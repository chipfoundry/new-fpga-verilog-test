#!/bin/bash
# scripts/check_lvs_timing.sh

echo "=========================================="
echo "LVS and Timing Closure Check"
echo "=========================================="

LATEST_RUN=$(ls -t librelane/runs/ 2>/dev/null | head -1)

if [ -z "$LATEST_RUN" ]; then
    echo "No runs found"
    exit 1
fi

echo "Latest Run: $LATEST_RUN"
echo ""

# 1. Check LVS
echo "--------------------------------------------------"
echo "1. LVS Status"
echo "--------------------------------------------------"

if [ -f "librelane/runs/$LATEST_RUN/final/metrics.csv" ]; then
    echo "   LVS Metrics:"
    grep -E "lvs" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null | while read line; do
        key=$(echo "$line" | cut -d',' -f1)
        value=$(echo "$line" | cut -d',' -f2)
        if [ "$value" = "0" ]; then
            echo "     [OK] $key: $value"
        else
            echo "     [FAIL] $key: $value"
        fi
    done
else
    echo "   No metrics.csv found"
fi

echo ""
echo "--------------------------------------------------"
echo "2. Timing Status"
echo "--------------------------------------------------"

if [ -f "librelane/runs/$LATEST_RUN/final/metrics.csv" ]; then
    SETUP_WS=$(grep "timing__setup__ws" librelane/runs/$LATEST_RUN/final/metrics.csv | head -1 | cut -d',' -f2 2>/dev/null)
    HOLD_WS=$(grep "timing__hold__ws" librelane/runs/$LATEST_RUN/final/metrics.csv | head -1 | cut -d',' -f2 2>/dev/null)
    SETUP_WNS=$(grep "timing__setup__wns" librelane/runs/$LATEST_RUN/final/metrics.csv | head -1 | cut -d',' -f2 2>/dev/null)
    HOLD_WNS=$(grep "timing__hold__wns" librelane/runs/$LATEST_RUN/final/metrics.csv | head -1 | cut -d',' -f2 2>/dev/null)
    SETUP_TNS=$(grep "timing__setup__tns" librelane/runs/$LATEST_RUN/final/metrics.csv | head -1 | cut -d',' -f2 2>/dev/null)
    HOLD_TNS=$(grep "timing__hold__tns" librelane/runs/$LATEST_RUN/final/metrics.csv | head -1 | cut -d',' -f2 2>/dev/null)
    
    # Default values if empty
    [ -z "$SETUP_WS" ] && SETUP_WS="N/A"
    [ -z "$HOLD_WS" ] && HOLD_WS="N/A"
    [ -z "$SETUP_WNS" ] && SETUP_WNS="N/A"
    [ -z "$HOLD_WNS" ] && HOLD_WNS="N/A"
    [ -z "$SETUP_TNS" ] && SETUP_TNS="N/A"
    [ -z "$HOLD_TNS" ] && HOLD_TNS="N/A"
    
    echo "   Timing Metrics:"
    echo "    Setup WNS: $SETUP_WNS ns (must be >= 0)"
    echo "    Setup WS:  $SETUP_WS ns"
    echo "    Setup TNS: $SETUP_TNS ns"
    echo "    Hold WNS:  $HOLD_WNS ns (must be >= 0)"
    echo "    Hold WS:   $HOLD_WS ns"
    echo "    Hold TNS:  $HOLD_TNS ns"
    echo ""
    
    # Check timing status using awk for numeric comparison
    SETUP_OK=1
    HOLD_OK=1
    
    if [ "$SETUP_WNS" != "N/A" ]; then
        if ! awk "BEGIN {exit !($SETUP_WNS >= 0)}" 2>/dev/null; then
            SETUP_OK=0
        fi
    else
        SETUP_OK=0
    fi
    
    if [ "$HOLD_WNS" != "N/A" ]; then
        if ! awk "BEGIN {exit !($HOLD_WNS >= 0)}" 2>/dev/null; then
            HOLD_OK=0
        fi
    else
        HOLD_OK=0
    fi
    
    if [ $SETUP_OK -eq 1 ] && [ $HOLD_OK -eq 1 ]; then
        echo "   [OK] Timing: PASSED"
    else
        echo "   [FAIL] Timing: FAILED"
        if [ $SETUP_OK -ne 1 ]; then
            echo "     - Setup violation: $SETUP_WNS ns"
        fi
        if [ $HOLD_OK -ne 1 ]; then
            echo "     - Hold violation: $HOLD_WNS ns"
        fi
    fi
else
    echo "   No metrics.csv found"
fi

echo ""
echo "--------------------------------------------------"
echo "3. Summary"
echo "--------------------------------------------------"

ALL_PASS=1

# Check LVS
if [ -f "librelane/runs/$LATEST_RUN/final/metrics.csv" ]; then
    LVS_ERROR=$(grep "design__lvs_error__count" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null | cut -d',' -f2 | tr -d '\r')
    if [ "$LVS_ERROR" = "0" ]; then
        echo "   [OK] LVS: PASSED"
    else
        echo "   [FAIL] LVS: FAILED (${LVS_ERROR:-unknown} errors)"
        ALL_PASS=0
    fi
    
    # Check timing
    SETUP_WNS=$(grep "timing__setup__wns" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null | head -1 | cut -d',' -f2 | tr -d '\r')
    HOLD_WNS=$(grep "timing__hold__wns" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null | head -1 | cut -d',' -f2 | tr -d '\r')
    
    SETUP_OK=1
    HOLD_OK=1
    
    if [ -n "$SETUP_WNS" ] && [ "$SETUP_WNS" != "N/A" ]; then
        if ! awk "BEGIN {exit !($SETUP_WNS >= 0)}" 2>/dev/null; then
            SETUP_OK=0
        fi
    else
        SETUP_OK=0
    fi
    
    if [ -n "$HOLD_WNS" ] && [ "$HOLD_WNS" != "N/A" ]; then
        if ! awk "BEGIN {exit !($HOLD_WNS >= 0)}" 2>/dev/null; then
            HOLD_OK=0
        fi
    else
        HOLD_OK=0
    fi
    
    if [ $SETUP_OK -eq 1 ] && [ $HOLD_OK -eq 1 ]; then
        echo "   [OK] Timing: PASSED"
    else
        echo "   [FAIL] Timing: FAILED"
        ALL_PASS=0
    fi
fi

echo ""
echo "=========================================="

if [ $ALL_PASS -eq 1 ]; then
    echo "ALL CHECKS PASSED!"
    echo "  Your design is ready for final sign-off!"
    echo ""
    echo "  Next steps:"
    echo "  1. Tag your design: git tag v1.0.0-final"
    echo "  2. Push tags: git push --tags"
else
    echo "SOME CHECKS FAILED!"
    echo "  Please review the issues above"
    echo ""
    echo "  Common fixes:"
    echo "  - Setup violations: Restructure critical path, tighten SDC"
    echo "  - Hold violations: Add hold buffers, increase RSZ_HOLD_MAX_BUFFER_PERCENT"
    echo "  - LVS errors: Check pin_order.cfg for port name mismatches"
fi

echo "=========================================="
