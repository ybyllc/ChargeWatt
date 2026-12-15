APP = build/ChargeWatt.app
DEST = $(HOME)/Applications/ChargeWatt.app
BIN = Contents/MacOS/ChargeWatt
JOB = gui/$(shell id -u)/local.ChargeWatt
VERSION = $(shell /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)
DMG_ROOT = build/dmg-root
DMG = build/ChargeWatt-$(VERSION).dmg

.PHONY: build check install uninstall dmg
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

dmg: build
	rm -rf "$(DMG_ROOT)"
	mkdir -p "$(DMG_ROOT)"
	ditto "$(APP)" "$(DMG_ROOT)/ChargeWatt.app"
	ln -s /Applications "$(DMG_ROOT)/Applications"
	hdiutil create -volname "ChargeWatt" -srcfolder "$(DMG_ROOT)" -ov -format UDZO "$(DMG)"
	rm -rf "$(DMG_ROOT)"

uninstall:
	-launchctl bootout $(JOB)
	-pkill -x ChargeWatt
	rm -f "$(HOME)/Library/LaunchAgents/local.ChargeWatt.plist"
	rm -rf "$(DEST)"
