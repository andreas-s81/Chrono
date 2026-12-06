PACKAGE := Packages/ChronoKit
SWIFT_SOURCES := App AppUITests $(PACKAGE)/Package.swift $(PACKAGE)/Sources $(PACKAGE)/Tests

.PHONY: test-unit clean

test-unit:
	swift test --package-path $(PACKAGE) --enable-code-coverage

clean:
	rm -rf build $(PACKAGE)/.build

PROJECT := Chrono.xcodeproj
XCODEBUILD := xcodebuild -quiet -project $(PROJECT) -scheme Chrono -destination 'platform=macOS' -derivedDataPath build

.PHONY: bootstrap generate build run release test test-ui

bootstrap:
	@command -v xcodegen >/dev/null || brew install xcodegen
	xcodegen generate

generate:
	xcodegen generate

build: $(PROJECT)
	$(XCODEBUILD) -configuration Debug build

run: build
	open build/Build/Products/Debug/Chrono.app

release: $(PROJECT)
	$(XCODEBUILD) -configuration Release build

$(PROJECT): project.yml
	xcodegen generate

test: test-unit test-ui

test-ui: $(PROJECT)
	$(XCODEBUILD) test -only-testing:ChronoUITests

.PHONY: lint format coverage

lint:
	swift format lint --strict --recursive $(SWIFT_SOURCES)
	scripts/check-boundaries.sh

format:
	swift format --in-place --recursive $(SWIFT_SOURCES)

coverage:
	scripts/coverage.sh

.PHONY: gallery

# Renders DesignGalleryView in both themes to build/gallery/ for visual review against the designs.
gallery:
	mkdir -p build/gallery
	CHRONO_GALLERY_DIR="$(CURDIR)/build/gallery" swift test --package-path $(PACKAGE) \
		--filter 'ChronoDesignTests.GalleryRenderingTests|ChronoFeaturesTests.ShellRenderingTests'
	@echo "Wrote build/gallery/gallery-{obsidian,tokyo-night}.png and build/gallery/shell-{obsidian,tokyoNight}.png"

# Constraint checks (CONSTRAINTS.md is the source of truth; these targets mirror it).
# Rules added with CONSTRAINTS.md (boundaries B2, B3, B5-B21, the 95% coverage target) only warn until this
# date and block after it. The floor and the pre-existing gates always block.
export CONSTRAINTS_WARN_UNTIL := 2026-12-19

.PHONY: floor check-fast check-task check-full install-hooks

floor:
	/usr/bin/python3 scripts/floor_guard.py

# After every edit: seconds.
check-fast: floor lint

# When a task is done: unit tests, coverage, UI smoke tests.
check-task: check-fast test-unit coverage test-ui

# Before committing or merging: also prove the Release build (hardened runtime) compiles.
check-full: check-task release

# Optional, never run by another target: a git pre-commit hook that runs the floor guard, so a commit that lowers
# the bar stops before it is made. Overwrites an existing pre-commit hook.
install-hooks:
	hook="$$(git rev-parse --git-path hooks)/pre-commit"; \
	printf '#!/bin/sh\nexec make floor\n' > "$$hook" && chmod +x "$$hook" && echo "Installed $$hook"
