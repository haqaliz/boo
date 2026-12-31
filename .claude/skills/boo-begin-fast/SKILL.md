---
name: boo-begin-fast
description: Use when starting work on a Boo terminal feature or fix and you want the fast path to an implementation plan. Triggers on "boo-begin-fast", "bbf", "begin fast".
arguments: "type slug"
---

# Boo Begin (Fast Track)

**isolate → gather → dig → PRD → review → plan → implement (TDD)**

`type` is `feat | fix | task | chore`; `slug` is short and descriptive (e.g. `agent-status`).
There is no tracker: take the item from `ROADMAP.md`, or ask for a one-paragraph brief.

0. **Isolate** with `boo-worktrees`: branch `<type>/<slug>/aliz` off `main-boo`.
1. **Gather** the brief into `docs/planning/_card/issue.md`, with any Warp screenshots described.
2. **Dig**: read `CLAUDE.md` invariants, map the code, check what Ghostty already does
   (`boo +list-actions`, `boo +show-config --default --docs`). Note risks and open questions.
3. **PRD** with `boo-prd` (interview mode), then its critique mode.
4. **Stop.** Show the PRD and gaps; wait for approval.
5. **Plan** with `boo-plan`.
6. **Implement** with `superpowers:test-driven-development`. Pure logic gets a test first;
   UI is checked by the render method in `CLAUDE.md`.

| Mistake | Fix |
|---|---|
| Building what Ghostty already has | Check the actions and config list first |
| Claiming clicks or hover work from a render | Say they were not tried |
| Replacing the installed app over running work | Check its child processes first |
