#!/bin/bash
# xcode.sh - Installing Xcode Command Line Tools
# Can be sourced from setup or run standalone

# Guard: only set up environment when running standalone (not sourced from setup)
if [[ -z "${SCRIPT_DIR:-}" ]]; then
    set -euo pipefail
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
    source "$SCRIPT_DIR/modules/_functions.sh"
    load_system_config
fi

echo ""
echo "════════════════════════════════════════════════════════════════"
echo "                    Xcode Command Line Tools                    "
echo "════════════════════════════════════════════════════════════════"
echo ""

# Check if Xcode CLI tools are installed
if xcode-select -p &>/dev/null; then
    XCODE_PATH=$(xcode-select -p)
    success "Xcode Command Line Tools already installed"
    info "Path: $XCODE_PATH"

    # Check version
    if command -v xcodebuild &>/dev/null; then
        XCODE_VERSION=$(xcodebuild -version | head -1)
        info "Version: $XCODE_VERSION"
    fi
else
    warning "Xcode Command Line Tools not installed"
    info "Starting installation..."

    # Trigger the installation
    touch /tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress

    # Find the CLI tools package
    PROD=$(softwareupdate -l | grep "\*.*Command Line Tools" | tail -1 | sed 's/^[[:space:]]*\*//')

    if [[ -n "$PROD" ]]; then
        info "Installing: $PROD"
        softwareupdate -i "$PROD" --verbose

        rm -f /tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress

        if xcode-select -p &>/dev/null; then
            success "Xcode Command Line Tools installed successfully!"
        else
            error "Error installing Xcode Command Line Tools"
            return 1 2>/dev/null || exit 1
        fi
    else
        # Alternative method
        info "Using alternative installation method..."
        xcode-select --install

        warning "Follow the instructions in the installation window"
        warning "Press Enter when installation is complete..."
        read -r

        rm -f /tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress

        if xcode-select -p &>/dev/null; then
            success "Xcode Command Line Tools installed successfully!"
        else
            error "Error installing Xcode Command Line Tools"
            return 1 2>/dev/null || exit 1
        fi
    fi
fi

# Accept license if needed
if ! sudo xcodebuild -license status &>/dev/null; then
    warning "Need to accept Xcode license"
    sudo xcodebuild -license accept
    success "License accepted"
fi

echo ""
success "Xcode Command Line Tools ready to use!"
echo ""
