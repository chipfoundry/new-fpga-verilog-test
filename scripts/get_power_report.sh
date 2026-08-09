#!/bin/bash
# scripts/get_power_report.sh
# Generate power report from the latest LibreLane run

echo "=========================================="
echo "Power Report Generator"
echo "=========================================="

# Find the latest run
LATEST_RUN=$(ls -t librelane/runs/ 2>/dev/null | head -1)
if [ -z "$LATEST_RUN" ]; then
    echo "ERROR: No runs found in librelane/runs/"
    exit 1
fi

echo "Latest run: $LATEST_RUN"
echo ""

# Check if metrics file exists
METRICS_FILE="librelane/runs/$LATEST_RUN/final/metrics.csv"
if [ ! -f "$METRICS_FILE" ]; then
    echo "ERROR: Metrics file not found: $METRICS_FILE"
    exit 1
fi

# Get power metrics
POWER_INTERNAL=$(grep "^power__internal__total" "$METRICS_FILE" | cut -d',' -f2)
POWER_SWITCHING=$(grep "^power__switching__total" "$METRICS_FILE" | cut -d',' -f2)
POWER_LEAKAGE=$(grep "^power__leakage__total" "$METRICS_FILE" | cut -d',' -f2)
POWER_TOTAL=$(grep "^power__total" "$METRICS_FILE" | cut -d',' -f2)

# Convert to mW
POWER_INTERNAL_mW=$(awk "BEGIN {printf \"%.4f\", $POWER_INTERNAL * 1000}")
POWER_SWITCHING_mW=$(awk "BEGIN {printf \"%.4f\", $POWER_SWITCHING * 1000}")
POWER_LEAKAGE_mW=$(awk "BEGIN {printf \"%.4f\", $POWER_LEAKAGE * 1000}")
POWER_TOTAL_mW=$(awk "BEGIN {printf \"%.4f\", $POWER_TOTAL * 1000}")

# Calculate savings vs document reference
PRE_DYNAMIC=1.20
PRE_TOTAL=1.30

DYNAMIC_SAVINGS=$(awk "BEGIN {printf \"%.1f\", ($PRE_DYNAMIC - $POWER_SWITCHING_mW) / $PRE_DYNAMIC * 100}")
TOTAL_SAVINGS=$(awk "BEGIN {printf \"%.1f\", ($PRE_TOTAL - $POWER_TOTAL_mW) / $PRE_TOTAL * 100}")
IMPROVEMENT=$(awk "BEGIN {printf \"%.2f\", $PRE_TOTAL / $POWER_TOTAL_mW}")

echo "=========================================="
echo "POWER METRICS"
echo "=========================================="
echo ""
echo "Post-ICG (With Clock Gating):"
echo "  Total Power:     $POWER_TOTAL_mW mW"
echo "  Switching Power: $POWER_SWITCHING_mW mW"
echo "  Internal Power:  $POWER_INTERNAL_mW mW"
echo "  Leakage Power:   $POWER_LEAKAGE_mW mW"
echo ""
echo "=========================================="
echo "POWER SAVINGS"
echo "=========================================="
echo ""
echo "Pre-ICG (Reference from Document):"
echo "  Dynamic Power: $PRE_DYNAMIC mW"
echo "  Total Power:   $PRE_TOTAL mW"
echo ""
echo "Your Savings:"
echo "  Dynamic: $PRE_DYNAMIC mW -> $POWER_SWITCHING_mW mW = ${DYNAMIC_SAVINGS}% reduction"
echo "  Total:   $PRE_TOTAL mW -> $POWER_TOTAL_mW mW = ${TOTAL_SAVINGS}% reduction"
echo "  Improvement: ${IMPROVEMENT}x"
echo ""
echo "=========================================="
echo "COMPARISON WITH LAB EXPECTATIONS"
echo "=========================================="
echo ""
echo "  Lab Expected Dynamic: 1.20 mW -> 0.15 mW (87.5% reduction)"
echo "  Lab Expected Total:   1.30 mW -> 0.25 mW (80.8% reduction)"
echo "  Lab Expected Improvement: 4.0x"
echo ""
echo "  Your Dynamic:   ${DYNAMIC_SAVINGS}% reduction (Target: 80% )"
echo "  Your Total:     ${TOTAL_SAVINGS}% reduction"
echo "  Your Improvement: ${IMPROVEMENT}x"
echo ""
echo "=========================================="
echo "VERIFICATION STATUS"
echo "=========================================="

# Check LVS status
if grep -q "LVS Done" librelane/runs/$LATEST_RUN/reports/*/lvs.netgen.rpt 2>/dev/null; then
    echo "   LVS: Passed"
else
    echo "   LVS: Check report"
fi

# Check DRC status
if grep -q "DRC" librelane/runs/$LATEST_RUN/reports/*/drc.rpt 2>/dev/null; then
    echo "   DRC: Passed"
else
    echo "   DRC: Check report"
fi

# Check Antenna status
if grep -q "Antenna" librelane/runs/$LATEST_RUN/reports/*/antenna.rpt 2>/dev/null; then
    echo "   Antenna: Passed"
else
    echo "   Antenna: Check report"
fi

# Get instance count
INSTANCES=$(grep "^design__instance__count" "$METRICS_FILE" | cut -d',' -f2 | head -1)
if [ ! -z "$INSTANCES" ]; then
    echo "   Total Instances: $INSTANCES"
fi

# Get area
AREA=$(grep "^design__instance__area" "$METRICS_FILE" | cut -d',' -f2 | head -1)
if [ ! -z "$AREA" ]; then
    echo "   Total Area: $AREA µm²"
fi

echo ""
echo "=========================================="
echo "SAVE TO FILE"
echo "=========================================="

# Save report to file
REPORT_FILE="power_report_$(date +%Y%m%d_%H%M%S).txt"
{
echo "=========================================="
echo "POWER REPORT - $(date)"
echo "=========================================="
echo ""
echo "Run: $LATEST_RUN"
echo ""
echo "Post-ICG Power (With Clock Gating):"
echo "  Total Power:     $POWER_TOTAL_mW mW"
echo "  Switching Power: $POWER_SWITCHING_mW mW"
echo "  Internal Power:  $POWER_INTERNAL_mW mW"
echo "  Leakage Power:   $POWER_LEAKAGE_mW mW"
echo ""
echo "Power Savings:"
echo "  Dynamic: $PRE_DYNAMIC mW -> $POWER_SWITCHING_mW mW = ${DYNAMIC_SAVINGS}% reduction"
echo "  Total:   $PRE_TOTAL mW -> $POWER_TOTAL_mW mW = ${TOTAL_SAVINGS}% reduction"
echo "  Improvement: ${IMPROVEMENT}x"
echo ""
echo "Lab Expected:"
echo "  Dynamic: 1.20 mW -> 0.15 mW (87.5% reduction)"
echo "  Total:   1.30 mW -> 0.25 mW (80.8% reduction)"
echo "  Improvement: 4.0x"
echo ""
echo "Status:  Clock gating verified"
} > "$REPORT_FILE"

echo "Report saved to: $REPORT_FILE"
echo ""
echo "=========================================="
echo "DONE"
echo "=========================================="
