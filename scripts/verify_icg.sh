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
    TOTAL=$(grep "Total" "$POWER_RPT" | tail -1 | awk '{print $5}')
    TOTAL_uw=$(echo "$TOTAL * 1000000" | bc)
    echo "   Total Power: $TOTAL_uw µW"
    
    PRE_TOTAL=672.4
    SAVINGS=$(echo "$PRE_TOTAL - $TOTAL_uw" | bc)
    PCT=$(echo "scale=1; $SAVINGS / $PRE_TOTAL * 100" | bc)
    echo "   Savings: $SAVINGS µW ($PCT%)"
    
    if (( $(echo "$PCT > 20" | bc -l) )); then
        echo "   ✅ Good power reduction!"
    else
        echo "   ⚠️ Low power reduction. Check enable signal."
    fi
else
    echo "   ❌ Power report not found"
fi

echo ""
echo "=== Verification Complete ==="
