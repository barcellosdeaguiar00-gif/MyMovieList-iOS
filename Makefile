.PHONY: setup generate build test lint format format-check run ci clean maestro

SIMULATOR_NAME ?= iPhone 17
PACKAGES := MMLCore MMLDomain MMLNetworking MMLData

# Installs the toolchain and creates Secrets.xcconfig from the sample if it
# doesn't exist yet (you still need to fill in your TMDB key by hand).
setup:
	brew install xcodegen swiftlint swiftformat
	@test -f Secrets.xcconfig || cp Secrets.xcconfig.sample Secrets.xcconfig
	$(MAKE) generate

generate:
	xcodegen generate

# Compiles the app for the simulator without installing/running it — the
# fastest way to check "does this still build" from the terminal.
build: generate
	xcodebuild build -scheme MyMovieList -destination 'generic/platform=iOS Simulator'

# Runs every package's tests the same way CI does: plain `swift test` for the
# UIKit-independent packages, and MMLHomeFeature through the app scheme (its
# own implicit scheme has no Test action on some Xcode versions — see
# HANDOFF.md).
test: generate
	@for pkg in $(PACKAGES); do \
		echo "--- swift test: $$pkg ---"; \
		(cd Packages/$$pkg && swift test) || exit 1; \
	done
	xcodebuild test -scheme MyMovieList -destination 'platform=iOS Simulator,name=$(SIMULATOR_NAME)'

lint:
	swiftlint lint

format:
	swiftformat .

format-check:
	swiftformat --lint .

# Boots the simulator (if needed), builds, installs, and launches the app —
# no Xcode GUI required. Pass SIMULATOR_NAME=... to target a different device.
RUN_DERIVED_DATA := /tmp/mymovielist-ios-build

run: generate
	@xcrun simctl boot "$(SIMULATOR_NAME)" 2>/dev/null || true
	xcrun simctl bootstatus "$(SIMULATOR_NAME)" -b
	xcodebuild build -scheme MyMovieList -destination 'platform=iOS Simulator,name=$(SIMULATOR_NAME)' -derivedDataPath $(RUN_DERIVED_DATA)
	xcrun simctl install "$(SIMULATOR_NAME)" "$(RUN_DERIVED_DATA)/Build/Products/Debug-iphonesimulator/MyMovieList.app"
	xcrun simctl launch "$(SIMULATOR_NAME)" com.barcellosdeaguiar.MyMovieList
	open -a Simulator

# Runs the Maestro E2E flows against whatever is currently installed on
# SIMULATOR_NAME (run `make run` first). Requires the Maestro CLI.
maestro:
	@UDID=$$(xcrun simctl list devices | grep "$(SIMULATOR_NAME) (" | grep -oE '[0-9A-F-]{36}' | head -1); \
	maestro --udid "$$UDID" test .maestro/home_loads_popular_movies.yaml; \
	maestro --udid "$$UDID" test .maestro/tab_navigation.yaml

# Everything CI runs, in order, for a full local pre-push check.
ci: lint format-check test build

clean:
	rm -rf MyMovieList.xcodeproj .build
	@for pkg in $(PACKAGES) MMLTheme MMLHomeFeature; do rm -rf Packages/$$pkg/.build; done
