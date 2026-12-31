---
name: boo-prd
description: Write or critique a PRD for a Boo terminal feature. Interview mode from a brief, critique mode on an existing PRD. Triggers on "boo-prd", "critique prd".
---

# Boo PRD

Output: `docs/planning/{slug}/prd.md`.

## Interview mode

1. The ask in one sentence; confirm the slug.
2. What the user sees and does, including keyboard access.
3. Where the data comes from (surface state, OSC sequences, shell integration, a CLI), how
   often, and what shows when it is missing.
4. Fit with the `CLAUDE.md` invariants; flag any deviation.
5. **Side effects & blast radius**: tab order, window restoration, splits, horizontal mode,
   quick terminal, fullscreen, AppleScript.
6. Non-goals.
7. Open questions: ask only what the code cannot answer, as options.

## Critique mode

Mark each gap red (breaks an invariant, no real data source, runs untrusted repo code) or
amber (unclear default, empty state or failure behavior), with a concrete fix.
