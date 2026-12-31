---
name: boo-plan
description: Turn an approved Boo PRD into a phased implementation plan. Triggers on "boo plan", "implementation plan".
---

# Boo Plan

Output: `docs/planning/{slug}/plan_YYYYMMDD.md`. For each phase give a goal, files touched,
steps, verification and dependencies.

- Model and pure logic first (with tests), then view, then settings.
- Every phase ends with a building app and passing tests.
- Core (Zig) changes get `zig build test -Dtest-filter=...`; app changes get the Xcode tests.
- Say how old saved state still loads (`TerminalRestorableState`, `BooGroups`, `BooTabConfigs`).
