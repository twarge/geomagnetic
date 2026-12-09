# SPDX-FileCopyrightText: 2026 Twarge LLC
# SPDX-License-Identifier: Apache-2.0
#
# Builds exactly as Xcode's Build does: the same project, the default DerivedData
# location, and normal signing — so the products are byte-for-byte what ⌘B produces.
# Override the simulators with IOS_SIM / WATCH_SIM if the defaults aren't installed.

IOS_SIM ?= iPhone 18 Pro
WATCH_SIM ?= Apple Watch Series 12 (46mm)
VISION_SIM ?= Apple Vision Pro
PROJECT := Geomagnetic.xcodeproj

.PHONY: all macos ios visionos watchos screenshots help

all: macos ios visionos watchos ## Build every platform

macos: ## Build the macOS app
	xcodebuild -project $(PROJECT) -scheme Observatory \
	  -destination 'platform=macOS,arch=arm64' build

ios: ## Build the iOS app for the simulator
	xcodebuild -project $(PROJECT) -scheme Observatory \
	  -destination 'platform=iOS Simulator,name=$(IOS_SIM)' build

visionos: ## Build the visionOS app for the simulator
	xcodebuild -project $(PROJECT) -scheme Observatory \
	  -destination 'platform=visionOS Simulator,name=$(VISION_SIM)' build

watchos: ## Build the watch app for the simulator
	xcodebuild -project $(PROJECT) -scheme ObservatoryWatch \
	  -destination 'platform=watchOS Simulator,name=$(WATCH_SIM)' build

screenshots: ## Regenerate docs/screenshots (simulators, then the Mac; needs the screen unlocked)
	Scripts/screenshots.sh --install

help: ## List targets
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-12s %s\n", $$1, $$2}'
