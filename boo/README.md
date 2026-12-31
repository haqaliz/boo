# Boo

Our fork of Ghostty (base: v1.4.0, branch `main-boo`, remote `upstream`).

- Build: `boo/build.sh` (add `install` to copy to /Applications/Boo.app). Needs Zig 0.17, Xcode, Metal Toolchain.
- Added: vertical tabs (View > Vertical Tabs, ⇧⌘L) in `macos/Sources/Features/Terminal/Boo/`.
- Added: tab groups (right-click a tab; drag to move), double-click to rename, tab configs and reopen closed tab (right-click empty sidebar).
- Added: view options button (panes/tabs, density, title, metadata, hover details).
- Added: diff stats and PR badges in expanded rows (needs `gh` for GitHub, `az` with azure-devops for Azure DevOps).
- Changed: name, icon, bundle id `ca.aliz.boo`, Ghostty auto-updater off.
- Shares Ghostty's config file.
- Upgrade: `git fetch upstream --tags && git merge vX.Y.Z`, then `boo/build.sh`.
- Icon: `swift boo/make-icon.swift` from the repo root.
