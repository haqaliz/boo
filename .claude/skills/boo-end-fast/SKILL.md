---
name: boo-end-fast
description: Use when a Boo change is ready to land locally and be cleaned up, without a report. Triggers on "boo-end-fast", "bef", "end fast".
arguments: "type slug"
---

# Boo End (Fast Track)

Boo has no remote of its own, so landing is a local merge into `main-boo`. Never push to
`upstream`.

1. **Check**: worktree clean; `zig build test` (if core changed) and Xcode tests pass.
2. **Ask** before merging, then from the primary checkout:
   `git switch main-boo && git merge --no-ff <type>/<slug>/aliz`
3. **Clean**: `git worktree remove .claude/worktrees/<type>-<slug> && git branch -d <branch>`.
   Stop on any refusal; no `--force` or `-D` without the user's say.
4. **Record**: tick `ROADMAP.md`; update `boo/README.md` and `CLAUDE.md` if behavior changed.
5. **Install**: `boo/build.sh install`, after checking the running Boo has only idle shells.
