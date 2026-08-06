#!/bin/bash
# scripts/build-submission.sh

echo "=========================================="
echo "Building Submission Tarball"
echo "=========================================="

# Get Discord handle from info.yaml
if [ -f "info.yaml" ]; then
    DISCORD=$(grep "discord:" info.yaml | cut -d':' -f2 | sed 's/^ *//' | tr -d '"' | head -1)
    if [ -z "$DISCORD" ] || [ "$DISCORD" = "YOUR_DISCORD_HANDLE" ]; then
        DISCORD="silicon-dreams"
    fi
else
    DISCORD="silicon-dreams"
fi

# Get latest run
LATEST_RUN=$(ls -t librelane/runs/ 2>/dev/null | head -1)

if [ -z "$LATEST_RUN" ]; then
    echo "ERROR: No runs found in librelane/runs/"
    exit 1
fi

echo "Latest run: $LATEST_RUN"
echo "Discord: $DISCORD"

# Create submission directory
mkdir -p submission

# Build tarball name
TARBALL="submission/silicon-dreams-$DISCORD-m3.tar.gz"

echo ""
echo "Creating tarball: $TARBALL"

# Find actual GDS file (could be top.gds or tt_um_silicon_dreams.gds)
GDS_FILE=$(find librelane/runs/$LATEST_RUN/final/gds -name "*.gds" 2>/dev/null | head -1)
LEF_FILE=$(find librelane/runs/$LATEST_RUN/final/lef -name "*.lef" 2>/dev/null | head -1)

if [ -z "$GDS_FILE" ]; then
    echo "  [ERROR] No GDS file found!"
    exit 1
fi

if [ -z "$LEF_FILE" ]; then
    echo "  [WARN] No LEF file found"
fi

echo "  GDS: $GDS_FILE"
echo "  LEF: $LEF_FILE"
echo ""

# Create tarball with found files
tar -czf "$TARBALL" \
    "$GDS_FILE" \
    "$LEF_FILE" \
    "librelane/runs/$LATEST_RUN/final/metrics.csv" \
    "info.yaml" \
    2>/dev/null

if [ $? -eq 0 ]; then
    echo "[OK] Tarball created successfully"
    echo "  Size: $(du -h "$TARBALL" | cut -f1)"
    echo "  Path: $TARBALL"
    
    echo ""
    echo "Tarball contents:"
    tar -tzf "$TARBALL"
else
    echo "[FAIL] Failed to create tarball"
    exit 1
fi

echo ""
echo "=========================================="
echo "SUBMISSION READY"
echo "=========================================="
echo ""
echo "To upload via GitHub release:"
echo "  gh release create v1.0.0-final $TARBALL --title \"M3 tape-out submission\""
echo ""
echo "Or upload via portal.chipfoundry.io"
echo "=========================================="
