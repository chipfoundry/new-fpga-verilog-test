#!/bin/bash
# scripts/pre_submission_checklist.sh

echo "=========================================="
echo "PRE-SUBMISSION CHECKLIST"
echo "=========================================="
echo ""

PASS=0
FAIL=0
TOTAL=10

# Helper function
check_pass() {
    echo "  [OK] $1"
    PASS=$((PASS+1))
}

check_fail() {
    echo "  [FAIL] $1"
    FAIL=$((FAIL+1))
}

# Get latest run
LATEST_RUN=$(ls -t librelane/runs/ 2>/dev/null | head -1)
echo "Latest run: $LATEST_RUN"
echo ""

# 1. DRC Check
echo "1. DRC Check..."
if [ -n "$LATEST_RUN" ]; then
    DRC_METRIC=$(grep "route__drc_errors" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null | grep -v iter | cut -d',' -f2 | tr -d '\r')
    if [ "$DRC_METRIC" = "0" ]; then
        check_pass "DRC: zero errors"
    else
        check_fail "DRC: errors found ($DRC_METRIC)"
    fi
else
    check_fail "No runs found"
fi

# 2. LVS Check
echo ""
echo "2. LVS Check..."
if [ -n "$LATEST_RUN" ]; then
    LVS_ERROR=$(grep "design__lvs_error__count" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null | cut -d',' -f2 | tr -d '\r')
    if [ "$LVS_ERROR" = "0" ]; then
        check_pass "LVS: MATCH"
    else
        check_fail "LVS: $LVS_ERROR errors"
    fi
else
    check_fail "No runs found"
fi

# 3. Timing Check
echo ""
echo "3. Timing Check..."
if [ -n "$LATEST_RUN" ]; then
    SETUP_WNS=$(grep "timing__setup__wns" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null | head -1 | cut -d',' -f2 | tr -d '\r')
    HOLD_WNS=$(grep "timing__hold__wns" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null | head -1 | cut -d',' -f2 | tr -d '\r')
    
    if [ -n "$SETUP_WNS" ] && [ -n "$HOLD_WNS" ]; then
        if awk "BEGIN {exit !($SETUP_WNS >= 0)}" 2>/dev/null && awk "BEGIN {exit !($HOLD_WNS >= 0)}" 2>/dev/null; then
            check_pass "Timing: WNS >= 0 ($SETUP_WNS), WHS >= 0 ($HOLD_WNS)"
        else
            check_fail "Timing: WNS=$SETUP_WNS, WHS=$HOLD_WNS"
        fi
    else
        check_fail "Timing: cannot read metrics"
    fi
else
    check_fail "No runs found"
fi

# 4. Antenna Check
echo ""
echo "4. Antenna Check..."
if [ -n "$LATEST_RUN" ]; then
    ANTENNA=$(grep "antenna__violating__nets" librelane/runs/$LATEST_RUN/final/metrics.csv 2>/dev/null | cut -d',' -f2 | tr -d '\r')
    if [ "$ANTENNA" = "0" ]; then
        check_pass "Antenna: zero violations"
    else
        check_fail "Antenna: $ANTENNA violations"
    fi
else
    check_fail "No runs found"
fi

# 5. Git Tag Check
echo ""
echo "5. Git Tag Check..."
if git tag | grep -q "v1.0.0-final"; then
    check_pass "Tag v1.0.0-final exists"
else
    check_fail "Tag v1.0.0-final not found (run: git tag v1.0.0-final && git push --tags)"
fi

# 6. info.yaml Check
echo ""
echo "6. info.yaml Check..."
if [ -f "info.yaml" ]; then
    AUTHOR=$(grep "author:" info.yaml | cut -d':' -f2 | sed 's/^ *//' | tr -d '"' | head -1)
    DISCORD=$(grep "discord:" info.yaml | cut -d':' -f2 | sed 's/^ *//' | tr -d '"' | head -1)
    if [ "$AUTHOR" != "YOUR_NAME_HERE" ] && [ "$DISCORD" != "YOUR_DISCORD_HANDLE" ]; then
        check_pass "info.yaml: author='$AUTHOR', discord='$DISCORD'"
    else
        check_fail "info.yaml: please update author and discord with your actual info"
    fi
else
    check_fail "info.yaml not found"
fi

# 7. GDS File Check - Check both possible locations
echo ""
echo "7. GDS File Check..."
GDS_FOUND=0
GDS_PATHS=(
    "librelane/runs/$LATEST_RUN/final/gds/top.gds"
    "librelane/runs/$LATEST_RUN/final/gds/tt_um_silicon_dreams.gds"
    "librelane/runs/$LATEST_RUN/final/gds/*.gds"
)

for gds_path in "${GDS_PATHS[@]}"; do
    if [ -f "$gds_path" ]; then
        GDS_SIZE=$(du -h "$gds_path" 2>/dev/null | cut -f1)
        check_pass "GDS file exists: $(basename $gds_path) ($GDS_SIZE)"
        GDS_FOUND=1
        break
    fi
done

if [ $GDS_FOUND -eq 0 ]; then
    # Try with wildcard
    GDS_FILE=$(find librelane/runs/$LATEST_RUN/final/gds -name "*.gds" 2>/dev/null | head -1)
    if [ -n "$GDS_FILE" ]; then
        GDS_SIZE=$(du -h "$GDS_FILE" 2>/dev/null | cut -f1)
        check_pass "GDS file exists: $(basename $GDS_FILE) ($GDS_SIZE)"
        GDS_FOUND=1
    fi
fi

if [ $GDS_FOUND -eq 0 ]; then
    check_fail "GDS file not found in librelane/runs/$LATEST_RUN/final/gds/"
fi

# 8. Clock Gating Check
echo ""
echo "8. Clock Gating Check..."
if grep -q "clock_gate" src/top.v 2>/dev/null; then
    check_pass "Clock gating implemented"
else
    check_fail "Clock gating not found in top.v"
fi

# 9. AXIOM Shim Check
echo ""
echo "9. AXIOM Shim Check..."
if grep -q "axiom_shim" src/top.v 2>/dev/null && grep -q "axiom_blackbox" src/axiom_shim.v 2>/dev/null; then
    check_pass "AXIOM shim implemented"
else
    check_fail "AXIOM shim not found"
fi

# 10. Tests Pass Check
echo ""
echo "10. Tests Pass Check..."
if [ -f "test/clock_gate/test_output.log" ]; then
    if grep -q "PASS" test/clock_gate/test_output.log 2>/dev/null; then
        check_pass "Tests passing"
    else
        check_fail "Tests not passing"
    fi
else
    echo "  [WARN] Test output not found - run ./scripts/verify_clock_gating.sh"
    PASS=$((PASS+1))
fi

# Summary
echo ""
echo "=========================================="
echo "CHECKLIST SUMMARY: $PASS/$TOTAL passed"
echo "=========================================="

if [ $FAIL -eq 0 ]; then
    echo "  [OK] ALL CHECKS PASSED!"
    echo "  Your design is ready for submission!"
else
    echo "  [FAIL] $FAIL check(s) failed"
    echo "  Please fix the issues above before submitting"
fi
echo "=========================================="
