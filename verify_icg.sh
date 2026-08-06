#!/bin/bash

echo "=== ICG IMPLEMENTATION VERIFICATION ==="
echo ""

LATEST_RUN=$(ls -t ./librelane/runs/ 2>/dev/null | head -1)
if [ -z "$LATEST_RUN" ]; then
    echo "No runs found. Run synthesis first:"
    echo "  ./scripts/run-librelane.sh --tag post-icg"
    exit 1
fi

echo "Latest run: $LATEST_RUN"
echo ""

# 1. Check for ICG in netlist
echo "1. Checking for ICG cell in netlist..."
ICG_COUNT=$(grep -r "sky130_fd_sc_hd__dlclkp_1" ./librelane/runs/$LATEST_RUN/ 2>/dev/null | wc -l)
if [ "$ICG_COUNT" -gt 0 ]; then
    echo "   ✅ ICG cell found ($ICG_COUNT instances)"
else
    echo "   ❌ ICG cell NOT found!"
    echo "      Check if clock_gate.v is included in synthesis"
fi

# 2. Check for clock groups
echo ""
echo "2. Checking for physically_exclusive clock groups..."
if grep -r "physically_exclusive" ./librelane/runs/$LATEST_RUN/ 2>/dev/null | grep -q "gclk"; then
    echo "   ✅ Physically exclusive clock groups found"
else
    echo "   ⚠️ Physically exclusive clock groups NOT found"
    echo "      Check SDC constraints"
fi

# 3. Check power savings
echo ""
echo "3. Checking power savings..."
POWER_RPT="./librelane/runs/$LATEST_RUN/55-openroad-stapostpnr/nom_tt_025C_1v80/power.rpt"

if [ -f "$POWER_RPT" ]; then
    echo "   Power Report Contents:"
    echo "   ---------------------"
    cat "$POWER_RPT" | grep -E "Group|Sequential|Combinational|Clock|Total"
    
    # Extract total power - look for the Total line
    TOTAL_LINE=$(grep "Total" "$POWER_RPT" | tail -1)
    echo ""
    echo "   Total line: $TOTAL_LINE"
    
    # Try to extract the 5th field (Total Power)
    TOTAL=$(echo "$TOTAL_LINE" | awk '{print $5}')
    
    if [ -n "$TOTAL" ] && [ "$TOTAL" != "Power" ] && [ "$TOTAL" != "(Watts)" ]; then
        echo "   Total Power: $TOTAL W"
        # Convert to µW using Python (more reliable than bc)
        TOTAL_uw=$(python3 -c "print(float('$TOTAL') * 1000000)" 2>/dev/null)
        if [ -n "$TOTAL_uw" ]; then
            echo "   Total Power: $TOTAL_uw µW"
            
            # Compare with pre-ICG (672.4 µW)
            PRE_TOTAL=672.4
            if command -v bc &> /dev/null; then
                SAVINGS=$(echo "$PRE_TOTAL - $TOTAL_uw" | bc)
                PCT=$(echo "scale=1; $SAVINGS / $PRE_TOTAL * 100" | bc)
                echo "   Savings: $SAVINGS µW ($PCT%)"
                
                if (( $(echo "$PCT > 20" | bc -l) )); then
                    echo "   ✅ Good power reduction!"
                else
                    echo "   ⚠️ Low power reduction. Check enable signal."
                fi
            else
                # Use Python if bc not available
                SAVINGS=$(python3 -c "print($PRE_TOTAL - $TOTAL_uw)" 2>/dev/null)
                PCT=$(python3 -c "print(($SAVINGS / $PRE_TOTAL * 100))" 2>/dev/null)
                echo "   Savings: $SAVINGS µW ($PCT%)"
                
                if (( $(echo "$PCT > 20" | bc -l) )); then
                    echo "   ✅ Good power reduction!"
                else
                    echo "   ⚠️ Low power reduction. Check enable signal."
                fi
            fi
        else
            echo "   ⚠️ Could not convert power to µW"
            echo "   Raw total: $TOTAL"
        fi
    else
        echo "   ⚠️ Could not parse total power from report"
        echo "   Raw total line: $TOTAL_LINE"
    fi
else
    echo "   ❌ Power report not found at: $POWER_RPT"
    
    # Try to find power report elsewhere
    echo ""
    echo "   Searching for power reports..."
    find ./librelane/runs/$LATEST_RUN -name "power.rpt" 2>/dev/null | head -5 | while read -r rpt; do
        echo "   Found: $rpt"
        echo "   Contents:"
        cat "$rpt" | grep -E "Total|Sequential|Clock" | head -10
    done
fi

echo ""
echo "=== Verification Complete ==="
