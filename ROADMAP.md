# Boo Roadmap

Boo aims to be the terminal for running many things at once, especially coding agents, with
Warp's sidebar and Ghostty's speed, and no account or cloud.

Already inherited, so not listed below: splits, command palette, quick terminal, shell
integration with jump-to-prompt, in-terminal search, undo close, secure input, AppleScript.

## M0: Settle what is built (next)

- [x] Vertical tabs, groups, colors, tab configs, view options, badges
- [x] Full rename, gradient `+ghost`
- [ ] Try by hand: hover ⋮/✕, double-click rename, drag and drop, pane rows, tooltips
- [x] PR badge proved against a real open PR on GitHub
- [ ] Prove the PR badge on Azure DevOps: the app does not see shell variables such as
      `AZURE_DEVOPS_EXT_PAT`, so run `az devops login` first. Not yet seen working in the app
- [ ] Restart check: groups and names come back
- [x] Commit the rename; public repo at github.com/haqaliz/boo, CI for the core library
- [x] CI for the app tests
- [ ] Upstream watch (ongoing). Last done 2026-12-31: all published advisories covered and crash
      fixes ported, except `983d59618` (cloneRow) and `cc975a401` (resize): they sit on about 140
      unreleased engine commits, so take them with Ghostty's next release

## M1: Agent awareness

The reason to leave Warp should not be losing this.

- [x] Tab status from programs: working, waiting, done, failed (OSC 9/777 first, then a small
      hook for Claude Code, see `boo/agents/`). Sidebar icon plus a group roll-up
- [x] Unread ring on the pane and row; a shortcut to jump to the latest one
- [x] Notification list with All / Unread / Errors
- [x] macOS notification when an unfocused tab finishes or waits

- [ ] Hand-test with a real agent session
- [x] Native status reporting (OSC 7501): Claude Code and OpenCode need no hooks
- [x] Inbox in the title bar, laid out like Warp's

## M2: Survive restarts

- [x] Restore groups, splits, folders and names, whatever the macOS setting says
- [x] Keep recent scrollback per pane (local, plain text, deleted once restored; off switch)
- [x] Offer to resume Claude Code and OpenCode in restored tabs (typed, not run)
- [x] Longer, visible "reopen closed tab" history
- [x] Scrollback survives a crash too (saved every 30 seconds)
- [x] Resume the exact Claude Code conversation (OpenCode still resumes the latest)

## M3: Find and drive

- [x] Switcher (⌘P): find any pane by title, folder, branch or status
- [x] Search output across all tabs, in the same switcher
- [x] `boo://` links to open a folder, config or group, after confirming (`open boo://…` from scripts)
- [x] Type into all panes of a tab (View menu; red border while on; keys only, not paste)

## M4: Command blocks, lightly

Built on the shell integration marks, without replacing the shell's editor.

- [x] Copy (⌥⌘C) or select (⌥⌘A) the last command's output
- [x] A failed command shows its exit code and duration on its tab
- [x] Sticky header for the command whose output is on screen
- [x] Filter the lines of the last output (⌥⌘L)
- [x] Pick any earlier command (⌥⌘P), and a red mark beside failed ones

## M5: Workspaces

- [x] Tab configs keep split layouts, with a command per pane (split sizes are not kept)
- [x] New Worktree Tab: branch name in, worktree and tab out
- [x] Snippets with `{parameters}` in the command palette, from `~/.config/boo/snippets.json`
      and a repository's `.boo/snippets.json`; typed, never run
- [x] Tab color by folder or SSH host, from `~/.config/boo/profiles.json`
- [x] Drag a group's header onto another to reorder
- [x] Profiles that change theme or font, through a config file per rule

## M6: Ship it

- [x] Public name: Boo (coder/boo, a terminal multiplexer, shares it)
- [x] Settings window for the sidebar and view options
- [ ] Developer ID signing, notarization, our own update feed (on hold: no releases for now)
- [x] Own README and Linux icons; release and packaging files removed
- [x] Alternate icons and `HACKING.md` are our own
- [x] First release: v0.1.0, unsigned

## Ideas to revisit

Scriptable browser pane, SFTP drag and drop, durable SSH sessions, phone companion.

## Not doing

Accounts, cloud sync, block sharing links, a built-in AI agent.

## Sources

Surveyed 2026-12-31: [Warp docs](https://docs.warp.dev/), [cmux changelog](https://cmux.com/docs/changelog),
[Wave release notes](https://docs.waveterm.dev/releasenotes), [kitty](https://sw.kovidgoyal.net/kitty/overview/),
[iTerm2](https://iterm2.com/features.html), [WezTerm](https://wezterm.org/features.html).
Re-check a feature there before writing its PRD; parts of some pages were only skimmed.
