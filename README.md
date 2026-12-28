# MyMovieList-iOS

Native SwiftUI mirror of [MyMovieList](https://github.com/arthuraguiar/MyMovieList),
a Kotlin Multiplatform app that lists TMDB's popular movies. This project
re-implements the same features using idiomatic, current iOS development
practices instead of sharing code with the Android app.

> Status: Home screen is fully working (live TMDB data); Search and Favorite
> are intentional "under construction" placeholders, matching the Android app.
> **Picking this project back up (human or AI agent)? Read `HANDOFF.md` first.**

## Stack

- Swift 6, SwiftUI, iOS 17+
- MVVM + Clean Architecture, split into local Swift Package Manager modules
- `async`/`await` networking against the TMDB API
- Swift Testing for unit tests
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) generates the `.xcodeproj` from `project.yml`
- SwiftLint + SwiftFormat for code quality
- GitHub Actions CI for automated lint, format, test, and build checks
- [Maestro](https://maestro.dev) end-to-end flows, run in CI by
  [mobile-test-automator](https://github.com/barcellosdeaguiar00-gif/mobile-test-automator)
  against Hoverfly mocks

## Architecture

The app is organized into six local Swift Package Manager modules, each with clear separation of concerns:

- **MMLCore** — Shared utilities, extensions, and foundation types
- **MMLDomain** — Domain models and use cases (business logic)
- **MMLNetworking** — HTTP client and API request/response handling
- **MMLData** — Repository implementations and data sources
- **MMLTheme** — Design tokens, colors, typography, and shared UI components
- **MMLHomeFeature** — Feature module for the Home screen with MVVM structure

Each package (except MMLTheme) includes comprehensive unit tests via Swift Testing.

## Setup

1. Install the toolchain: `brew install xcodegen swiftlint swiftformat`
2. Copy `Secrets.xcconfig.sample` to `Secrets.xcconfig` and fill in your TMDB API key
3. `xcodegen generate`
4. Open the generated `.xcodeproj` in Xcode and run the `MyMovieList` scheme

   Or skip Xcode entirely — see "Running without Xcode" below.

## Running without Xcode

There's a `Makefile` at the repo root so the whole thing — build, test, lint,
and actually launching the app on a Simulator — can be driven from the
terminal, the same way `./gradlew` lets you drive the Android project without
opening Android Studio:

```bash
make setup           # brew install the toolchain + create Secrets.xcconfig
make build            # compile the app (generic Simulator destination)
make test             # run every package's tests the same way CI does
make lint             # swiftlint
make format           # swiftformat (applies changes); `make format-check` to only check
make run              # boot a Simulator, build, install, and launch the app
make maestro          # run the Maestro E2E flows against whatever `make run` installed
make ci               # lint + format-check + test + build, in that order — the full CI check, locally
make clean            # remove the generated .xcodeproj and all build caches
```

`make run`/`make test`/`make maestro` default to an "iPhone 17" simulator;
override with `make run SIMULATOR_NAME="iPhone 16"` for a different device.

## Development

Run `make ci` before opening a pull request — it's the same lint/format/test/build
sequence GitHub Actions runs on every PR to `master`
(`.github/workflows/build_test.yml`).

**Careful:** the CI workflow's "Setup Secrets.xcconfig" step runs
`cp Secrets.xcconfig.sample Secrets.xcconfig`. Don't run that command (or
`make setup`, which does the same thing, but only if `Secrets.xcconfig`
doesn't already exist) once you have a real `Secrets.xcconfig` configured —
running `cp` directly, unlike `make setup`, will silently overwrite your real
TMDB key with the empty sample.

### End-to-end tests

Every PR to `master` also runs the Maestro flows in `.maestro/` on an iOS
Simulator (`.github/workflows/mobile-e2e.yml`). The workflow builds the app,
then calls the reusable workflow of
[mobile-test-automator](https://github.com/barcellosdeaguiar00-gif/mobile-test-automator).
That workflow starts Hoverfly and routes the Simulator's traffic through it.

Hoverfly answers the TMDB calls from `e2e/mocks/hoverfly-simulation.json`:
the popular-movies list and the poster images. The run needs no TMDB key and
no secret, so it also works on PRs from forks. The CI build uses a placeholder
key that the real API rejects. If a request bypasses the mocks, the Home
screen shows the retry view and the flows fail.

When the app calls a new TMDB route, add a pair for that route to the
simulation file.

`make maestro` runs the same flows against the real TMDB API with your own
key. To run them with the mocks on your Mac, follow the local steps in the
[adoption guide](https://github.com/barcellosdeaguiar00-gif/mobile-test-automator/blob/main/docs/adoption-guide.md).

## Scope

Mirrors the current Android app exactly: a fully working Home screen (popular
movies from TMDB), and placeholder "under construction" Search and Favorite
screens — matching the Android app's current feature set.

The bottom tab bar uses icons + text labels (unlike the icon-only Material
bottom nav on Android) to follow iOS Human Interface Guidelines.

## Project TODO

The migration itself (matching the Android app's current feature set) is
done and verified end to end. These are intentionally deferred — either
because they go beyond what Android has today, or because they're low-risk
polish — not gaps in the mirror:

- [ ] **Real Search** — wire a TMDB search endpoint (new `MMLNetworking` call,
      new `MMLDomain` use case, replace the `SearchView` placeholder).
- [ ] **Real Favorites** — needs a persistence layer (e.g. SwiftData), which
      doesn't exist anywhere in this codebase yet.
- [ ] **Pagination on Home** — `HomeViewModel` only ever fetches page 1.
- [ ] **Real distinct Home sections** — Popular/Action/Animation are
      currently the same API response reversed/resorted three different ways
      (carried over verbatim from the Android app's own
      `// TODO map other api endpoints`). Needs real distinct TMDB endpoints,
      which is Android-and-iOS work, not iOS-only.
- [ ] **App icon** — currently the default Xcode placeholder.
- [ ] **`Localizable.xcstrings`** — extract the handful of hardcoded UI
      strings ("Retry", "Ops... Something Went Wrong", "Under construction",
      tab titles) for localization. Android's own `strings.xml` is also
      English-only today, so this isn't a mirror gap, just an idiom gap.

See `HANDOFF.md` for the full state-of-the-project notes (what's verified,
known footguns, exact commands) — read that first if you're picking this
project back up, whether you're human or an AI agent in a different session.
