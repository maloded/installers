#!/bin/bash

# Terminal styling
BOLD=$(tput bold)
NORMAL=$(tput sgr0)
CYAN='\033[1;36m'

# Function to print formatted messages
log_message() {
    case $2 in
        "error")
            echo -e "${CYAN}${BOLD}❌ ERROR: $1${NORMAL}"
            ;;
        "info")
            echo -e "${CYAN}${BOLD}ℹ️ INFO: $1${NORMAL}"
            ;;
        "loading")
            echo -e "${CYAN}${BOLD}⏳ WORKING: $1${NORMAL}"
            ;;
        *)
            echo -e "${CYAN}${BOLD}✅ SUCCESS: $1${NORMAL}"
            ;;
    esac
}

# Ensure curl is installed
if ! command -v curl &> /dev/null; then
    log_message "curl not found, installing..." "loading"
    sudo apt-get update
    sudo apt-get install -y curl
    if [ $? -ne 0 ]; then
        log_message "Unable to install curl. Install it manually and retry." "error"
        exit 1
    fi
fi

# Detect existing Node.js installation
CURRENT_NODE=$(which node 2>/dev/null)
if [ -n "$CURRENT_NODE" ]; then
    log_message "Detected Node.js at $CURRENT_NODE. Installing latest system-wide version." "info"
fi

# Retrieve latest Node.js LTS version
log_message "Retrieving latest Node.js LTS version..." "loading"
LTS_VERSION=$(curl -s https://nodejs.org/dist/index.tab | grep -E "^v[0-9]+\.[0-9]+\.[0-9]+.*latest.*LTS" | head -1 | cut -f1 | sed 's/^v//')

if [ -z "$LTS_VERSION" ]; then
    log_message "Primary method failed. Trying alternative approach..." "loading"
    LTS_VERSION=$(curl -s https://nodejs.org/en/download/ | grep -oP 'Latest LTS Version.*?(\d+\.\d+\.\d+)' | grep -oP '\d+\.\d+\.\d+' | head -1)
fi

if [ -z "$LTS_VERSION" ]; then
    log_message "Could not determine latest Node.js version. Defaulting to LTS 20.x" "info"
    MAJOR_VERSION=20
else
    log_message "Latest Node.js LTS is $LTS_VERSION" "info"
    MAJOR_VERSION=$(echo $LTS_VERSION | cut -d. -f1)
fi

# Set up NodeSource repository
log_message "Configuring NodeSource repository for Node.js $MAJOR_VERSION.x..." "loading"

TEMP_FILE=$(mktemp)

# Download NodeSource setup script with error handling
if ! curl -sL "https://deb.nodesource.com/setup_${MAJOR_VERSION}.x" -o "$TEMP_FILE"; then
    log_message "Failed to download NodeSource setup script. Check your network." "error"
    rm -f "$TEMP_FILE"
    exit 1
fi

# Validate script content
if grep -q "<html>" "$TEMP_FILE" || grep -q "404" "$TEMP_FILE" || [ $(wc -l < "$TEMP_FILE") -lt 10 ]; then
    log_message "NodeSource script seems invalid. Using alternative installation..." "loading"
    rm -f "$TEMP_FILE"

    # Alternative: install via apt and keys
    log_message "Installing Node.js via direct apt method..." "loading"
    sudo apt-get update
    sudo apt-get install -y ca-certificates gnupg
    sudo mkdir -p /etc/apt/keyrings
    curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | sudo gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg
    echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_$MAJOR_VERSION.x nodistro main" | sudo tee /etc/apt/sources.list.d/nodesource.list > /dev/null
    sudo apt-get update
    if ! sudo apt-get install -y nodejs; then
        log_message "Failed to install Node.js via alternative apt method." "error"
        exit 1
    fi
else
    # Run NodeSource script
    sudo bash "$TEMP_FILE"
    if [ $? -ne 0 ]; then
        log_message "Execution of NodeSource setup script failed." "error"
        rm -f "$TEMP_FILE"
        exit 1
    fi
    rm -f "$TEMP_FILE"

    log_message "Installing Node.js and npm..." "loading"
    sudo apt-get install -y nodejs
    if [ $? -ne 0 ]; then
        log_message "Node.js/npm installation failed." "error"
        exit 1
    fi
fi

# Validate installation
log_message "Verifying Node.js and npm installation..." "loading"
if command -v node &> /dev/null && command -v npm &> /dev/null; then
    NODE_VER=$(node -v)
    NPM_VER=$(npm -v)
    NODE_PATH=$(which node)
    log_message "Node.js $NODE_VER and npm $NPM_VER installed at $NODE_PATH"
    if [ "$NODE_PATH" != "/usr/bin/node" ]; then
        log_message "Note: Node.js installed at $NODE_PATH, not /usr/bin/node. Adjust PATH if needed." "info"
    fi
else
    log_message "Installation completed, but node or npm not found in PATH." "error"
    log_message "Make sure /usr/bin is in your PATH (e.g., export PATH=/usr/bin:\$PATH) and restart shell." "error"
    exit 1
fi

log_message "Node.js installation finished successfully!" "info"
