.DEFAULT_GOAL := help
FLUTTER ?= flutter
DEVICE ?= linux

.PHONY: help setup dev test test-cutout build
help:
	@printf '%s\n' 'Available commands' '  make setup  Install build dependencies' '  make dev    Launch the desktop app (DEVICE=linux or windows)' '  make test   Run Flutter tests' '  make test-cutout  Run the native cutout test on DEVICE' '  make build  Build the desktop app for DEVICE'

setup:
	$(FLUTTER) pub get

dev:
	$(FLUTTER) run -d $(DEVICE)

test:
	$(FLUTTER) test

test-cutout:
	$(FLUTTER) test integration_test/cutout_test.dart -d $(DEVICE)

build:
	$(FLUTTER) build $(DEVICE)
