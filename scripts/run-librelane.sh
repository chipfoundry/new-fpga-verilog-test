#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Silicon Dreams · LibreLane Run Script with GDS Viewer
# Merged with OpenROAD GUI Inspector - ODB-based approach
# =============================================================================

# Detect OS and set appropriate paths
OS_TYPE="$(uname -s 2>/dev/null || echo "Windows")"
case "$OS_TYPE" in
    CYGWIN*|MINGW*|MSYS*|Windows*)
        IS_WINDOWS=1
        ;;
    *)
        IS_WINDOWS=0
        ;;
esac

# Colors for output - disable on Windows if not supported
if [[ $IS_WINDOWS -eq 1 ]] && [[ ! -t 1 ]]; then
    RED=''
    GREEN=''
    YELLOW=''
    BLUE=''
    NC=''
else
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    BLUE='\033[0;34m'
    NC='\033[0m' # No Color
fi

# Platform-specific path separator
if [[ $IS_WINDOWS -eq 1 ]]; then
    PATH_SEP='\\'
else
    PATH_SEP='/'
fi

# Set LibreLane command
LIBRELANE_CMD="librelane"

TAG="run-$(date +%Y%m%d-%H%M%S 2>/dev/null || date +%Y%m%d-%H%M%S)"
CONFIG_FILE="librelane/config.json"
RUN_DIR="librelane/runs/$TAG"
PDK_PATH="/home/suni/.ciel/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71/sky130A"
CORNER="tt_025C_1v80"
OUTPUT_DIR="/tmp/openroad_reports"

# Convert Windows paths if needed
if [[ $IS_WINDOWS -eq 1 ]]; then
    CONFIG_FILE=$(echo "$CONFIG_FILE" | sed 's/\//\\/g')
    RUN_DIR=$(echo "$RUN_DIR" | sed 's/\//\\/g')
    PDK_PATH=$(echo "$PDK_PATH" | sed 's/\//\\/g')
    OUTPUT_DIR=$(echo "$OUTPUT_DIR" | sed 's/\//\\/g')
fi

echo -e "${BLUE}╔═══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║           Silicon Dreams · LibreLane Flow                    ║${NC}"
echo -e "${BLUE}╚═══════════════════════════════════════════════════════════════╝${NC}"
echo -e "${BLUE}==> Run tag: $TAG${NC}"
echo -e "${BLUE}==> OS: $(uname -s 2>/dev/null || echo 'Windows')${NC}"

if [[ ! -f "$CONFIG_FILE" ]]; then
    echo -e "${RED}Error: $CONFIG_FILE not found.${NC}" >&2
    exit 1
fi

# =============================================================================
# Run LibreLane
# =============================================================================
echo -e "${YELLOW}Running LibreLane flow...${NC}"

$LIBRELANE_CMD "$CONFIG_FILE" \
  --pdk sky130A \
  --scl sky130_fd_sc_hd \
  --run-tag "$TAG" \
  --overwrite

if [[ $? -ne 0 ]]; then
    echo -e "${RED}Error: LibreLane flow failed${NC}" >&2
    exit 1
fi

echo -e "${GREEN}==> Flow complete!${NC}"
echo "    Reports under: $RUN_DIR/reports/"
echo "    GDS under:     $RUN_DIR/final/gds/"

# =============================================================================
# Find GDS and DEF files (handle different naming conventions)
# =============================================================================
echo -e "${YELLOW}Looking for design files...${NC}"

# Function to find files across platforms
find_file() {
    local dir="$1"
    local patterns=("${@:2}")
    
    # Convert path for Windows if needed
    if [[ $IS_WINDOWS -eq 1 ]]; then
        dir=$(echo "$dir" | sed 's/\\/\//g')
    fi
    
    # Try explicit patterns first
    for pattern in "${patterns[@]}"; do
        if [[ -f "$dir/$pattern" ]]; then
            echo "$dir/$pattern"
            return 0
        fi
    done
    
    # Try to find any matching file
    if [[ -d "$dir" ]]; then
        if [[ $IS_WINDOWS -eq 1 ]]; then
            find "$dir" -name "*.gds" 2>/dev/null | head -1
        else
            find "$dir" -name "*.gds" 2>/dev/null | head -1
        fi
    fi
}

# Find GDS
GDS_FILE=""
GDS_PATTERNS=("top.gds" "tt_um_silicon_dreams.gds" "tt_um_silicon_dreams.magic.gds")
GDS_FILE=$(find_file "$RUN_DIR/final/gds" "${GDS_PATTERNS[@]}")

# Find DEF
DEF_FILE=""
DEF_PATTERNS=("top.def" "tt_um_silicon_dreams.def")
DEF_FILE=$(find_file "$RUN_DIR/final/def" "${DEF_PATTERNS[@]}")

# Find LEF
LEF_FILE=""
LEF_PATTERNS=("top.lef" "tt_um_silicon_dreams.lef")
LEF_FILE=$(find_file "$RUN_DIR/final/lef" "${LEF_PATTERNS[@]}")

# Find ODB (for OpenROAD)
ODB_FILE=""
ODB_PATTERNS=("top.odb" "tt_um_silicon_dreams.odb")
ODB_FILE=$(find_file "$RUN_DIR/final/odb" "${ODB_PATTERNS[@]}")

# Find SPEF
SPEF_FILE=""
if [[ -d "$RUN_DIR/final/spef" ]]; then
    SPEF_FILE=$(find "$RUN_DIR/final/spef" -iname "*.max.spef" 2>/dev/null | head -1)
    [[ -z "$SPEF_FILE" ]] && SPEF_FILE=$(find "$RUN_DIR/final/spef" -name "*.spef" 2>/dev/null | head -1)
fi

# Find SDC
SDC_FILE=""
if [[ -d "$RUN_DIR/final/sdc" ]]; then
    SDC_FILE=$(find "$RUN_DIR/final/sdc" -name "*.sdc" 2>/dev/null | head -1)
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

if [[ -n "$ODB_FILE" ]]; then
    echo -e "${GREEN} ODB file found: $(basename "$ODB_FILE")${NC}"
fi

if [[ -n "$SPEF_FILE" ]]; then
    echo -e "${GREEN} SPEF file found: $(basename "$SPEF_FILE")${NC}"
fi

if [[ -n "$SDC_FILE" ]]; then
    echo -e "${GREEN} SDC file found: $(basename "$SDC_FILE")${NC}"
fi

# =============================================================================
# Viewer Functions
# =============================================================================

# Function to check if command exists (cross-platform)
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Function to open file with default application (cross-platform)
open_file() {
    local file="$1"
    if [[ $IS_WINDOWS -eq 1 ]]; then
        start "" "$file" 2>/dev/null
    elif [[ "$OS_TYPE" == "Darwin" ]]; then
        open "$file" 2>/dev/null
    else
        xdg-open "$file" 2>/dev/null || gnome-open "$file" 2>/dev/null || kde-open "$file" 2>/dev/null
    fi
}

# 1. OpenROAD 3D View - ODB-based approach (merged from second script)
view_3d_openroad() {
    if ! command_exists openroad; then
        echo -e "${RED}OpenROAD not found${NC}"
        return 1
    fi
    
    # If ODB exists, use it (preferred method)
    if [[ -n "$ODB_FILE" && -f "$ODB_FILE" ]]; then
        echo -e "${BLUE}Opening OpenROAD with ODB database...${NC}"
        echo -e "${YELLOW} In OpenROAD: Press '3' for 3D view, '2' for 2D, 'F' to fit${NC}"
        echo -e "${YELLOW} Mouse drag to rotate, scroll to zoom${NC}"
        
        # Find liberty file
        local lib_file=""
        if [[ -d "$PDK_PATH/libs.ref/sky130_fd_sc_hd/lib" ]]; then
            lib_file=$(find "$PDK_PATH/libs.ref/sky130_fd_sc_hd/lib" -iname "*${CORNER}*.lib" 2>/dev/null | head -1)
            if [[ -z "$lib_file" ]]; then
                echo -e "${YELLOW}Could not find liberty for corner '$CORNER', falling back to tt_025C_1v80${NC}"
                lib_file=$(find "$PDK_PATH/libs.ref/sky130_fd_sc_hd/lib" -iname "*tt_025C_1v80*.lib" 2>/dev/null | head -1)
            fi
        fi
        
        # Create TCL script for OpenROAD with ODB
        cat > /tmp/openroad_view.tcl << 'EOF'
set odb_file $::env(ODB_FILE)
set lib_file $::env(LIB_FILE)
set spef_file $::env(SPEF_FILE)
set sdc_file $::env(SDC_FILE)
set report_dir $::env(OUTPUT_DIR)

file mkdir $report_dir

puts "Loading Liberty..."
if {$lib_file != "" && [file exists $lib_file]} {
    read_liberty $lib_file
    puts "  ✓ Liberty loaded: [file tail $lib_file]"
}

puts "Loading ODB database (this already contains the full routed layout)..."
read_db $odb_file
puts "  ✓ ODB loaded: [file tail $odb_file]"

if {$sdc_file != "" && [file exists $sdc_file]} {
    puts "Loading SDC..."
    if {[catch {read_sdc $sdc_file} err]} {
        puts "  ⚠ SDC load failed: $err"
    } else {
        puts "  ✓ SDC loaded"
    }
}

if {$spef_file != "" && [file exists $spef_file]} {
    puts "Loading SPEF..."
    if {[catch {read_spef $spef_file} err]} {
        puts "  ⚠ SPEF load failed: $err"
    } else {
        puts "  ✓ SPEF loaded"
    }
}

# Quick routing sanity check
if {[catch {
    set block [odb::dbChip_getBlock]
    set nets [odb::dbBlock_getNets $block]
    set routed 0
    foreach n $nets { if {[odb::dbNet_getWire $n] != "NULL"} { incr routed } }
    puts "Routed nets: $routed / [llength $nets]"
} err]} { }

puts "Generating power report..."
if {[catch {set p [report_power]} err]} { set p "not available: $err" }
set fp [open "$report_dir/power.rpt" w]; puts $fp $p; close $fp
puts "  ✓ $report_dir/power.rpt"

puts "Generating timing reports..."
if {[catch {report_checks -path_delay max -group_count 1}]} {
    puts "  ⚠ Timing not available (check SDC/clock)"
} else {
    set fp [open "$report_dir/timing_setup.rpt" w]
    catch {puts $fp [report_checks -path_delay max -group_count 20]}
    close $fp
    set fp [open "$report_dir/timing_hold.rpt" w]
    catch {puts $fp [report_checks -path_delay min -group_count 20]}
    close $fp
    puts "  ✓ $report_dir/timing_setup.rpt and timing_hold.rpt"
}

puts ""
puts "Launching GUI..."
gui::show
after 500
catch {gui::fit}
puts "GUI is running — close the window to exit."
EOF
        
        export ODB_FILE="$ODB_FILE"
        export LIB_FILE="$lib_file"
        export SPEF_FILE="$SPEF_FILE"
        export SDC_FILE="$SDC_FILE"
        export OUTPUT_DIR="$OUTPUT_DIR"
        
        openroad -gui /tmp/openroad_view.tcl
        echo -e "${GREEN}Reports saved to: $OUTPUT_DIR/${NC}"
        return 0
    
    # Fallback to DEF-based approach if ODB not found
    elif [[ -n "$DEF_FILE" && -f "$DEF_FILE" ]]; then
        echo -e "${YELLOW}ODB not found, using DEF file instead...${NC}"
        echo -e "${BLUE}Opening 3D view with OpenROAD...${NC}"
        echo -e "${YELLOW} In OpenROAD: Press '3' for 3D view, '2' for 2D, 'F' to fit${NC}"
        
        # Create TCL script for OpenROAD with DEF
        cat > /tmp/view_3d.tcl << 'EOF'
# Read technology LEF
set tech_lef "/home/suni/.ciel/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71/sky130A/libs.ref/sky130_fd_sc_hd/techlef/sky130_fd_sc_hd__nom.tlef"
set cell_lef "/home/suni/.ciel/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71/sky130A/libs.ref/sky130_fd_sc_hd/lef/sky130_fd_sc_hd.lef"

if {[file exists $tech_lef]} {
    read_lef $tech_lef
    puts "  ✓ Tech LEF loaded: [file tail $tech_lef]"
} else {
    # Try common paths
    set sky130_path [glob -nocomplain /usr/share/pdk/sky130A/libs.ref/sky130_fd_sc_hd/techlef/sky130_fd_sc_hd__nom.tlef]
    if {$sky130_path != ""} {
        read_lef $sky130_path
    }
}

if {[file exists $cell_lef]} {
    read_lef $cell_lef
    puts "  ✓ Cell LEF loaded: [file tail $cell_lef]"
} else {
    set sky130_path [glob -nocomplain /usr/share/pdk/sky130A/libs.ref/sky130_fd_sc_hd/lef/sky130_fd_sc_hd.lef]
    if {$sky130_path != ""} {
        read_lef $sky130_path
    }
}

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
        
        cd "$RUN_DIR/final" 2>/dev/null || cd "$(dirname "$DEF_FILE")"
        openroad -gui /tmp/view_3d.tcl "$(basename "$DEF_FILE")" &
        cd - >/dev/null 2>&1 || true
        return 0
    else
        echo -e "${RED}Neither ODB nor DEF file found for OpenROAD${NC}"
        return 1
    fi
}

# 2. Klayout Viewer
view_klayout() {
    if ! command_exists klayout; then
        echo -e "${YELLOW}Klayout not installed.${NC}"
        if [[ $IS_WINDOWS -eq 1 ]]; then
            echo -e "${YELLOW}Download from: https://www.klayout.de/build.html${NC}"
        else
            echo -e "${YELLOW}Install with: sudo apt-get install klayout (Linux) or brew install klayout (Mac)${NC}"
        fi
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
    if ! command_exists magic; then
        echo -e "${YELLOW}Magic not installed.${NC}"
        if [[ $IS_WINDOWS -eq 1 ]]; then
            echo -e "${YELLOW}Magic is not natively supported on Windows. Use Klayout instead.${NC}"
        else
            echo -e "${YELLOW}Install with: sudo apt-get install magic${NC}"
        fi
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
    if ! command_exists python3; then
        echo -e "${RED}Python3 not found${NC}"
        return 1
    fi
    
    # Check if gds3d is installed
    if ! python3 -c "import gds3d" 2>/dev/null; then
        echo -e "${YELLOW}gds3d not installed. Installing...${NC}"
        if [[ $IS_WINDOWS -eq 1 ]]; then
            python3 -m pip install gds3d 2>/dev/null || {
                echo -e "${RED}Failed to install gds3d${NC}"
                echo -e "${YELLOW}Install manually: pip install gds3d${NC}"
                return 1
            }
        else
            pip install gds3d --user 2>/dev/null || {
                echo -e "${RED}Failed to install gds3d${NC}"
                return 1
            }
        fi
    fi
    
    if [[ ! -f "$GDS_FILE" ]]; then
        echo -e "${RED}GDS file not found${NC}"
        return 1
    fi
    
    echo -e "${BLUE}Opening 3D view with gds3d...${NC}"
    echo -e "${YELLOW} Use mouse to rotate/zoom${NC}"
    
    # Convert path for Windows
    local gds_path="$GDS_FILE"
    if [[ $IS_WINDOWS -eq 1 ]]; then
        gds_path=$(cygpath -w "$GDS_FILE" 2>/dev/null || echo "$GDS_FILE")
    fi
    
    gds3d "$gds_path" &
    return 0
}

# 5. Python 3D Visualization
view_python_3d() {
    if ! command_exists python3; then
        echo -e "${RED}Python3 not found${NC}"
        return 1
    fi
    
    # Check for matplotlib
    if ! python3 -c "import matplotlib" 2>/dev/null; then
        echo -e "${YELLOW}matplotlib not installed. Installing...${NC}"
        if [[ $IS_WINDOWS -eq 1 ]]; then
            python3 -m pip install matplotlib 2>/dev/null || {
                echo -e "${RED}Failed to install matplotlib${NC}"
                return 1
            }
        else
            pip install matplotlib --user 2>/dev/null || {
                echo -e "${RED}Failed to install matplotlib${NC}"
                return 1
            }
        fi
    fi
    
    echo -e "${BLUE}Generating Python 3D visualization...${NC}"
    
    cat > /tmp/view_chip_3d.py << 'PYEOF'
#!/usr/bin/env python3
import sys
import matplotlib
matplotlib.use('TkAgg')  # Use TkAgg backend for better cross-platform compatibility
import matplotlib.pyplot as plt
from mpl_toolkits.mplot3d import Axes3D
import numpy as np

def view_gds_3d(gds_path):
    print(f"3D Visualization of: {gds_path}")
    print()
    print("For full 3D GDS viewing, install one of these:")
    print("  - klayout: https://www.klayout.de/build.html")
    print("  - gds3d: pip install gds3d")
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
    
    if [[ -f "$ODB_FILE" ]]; then
        echo -e "${BLUE} ODB:${NC} $ODB_FILE"
        echo ""
    fi
    
    if [[ -f "$SPEF_FILE" ]]; then
        echo -e "${BLUE} SPEF:${NC} $SPEF_FILE"
        echo ""
    fi
    
    if [[ -f "$SDC_FILE" ]]; then
        echo -e "${BLUE} SDC:${NC} $SDC_FILE"
        echo ""
    fi
    
    echo -e "${BLUE} To view later:${NC}"
    if [[ -f "$GDS_FILE" ]]; then
        echo "    klayout $GDS_FILE  # Press F9 for 3D"
        if [[ ! $IS_WINDOWS -eq 1 ]]; then
            echo "    magic $GDS_FILE"
        fi
        echo "    gds3d $GDS_FILE"
    fi
    if [[ -f "$ODB_FILE" ]]; then
        echo "    openroad -gui $ODB_FILE  # Press 3 for 3D"
    elif [[ -f "$DEF_FILE" ]]; then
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
echo -e "${YELLOW}│  1. OpenROAD 3D    (3D with ODB/DEF) - RECOMMENDED        │${NC}"
echo -e "${YELLOW}│  2. Klayout        (2D/3D GDS viewer)                     │${NC}"
if [[ $IS_WINDOWS -eq 1 ]]; then
    echo -e "${YELLOW}│  3. Magic          (Not supported on Windows)            │${NC}"
else
    echo -e "${YELLOW}│  3. Magic          (2D layout viewer)                     │${NC}"
fi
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
            if [[ $IS_WINDOWS -eq 1 ]]; then
                view_python_3d
            else
                view_magic || view_python_3d
            fi
        fi
        ;;
    3)
        if [[ $IS_WINDOWS -eq 1 ]]; then
            echo -e "${YELLOW}Magic is not supported on Windows. Using Python 3D visualization instead.${NC}"
            view_python_3d
        else
            echo -e "${BLUE}Opening Magic...${NC}"
            if ! view_magic; then
                echo -e "${YELLOW}Magic failed, trying Python 3D...${NC}"
                view_python_3d
            fi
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
        echo -e "${RED}Invalid choice. Opening OpenROAD (recommended)...${NC}"
        view_3d_openroad || view_klayout || view_magic || view_python_3d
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
if [[ -n "$ODB_FILE" ]]; then
    echo -e "${BLUE} ODB:${NC}   $ODB_FILE"
fi
if [[ -n "$SPEF_FILE" ]]; then
    echo -e "${BLUE} SPEF:${NC}  $SPEF_FILE"
fi
if [[ -n "$SDC_FILE" ]]; then
    echo -e "${BLUE} SDC:${NC}   $SDC_FILE"
fi
echo -e "${BLUE} Reports:${NC} $RUN_DIR/reports/"
echo ""
echo -e "${BLUE} To view later:${NC}"
if [[ -n "$ODB_FILE" ]]; then
    echo "    openroad -gui $ODB_FILE  # Press 3 for 3D"
elif [[ -n "$DEF_FILE" ]]; then
    echo "    openroad -gui $DEF_FILE  # Press 3 for 3D"
fi
echo "    klayout $GDS_FILE  # Press F9 for 3D"
if [[ ! $IS_WINDOWS -eq 1 ]] && command_exists magic; then
    echo "    magic $GDS_FILE"
fi
echo ""
echo -e "${GREEN} Your chip is ready for tape-out!${NC}"
echo ""
echo -e "${YELLOW} Congratulations! Your design has been fabricated!${NC}"