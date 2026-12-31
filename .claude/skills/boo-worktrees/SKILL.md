---
name: boo-worktrees
description: Isolate parallel work in the Boo repo under .claude/worktrees. Branch naming, placement and cleanup.
---

# Boo Worktrees

```sh
git worktree add .claude/worktrees/<type>-<slug> -b <type>/<slug>/aliz main-boo
cd .claude/worktrees/<type>-<slug> && boo/build.sh
```

Each worktree builds on its own (`zig-out`, `.zig-cache`, `macos/build`), so the first build is
slow and uses several GB. Planning files and code change inside the worktree. All worktrees
share one app identity, so do not run two builds of the app at once. Cleanup: `boo-end-fast`.
