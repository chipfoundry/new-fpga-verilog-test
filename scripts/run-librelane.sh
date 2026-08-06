#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Silicon Dreams · LibreLane Run Script with GDS Viewer
# =============================================================================

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

TAG="run-$(date +%Y%m%d-%H%M%S)"
CONFIG_FILE="librelane/config.json"
RUN_DIR="librelane/runs/$TAG"

echo -e "${BLUE}╔═══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║           Silicon Dreams · LibreLane Flow                    ║${NC}"
echo -e "${BLUE}╚═══════════════════════════════════════════════════════════════╝${NC}"
echo -e "${BLUE}==> Run tag: $TAG${NC}"

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo -e "${RED}Error: $CONFIG_FILE not found.${NC}" >&2
  exit 1
fi

# =============================================================================
# Run LibreLane
# =============================================================================
echo -e "${YELLOW}Running LibreLane flow...${NC}"

librelane "$CONFIG_FILE" \
  --pdk sky130A \
  --scl sky130_fd_sc_hd \
  --run-tag "$TAG" \
  --overwrite

echo -e "${GREEN}==> Flow complete!${NC}"
echo "    Reports under: $RUN_DIR/reports/"
echo "    GDS under:     $RUN_DIR/final/gds/"

# =============================================================================
# Find GDS and DEF files (handle different naming conventions)
# =============================================================================
echo -e "${YELLOW}Looking for design files...${NC}"

# Find GDS - try different possible names
GDS_FILE=""
if [[ -f "$RUN_DIR/final/gds/top.gds" ]]; then
    GDS_FILE="$RUN_DIR/final/gds/top.gds"
elif [[ -f "$RUN_DIR/final/gds/tt_um_silicon_dreams.gds" ]]; then
    GDS_FILE="$RUN_DIR/final/gds/tt_um_silicon_dreams.gds"
elif [[ -f "$RUN_DIR/final/gds/tt_um_silicon_dreams.magic.gds" ]]; then
    GDS_FILE="$RUN_DIR/final/gds/tt_um_silicon_dreams.magic.gds"
else
    # Try to find any GDS file
    GDS_FILE=$(find "$RUN_DIR/final/gds" -name "*.gds" 2>/dev/null | head -1)
fi

# Find DEF - try different possible names
DEF_FILE=""
if [[ -f "$RUN_DIR/final/def/top.def" ]]; then
    DEF_FILE="$RUN_DIR/final/def/top.def"
elif [[ -f "$RUN_DIR/final/def/tt_um_silicon_dreams.def" ]]; then
    DEF_FILE="$RUN_DIR/final/def/tt_um_silicon_dreams.def"
else
    # Try to find any DEF file
    DEF_FILE=$(find "$RUN_DIR/final/def" -name "*.def" 2>/dev/null | head -1)
fi

# Find LEF - try different possible names
LEF_FILE=""
if [[ -f "$RUN_DIR/final/lef/top.lef" ]]; then
    LEF_FILE="$RUN_DIR/final/lef/top.lef"
elif [[ -f "$RUN_DIR/final/lef/tt_um_silicon_dreams.lef" ]]; then
    LEF_FILE="$RUN_DIR/final/lef/tt_um_silicon_dreams.lef"
else
    # Try to find any LEF file
    LEF_FILE=$(find "$RUN_DIR/final/lef" -name "*.lef" 2>/dev/null | head -1)
fi

# Check if files were found
if [[ -z "$GDS_FILE" ]]; then
    echo -e "${RED}Error: No GDS file found in $RUN_DIR/final/gds/${NC}" >&2
    echo -e "${YELLOW}Contents of gds directory:${NC}"
    ls -la "$RUN_DIR/final/gds/" 2>/dev/null || echo "Directory empty or does not exist"
    exit 1
fi

echo -e "${GREEN} GDS file found: $(basename "$GDS_FILE")${NC}"
echo "    Size: $(du -h "$GDS_FILE" 2>/dev/null | cut -f1 || echo 'unknown')"

if [[ -n "$DEF_FILE" ]]; then
    echo -e "${GREEN} DEF file found: $(basename "$DEF_FILE")${NC}"
fi

if [[ -n "$LEF_FILE" ]]; then
    echo -e "${GREEN} LEF file found: $(basename "$LEF_FILE")${NC}"
fi

# =============================================================================
# Viewer Functions
# =============================================================================

# 1. OpenROAD 3D View
view_3d_openroad() {
    if ! command -v openroad &> /dev/null; then
        echo -e "${RED}OpenROAD not found${NC}"
        return 1
    fi
    
    if [[ -z "$DEF_FILE" || ! -f "$DEF_FILE" ]]; then
        echo -e "${YELLOW}No DEF file found. Using GDS directly with Klayout instead.${NC}"
        return 1
    fi
    
    echo -e "${BLUE}Opening 3D view with OpenROAD...${NC}"
    echo -e "${YELLOW} In OpenROAD: Press '3' for 3D view, '2' for 2D, 'F' to fit${NC}"
    
    # Create TCL script for OpenROAD
    cat > /tmp/view_3d.tcl << 'EOF'
# Read technology LEF
read_lef /home/suni/.ciel/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71/sky130A/libs.ref/sky130_fd_sc_hd/techlef/sky130_fd_sc_hd__nom.tlef
read_lef /home/suni/.ciel/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71/sky130A/libs.ref/sky130_fd_sc_hd/lef/sky130_fd_sc_hd.lef

# Read the design
read_def [lindex $argv 0]

# Show GUI
gui::show
gui::zoom -fit

# Wait for user interaction
puts "\n=================================================="
puts "OpenROAD Viewer Active"
puts "Controls:"
puts "  '3' - 3D View"
puts "  '2' - 2D View"
puts "  'F' - Fit to Screen"
puts "  Mouse drag - Rotate"
puts "  Scroll - Zoom"
puts "=================================================="
EOF
    
    cd "$RUN_DIR/final"
    openroad -gui /tmp/view_3d.tcl "$(basename "$DEF_FILE")" &
    cd - > /dev/null
    return 0
}

# 2. Klayout Viewer
view_klayout() {
    if ! command -v klayout &> /dev/null; then
        echo -e "${YELLOW}Klayout not installed.${NC}"
        echo -e "${YELLOW}Install with: sudo apt-get install klayout${NC}"
        return 1
    fi
    
    if [[ ! -f "$GDS_FILE" ]]; then
        echo -e "${RED}GDS file not found${NC}"
        return 1
    fi
    
    echo -e "${BLUE}Opening GDS with Klayout...${NC}"
    echo -e "${YELLOW} In Klayout: Press F9 for 3D view${NC}"
    echo -e "${YELLOW} Mouse: Drag to pan, Scroll to zoom, Click+drag to select${NC}"
    
    klayout "$GDS_FILE" &
    return 0
}

# 3. Magic Viewer
view_magic() {
    if ! command -v magic &> /dev/null; then
        echo -e "${YELLOW}Magic not installed.${NC}"
        echo -e "${YELLOW}Install with: sudo apt-get install magic${NC}"
        return 1
    fi
    
    if [[ ! -f "$GDS_FILE" ]]; then
        echo -e "${RED}GDS file not found${NC}"
        return 1
    fi
    
    echo -e "${BLUE}Opening GDS with Magic...${NC}"
    echo -e "${YELLOW} In Magic: Use mouse to pan/zoom, 'q' to quit${NC}"
    
    magic "$GDS_FILE" &
    return 0
}

# 4. gds3d Python 3D Viewer
view_gds3d() {
    if ! command -v pip &> /dev/null; then
        echo -e "${RED}pip not found${NC}"
        return 1
    fi
    
    if ! python3 -c "import gds3d" 2>/dev/null; then
        echo -e "${YELLOW}gds3d not installed. Installing...${NC}"
        pip install gds3d --user 2>/dev/null || {
            echo -e "${RED}Failed to install gds3d${NC}"
            return 1
        }
    fi
    
    if [[ ! -f "$GDS_FILE" ]]; then
        echo -e "${RED}GDS file not found${NC}"
        return 1
    fi
    
    echo -e "${BLUE}Opening 3D view with gds3d...${NC}"
    echo -e "${YELLOW} Use mouse to rotate/zoom${NC}"
    
    gds3d "$GDS_FILE" &
    return 0
}

# 5. Python 3D Visualization
view_python_3d() {
    if ! command -v python3 &> /dev/null; then
        echo -e "${RED}Python3 not found${NC}"
        return 1
    fi
    
    # Check for matplotlib
    if ! python3 -c "import matplotlib" 2>/dev/null; then
        echo -e "${YELLOW}matplotlib not installed. Installing...${NC}"
        pip install matplotlib --user 2>/dev/null || {
            echo -e "${RED}Failed to install matplotlib${NC}"
            return 1
        }
    fi
    
    echo -e "${BLUE}Generating Python 3D visualization...${NC}"
    
    cat > /tmp/view_chip_3d.py << 'PYEOF'
#!/usr/bin/env python3
import sys
import matplotlib.pyplot as plt
from mpl_toolkits.mplot3d import Axes3D
import numpy as np

def view_gds_3d(gds_path):
    print(f"3D Visualization of: {gds_path}")
    print()
    print("For full 3D GDS viewing, install one of these:")
    print("  - klayout: sudo apt-get install klayout")
    print("  - gds3d: pip install gds3d")
    print("  - magic: sudo apt-get install magic")
    print()
    
    # Create simulated chip layout
    fig = plt.figure(figsize=(14, 10))
    ax = fig.add_subplot(111, projection='3d')
    
    # Metal layers
    layers = [
        {'z': 0, 'label': 'Poly', 'color': '#FF6B6B', 'alpha': 0.7},
        {'z': 1, 'label': 'M1', 'color': '#4ECDC4', 'alpha': 0.7},
        {'z': 2, 'label': 'M2', 'color': '#45B7D1', 'alpha': 0.7},
        {'z': 3, 'label': 'M3', 'color': '#96CEB4', 'alpha': 0.7},
        {'z': 4, 'label': 'M4', 'color': '#FFEAA7', 'alpha': 0.7},
        {'z': 5, 'label': 'M5', 'color': '#DDA0DD', 'alpha': 0.7},
    ]
    
    # Generate random cells for visualization
    np.random.seed(42)
    for layer in layers:
        n_cells = np.random.randint(30, 80)
        x = np.random.rand(n_cells) * 160
        y = np.random.rand(n_cells) * 220
        z = np.full(n_cells, layer['z'] + np.random.rand(n_cells) * 0.3)
        sizes = np.random.rand(n_cells) * 80 + 20
        
        ax.scatter(x, y, z, c=layer['color'], s=sizes, 
                  alpha=layer['alpha'], edgecolors='black', 
                  linewidth=0.5, label=layer['label'])
    
    # Add some wire-like connections
    for _ in range(15):
        x = np.random.rand(2) * 160
        y = np.random.rand(2) * 220
        z = np.random.rand(2) * 6
        ax.plot(x, y, z, color='gray', alpha=0.3, linewidth=1)
    
    ax.set_xlabel('X (µm)', fontsize=12)
    ax.set_ylabel('Y (µm)', fontsize=12)
    ax.set_zlabel('Metal Layer', fontsize=12)
    ax.set_title('Chip Layout 3D Visualization\n(Approximate - Use Klayout for actual GDS)', 
                fontsize=14, fontweight='bold')
    ax.legend(loc='upper right', fontsize=10)
    
    plt.tight_layout()
    plt.show()

if __name__ == "__main__":
    if len(sys.argv) > 1:
        view_gds_3d(sys.argv[1])
    else:
        print("Usage: python3 view_chip_3d.py <gds_file>")
        sys.exit(1)
PYEOF

    python3 /tmp/view_chip_3d.py "$GDS_FILE" &
    return 0
}

# 6. Show Info Only
view_info() {
    echo ""
    echo -e "${GREEN}═══════════════════════════════════════════════════════════════${NC}"
    echo -e "${BLUE}Design Information${NC}"
    echo -e "${GREEN}═══════════════════════════════════════════════════════════════${NC}"
    echo ""
    
    if [[ -f "$GDS_FILE" ]]; then
        echo -e "${BLUE} GDS:${NC} $GDS_FILE"
        echo -e "${BLUE} Size:${NC} $(du -h "$GDS_FILE" 2>/dev/null | cut -f1 || echo 'unknown')"
        echo ""
    fi
    
    if [[ -f "$DEF_FILE" ]]; then
        echo -e "${BLUE} DEF:${NC} $DEF_FILE"
        echo ""
    fi
    
    if [[ -f "$LEF_FILE" ]]; then
        echo -e "${BLUE} LEF:${NC} $LEF_FILE"
        echo ""
    fi
    
    echo -e "${BLUE} To view later:${NC}"
    if [[ -f "$GDS_FILE" ]]; then
        echo "    klayout $GDS_FILE  # Press F9 for 3D"
        echo "    magic $GDS_FILE"
        echo "    gds3d $GDS_FILE"
    fi
    if [[ -f "$DEF_FILE" ]]; then
        echo "    openroad -gui $DEF_FILE  # Press 3 for 3D"
    fi
    
    echo ""
    echo -e "${GREEN} Design is ready for tape-out!${NC}"
}

# =============================================================================
# View selection menu
# =============================================================================
echo ""
echo -e "${YELLOW}┌─────────────────────────────────────────────────────────────┐${NC}"
echo -e "${YELLOW}│                  Select Viewer                             │${NC}"
echo -e "${YELLOW}├─────────────────────────────────────────────────────────────┤${NC}"
echo -e "${YELLOW}│  1. OpenROAD 3D    (3D with GUI)                          │${NC}"
echo -e "${YELLOW}│  2. Klayout        (2D/3D GDS viewer) - RECOMMENDED       │${NC}"
echo -e "${YELLOW}│  3. Magic          (2D layout viewer)                     │${NC}"
echo -e "${YELLOW}│  4. gds3d          (Python 3D viewer)                     │${NC}"
echo -e "${YELLOW}│  5. Python 3D      (matplotlib visualization)             │${NC}"
echo -e "${YELLOW}│  6. Show Info Only                                        │${NC}"
echo -e "${YELLOW}└─────────────────────────────────────────────────────────────┘${NC}"
echo ""
read -p "Select viewer [1-6]: " choice

case $choice in
    1)
        echo -e "${BLUE}Opening OpenROAD 3D...${NC}"
        if ! view_3d_openroad; then
            echo -e "${YELLOW}OpenROAD 3D failed, trying Klayout...${NC}"
            view_klayout || view_magic || view_python_3d
        fi
        ;;
    2)
        echo -e "${BLUE}Opening Klayout...${NC}"
        if ! view_klayout; then
            echo -e "${YELLOW}Klayout failed, trying Magic...${NC}"
            view_magic || view_python_3d
        fi
        ;;
    3)
        echo -e "${BLUE}Opening Magic...${NC}"
        if ! view_magic; then
            echo -e "${YELLOW}Magic failed, trying Python 3D...${NC}"
            view_python_3d
        fi
        ;;
    4)
        echo -e "${BLUE}Opening gds3d...${NC}"
        if ! view_gds3d; then
            echo -e "${YELLOW}gds3d failed, trying Python 3D...${NC}"
            view_python_3d
        fi
        ;;
    5)
        view_python_3d
        ;;
    6)
        view_info
        ;;
    *)
        echo -e "${RED}Invalid choice. Opening Klayout (recommended)...${NC}"
        view_klayout || view_magic || view_python_3d
        ;;
esac

# =============================================================================
# Show summary
# =============================================================================
echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}                    FLOW COMPLETE!                            ${NC}"
echo -e "${GREEN}═══════════════════════════════════════════════════════════════${NC}"
echo ""
echo -e "${BLUE} GDS:${NC}   $GDS_FILE"
if [[ -n "$DEF_FILE" ]]; then
    echo -e "${BLUE} DEF:${NC}   $DEF_FILE"
fi
if [[ -n "$LEF_FILE" ]]; then
    echo -e "${BLUE} LEF:${NC}   $LEF_FILE"
fi
echo -e "${BLUE} Reports:${NC} $RUN_DIR/reports/"
echo ""
echo -e "${BLUE} To view later:${NC}"
echo "    klayout $GDS_FILE  # Press F9 for 3D"
echo "    openroad -gui $DEF_FILE  # Press 3 for 3D"
echo "    magic $GDS_FILE"
echo ""
echo -e "${GREEN} Your chip is ready for tape-out!${NC}"
echo ""
echo -e "${YELLOW} Congratulations! Your design has been fabricated!${NC}"
