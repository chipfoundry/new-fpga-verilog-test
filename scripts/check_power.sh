#!/bin/bash

echo "=== Power Report ==="
echo ""

# Get the latest run
LATEST_RUN=$(ls -t ./librelane/runs/ 2>/dev/null | head -1)

if [ -z "$LATEST_RUN" ]; then
    echo "No runs found!"
    exit 1
fi

echo "Latest run: $LATEST_RUN"
echo ""

# Check for power.rpt file
POWER_RPT="./librelane/runs/$LATEST_RUN/55-openroad-stapostpnr/nom_tt_025C_1v80/power.rpt"

if [ -f "$POWER_RPT" ]; then
    echo "=== Power Report Contents ==="
    echo "----------------------------"
    cat "$POWER_RPT"
    echo ""
    echo "----------------------------"
else
    echo "Power report not found at: $POWER_RPT"
    
    # Try to find it
    echo ""
    echo "Searching for power.rpt files..."
    ls -la ./librelane/runs/$LATEST_RUN/*/power.rpt 2>/dev/null || echo "No power.rpt files found"
    ls -la ./librelane/runs/$LATEST_RUN/*/*/power.rpt 2>/dev/null || echo "No power.rpt files found in subdirectories"
fi

echo ""
echo "=== Done ==="
