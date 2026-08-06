#!/bin/bash
# scripts/final_submission.sh

echo "=========================================="
echo "FINAL SUBMISSION PREPARATION"
echo "=========================================="
echo ""

# 1. Update info.yaml
echo "1. Update info.yaml..."
if [ -f "info.yaml" ]; then
    echo "  [OK] info.yaml exists"
    echo "  Please verify your name and discord are correct:"
    grep -E "author:|discord:" info.yaml
else
    echo "  [FAIL] info.yaml not found"
    exit 1
fi
echo ""

# 2. Check tag
echo "2. Check git tag..."
if git tag | grep -q "v1.0.0-final"; then
    echo "  [OK] Tag v1.0.0-final exists"
else
    echo "  [WARN] Tag not found. Creating..."
    git tag v1.0.0-final
    git push --tags
    echo "  [OK] Tag created and pushed"
fi
echo ""

# 3. Find latest run
LATEST_RUN=$(ls -t librelane/runs/ 2>/dev/null | head -1)
echo "3. Latest run: $LATEST_RUN"
echo ""

# 4. Check GDS file
echo "4. Check GDS file..."
GDS_FILE="librelane/runs/$LATEST_RUN/final/gds/tt_um_silicon_dreams.gds"
if [ -f "$GDS_FILE" ]; then
    GDS_SIZE=$(du -h "$GDS_FILE" 2>/dev/null | cut -f1)
    echo "  [OK] GDS file: $(basename $GDS_FILE) ($GDS_SIZE)"
else
    echo "  [FAIL] GDS file not found: $GDS_FILE"
    exit 1
fi
echo ""

# 5. Build submission
echo "5. Building submission tarball..."
./scripts/build-submission.sh
echo ""

# 6. Final checklist
echo "6. Running final checklist..."
./scripts/pre_submission_checklist.sh
echo ""

echo "=========================================="
echo "SUBMISSION READY"
echo "=========================================="
echo ""
echo "Files in submission/:"
ls -la submission/
echo ""
echo "Next steps:"
echo "1. Upload submission/silicon-dreams-*.tar.gz to portal.chipfoundry.io"
echo "2. Or create GitHub release:"
echo "   gh release create v1.0.0-final submission/*.tar.gz --title \"M3 tape-out submission\""
echo "3. Wait for shuttle confirmation email"
echo "=========================================="
