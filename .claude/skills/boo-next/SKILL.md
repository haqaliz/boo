---
name: boo-next
description: Use when deciding what to build next in Boo. Picks one item from ROADMAP.md and docs/planning, not invented. Triggers on "boo-next", "bn", "what's next".
---

# Boo Next

Read `ROADMAP.md`, `docs/planning/*/` (in flight and deferred), and `git log`. Recommend only;
do not create a worktree.

Rank: (1) finishes or fixes something shipped, (2) helps running several coding agents at once,
(3) uses what the core already provides, (4) has a clear first slice, (5) is testable.
Never re-recommend shipped work, or deferred work whose blocker still stands.

Output: the pick and slug; 2–3 reasons each citing a file; one or two alternates; the nearest
risk; a ready `bbf <type> <slug>` line with a short brief.
