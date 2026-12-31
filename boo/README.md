# Boo

Our own terminal, started from Ghostty v1.4.0 (branch `main-boo`). Renamed throughout, so
upstream releases no longer merge: port fixes by hand from the `upstream` remote.

- Build: `boo/build.sh` (add `install` to copy to /Applications/Boo.app). Needs Zig 0.17, Xcode, Metal Toolchain.
- Config: `~/Library/Application Support/ca.aliz.boo/config` or `~/.config/boo/config`.
- Added: vertical tabs (View > Vertical Tabs, ⇧⌘L), tab groups, tab configs, view options,
  diff stats and PR badges (need `gh`, or `az` with azure-devops). Code: `macos/Sources/Features/Terminal/Boo/`.
- `boo +ghost` shows the animated ghost in the icon's colors.
- Icon: `swift boo/make-icon.swift` from the repo root.
- Ghostty's authors keep their copyright in `LICENSE`.
