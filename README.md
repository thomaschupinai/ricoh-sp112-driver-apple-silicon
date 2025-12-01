# Ricoh SP112 Driver for macOS Apple Silicon

A working CUPS driver for Ricoh SP110/SP112 printers on macOS with Apple Silicon (M1/M2/M3...).

## Supported Printers

- Ricoh SP 112
- Ricoh SP 110 (untested but should work)

## Requirements

- macOS on Apple Silicon (arm64)
- [Homebrew](https://brew.sh)
- The following Homebrew packages (installed automatically by the installer):
  - `jbigkit`
  - `libusb`
  - `ghostscript`

## Installation

1. Clone this repository:
   ```bash
   git clone https://github.com/thomaschupinai/ricoh-sp112-driver-apple-silicon.git
   cd ricoh-sp112-driver-apple-silicon
   ```

2. Run the installer:
   ```bash
   ./install.sh
   ```

3. Connect your printer and turn it on

4. Print a test page:
   ```bash
   lp -d RICOH_SP_112 /path/to/document.pdf
   ```

## Manual Installation

If you prefer to install manually:

```bash
# Install dependencies
brew install jbigkit libusb ghostscript

# Build
make clean && make

# Install filter
sudo cp bin/gurich /usr/libexec/cups/filter/gurich
sudo chmod 755 /usr/libexec/cups/filter/gurich
sudo codesign -f -s - /usr/libexec/cups/filter/gurich

# Install PPD
sudo mkdir -p /usr/share/cups/model/Ricoh
sudo cp ppd/Ricoh-SP_112.ppd /usr/share/cups/model/Ricoh/

# Configure printer (replace <device_uri> with your printer's URI)
# Find it with: lpinfo -v | grep RICOH
lpadmin -p RICOH_SP_112 -E -v <device_uri> -P /usr/share/cups/model/Ricoh/Ricoh-SP_112.ppd
```

## Troubleshooting

### "Filter failed" error

This usually means Ghostscript is not properly set up for the CUPS sandbox. Run the installer again or manually copy Ghostscript:

```bash
# Copy gs to CUPS filter directory
sudo cp $(brew --prefix ghostscript)/bin/gs /usr/libexec/cups/filter/gs
sudo codesign -f -s - /usr/libexec/cups/filter/gs

# Copy gs resources
sudo mkdir -p /usr/libexec/cups/share/ghostscript
sudo cp -R $(brew --prefix ghostscript)/share/ghostscript/*/* /usr/libexec/cups/share/ghostscript/
```

### Printer not detected

1. Make sure the printer is connected via USB and powered on
2. Check if macOS sees the printer: `system_profiler SPUSBDataType | grep -A5 RICOH`
3. List available printers: `lpinfo -v | grep -i ricoh`

### Check CUPS logs

```bash
# View recent print job logs
log show --predicate 'subsystem == "com.apple.cups"' --last 5m

# Or check the error log directly
tail -100 /var/log/cups/error_log
```

## Technical Details

This driver works by:
1. Receiving PDF input from CUPS
2. Converting PDF to PBM (bitmap) using Ghostscript
3. Compressing the bitmap using JBIG
4. Wrapping the compressed data in PJL commands
5. Sending to the printer via the standard CUPS USB backend

### Key fixes for Apple Silicon

- **SIGBUS fix**: String literals are in read-only memory on ARM64. The driver now copies strings to local buffers before modification.
- **CUPS sandbox**: Ghostscript and its dependencies are copied to `/usr/libexec/cups/` to work within the CUPS sandbox.
- **Buffer size**: Increased PJL header buffer from 100 to 512 bytes to prevent truncation.

## Credits

- Original Gurich driver by Gustaf Haglund (2016-2017)
- Apple Silicon port and fixes by Thomas Chupin (2025)

## License

GNU General Public License v3.0 - see [LICENSE](LICENSE) for details.
