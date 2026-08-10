PROJECT           := NecoSaver.xcodeproj
SCHEME            := NecoSaver
PREVIEW_SCHEME    := NecoSaverPreview
CONFIGURATION     := Release
DERIVED_DATA      := build
PRODUCTS          := $(DERIVED_DATA)/Build/Products/$(CONFIGURATION)
SAVER             := $(PRODUCTS)/NecoSaver.saver
PREVIEW           := $(PRODUCTS)/NecoSaverPreview.app/Contents/MacOS/NecoSaverPreview
INSTALL_DIR       := $(HOME)/Library/Screen Savers
DIST_DIR          := dist
DIST              := $(DIST_DIR)/NecoSaver.zip
CHECKSUM          := $(DIST_DIR)/checksum.txt
SUBMISSION        := $(DERIVED_DATA)/submission.zip

# codesign resolves this by prefix, and there is only one such identity.
CODESIGN_IDENTITY ?= Developer ID Application
NOTARY_PROFILE    ?= necosaver

XCODEBUILD := xcodebuild -project $(PROJECT) -configuration $(CONFIGURATION) -derivedDataPath $(DERIVED_DATA)

.DEFAULT_GOAL := build

.PHONY: build
build:
	$(XCODEBUILD) -scheme $(SCHEME) build

.PHONY: install
install: build
	mkdir -p "$(INSTALL_DIR)"
	rm -rf "$(INSTALL_DIR)/NecoSaver.saver"
	cp -R $(SAVER) "$(INSTALL_DIR)/"
	@echo
	@echo 'Installed. macOS caches the loaded bundle, so if an older build is'
	@echo 'still running: killall legacyScreenSaver, then reopen System Settings.'

.PHONY: uninstall
uninstall:
	rm -rf "$(INSTALL_DIR)/NecoSaver.saver"

.PHONY: preview
preview:
	$(XCODEBUILD) -scheme $(PREVIEW_SCHEME) build
	$(PREVIEW)

# The picture the screen saver list shows before it starts a live preview.
# Rendered at 2x and downsampled, so both sizes come from one run. Where the cat
# ends up is down to where it happened to wander, so run this until you get one
# you like.
.PHONY: thumbnail
thumbnail:
	$(XCODEBUILD) -scheme $(PREVIEW_SCHEME) build
	$(PREVIEW) --snapshot Resources/thumbnail@2x.png \
		--preview --size 90x58 --frames 2400 --grey --cats 1 --speed 5
	cp Resources/thumbnail@2x.png Resources/thumbnail.png
	sips -z 58 90 Resources/thumbnail.png >/dev/null

.PHONY: lint
lint:
	swiftlint --strict

.PHONY: format
format:
	swiftformat Sources Preview

# Signs with Developer ID rather than the ad-hoc signature a plain build
# produces, then notarizes. Gatekeeper rejects anything less once the bundle
# reaches another Mac and picks up a quarantine flag. Stapling attaches the
# ticket to the bundle so it validates without a network round trip.
.PHONY: release
release:
	$(XCODEBUILD) -scheme $(SCHEME) \
		CODE_SIGN_STYLE=Manual \
		CODE_SIGN_IDENTITY="$(CODESIGN_IDENTITY)" \
		OTHER_CODE_SIGN_FLAGS="--timestamp" \
		build
	codesign --verify --strict --verbose=2 $(SAVER)
	rm -f $(SUBMISSION)
	ditto -c -k --keepParent $(SAVER) $(SUBMISSION)
	xcrun notarytool submit $(SUBMISSION) --keychain-profile "$(NOTARY_PROFILE)" --wait
	xcrun stapler staple $(SAVER)
	xcrun stapler validate $(SAVER)
	mkdir -p $(DIST_DIR)
	rm -f $(DIST) $(CHECKSUM)
	ditto -c -k --keepParent $(SAVER) $(DIST)
	cd $(DIST_DIR) && shasum -a 256 $(notdir $(DIST)) > $(notdir $(CHECKSUM))
	@echo
	@echo "Ready to distribute:"
	@cat $(CHECKSUM)

.PHONY: clean
clean:
	rm -rf $(DERIVED_DATA) dist
