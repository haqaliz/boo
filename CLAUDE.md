# Boo

Our own open-source terminal for running many coding agents, started from Ghostty v1.4.0 and renamed throughout. Zig core, Swift app.
Build and test commands for the core are in @AGENTS.md; product plan in `ROADMAP.md`.

## Commands

```sh
boo/build.sh                 # core (ReleaseFast) + app
boo/build.sh install         # also copies to /Applications/Boo.app
zig build test               # core tests (slow; use -Dtest-filter=<name>)
xcodebuild -project macos/Boo.xcodeproj -scheme Boo -configuration Debug \
  SYMROOT="$PWD/macos/build" -skip-testing BooUITests test   # app tests
```

Run `zig build` before the app tests: the app copies its resources from `zig-out/`.

## Where our code is

| Area | Path |
|---|---|
| Sidebar, groups, view options, PR/diff badges | `macos/Sources/Features/Terminal/Boo/` |
| Hooks into the app | `TerminalController.swift`, `Window Styles/TerminalWindow.swift`, `AppDelegate.swift` |
| Tests for our code | `macos/Tests/BooTabsTests.swift` |
| `+woo` animation | `src/cli/woo.zig` |
| Build script, icon | `boo/` |

## Invariants

- Tabs are native macOS window tabs. The sidebar only draws and reorders them.
- Grouped tabs stay next to each other in the real tab order, so ⌘1–9 match the sidebar.
- State shared between sidebars lives in `BooStore`: every tab is its own window with its own view.
- The sidebar never blocks on a process or the network (see `RepoStatus.swift`).
- Commands run automatically in a tab's folder must not let that repository run its own programs.
- Ghostty's auto-updater stays off. `LICENSE` and its copyright line stay as they are.
- Upstream no longer merges. Port fixes by hand from the `upstream` remote; never push to it.

## Checking the UI

There is no Screen Recording permission here. Add a temporary hook that renders `contentView`
with `cacheDisplay(in:)` to a PNG, run the **Debug** build (separate defaults, so real groups
are safe) with `--window-save-state=never`, then remove the hook. A still render cannot prove
clicks, hover or drag: say which of those were not tried.

Boo may be in use: before replacing `/Applications/Boo.app`, check it has only idle shells.

## Workflow

`boo-next` → `boo-begin-fast` (or `boo-begin`) → `boo-prd` → `boo-plan` → TDD → `boo-end-fast`
(or `boo-end`). Branches are `<type>/<slug>/aliz` off `main-boo`; `origin` is github.com/haqaliz/boo (public). Every `ROADMAP.md` milestone ends with a tagged GitHub release. Releases are unsigned `.dmg` files until M5 adds signing and updates.
