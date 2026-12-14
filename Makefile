APP = build/ChargeWatt.app
DEST = $(HOME)/Applications/ChargeWatt.app
BIN = Contents/MacOS/ChargeWatt
JOB = gui/$(shell id -u)/local.ChargeWatt

.PHONY: build check install uninstall
build:
	mkdir -p "$(APP)/Contents/MacOS"
	cp Info.plist "$(APP)/Contents/"
	swiftc -O -target $$(uname -m)-apple-macosx13.0 ChargeWatt.swift -o "$(APP)/$(BIN)"
	codesign --force --sign - "$(APP)"

check: build
	"$(APP)/$(BIN)" --check

install: build
	-pkill -x ChargeWatt
	mkdir -p "$(HOME)/Applications"
	ditto "$(APP)" "$(DEST)"
	open -g "$(DEST)"

uninstall:
	-launchctl bootout $(JOB)
	-pkill -x ChargeWatt
	rm -f "$(HOME)/Library/LaunchAgents/local.ChargeWatt.plist"
	rm -rf "$(DEST)"
