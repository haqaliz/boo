# Boo Roadmap

Boo is a public, open-source macOS terminal for running many coding agents at once: see them,
steer them and let them work together, in real terminals, with no account and no cloud.

## Decisions (2027-01-01)

| Topic | Decision |
|---|---|
| Audience | Public, open source |
| Edge | Agent orchestration first, then project workspaces, then remote and durable work |
| Agent UI | Agents keep their own terminal UI; Boo adds a control panel. No chat GUI for now |
| Agent to agent | Boo is the hub (local command line and MCP server) |
| Permissions | Reading and messaging are free; starting an agent or typing into a shell asks you |
| First agents | Claude Code, OpenCode, Codex |
| AI | Boo calls no models. An "orchestrator" is one of your own agent sessions using the hub |
| Privacy | Nothing leaves the machine automatically. No accounts, no cloud or relay servers |
| Releases | Every milestone ends with a tagged GitHub release |
| Signing | Developer ID ($99 a year) when going public (M5); unsigned until then |
| Platforms | macOS. Linux after macOS 1.0; keep the hub portable meanwhile |
| Engine | Keep porting Ghostty's security and crash fixes; keep our changes out of the core |
| Name | Boo, although coder/boo shares it |

## Already built

Vertical tabs with groups and colors, agent status and notifications, restore with scrollback,
switcher and cross-tab search, command blocks, tab configs, worktree tabs, snippets, profiles,
`boo://` links, and (0.2.0) a settings page. From Ghostty: splits, command palette, quick
terminal, shell integration, search, secure input, AppleScript.

Each milestone below starts with its own PRD (`boo-prd`) and plan (`boo-plan`) in a new session.

## M0: Release 0.2.0 (hand tests left; M1 next)

- [x] Merge `feat/settings-page/aliz` into `main-boo`, push, CI green
- [ ] Try by hand: settings page, theme and icon, notifications (other tab, other app, long
      command, click to jump), tab drag and drop, hover, rename, groups after restart, a real
      agent session, PR badge on Azure DevOps (`az devops login` first)
- [x] Publish v0.2.0 (unsigned `.dmg`), with notes on allowing notifications in System Settings

## M1: Agent hub (0.3)

Agents can see and talk to each other through Boo.

- [ ] Local server in the app (Unix socket) with a `boo agents` command and an MCP server:
      list, read output, send, start, wait
- [ ] Claude Code, OpenCode and Codex appear with status; setup is one click or command
- [ ] Permission rules as decided above; a visible log of every message; pause all
- [ ] Safety: only local panes with a per-pane token may connect; message text is untrusted;
      no agent can approve another's prompt; rate and loop limits
- [ ] Protocol written so that it can later move into a background server (M7)

## M2: Agent panel (0.4)

- [ ] A tab, like Settings: every agent with status, folder, branch and last message
- [ ] Reply, jump to, stop, and answer permission prompts where the agent allows it
- [ ] Message timeline between agents
- [ ] Start an orchestrator: one of your agents, given the hub tools

## M3: Parallel work (0.5)

- [ ] Worktree per agent, so parallel agents never edit the same files; clean up when done
- [ ] Diff review panel per agent, with line comments sent back to it

## M4: Project workspaces (0.6)

- [ ] Open a project and get its tabs, splits (with sizes), commands, agents and worktrees
- [ ] A shareable file in the repository; nothing in it runs without your confirmation

## M5: Public 1.0

- [ ] Developer ID signing and notarization
- [ ] Signed auto-update from our own feed
- [ ] Local crash reports and an issue template that asks for them
- [ ] Documentation (Help menu opens ours, not Ghostty's), security and contributing notes
- [ ] First-run setup: agents, notifications, shell integration

## M6: Browser and usage (1.1)

- [ ] Browser pane that agents can read and drive
- [ ] Usage and cost per agent, where the agent reports it

## M7: Durable and remote (1.2)

- [ ] Background session server: agents survive quitting, crashes and updates
- [ ] SSH sessions that survive sleep and network loss; remote agents appear in the hub

## M8: Linux (2.0)

- [ ] Sidebar, hub and panel in the GTK app

## Ongoing

- Upstream watch. Last done 2026-12-31: published advisories covered and crash fixes ported,
  except `983d59618` (cloneRow) and `cc975a401` (resize), which sit on unreleased engine
  commits; take them with Ghostty's next release.

## Later ideas

Chat view for agents, shared task board, phone companion over your own network, SFTP drag and drop.

## Sources

Surveyed 2026-12-31: [Warp docs](https://docs.warp.dev/), [cmux changelog](https://cmux.com/docs/changelog),
[Wave release notes](https://docs.waveterm.dev/releasenotes), [kitty](https://sw.kovidgoyal.net/kitty/overview/),
[iTerm2](https://iterm2.com/features.html), [WezTerm](https://wezterm.org/features.html).
Surveyed 2027-01-01: [T3 Code](https://github.com/pingdotgg/t3code), [cmux agents](https://cmux.com/next/docs/agents),
[Claude Code cross-session messaging](https://code.claude.com/docs/en/cross-session-messaging).
Re-check a feature there before writing its PRD; parts of some pages were only skimmed.
