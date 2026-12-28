# Handoff notes

**2026-12-27**: CI wiring for `mobile-test-automator` is in place.
`.github/workflows/mobile-e2e.yml` builds the app and calls the reusable
workflow (pinned to the `v0.2.0` commit) on every PR to `master`. Hoverfly
answers every TMDB call from `e2e/mocks/hoverfly-simulation.json`, so the run
needs no TMDB key and no secret. See "End-to-end tests" in `README.md`.

**2026-11-28, later session**: validated `mobile-test-automator`
(`~/projects/mobile-test-automator`) end-to-end against this app — `.maestro/`
flows pass locally (Home + tab navigation), including Hoverfly network
mocking via the new `--ios-proxy` flag (intercepts the real TMDB call).
Full status, exact next steps, and known bugs found in the *other* two repos
(not this one — this app is healthy) are in
`mobile-test-automator/docs/CONSUMER-INTEGRATION-STATUS.md`.

Written at the end of the initial build-out session (2026-11-20), updated
after a validation pass (2026-11-28 morning), again after resolving the
Dependabot PR and adding a `Makefile` (2026-11-28 afternoon), and again after
both this repo and the Android repo were moved (2026-11-28, later same
afternoon). For whoever (human or AI) picks this up next: **read this file
before touching the code**, and see the "Project TODO" section in
`README.md` for the user-facing checklist of deferred work (kept in sync
with the detail below).

**Both projects moved on 2026-11-28**: this repo and the Android repo now
live at `/Users/arthur/projects/MyMovieList-iOS` and
`/Users/arthur/projects/MyMovieList` (previously under `~/Documents`, which
is iCloud Drive-synced — see the "Environment gotcha" note further down,
this is exactly why they moved). If you're reading this from an old clone
at the `~/Documents` path, that location no longer exists; `cd` to
`~/projects` instead. Everything (git remotes, `Secrets.xcconfig`, git
history) survived the move intact and was re-verified (`make ci` and
`make run` both pass from the new location) — the only thing that doesn't
carry over automatically is Claude Code's own per-path conversation history
for the Android repo (keyed by the old absolute path).

One thing *not* related to the move: the Android repo's untracked
`Interview.kt` file (which earlier sessions were told to never touch/commit)
was already gone — not deleted via any git operation, not present on disk,
no trace in git history — by the time of the move. Whatever happened to it
happened independently, over the roughly 8 days between sessions; nothing
in this project's tooling removed it.

## Current state (verified working, not just "should work")

- All 6 local SPM packages build and test clean: `MMLCore`, `MMLDomain`,
  `MMLNetworking`, `MMLData`, `MMLTheme` (no tests), `MMLHomeFeature`.
- The `MyMovieList` app target builds via XcodeGen (`project.yml`), was
  installed and launched on an iOS 26.5 simulator, and **actually loads real
  TMDB data** — confirmed visually (screenshot) and via Maestro flow
  (`.maestro/home_loads_popular_movies.yaml`, `.maestro/tab_navigation.yaml`),
  both passing against a real simulator.
- **GitHub Actions CI actually runs and passes now** (confirmed on a real
  run, 2026-11-28: https://github.com/barcellosdeaguiar00-gif/MyMovieList-iOS/actions/runs/46151421338).
  It did NOT work before this — see "The CI bug that was never actually
  caught" below, it's worth reading if CI breaks again.
- `swiftlint lint` is 100% clean (0 warnings, 0 errors) and `swiftformat --lint .`
  reports nothing to format.
- Scope mirrors the Android app (`/Users/arthur/projects/MyMovieList`)
  exactly: Home is fully functional, Search/Favorite are literal "under
  construction" placeholders, same as Android today.

## The CI bug that was never actually caught (read this if CI breaks again)

The workflow was written and "verified" during the original build-out by
running its steps locally — but locally means Xcode 26.6, and GitHub's
`macos-15` runner image uses Xcode 16.4. `xcodebuild test -scheme MMLCore`
(and every other single-product package scheme) fails on Xcode 16.4 with
`Scheme X is not currently configured for the test action` — the implicit
scheme Xcode auto-generates for a standalone SPM package apparently doesn't
get a Test action by default on that Xcode version, even though it does on
newer ones. There's no `<Name>-Package` aggregate fallback scheme either
(that only exists for packages with more than one library product).

This went undetected for over a week because the only two times the workflow
actually ran on GitHub before 2026-11-28, both failed for an *unrelated*
reason (macOS runner capacity/queueing), which looked like transient infra
noise rather than a real bug — so nobody looked past it.

Fix applied: `MMLCore`/`MMLDomain`/`MMLNetworking`/`MMLData` (no UIKit
dependency) now run via plain `swift test`, bypassing Xcode scheme machinery
entirely. `MMLHomeFeature` (needs the iOS Simulator SDK because of
`MMLTheme`'s UIKit-only image helpers) has its test target wired into the
`MyMovieList` app scheme's Test action in `project.yml`
(`test.targets: [package: MMLHomeFeature/MMLHomeFeatureTests]`) instead —
that scheme is deterministically generated by XcodeGen from committed YAML,
not by Xcode's version-dependent implicit-scheme heuristics.

**Lesson**: a green run of a given CI step *locally* doesn't mean it'll pass
in CI if the step depends on Xcode's own implicit behavior rather than
something explicitly defined in a committed file (`project.yml`, an
`.xcscheme`, etc.). Prefer `swift test`/explicitly-defined schemes over
bare `xcodebuild test -scheme <implicit-package-scheme>` for exactly this
reason.

## How to pick this up and verify it still works

Fast path — there's a `Makefile` now (see README's "Running without Xcode"):

```bash
cd /Users/arthur/projects/MyMovieList-iOS
make ci     # lint + format-check + every package's tests + app build
make run    # boot a simulator, build, install, launch — for a visual check
make maestro  # E2E flows against whatever `make run` just installed
```

Manual/longhand version of the same thing, useful if you need to see exactly
which command failed or don't have `make`:

```bash
cd /Users/arthur/projects/MyMovieList-iOS
brew install xcodegen swiftlint swiftformat   # if not already installed
# Secrets.xcconfig should already exist locally (git-ignored) with a real
# TMDB key. If missing/empty, see "TMDB key" below.
xcodegen generate
xcodebuild build -scheme MyMovieList -destination 'generic/platform=iOS Simulator'
swiftlint lint
swiftformat --lint .

# Per-package tests. MMLCore/MMLDomain/MMLNetworking/MMLData have no UIKit
# dependency, so plain `swift test` works (matches what CI does):
for pkg in MMLCore MMLDomain MMLNetworking MMLData; do
  (cd "Packages/$pkg" && swift test)
done
# MMLHomeFeature depends on MMLTheme's UIKit-only image helpers, so it needs
# the iOS Simulator SDK. Don't use `xcodebuild test -scheme MMLHomeFeature`
# directly (its implicit scheme has no Test action on Xcode 16/CI, see below)
# — test it through the app scheme instead, same as CI does:
xcodebuild test -scheme MyMovieList -destination 'platform=iOS Simulator,name=iPhone 17'

# End-to-end smoke test (Maestro CLI must be installed, see below):
xcrun simctl boot "iPhone 17" 2>/dev/null; xcrun simctl bootstatus "iPhone 17" -b
xcodebuild build -scheme MyMovieList -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath /tmp/mml-build
xcrun simctl install "iPhone 17" /tmp/mml-build/Build/Products/Debug-iphonesimulator/MyMovieList.app
UDID=$(xcrun simctl list devices | grep "iPhone 17 (" | grep -oE '[0-9A-F-]{36}')
maestro --udid "$UDID" test .maestro/home_loads_popular_movies.yaml
maestro --udid "$UDID" test .maestro/tab_navigation.yaml
```

Note on `make run`/the manual `-derivedDataPath` above: use `/tmp/...` or
`$(RUN_DERIVED_DATA)` (outside the repo), not a path under the repo like
`.build/xcodebuild` — that failed once with `CodeSign ... resource fork,
Finder information, or similar detritus not allowed`, seemingly from stray
extended attributes picked up inside the repo directory. Building to `/tmp`
sidesteps it entirely and is what the `Makefile` does.

**Environment gotcha (historical — repo has since moved, see top of file)**:
this repo used to live under `~/Documents`, which is iCloud Drive-synced on
macOS (confirmed: the `FPCKService` iCloud file-provider daemon had an open
handle into this directory). A tool writing a file at almost the same moment
as something else touched it repeatedly produced stray `<name> 2`/`3`/`4`
duplicates — `Color+MyMovieList 2.swift` once, and by the end, THREE stray
`MyMovieList N.xcodeproj` copies had silently accumulated across the
session's many `xcodegen generate` runs, finally breaking `xcodebuild`/`make
test` outright with "contains 3 projects... Specify the project to use with
the -project option" (and that's what triggered moving both projects to
`~/projects`, which isn't iCloud-synced). If this ever recurs anywhere:
`ls` the directory for a stray `" N"` copy before assuming the code is
broken — delete the duplicates (the plain, un-numbered name is always the
real one in every case observed so far), then `make clean && make ci`.

## TMDB key

The real key lives only in two gitignored places, never in this repo's
history: `Secrets.xcconfig` here, and `local.properties` in the Android
project (`/Users/arthur/projects/MyMovieList/local.properties`, key
`API_KEY`). If `Secrets.xcconfig` is missing or its `TMDB_API_KEY` is empty,
copy the value from that Android `local.properties` file (same TMDB account,
same key — don't generate a new one unless the user says the key was
rotated).

**Known footgun**: don't run `cp Secrets.xcconfig.sample Secrets.xcconfig`
locally once a real `Secrets.xcconfig` exists — it silently wipes the real
key with the empty template. This is literally the CI workflow's setup step;
it only runs destructively if you re-run it locally over an already-configured
file. This bit us once during the original build-out (caught by the final
simulator smoke test, not by any automated build/test — `xcodebuild build`
doesn't catch it because the empty-key check is a runtime `fatalError`, not a
compile error).

Also: `.xcconfig` files treat `//` anywhere on a line as a comment start, so
`TMDB_API_URL` is written as `https:/$()/api.themoviedb.org/3/movie/` (the
empty `$()` macro splits the slashes so they survive parsing, then
disappears during build-setting expansion). Don't "simplify" this back to a
plain `https://` — it will silently truncate the URL to `https:` again.

## Maestro

CLI is installed at `~/.maestro/bin/maestro` (your shell's PATH may not pick
it up without a new shell session). An MCP server is registered at **user
scope** (`claude mcp list` should show `maestro: ... - ✔ Connected`), so a
fresh Claude Code session should have Maestro tools available directly
without needing the CLI commands above.

Flows exist in both repos:
- `/Users/arthur/projects/MyMovieList-iOS/.maestro/` — pushed, verified passing.
- `/Users/arthur/projects/MyMovieList/.maestro/` — committed locally on
  branch `app/kmp-migration`, **not pushed** (pending user decision — ask
  before pushing). The Android repo is git-clean as of 2026-11-28 (the
  `Interview.kt` caution mentioned in earlier versions of this file no
  longer applies — see the move note at the top), so there's nothing else
  to worry about disturbing there; it's just unpushed because nobody's
  confirmed they want it pushed yet. Also not yet run against a real
  Android emulator (none was available in the session that wrote them) —
  only the iOS side has been actually executed.

## What's NOT done yet (real gaps, not just "nice to have")

- **Search**: still the "under construction" placeholder, same as Android.
  Real search would need a new TMDB endpoint call, not present in any layer
  yet (would touch `MMLNetworking`, a new use case in `MMLDomain`, and a new
  feature package).
- **Favorite**: same — placeholder only, no persistence layer exists at all
  (no SwiftData/local storage anywhere in this codebase).
- **Pagination**: `HomeViewModel` always fetches page 1, matching the
  Android app today — no infinite scroll / load-more.
- **The three Home sections (Popular/Action/Animation) are fake**: they're
  all built from the *same* popular-movies API response (reversed / sorted
  differently), carried over verbatim from the Android app's own
  `// TODO map other api endpoints` comment (preserved in
  `HomeView.swift`). Wiring real distinct endpoints is Android-and-iOS work,
  not an iOS-only gap.
- **No app icon**, default Xcode launch screen only.
- **No `Localizable.xcstrings`**: all UI strings ("Retry", "Ops... Something
  Went Wrong", "Under construction", tab titles) are hardcoded string
  literals in the SwiftUI views, not extracted for localization. Android's
  own equivalent (`strings.xml`) only has English strings too, so this is a
  minor idiom gap, not a mirror gap — low priority.
- **TMDB key rotation**: during final verification, the real key was briefly
  printed to a background subagent's own tool output (never committed, never
  shown to the user in chat) while debugging the Info.plist wiring. Low risk,
  but the user was told and has not yet decided whether to rotate it.
- ~~Dependabot PR #1 (`actions/checkout` 4→7)~~ — **resolved 2026-11-28**:
  merged master into its branch to pick up the CI fix, CI passed, merged.
- **Android repo's Maestro flows** (`/Users/arthur/projects/MyMovieList/.maestro/`,
  committed locally on `app/kmp-migration`) are still unpushed as of
  2026-11-28 — same pending-decision status as before, nothing changed here.

## Architecture quick-reference

Six local SPM packages under `Packages/`, one app target under `App/`,
`project.yml` (XcodeGen) ties them together. Each package was built and
verified independently before being wired into the next — see commit history
for the exact order (`Core/Domain` → `Networking/Data` → `Theme` → `HomeFeature`
→ App shell → tooling/CI). MVVM + Clean Architecture, mirroring the layering
of the Android `core:*` Gradle modules. No DI framework — `App/AppDependencies.swift`
wires everything by hand. No third-party dependencies anywhere.
