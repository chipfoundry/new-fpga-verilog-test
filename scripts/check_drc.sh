#!/bin/bash
# scripts/check_drc.sh

echo "=========================================="
echo "        DRC Report Check"
echo "=========================================="

LATEST_RUN=$(ls -t librelane/runs/ 2>/dev/null | head -1)

if [ -z "$LATEST_RUN" ]; then
    echo " No runs found in librelane/runs/"
    echo ""
    echo "Please run LibreLane first:"
    echo "  ./scripts/run-librelane-local.sh"
    exit 1
fi

echo " Latest Run: $LATEST_RUN"
echo ""

# 1. Check metrics CSV
echo "──────────────────────────────────────────"
echo "1. DRC Metrics (from metrics.csv)"
echo "──────────────────────────────────────────"
if [ -f "librelane/runs/$LATEST_RUN/final/metrics.csv" ]; then
    echo ""
    echo "  DRC Results:"
    grep -E "drc__|magic__drc|klayout__drc|route__drc" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null | while read line; do
        key=$(echo "$line" | cut -d',' -f1)
        value=$(echo "$line" | cut -d',' -f2)
        if [ "$value" = "0" ] || [ "$value" = "0.0" ]; then
            echo "     $key: $value"
        else
            echo "     $key: $value"
        fi
    done
    
    echo ""
    echo "  Antenna Results:"
    grep -E "antenna" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null | while read line; do
        key=$(echo "$line" | cut -d',' -f1)
        value=$(echo "$line" | cut -d',' -f2)
        if [ "$value" = "0" ] || [ "$value" = "0.0" ]; then
            echo "     $key: $value"
        else
            echo "      $key: $value"
        fi
    done
else
    echo "    No metrics.csv found"
fi

echo ""
echo "──────────────────────────────────────────"
echo "2. DRC Report (violations)"
echo "──────────────────────────────────────────"

# Check multiple DRC report locations
DRC_RPT="librelane/runs/$LATEST_RUN/reports/signoff/drc.rpt"
DRC_KLAYOUT_RPT="librelane/runs/$LATEST_RUN/reports/signoff/drc.klayout.rpt"
DRC_KLAYOUT_XML="librelane/runs/$LATEST_RUN/reports/signoff/drc.klayout.xml"

DRC_FOUND=0

if [ -f "$DRC_RPT" ]; then
    DRC_FOUND=1
    ERROR_COUNT=$(grep -c -i "ERROR\|violation" "$DRC_RPT" 2>/dev/null || echo 0)
    if [ "$ERROR_COUNT" -eq 0 ] || [ "$ERROR_COUNT" = "" ]; then
        ERROR_COUNT=0
    fi
    echo "    drc.rpt: $ERROR_COUNT violations"
    if [ "$ERROR_COUNT" -gt 0 ]; then
        echo ""
        echo "   First 5 violations:"
        grep -i "ERROR\|violation" "$DRC_RPT" 2>/dev/null | head -5 | sed 's/^/     /'
    else
        echo "    No violations found in drc.rpt"
    fi
fi

if [ -f "$DRC_KLAYOUT_RPT" ]; then
    DRC_FOUND=1
    KLAYOUT_COUNT=$(grep -c -i "ERROR\|violation" "$DRC_KLAYOUT_RPT" 2>/dev/null || echo 0)
    if [ "$KLAYOUT_COUNT" -eq 0 ] || [ "$KLAYOUT_COUNT" = "" ]; then
        KLAYOUT_COUNT=0
    fi
    echo "    drc.klayout.rpt: $KLAYOUT_COUNT violations"
    if [ "$KLAYOUT_COUNT" -gt 0 ]; then
        echo ""
        echo "   First 5 KLayout violations:"
        grep -i "ERROR\|violation" "$DRC_KLAYOUT_RPT" 2>/dev/null | head -5 | sed 's/^/     /'
    else
        echo "    No violations found in drc.klayout.rpt"
    fi
fi

if [ -f "$DRC_KLAYOUT_XML" ]; then
    DRC_FOUND=1
    XML_COUNT=$(grep -c "<violation" "$DRC_KLAYOUT_XML" 2>/dev/null || echo 0)
    if [ "$XML_COUNT" -eq 0 ] || [ "$XML_COUNT" = "" ]; then
        XML_COUNT=0
    fi
    echo "    drc.klayout.xml: $XML_COUNT violations"
fi

if [ "$DRC_FOUND" -eq 0 ]; then
    echo "     No DRC report files found"
    echo "   (This is normal if DRC passed with zero violations)"
fi

echo ""
echo "──────────────────────────────────────────"
echo "3. Flow Status"
echo "──────────────────────────────────────────"

if [ -f "librelane/runs/$LATEST_RUN/run.log" ]; then
    if grep -q "Flow complete" librelane/runs/$LATEST_RUN/run.log 2>/dev/null; then
        echo "    Flow completed successfully"
    else
        echo "     Flow may not have completed"
        echo "   Last 5 lines of run.log:"
        tail -5 librelane/runs/$LATEST_RUN/run.log 2>/dev/null | sed 's/^/     /'
    fi
else
    echo "    No run.log found"
fi

echo ""
echo "──────────────────────────────────────────"
echo "4. Summary"
echo "──────────────────────────────────────────"

# Check if all DRC metrics are zero
ALL_CLEAN=1

if [ -f "librelane/runs/$LATEST_RUN/final/metrics.csv" ]; then
    if grep -q "magic__drc_error__count,0" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null; then
        echo "    Magic DRC: Clean"
    else
        echo "    Magic DRC: Has violations"
        ALL_CLEAN=0
    fi
    
    if grep -q "klayout__drc_error__count,0" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null; then
        echo "    KLayout DRC: Clean"
    else
        echo "    KLayout DRC: Has violations"
        ALL_CLEAN=0
    fi
    
    if grep -q "route__drc_errors,0" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null; then
        echo "    Routing DRC: Clean"
    else
        echo "    Routing DRC: Has violations"
        ALL_CLEAN=0
    fi
    
    if grep -q "antenna__violating__nets,0" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null; then
        echo "    Antenna: Clean"
    else
        echo "    Antenna: Has violations"
        ALL_CLEAN=0
    fi
else
    echo "    Cannot verify - metrics.csv missing"
    ALL_CLEAN=0
fi

echo ""
echo "=========================================="

if [ "$ALL_CLEAN" -eq 1 ]; then
    echo " ALL DRC CHECKS PASSED!"
    echo "   Your design is manufacturable!"
    echo "   Ready for final sign-off!"
else
    echo " SOME DRC CHECKS FAILED!"
    echo "   Please review the violations above"
    echo "   and apply the appropriate fixes."
    echo ""
    echo "   Common fixes:"
    echo "   - met1 spacing: Lower PL_TARGET_DENSITY_PCT"
    echo "   - antenna: Set DIODE_INSERTION_STRATEGY: 3"
    echo "   - tap spacing: Set FP_TAP_DISTANCE: 14"
fi

echo "=========================================="
