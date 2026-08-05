#!/bin/bash
# Silicon Dreams - Tool Detection & Setup Script
# Scans for existing tools, shows versions, installs only missing components
# NO OVERWRITE - Preserves existing installations

# Note: NOT using 'set -e' to prevent script from exiting on errors
# set -e  # Commented out to prevent unexpected exits

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
PURPLE='\033[0;35m'
NC='\033[0m' # No Color

# Configuration
AUTO_INSTALL_MISSING=false
DRY_RUN=false
VERBOSE=false
LOG_FILE="setup_detection_$(date +%Y%m%d_%H%M%S).log"
CONFIG_FILE="$HOME/.silicon_dreams.conf"
SETUP_STATE_FILE=".setup_state"
COCOTB_MIN_VERSION="1.7.0"

# Tool arrays
TOOLS_LINUX=("git" "python3" "python3-pip" "python3-venv" "iverilog" "gtkwave" "make" "build-essential")
TOOLS_MACOS=("git" "python" "icarus-verilog" "gtkwave" "make")
TOOLS_WINDOWS=("git" "python" "iverilog" "gtkwave" "make")

# Track missing tools
MISSING_TOOLS=()
INSTALLED_TOOLS=()

# Detect OS
detect_os() {
    case "$(uname -s)" in
        Linux*)     echo "linux";;
        Darwin*)    echo "macos";;
        MINGW*|CYGWIN*|MSYS*) echo "windows";;
        *)          echo "unknown";;
    esac
}

OS=$(detect_os)

# Trap for cleanup
trap cleanup EXIT INT TERM

cleanup() {
    if [ -f "$SETUP_STATE_FILE" ]; then
        rm -f "$SETUP_STATE_FILE"
    fi
}

# Parse command line arguments
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --auto)
                AUTO_INSTALL_MISSING=true
                shift
                ;;
            --scan-only)
                detect_tools
                exit 0
                ;;
            --fix)
                AUTO_INSTALL_MISSING=true
                detect_tools
                install_missing_tools
                exit 0
                ;;
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --verbose)
                VERBOSE=true
                shift
                ;;
            --help)
                show_help
                exit 0
                ;;
            *)
                echo "Unknown option: $1"
                show_help
                exit 1
                ;;
        esac
    done
}

show_help() {
    cat << EOF
Silicon Dreams - Tool Detection & Setup Script

Usage: $0 [OPTIONS]

Options:
    --auto          Automatically install missing tools without prompting
    --scan-only     Only scan and display existing tools, then exit
    --fix           Scan and automatically install missing tools
    --dry-run       Show what would be installed without actually installing
    --verbose       Show verbose output
    --help          Display this help message

Examples:
    $0                     # Interactive mode
    $0 --scan-only        # Just check what's installed
    $0 --fix              # Automatically install missing components
    $0 --auto --dry-run   # Preview automatic installation

EOF
}

# Log function
log() {
    echo -e "$1" | tee -a "$LOG_FILE"
}

log_verbose() {
    if [ "$VERBOSE" = true ]; then
        echo -e "${CYAN}[VERBOSE]${NC} $1" | tee -a "$LOG_FILE"
    fi
}

# Print section header
print_section() {
    echo ""
    log "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    log "${GREEN}▶ $1${NC}"
    log "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Get tool version
get_version() {
    local tool=$1
    case $tool in
        git)
            git --version 2>&1 | head -n1
            ;;
        python|python3)
            if command_exists python3; then
                python3 --version 2>&1
            elif command_exists python; then
                python --version 2>&1
            else
                echo "Not installed"
            fi
            ;;
        iverilog)
            iverilog -v 2>&1 | head -n1
            ;;
        gtkwave)
            gtkwave --version 2>&1 | head -n1
            ;;
        make)
            make --version 2>&1 | head -n1
            ;;
        *)
            echo "Unknown"
            ;;
    esac
}

# Save state for recovery
save_state() {
    echo "LAST_OPERATION=$1" > "$SETUP_STATE_FILE"
    echo "TIMESTAMP=$(date +%s)" >> "$SETUP_STATE_FILE"
    log_verbose "State saved: $1"
}

# Check Python version
check_python_version() {
    local python_cmd=$1
    local version=$($python_cmd --version 2>&1 | awk '{print $2}')
    local major=$(echo $version | cut -d. -f1)
    local minor=$(echo $version | cut -d. -f2)
    
    if [ "$major" -gt 3 ] || ([ "$major" -eq 3 ] && [ "$minor" -ge 7 ]); then
        echo " Python $version (meets minimum 3.7+)"
        return 0
    else
        echo " Python $version (requires 3.7+)"
        return 1
    fi
}

# Check cocotb with version requirement
check_cocotb() {
    if python3 -c "import cocotb" 2>/dev/null; then
        local version=$(pip3 show cocotb 2>/dev/null | grep Version | cut -d' ' -f2)
        
        # Check version requirement
        if python3 -c "from packaging import version; assert version.parse('$version') >= version.parse('$COCOTB_MIN_VERSION')" 2>/dev/null; then
            echo " cocotb: $version (meets minimum $COCOTB_MIN_VERSION)"
            return 0
        else
            echo "  cocotb: $version (upgrade to $COCOTB_MIN_VERSION+)"
            return 2
        fi
    elif python -c "import cocotb" 2>/dev/null; then
        local version=$(pip show cocotb 2>/dev/null | grep Version | cut -d' ' -f2)
        
        if python -c "from packaging import version; assert version.parse('$version') >= version.parse('$COCOTB_MIN_VERSION')" 2>/dev/null; then
            echo " cocotb: $version (meets minimum $COCOTB_MIN_VERSION)"
            return 0
        else
            echo "  cocotb: $version (upgrade to $COCOTB_MIN_VERSION+)"
            return 2
        fi
    else
        echo " cocotb: Not installed"
        return 1
    fi
}

# Check Python virtual environment
check_venv() {
    if [ -d ".venv" ]; then
        echo " Virtual environment: .venv exists"
        return 0
    else
        echo " Virtual environment: Not found"
        return 1
    fi
}

# Check repository
check_repository() {
    if [ -d "new-fpga-verilog-test" ]; then
        echo " Repository: new-fpga-verilog-test exists"
        if [ -d "new-fpga-verilog-test/.git" ]; then
            echo "    Git repository detected"
            (
                cd new-fpga-verilog-test
                local branch=$(git branch --show-current 2>/dev/null || echo "unknown")
                local commit=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
                echo "    Branch: $branch"
                echo "    Commit: $commit"
            )
        fi
        return 0
    else
        echo " Repository: Not found"
        return 1
    fi
}

# Check smoke test status
check_smoke_test() {
    if [ -f "new-fpga-verilog-test/test/tb.vcd" ]; then
        echo " Smoke test: Already run (tb.vcd exists)"
        local file_size=$(ls -lh new-fpga-verilog-test/test/tb.vcd | awk '{print $5}')
        echo "    Waveform size: $file_size"
        return 0
    else
        echo " Smoke test: Not run yet"
        return 1
    fi
}

# Check Docker support
check_docker() {
    if command_exists docker; then
        echo " Docker: $(docker --version 2>&1 | head -n1)"
        if docker images 2>/dev/null | grep -q "silicon-dreams"; then
            echo "    Silicon Dreams container found"
        fi
        return 0
    else
        echo " Docker: Not installed (optional for containerized workflow)"
        return 1
    fi
}

# Check package managers
check_package_managers() {
    case $OS in
        linux)
            if command_exists apt-get; then
                echo " APT package manager found"
                return 0
            elif command_exists yum; then
                echo " YUM package manager found"
                return 0
            elif command_exists dnf; then
                echo " DNF package manager found"
                return 0
            else
                echo "  No supported package manager found (apt-get, yum, dnf)"
                return 1
            fi
            ;;
        macos)
            if command_exists brew; then
                echo " Homebrew package manager found"
                return 0
            else
                echo " Homebrew not found"
                echo "   Install with: /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""
                return 1
            fi
            ;;
        windows)
            if command_exists winget; then
                echo " Winget package manager found"
                return 0
            else
                echo "  Winget not found (Windows 10/11 recommended)"
                return 1
            fi
            ;;
    esac
}

# Progress spinner for long operations
spinner() {
    local pid=$1
    local delay=0.1
    local spinstr='|/-\'
    while ps -p $pid > /dev/null 2>&1; do
        local temp=${spinstr#?}
        printf " [%c]  " "$spinstr"
        local spinstr=$temp${spinstr%"$temp"}
        sleep $delay
        printf "\b\b\b\b\b\b"
    done
    printf "    \b\b\b\b"
}

# Load configuration file
load_config() {
    if [ -f "$CONFIG_FILE" ]; then
        log_verbose "Loading config from $CONFIG_FILE"
        source "$CONFIG_FILE"
        echo -e "${GREEN}Loaded configuration from ~/.silicon_dreams.conf${NC}"
    fi
}

# Print banner
print_banner() {
    echo ""
    echo -e "${CYAN}╔══════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║                                                              ║${NC}"
    echo -e "${CYAN}║     ███████╗██╗██╗     ██╗ ██████╗ ██████╗ ███╗   ██╗        ║${NC}"
    echo -e "${CYAN}║     ██╔════╝██║██║     ██║██╔════╝██╔═══██╗████╗  ██║        ║${NC}"
    echo -e "${CYAN}║     ███████╗██║██║     ██║██║     ██║   ██║██╔██╗ ██║        ║${NC}"
    echo -e "${CYAN}║     ╚════██║██║██║     ██║██║     ██║   ██║██║╚██╗██║        ║${NC}"
    echo -e "${CYAN}║     ███████║██║███████╗██║╚██████╗╚██████╔╝██║ ╚████║        ║${NC}"
    echo -e "${CYAN}║     ╚══════╝╚═╝╚══════╝╚═╝ ╚═════╝ ╚═════╝ ╚═╝  ╚═══╝        ║${NC}"
    echo -e "${CYAN}║     ██████╗ ██████╗ ███████╗ █████╗ ███╗   ███╗███████╗      ║${NC}"
    echo -e "${CYAN}║     ██╔══██╗██╔══██╗██╔════╝██╔══██╗████╗ ████║██╔════╝      ║${NC}"
    echo -e "${CYAN}║     ██║  ██║██████╔╝█████╗  ███████║██╔████╔██║███████╗      ║${NC}"
    echo -e "${CYAN}║     ██║  ██║██╔══██╗██╔══╝  ██╔══██║██║╚██╔╝██║╚════██║      ║${NC}"
    echo -e "${CYAN}║     ██████╔╝██║  ██║██████╗ ██║  ██║██║ ╚═╝ ██║███████║      ║${NC}"
    echo -e "${CYAN}║     ╚═════╝ ╚═╝  ╚═╝╚═════╝ ╚═╝  ╚═╝╚═╝     ╚═╝╚══════╝      ║${NC}"
    echo -e "${CYAN}║                                                              ║${NC}"
    echo -e "${CYAN}║                           BY                                 ║${NC}"
    echo -e "${CYAN}║               CHIPMANGO X CHIPFOUDARY                        ║${NC}"
    echo -e "${CYAN}║           TOOL DETECTION & SETUP SCRIPT v1.0                 ║${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}


# Detect and display all tools
detect_tools() {
    # Reset arrays
    MISSING_TOOLS=()
    INSTALLED_TOOLS=()
    
    print_section "SCANNING FOR EXISTING TOOLS"
    
    echo -e "${CYAN}Operating System:${NC} $OS"
    echo ""
    
    # Package manager check
    echo -e "${YELLOW}┌─────────────────────────────────────────────────────────┐${NC}"
    echo -e "${YELLOW}│                 PACKAGE MANAGERS                        │${NC}"
    echo -e "${YELLOW}├─────────────────────────────────────────────────────────┤${NC}"
    while IFS= read -r line; do
        echo -e "│ $line"
    done < <(check_package_managers)
    echo -e "${YELLOW}└─────────────────────────────────────────────────────────┘${NC}"
    echo ""
    
    # Tool detection
    echo -e "${YELLOW}┌─────────────────────────────────────────────────────────┐${NC}"
    echo -e "${YELLOW}│                    SYSTEM TOOLS                         │${NC}"
    echo -e "${YELLOW}├─────────────────────────────────────────────────────────┤${NC}"
    
    # Git
    if command_exists git; then
        echo -e "${GREEN}│  Git:${NC} $(git --version 2>&1 | head -n1)"
        INSTALLED_TOOLS+=("git")
    else
        echo -e "${RED}│  Git: Not installed${NC}"
        MISSING_TOOLS+=("git")
    fi
    
    # Python
    if command_exists python3; then
        echo -e "${GREEN}│  Python3:${NC} $(python3 --version 2>&1)"
        if python3 -c "import sys; sys.exit(0 if sys.version_info >= (3, 7) else 1)" 2>/dev/null; then
            INSTALLED_TOOLS+=("python3")
        else
            MISSING_TOOLS+=("python3-upgrade")
        fi
    elif command_exists python; then
        echo -e "${GREEN}│  Python:${NC} $(python --version 2>&1)"
        if python -c "import sys; sys.exit(0 if sys.version_info >= (3, 7) else 1)" 2>/dev/null; then
            INSTALLED_TOOLS+=("python")
        else
            MISSING_TOOLS+=("python-upgrade")
        fi
    else
        echo -e "${RED}│  Python: Not installed${NC}"
        MISSING_TOOLS+=("python")
    fi
    
    # Icarus Verilog
    if command_exists iverilog; then
        echo -e "${GREEN}│  Icarus Verilog:${NC} $(iverilog -v 2>&1 | head -n1 | cut -d' ' -f1-4)"
        INSTALLED_TOOLS+=("iverilog")
    else
        echo -e "${RED}│  Icarus Verilog: Not installed${NC}"
        MISSING_TOOLS+=("iverilog")
    fi
    
    # GTKWave
    if command_exists gtkwave; then
        echo -e "${GREEN}│  GTKWave:${NC} $(gtkwave --version 2>&1 | head -n1)"
        INSTALLED_TOOLS+=("gtkwave")
    else
        echo -e "${RED}│  GTKWave: Not installed${NC}"
        MISSING_TOOLS+=("gtkwave")
    fi
    
    # Make
    if command_exists make; then
        echo -e "${GREEN}│  Make:${NC} $(make --version 2>&1 | head -n1 | cut -d',' -f1)"
        INSTALLED_TOOLS+=("make")
    else
        echo -e "${RED}│   Make: Not installed${NC}"
        MISSING_TOOLS+=("make")
    fi
    
    echo -e "${YELLOW}└─────────────────────────────────────────────────────────┘${NC}"
    echo ""
    
    # Python packages detection
    echo -e "${YELLOW}┌─────────────────────────────────────────────────────────┐${NC}"
    echo -e "${YELLOW}│                   PYTHON PACKAGES                       │${NC}"
    echo -e "${YELLOW}├─────────────────────────────────────────────────────────┤${NC}"
    
    # pip
    if command_exists pip3 || command_exists pip; then
        if command_exists pip3; then
            echo -e "${GREEN}│  pip3:${NC} $(pip3 --version 2>&1 | cut -d' ' -f1-2)"
        else
            echo -e "${GREEN}│  pip:${NC} $(pip --version 2>&1 | cut -d' ' -f1-2)"
        fi
    else
        echo -e "${RED}│   pip: Not installed${NC}"
    fi
    
    # cocotb detection
    local cocotb_result
    cocotb_result=$(check_cocotb)
    if [[ $cocotb_result == *"Installed"* ]]; then
        echo -e "${GREEN}│ $cocotb_result${NC}"
    elif [[ $cocotb_result == *"Missing"* ]]; then
        echo -e "${YELLOW}│ $cocotb_result${NC}"
        MISSING_TOOLS+=("cocotb-upgrade")
    else
        echo -e "${RED}│ $cocotb_result${NC}"
        MISSING_TOOLS+=("cocotb")
    fi
    
    echo -e "${YELLOW}└─────────────────────────────────────────────────────────┘${NC}"
    echo ""
    
    # Project status
    echo -e "${YELLOW}┌─────────────────────────────────────────────────────────┐${NC}"
    echo -e "${YELLOW}│                   PROJECT STATUS                        │${NC}"
    echo -e "${YELLOW}├─────────────────────────────────────────────────────────┤${NC}"
    
    while IFS= read -r line; do
        echo -e "│ $line"
    done < <(check_repository)
    
    while IFS= read -r line; do
        echo -e "│ $line"
    done < <(check_venv)
    
    while IFS= read -r line; do
        echo -e "│ $line"
    done < <(check_smoke_test)
    
    while IFS= read -r line; do
        echo -e "│ $line"
    done < <(check_docker)
    
    echo -e "${YELLOW}└─────────────────────────────────────────────────────────┘${NC}"
    echo ""
    
    # Summary
    echo -e "${CYAN}════════════════════════════════════════════════════════════${NC}"
    echo -e "${GREEN}DETECTION SUMMARY${NC}"
    echo -e "${CYAN}════════════════════════════════════════════════════════════${NC}"
    echo -e "Total tools found: ${GREEN}${#INSTALLED_TOOLS[@]}${NC}"
    echo -e "Missing tools:     ${RED}${#MISSING_TOOLS[@]}${NC}"
    
    if [ ${#MISSING_TOOLS[@]} -gt 0 ]; then
        echo -e "\n${YELLOW}Missing components:${NC}"
        for tool in "${MISSING_TOOLS[@]}"; do
            echo -e "  • $tool"
        done
    else
        echo -e "\n${GREEN}  All required tools are installed!${NC}"
    fi
    
    echo -e "${CYAN}════════════════════════════════════════════════════════════${NC}"
    echo ""
}

# Provide installation commands
show_install_commands() {
    print_section "INSTALLATION COMMANDS (Manual)"
    
    case $OS in
        linux)
            echo -e "${YELLOW}For Ubuntu/Debian, run:${NC}"
            echo -e "  ${GREEN}sudo apt-get update${NC}"
            echo -e "  ${GREEN}sudo apt-get install -y ${TOOLS_LINUX[*]}${NC}"
            echo ""
            echo -e "${YELLOW}For cocotb:${NC}"
            echo -e "  ${GREEN}pip3 install cocotb>=${COCOTB_MIN_VERSION}${NC}"
            ;;
        macos)
            echo -e "${YELLOW}For macOS, run:${NC}"
            echo -e "  ${GREEN}brew update${NC}"
            echo -e "  ${GREEN}brew install ${TOOLS_MACOS[*]}${NC}"
            echo ""
            echo -e "${YELLOW}For cocotb:${NC}"
            echo -e "  ${GREEN}pip3 install cocotb>=${COCOTB_MIN_VERSION}${NC}"
            ;;
        windows)
            echo -e "${YELLOW}For Windows, run in PowerShell:${NC}"
            echo -e "  ${GREEN}winget install --id Git.Git${NC}"
            echo -e "  ${GREEN}winget install --id Python.Python.3.12${NC}"
            echo -e "  ${GREEN}winget install ezwinports.make${NC}"
            echo ""
            echo -e "${YELLOW}Download Icarus Verilog from:${NC}"
            echo -e "  ${BLUE}https://bleyer.org/icarus/${NC}"
            echo ""
            echo -e "${YELLOW}For cocotb:${NC}"
            echo -e "  ${GREEN}pip install cocotb>=${COCOTB_MIN_VERSION}${NC}"
            ;;
    esac
}

# Install missing tools
install_missing_tools() {
    print_section "INSTALLING MISSING COMPONENTS"
    
    if [ "$DRY_RUN" = true ]; then
        echo -e "${YELLOW}[DRY RUN] Would install: ${MISSING_TOOLS[@]}${NC}"
        return 0
    fi
    
    save_state "installation_started"
    
    case $OS in
        linux)
            echo -e "${GREEN}Installing missing packages...${NC}"
            sudo apt-get update
            
            # Filter out non-package dependencies
            local packages_to_install=()
            for tool in "${MISSING_TOOLS[@]}"; do
                case $tool in
                    git|python3|python3-pip|python3-venv|iverilog|gtkwave|make|build-essential)
                        packages_to_install+=("$tool")
                        ;;
                    python3-upgrade)
                        echo -e "${YELLOW}Python 3.7+ required. Please upgrade Python manually.${NC}"
                        ;;
                    cocotb|cocotb-upgrade)
                        # Handle cocotb separately
                        ;;
                esac
            done
            
            if [ ${#packages_to_install[@]} -gt 0 ]; then
                sudo apt-get install -y "${packages_to_install[@]}"
            fi
            ;;
        macos)
            echo -e "${GREEN}Installing missing packages...${NC}"
            brew update
            
            local packages_to_install=()
            for tool in "${MISSING_TOOLS[@]}"; do
                case $tool in
                    git|python|icarus-verilog|gtkwave|make)
                        packages_to_install+=("$tool")
                        ;;
                    python-upgrade)
                        echo -e "${YELLOW}Python 3.7+ required. Please upgrade Python manually.${NC}"
                        ;;
                    cocotb|cocotb-upgrade)
                        # Handle cocotb separately
                        ;;
                esac
            done
            
            if [ ${#packages_to_install[@]} -gt 0 ]; then
                brew install "${packages_to_install[@]}"
            fi
            ;;
        windows)
            echo -e "${GREEN}Installing missing packages via winget...${NC}"
            for tool in "${MISSING_TOOLS[@]}"; do
                case $tool in
                    git)
                        winget install --id Git.Git --silent
                        ;;
                    python)
                        winget install --id Python.Python.3.12 --silent
                        ;;
                    make)
                        winget install ezwinports.make
                        ;;
                    iverilog|gtkwave)
                        echo -e "${YELLOW}Please install $tool manually from:${NC}"
                        echo "  https://bleyer.org/icarus/"
                        ;;
                    cocotb|cocotb-upgrade)
                        # Handle cocotb separately
                        ;;
                esac
            done
            ;;
    esac
    
    # Install/Upgrade cocotb if missing or needs upgrade
    if [[ " ${MISSING_TOOLS[@]} " =~ "cocotb" ]] || [[ " ${MISSING_TOOLS[@]} " =~ "cocotb-upgrade" ]]; then
        echo -e "${GREEN}Installing/upgrading cocotb...${NC}"
        if command_exists pip3; then
            pip3 install --upgrade "cocotb>=$COCOTB_MIN_VERSION"
        elif command_exists pip; then
            pip install --upgrade "cocotb>=$COCOTB_MIN_VERSION"
        fi
    fi
    
    save_state "installation_completed"
    echo -e "${GREEN}Installation complete!${NC}"
    echo -e "${YELLOW}Please restart your terminal for changes to take effect.${NC}"
}

# Interactive installation
interactive_install() {
    if [ ${#MISSING_TOOLS[@]} -eq 0 ]; then
        echo -e "${GREEN}  No missing tools detected. Skipping installation.${NC}"
        return 0
    fi
    
    if [ "$AUTO_INSTALL_MISSING" = true ]; then
        install_missing_tools
        return 0
    fi
    
    echo -e "${YELLOW}Do you want to install missing components?${NC}"
    echo -e "  ${GREEN}[Y]${NC} Yes, install all missing components"
    echo -e "  ${BLUE}[S]${NC} Show installation commands only"
    echo -e "  ${RED}[N]${NC} No, skip installation"
    read -p "Choice (Y/S/N): " INSTALL_CHOICE
    
    case $INSTALL_CHOICE in
        [Yy]*)
            install_missing_tools
            ;;
        [Ss]*)
            show_install_commands
            ;;
        *)
            echo -e "${YELLOW}Skipping installation. You can run the script again later.${NC}"
            ;;
    esac
}

# Setup project (if needed)
setup_project() {
    print_section "PROJECT SETUP"
    
    # Check if repository exists
    if [ ! -d "new-fpga-verilog-test" ]; then
        echo -e "${YELLOW}Repository not found. Clone it?${NC}"
        read -p "Clone repository? (y/n): " CLONE_REPO
        
        if [[ $CLONE_REPO =~ ^[Yy]$ ]]; then
            read -p "Enter your GitHub username (or press Enter for ChipMango template): " GITHUB_USER
            
            if [ -z "$GITHUB_USER" ]; then
                #REPO_URL="https://github.com/ChipMango/new-fpga-verilog-test.git"
                 REPO_URL="https://github.com/ChipMango/Silicon-Dreams-Ignite-Capstone.git"
            else
                REPO_URL="https://github.com/$GITHUB_USER/new-fpga-verilog-test.git"
            fi
            
            echo -e "${GREEN}Cloning repository...${NC}"
            if [ "$DRY_RUN" = true ]; then
                echo -e "${YELLOW}[DRY RUN] Would clone: $REPO_URL${NC}"
            else
                git clone "$REPO_URL"
                save_state "repository_cloned"
            fi
        fi
    else
        echo -e "${GREEN}Repository already exists.${NC}"
    fi
    
    # Check virtual environment
    if [ -d "new-fpga-verilog-test" ] && [ ! -d "new-fpga-verilog-test/.venv" ]; then
        echo -e "${YELLOW}Virtual environment not found. Create it?${NC}"
        read -p "Create virtual environment? (y/n): " CREATE_VENV
        
        if [[ $CREATE_VENV =~ ^[Yy]$ ]]; then
            if [ "$DRY_RUN" = true ]; then
                echo -e "${YELLOW}[DRY RUN] Would create virtual environment in new-fpga-verilog-test/.venv${NC}"
            else
                cd new-fpga-verilog-test
                echo -e "${GREEN}Creating virtual environment...${NC}"
                
                if command_exists python3; then
                    python3 -m venv .venv
                else
                    python -m venv .venv
                fi
                
                # Activate and install cocotb
                if [ -f ".venv/Scripts/activate" ]; then
                    source .venv/Scripts/activate
                else
                    source .venv/bin/activate
                fi
                
                echo -e "${GREEN}Installing cocotb...${NC}"
                pip install "cocotb>=$COCOTB_MIN_VERSION"
                cd ..
                save_state "venv_created"
            fi
        fi
    elif [ -d "new-fpga-verilog-test/.venv" ]; then
        echo -e "${GREEN}Virtual environment already exists.${NC}"
    fi
}

# Run smoke test
run_smoke_test() {
    print_section "SMOKE TEST"
    
    if [ ! -d "new-fpga-verilog-test/test" ]; then
        echo -e "${RED}Repository not found. Please run project setup first.${NC}"
        return 1
    fi
    
    echo -e "${YELLOW}Run smoke test?${NC}"
    read -p "Run 'make' in test folder? (y/n): " RUN_TEST
    
    if [[ $RUN_TEST =~ ^[Yy]$ ]]; then
        if [ "$DRY_RUN" = true ]; then
            echo -e "${YELLOW}[DRY RUN] Would run make in new-fpga-verilog-test/test${NC}"
            return 0
        fi
        
        cd new-fpga-verilog-test/test
        
        # Activate virtual environment if exists
        if [ -f "../.venv/Scripts/activate" ]; then
            source ../.venv/Scripts/activate
        elif [ -f "../.venv/bin/activate" ]; then
            source ../.venv/bin/activate
        fi
        
        # Run test with spinner
        echo -e "${BLUE}Running make...${NC}"
        make &
        local make_pid=$!
        spinner $make_pid
        wait $make_pid
        
        if [ $? -eq 0 ]; then
            echo ""
            echo -e "${GREEN}╔════════════════════════════════════════════════════════╗${NC}"
            echo -e "${GREEN}║                SMOKE TEST PASSED!                      ║${NC}"
            echo -e "${GREEN}╚════════════════════════════════════════════════════════╝${NC}"
            echo ""
            echo -e "Waveform saved to: ${CYAN}tb.vcd${NC}"
            
            # Offer to view waveform
            read -p "View waveform with GTKWave? (y/n): " VIEW_WAVE
            if [[ $VIEW_WAVE =~ ^[Yy]$ ]] && command_exists gtkwave; then
                gtkwave tb.vcd &
            fi
            
            save_state "smoke_test_passed"
        else
            echo -e "${RED} Smoke test failed${NC}"
            save_state "smoke_test_failed"
        fi
        
        cd ../..
    fi
}

# Generate report
generate_report() {
    print_section "SYSTEM REPORT"
    
    REPORT_FILE="silicon_dreams_report_$(date +%Y%m%d_%H%M%S).txt"
    
    {
        echo "Silicon Dreams - Environment Detection Report"
        echo "=============================================="
        echo "Date: $(date)"
        echo "OS: $OS"
        echo "Script Version: 2.0"
        echo ""
        echo "Package Managers:"
        check_package_managers
        echo ""
        echo "Installed Tools:"
        for tool in "${INSTALLED_TOOLS[@]}"; do
            echo "   $tool: $(get_version $tool)"
        done
        echo ""
        echo "Missing Tools:"
        for tool in "${MISSING_TOOLS[@]}"; do
            echo "   $tool"
        done
        echo ""
        echo "Project Status:"
        check_repository
        check_venv
        check_smoke_test
        check_docker
        echo ""
        echo "Python Environment:"
        if command_exists python3; then
            echo "  Python3: $(python3 --version)"
            echo "  pip3: $(pip3 --version 2>&1 | cut -d' ' -f1-2)"
        elif command_exists python; then
            echo "  Python: $(python --version)"
            echo "  pip: $(pip --version 2>&1 | cut -d' ' -f1-2)"
        fi
        echo ""
        echo "cocotb: $(check_cocotb)"
        echo ""
        echo "System Information:"
        echo "  Kernel: $(uname -r)"
        echo "  Architecture: $(uname -m)"
        echo "  Hostname: $(hostname)"
        echo "  User: $(whoami)"
    } > "$REPORT_FILE"
    
    echo -e "${GREEN}Report saved to: $REPORT_FILE${NC}"
    echo -e "${CYAN}You can share this report with instructors for troubleshooting.${NC}"
}

# Main menu function - this will loop until user chooses to exit
main_menu() {
    while true; do
        echo ""
        echo -e "${CYAN}════════════════════════════════════════════════════════════${NC}"
        echo -e "${GREEN}                    MAIN MENU${NC}"
        echo -e "${CYAN}════════════════════════════════════════════════════════════${NC}"
        echo -e "  ${GREEN}1${NC}) Scan and show all existing tools"
        echo -e "  ${GREEN}2${NC}) Install missing tools only"
        echo -e "  ${GREEN}3${NC}) Setup project (clone repo, venv)"
        echo -e "  ${GREEN}4${NC}) Run smoke test"
        echo -e "  ${GREEN}5${NC}) Generate detailed report"
        echo -e "  ${GREEN}6${NC}) Show installation commands only"
        echo -e "  ${GREEN}7${NC}) Do everything (scan → install → setup → test)"
        echo -e "  ${RED}8${NC}) Exit"
        echo -e "${CYAN}════════════════════════════════════════════════════════════${NC}"
        echo ""
        read -p "Select option [1-8]: " MENU_OPTION
        
        case $MENU_OPTION in
            1)
                detect_tools
                ;;
            2)
                detect_tools
                interactive_install
                ;;
            3)
                setup_project
                ;;
            4)
                run_smoke_test
                ;;
            5)
                generate_report
                ;;
            6)
                show_install_commands
                ;;
            7)
                echo -e "\n${GREEN}Starting complete setup process...${NC}"
                echo ""
                detect_tools
                interactive_install
                setup_project
                run_smoke_test
                generate_report
                echo -e "\n${GREEN}✓ Complete setup finished!${NC}"
                ;;
            8)
                echo -e "\n${GREEN}Goodbye!${NC}"
                exit 0
                ;;
            *)
                echo -e "\n${RED}Invalid option. Please select 1-8.${NC}"
                sleep 2
                ;;
        esac
        
        # If not exiting, show a prompt to continue
        if [ "$MENU_OPTION" != "8" ]; then
            echo ""
            read -p "Press Enter to return to main menu..."
        fi
    done
}

# Main execution
main() {
    parse_arguments "$@"
    load_config
    print_banner
    
    # Show mode indicators
    if [ "$DRY_RUN" = true ]; then
        echo -e "${YELLOW}  DRY RUN MODE - No changes will be made${NC}"
    fi
    if [ "$AUTO_INSTALL_MISSING" = true ]; then
        echo -e "${YELLOW} AUTO INSTALL MODE - Missing tools will be installed automatically${NC}"
    fi
    if [ "$VERBOSE" = true ]; then
        echo -e "${YELLOW} VERBOSE MODE - Showing detailed output${NC}"
    fi
    
    echo -e "Log file: ${BLUE}$LOG_FILE${NC}"
    echo ""
    echo -e "${YELLOW}This script will SCAN your system and show existing tools.${NC}"
    echo -e "${YELLOW}No automatic changes will be made without your confirmation.${NC}"
    echo ""
    
    # Skip menu if auto or fix mode
    if [ "$AUTO_INSTALL_MISSING" = true ]; then
        detect_tools
        install_missing_tools
        echo -e "\n${GREEN}Auto-installation complete!${NC}"
    else
        read -p "Press Enter to continue..."
        main_menu
    fi
}

# Run main with all arguments
main "$@"