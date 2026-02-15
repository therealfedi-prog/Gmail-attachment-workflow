#!/bin/bash

################################################################################
# Gmail Invoice Automation - Automated Setup Script
# Sets up complete n8n workflow in under 5 minutes
################################################################################

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Unicode symbols
CHECK="${GREEN}✓${NC}"
CROSS="${RED}✗${NC}"
INFO="${BLUE}ℹ${NC}"
WARN="${YELLOW}⚠${NC}"
ROCKET="${CYAN}🚀${NC}"

# Print functions
print_header() {
    echo -e "\n${CYAN}╔════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║${NC}  $1"
    echo -e "${CYAN}╚════════════════════════════════════════════════════════════════╝${NC}\n"
}

print_success() {
    echo -e "${CHECK} $1"
}

print_error() {
    echo -e "${CROSS} $1"
}

print_info() {
    echo -e "${INFO} $1"
}

print_warn() {
    echo -e "${WARN} $1"
}

# ASCII Art Banner
echo -e "${CYAN}"
cat << "EOF"
   _____ __  __       _ _   _                   _          
  / ____|  \/  |     (_) | (_)                 (_)         
 | |  __| \  / | __ _ _| |  _ _ ____   ___  _  _  ___ ___ 
 | | |_ | |\/| |/ _` | | | | | '_ \ \ / / |/ /| |/ __/ _ \
 | |__| | |  | | (_| | | | | | | | \ V /| / / | | (_|  __/
  \_____|_|  |_|\__,_|_|_| |_|_| |_|\_/ |_\_\ |_|\___\___|
                                                            
      Invoice Automation - Automated Setup v1.0
EOF
echo -e "${NC}\n"

# Step 1: Check Prerequisites
print_header "Step 1: Checking Prerequisites"

# Check Node.js
if command -v node &> /dev/null; then
    NODE_VERSION=$(node --version)
    NODE_MAJOR=$(echo $NODE_VERSION | cut -d'v' -f2 | cut -d'.' -f1)
    
    if [ "$NODE_MAJOR" -ge 18 ]; then
        print_success "Node.js $NODE_VERSION installed"
    else
        print_error "Node.js $NODE_VERSION found, but v18+ required"
        echo -e "\n${INFO} Please upgrade Node.js: https://nodejs.org/"
        exit 1
    fi
else
    print_error "Node.js not found"
    echo -e "\n${INFO} Install Node.js v18+ from: https://nodejs.org/"
    exit 1
fi

# Check npm
if command -v npm &> /dev/null; then
    NPM_VERSION=$(npm --version)
    print_success "npm v$NPM_VERSION installed"
else
    print_error "npm not found (should come with Node.js)"
    exit 1
fi

sleep 1

# Step 2: Install n8n
print_header "Step 2: Installing n8n"

if command -v n8n &> /dev/null; then
    N8N_VERSION=$(n8n --version 2>&1 | head -1)
    print_success "n8n already installed: $N8N_VERSION"
else
    print_info "Installing n8n globally (this may take a minute)..."
    
    if npm install -g n8n &> /dev/null; then
        print_success "n8n installed successfully"
    else
        print_error "Failed to install n8n"
        print_info "Try: sudo npm install -g n8n"
        exit 1
    fi
fi

sleep 1

# Step 3: Create Directory Structure
print_header "Step 3: Creating Directory Structure"

# Detect OS
if [[ "$OSTYPE" == "msys" || "$OSTYPE" == "win32" ]]; then
    INVOICE_DIR="C:/Invoices"
    OS_TYPE="Windows"
elif [[ "$OSTYPE" == "darwin"* ]]; then
    INVOICE_DIR="$HOME/Invoices"
    OS_TYPE="macOS"
else
    INVOICE_DIR="$HOME/Invoices"
    OS_TYPE="Linux"
fi

print_info "Detected OS: $OS_TYPE"
print_info "Invoice directory: $INVOICE_DIR"

if [ -d "$INVOICE_DIR" ]; then
    print_warn "Directory already exists: $INVOICE_DIR"
else
    if mkdir -p "$INVOICE_DIR" 2>/dev/null; then
        print_success "Created directory: $INVOICE_DIR"
    else
        print_error "Failed to create directory (permission denied?)"
        print_info "Creating in /tmp instead..."
        INVOICE_DIR="/tmp/invoices"
        mkdir -p "$INVOICE_DIR"
        print_success "Created directory: $INVOICE_DIR"
    fi
fi

sleep 1

# Step 4: Check Workflow File
print_header "Step 4: Verifying Workflow File"

if [ -f "workflow.json" ]; then
    print_success "Workflow file found: workflow.json"
    
    # Validate JSON
    if command -v jq &> /dev/null; then
        if jq empty workflow.json 2>/dev/null; then
            NODE_COUNT=$(jq '.nodes | length' workflow.json)
            print_success "Workflow validated: $NODE_COUNT nodes"
        else
            print_error "Invalid workflow JSON"
            exit 1
        fi
    fi
else
    print_error "Workflow file not found: workflow.json"
    print_info "Ensure workflow.json is in current directory"
    exit 1
fi

sleep 1

# Step 5: Gmail Setup Instructions
print_header "Step 5: Gmail App Password Setup"

echo -e "${WARN} ${YELLOW}IMPORTANT:${NC} You must manually generate a Gmail App Password\n"

echo -e "${INFO} Follow these steps:"
echo -e "   1. Go to: ${CYAN}https://myaccount.google.com/security${NC}"
echo -e "   2. Enable 2-Step Verification (if not already)"
echo -e "   3. Scroll to 'App passwords'"
echo -e "   4. Select: Mail + Other (Custom) → type 'n8n'"
echo -e "   5. Click 'Generate'"
echo -e "   6. Copy the 16-character password"
echo -e ""
echo -e "${WARN} You'll need this password when configuring n8n...\n"

read -p "Press ENTER after generating App Password (or Ctrl+C to exit)..."

sleep 1

# Step 6: Start n8n
print_header "Step 6: Starting n8n"

# Check if n8n is already running
if lsof -Pi :5678 -sTCP:LISTEN -t >/dev/null 2>&1; then
    print_warn "n8n already running on port 5678"
    N8N_RUNNING=true
else
    print_info "Starting n8n server..."
    
    # Start n8n in background
    nohup n8n > n8n.log 2>&1 &
    N8N_PID=$!
    
    print_info "Waiting for n8n to start (PID: $N8N_PID)..."
    sleep 8
    
    # Verify n8n started
    if lsof -Pi :5678 -sTCP:LISTEN -t >/dev/null 2>&1; then
        print_success "n8n started successfully"
        N8N_RUNNING=true
        
        # Save PID
        echo $N8N_PID > n8n.pid
    else
        print_error "Failed to start n8n"
        print_info "Check n8n.log for details"
        exit 1
    fi
fi

sleep 1

# Step 7: Save Configuration
print_header "Step 7: Saving Configuration"

# Create config file
cat > setup-config.txt << EOF
╔════════════════════════════════════════════════════════════════╗
║  Gmail Invoice Automation - Setup Configuration                ║
╚════════════════════════════════════════════════════════════════╝

Installation Date: $(date)
Operating System: $OS_TYPE
Node.js Version: $NODE_VERSION
npm Version: v$NPM_VERSION
n8n Version: ${N8N_VERSION:-Unknown}

Directories:
  Invoice Folder: $INVOICE_DIR
  Workflow File: $(pwd)/workflow.json
  Log File: $(pwd)/n8n.log

n8n Configuration:
  URL: http://localhost:5678
  Status: Running
  PID: ${N8N_PID:-N/A}

Next Steps:
  1. Open browser → http://localhost:5678
  2. Import workflow.json
  3. Configure Gmail App Password credential
  4. Update file path to: $INVOICE_DIR/{date}/{filename}
  5. Activate workflow (toggle to green)
  6. Test with sample email

Documentation:
  Setup Guide: SETUP_GUIDE.md
  Full Documentation: README.md
  Technical Details: TECHNICAL_DOCS.md
  Testing Guide: TESTING.md

Support:
  View logs: tail -f n8n.log
  Stop n8n: kill $(cat n8n.pid)
  Restart: ./setup.sh
EOF

print_success "Configuration saved: setup-config.txt"

sleep 1

# Final Instructions
print_header "✨ Setup Complete!"

echo -e "${ROCKET} ${GREEN}n8n is running!${NC}\n"

echo -e "${INFO} ${CYAN}Next Steps:${NC}\n"
echo -e "   ${CHECK} Open browser: ${CYAN}http://localhost:5678${NC}"
echo -e "   ${CHECK} Import workflow: ${CYAN}workflow.json${NC}"
echo -e "   ${CHECK} Configure Gmail: Add App Password credential"
echo -e "   ${CHECK} Set file path: ${CYAN}$INVOICE_DIR/{{dateFolder}}/{{safeFilename}}${NC}"
echo -e "   ${CHECK} Activate workflow: Toggle to ${GREEN}green${NC}"
echo -e "   ${CHECK} Test it: Send email with PDF attachment\n"

echo -e "${INFO} ${CYAN}Quick Commands:${NC}\n"
echo -e "   View logs:    ${CYAN}tail -f n8n.log${NC}"
echo -e "   Stop n8n:     ${CYAN}kill \$(cat n8n.pid)${NC}"
echo -e "   Check status: ${CYAN}lsof -i :5678${NC}"
echo -e "   Config file:  ${CYAN}cat setup-config.txt${NC}\n"

echo -e "${INFO} ${CYAN}Documentation:${NC}\n"
echo -e "   Quick setup:  ${CYAN}SETUP_GUIDE.md${NC}"
echo -e "   Full guide:   ${CYAN}README.md${NC}"
echo -e "   Testing:      ${CYAN}TESTING.md${NC}\n"

# Optional: Open browser
if command -v xdg-open &> /dev/null; then
    read -p "Open n8n in browser now? (y/n): " OPEN_BROWSER
    if [[ "$OPEN_BROWSER" =~ ^[Yy]$ ]]; then
        xdg-open http://localhost:5678 &
        print_success "Browser opened"
    fi
elif command -v open &> /dev/null; then
    read -p "Open n8n in browser now? (y/n): " OPEN_BROWSER
    if [[ "$OPEN_BROWSER" =~ ^[Yy]$ ]]; then
        open http://localhost:5678 &
        print_success "Browser opened"
    fi
fi

echo -e "\n${ROCKET} ${GREEN}Happy automating!${NC} 🎉\n"

# Save installation log
echo "Setup completed at: $(date)" >> installation.log
