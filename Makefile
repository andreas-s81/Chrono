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
