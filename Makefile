PACKAGE := Packages/ChronoKit
SWIFT_SOURCES := App AppUITests $(PACKAGE)/Package.swift $(PACKAGE)/Sources $(PACKAGE)/Tests

.PHONY: test-unit test-perf clean

# Extra `swift test` arguments, e.g. TEST_FLAGS=--no-parallel (CI runs the tests one at a time).
TEST_FLAGS ?=

test-unit:
	swift test --package-path $(PACKAGE) --enable-code-coverage $(TEST_FLAGS)

# Only the wall-clock budgets (`*PerformanceTests`). They are part of `make test-unit` on a Mac and turned off on CI
# (foundation resolved decision 10), so the pre-push hook runs them before anything reaches a pull request.
test-perf:
	swift test --package-path $(PACKAGE) --filter PerformanceTests

clean:
	rm -rf build $(PACKAGE)/.build

PROJECT := Chrono.xcodeproj
# Extra xcodebuild arguments, e.g. BUILD_SETTINGS="MARKETING_VERSION=1.2.3" (the release workflow sets the version).
BUILD_SETTINGS ?=
XCODEBUILD := xcodebuild -quiet -project $(PROJECT) -scheme Chrono -destination 'platform=macOS' -derivedDataPath build $(BUILD_SETTINGS)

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

# Renders DesignGalleryView in every theme to build/gallery/ for visual review against the designs.
gallery:
	mkdir -p build/gallery
	CHRONO_GALLERY_DIR="$(CURDIR)/build/gallery" swift test --package-path $(PACKAGE) \
		--filter 'ChronoDesignTests.GalleryRenderingTests|ChronoFeaturesTests.ShellRenderingTests'
	@echo "Wrote build/gallery/gallery-{obsidian,tokyo-night,catppuccin}.png and build/gallery/shell-{obsidian,tokyoNight,catppuccin}.png"

# Constraint checks (CONSTRAINTS.md lists them with their reasons).
.PHONY: floor check-fast check-task check-full install-hooks install-push-hook

floor:
	/usr/bin/python3 scripts/floor_guard.py

# After every edit: seconds.
check-fast: floor lint

# When a task is done: unit tests, coverage, UI smoke tests.
check-task: check-fast test-unit coverage test-ui

# What CI runs on a pull request: also prove the Release build (hardened runtime) compiles.
check-full: check-task release

# Optional, never run by another target: a git pre-commit hook that runs the floor guard. Overwrites an existing
# pre-commit hook.
install-hooks:
	hook="$$(git rev-parse --git-path hooks)/pre-commit"; \
	printf '#!/bin/sh\nexec make floor\n' > "$$hook" && chmod +x "$$hook" && echo "Installed $$hook"

# The git pre-push hook that runs the performance budgets, which CI does not measure. Overwrites an existing pre-push
# hook. `git push --no-verify` skips it.
install-push-hook:
	hook="$$(git rev-parse --git-path hooks)/pre-push"; \
	printf '#!/bin/sh\nexec make test-perf\n' > "$$hook" && chmod +x "$$hook" && echo "Installed $$hook"
