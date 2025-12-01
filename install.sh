#!/bin/bash
#
# Ricoh SP112 Driver Installation Script for macOS Apple Silicon
# This script installs the Gurich driver for Ricoh SP110/SP112 printers
#

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "=========================================="
echo "  Ricoh SP112 Driver Installer"
echo "  for macOS Apple Silicon (ARM64)"
echo "=========================================="
echo ""

# Check if running on macOS
if [[ "$(uname)" != "Darwin" ]]; then
    echo -e "${RED}Error: This installer is for macOS only${NC}"
    exit 1
fi

# Check architecture
ARCH=$(uname -m)
if [[ "$ARCH" != "arm64" ]]; then
    echo -e "${YELLOW}Warning: This driver is optimized for Apple Silicon (arm64)${NC}"
    echo "Your architecture: $ARCH"
    read -p "Continue anyway? (y/n) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# Check for Homebrew dependencies
echo "Checking dependencies..."

check_brew_pkg() {
    if ! brew list "$1" &>/dev/null; then
        echo -e "${YELLOW}Installing $1...${NC}"
        brew install "$1"
    else
        echo -e "${GREEN}✓ $1 is installed${NC}"
    fi
}

if ! command -v brew &> /dev/null; then
    echo -e "${RED}Error: Homebrew is required but not installed${NC}"
    echo "Install it from: https://brew.sh"
    exit 1
fi

check_brew_pkg "jbigkit"
check_brew_pkg "libusb"
check_brew_pkg "ghostscript"

# Get script directory
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# Build the driver
echo ""
echo "Building driver..."
cd "$SCRIPT_DIR"
make clean
make

if [[ ! -f "bin/gurich" ]]; then
    echo -e "${RED}Error: Build failed${NC}"
    exit 1
fi

echo -e "${GREEN}✓ Build successful${NC}"

# Install filter
echo ""
echo "Installing CUPS filter (requires sudo)..."
sudo cp bin/gurich /usr/libexec/cups/filter/gurich
sudo chmod 755 /usr/libexec/cups/filter/gurich
sudo chown root:wheel /usr/libexec/cups/filter/gurich
sudo codesign -f -s - /usr/libexec/cups/filter/gurich

# Install Ghostscript for CUPS sandbox
echo ""
echo "Setting up Ghostscript for CUPS sandbox..."

GS_SRC=$(brew --prefix ghostscript)/bin/gs
if [[ ! -f "$GS_SRC" ]]; then
    echo -e "${RED}Error: Ghostscript not found at $GS_SRC${NC}"
    exit 1
fi

# Copy gs binary
sudo cp "$GS_SRC" /usr/libexec/cups/filter/gs
sudo chmod 755 /usr/libexec/cups/filter/gs
sudo chown root:wheel /usr/libexec/cups/filter/gs

# Create lib directory for dependencies
sudo mkdir -p /usr/libexec/cups/lib

# Copy and fix dynamic libraries
echo "Copying Ghostscript dependencies..."
GS_LIBS=$(otool -L /usr/libexec/cups/filter/gs | grep homebrew | awk '{print $1}')

for lib in $GS_LIBS; do
    libname=$(basename "$lib")
    if [[ -f "$lib" ]]; then
        sudo cp "$lib" /usr/libexec/cups/lib/
        sudo chmod 644 /usr/libexec/cups/lib/"$libname"
        sudo install_name_tool -change "$lib" /usr/libexec/cups/lib/"$libname" /usr/libexec/cups/filter/gs 2>/dev/null || true
    fi
done

# Fix nested dependencies
for libfile in /usr/libexec/cups/lib/*.dylib; do
    if [[ -f "$libfile" ]]; then
        nested_libs=$(otool -L "$libfile" 2>/dev/null | grep homebrew | awk '{print $1}')
        for nested in $nested_libs; do
            nestedname=$(basename "$nested")
            if [[ -f "$nested" ]] && [[ ! -f /usr/libexec/cups/lib/"$nestedname" ]]; then
                sudo cp "$nested" /usr/libexec/cups/lib/
                sudo chmod 644 /usr/libexec/cups/lib/"$nestedname"
            fi
            sudo install_name_tool -change "$nested" /usr/libexec/cups/lib/"$nestedname" "$libfile" 2>/dev/null || true
        done
    fi
done

# Re-sign gs after library path changes
sudo codesign -f -s - /usr/libexec/cups/filter/gs

# Copy Ghostscript resources
echo "Copying Ghostscript resources..."
GS_SHARE=$(brew --prefix ghostscript)/share/ghostscript
GS_VERSION=$(ls "$GS_SHARE" | grep -E '^[0-9]+\.' | head -1)

sudo mkdir -p /usr/libexec/cups/share/ghostscript
sudo cp -R "$GS_SHARE/$GS_VERSION"/* /usr/libexec/cups/share/ghostscript/
sudo ln -sf . /usr/libexec/cups/share/ghostscript/"$GS_VERSION" 2>/dev/null || true

# Install PPD
echo ""
echo "Installing PPD file..."
sudo mkdir -p /usr/share/cups/model/Ricoh
sudo cp ppd/Ricoh-SP_112.ppd /usr/share/cups/model/Ricoh/

# Detect printer
echo ""
echo "Looking for Ricoh SP112 printer..."

PRINTER_URI=""
# Check for USB printer
if lpinfo -v 2>/dev/null | grep -q "RICOH.*SP.*112"; then
    PRINTER_URI=$(lpinfo -v 2>/dev/null | grep "RICOH.*SP.*112" | head -1 | awk '{print $2}')
    echo -e "${GREEN}Found printer: $PRINTER_URI${NC}"
fi

# Configure printer
if [[ -n "$PRINTER_URI" ]]; then
    echo ""
    read -p "Configure printer 'RICOH_SP_112' with this device? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        # Remove existing printer if exists
        lpadmin -x RICOH_SP_112 2>/dev/null || true

        # Add new printer
        lpadmin -p RICOH_SP_112 \
            -E \
            -v "$PRINTER_URI" \
            -P /usr/share/cups/model/Ricoh/Ricoh-SP_112.ppd \
            -o printer-is-shared=false

        echo -e "${GREEN}✓ Printer configured successfully!${NC}"
    fi
else
    echo -e "${YELLOW}No Ricoh SP112 printer detected via USB${NC}"
    echo "Make sure the printer is connected and turned on."
    echo ""
    echo "You can manually add the printer later with:"
    echo "  System Preferences -> Printers & Scanners -> Add Printer"
    echo "  Or run: lpadmin -p RICOH_SP_112 -E -v <device_uri> -P /usr/share/cups/model/Ricoh/Ricoh-SP_112.ppd"
fi

echo ""
echo "=========================================="
echo -e "${GREEN}Installation complete!${NC}"
echo "=========================================="
echo ""
echo "To print a test page:"
echo "  lp -d RICOH_SP_112 /path/to/file.pdf"
echo ""
echo "To check printer status:"
echo "  lpstat -p RICOH_SP_112"
echo ""
