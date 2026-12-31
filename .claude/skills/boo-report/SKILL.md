---
name: boo-report
description: Write a short non-technical completion note for Boo work into Projects Brain. Triggers on "boo-report", "br".
allowed-tools: Read, Grep, Glob, Bash, Write
arguments: "type slug"
---

# Boo Completion Note

Write `~/Documents/Projects Brain/at/boo/Cards/boo-<type>-<slug>-<YYYYMMDD>/<same>.md`
(quote the path; `mkdir -p` first) with frontmatter (`project: boo`, `kind: completion`,
`date`, `tags`) and `Part of [[boo]]`.

One plain paragraph on what you can now do, one line on how to try it, what was not verified.
Under 15 lines; no commit hashes or internal terms.
