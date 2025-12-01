##
##                              Gurich - macOS ARM Version
##      **      Ricoh SP110 series driver **
##

# Compilateur pour macOS ARM
CC = clang
CFLAGS = -Wall -pedantic -std=gnu99 -arch arm64
CFLAGS += -I/opt/homebrew/opt/cups/include
CFLAGS += -I/opt/homebrew/include
CFLAGS += -I/opt/homebrew/opt/libusb/include/libusb-1.0
CFLAGS += -Isrc

# Bibliothèques
# Bibliothèques
# Use static linking for libusb and libjbig to avoid sandbox issues
# Use system libcups (dynamic) as it is allowed in sandbox
LDFLAGS = 
LIBS = /opt/homebrew/lib/libusb-1.0.a /opt/homebrew/lib/libjbig.a -lcups -framework CoreFoundation -framework IOKit -framework Security

BIN = bin/gurich
BIN_CBACKEND = bin/gurich_cbackend
FILTER = bin/pstoricohddst-gdi

# Fichiers objets (basés sur les fichiers réels dans src/)
OBJS = src/basic.o src/gurich.o src/jbig.o src/misc.o src/prnt.o \
       src/prntcommon.o src/prntother.o src/shworkaround.o

CBACKEND_OBJS = src/cbackend/cbackend.o src/prntother.o src/basic.o src/prntcommon.o

all: setup $(BIN) $(BIN_CBACKEND) $(FILTER)

setup:
	mkdir -p bin

$(BIN): $(OBJS)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ $(LIBS)

$(BIN_CBACKEND): $(CBACKEND_OBJS)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ $(LIBS)

$(FILTER): $(BIN)
	cp $(BIN) $(FILTER)

%.o: %.c
	$(CC) $(CFLAGS) -c $< -o $@

install: all
	sudo mkdir -p /usr/local/libexec/cups/filter
	sudo mkdir -p /usr/local/libexec/cups/backend
	sudo mkdir -p /Library/Printers/PPDs/Contents/Resources
	sudo cp $(BIN) /usr/local/bin/
	sudo cp $(FILTER) /usr/local/libexec/cups/filter/
	sudo cp $(BIN_CBACKEND) /usr/local/libexec/cups/backend/gurich
	sudo chmod 755 /usr/local/libexec/cups/filter/pstoricohddst-gdi
	sudo chmod 755 /usr/local/libexec/cups/backend/gurich
	sudo cp ppd/rsp112.ppd /Library/Printers/PPDs/Contents/Resources/

clean:
	rm -f src/*.o src/cbackend/*.o
	rm -f $(BIN) $(BIN_CBACKEND) $(FILTER)

.PHONY: all setup install clean
