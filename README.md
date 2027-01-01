<p align="center"><img src="boo/logo.png" alt="Boo" width="128"></p>

# Boo

A macOS terminal for running many things at once, especially coding agents.

- Vertical tabs with colored groups; git branch, diff and pull request on each tab
- Working, waiting, done and failed states per tab, with an inbox ([details](boo/agents/))
- Restores tabs, splits and recent output, and offers to resume agents
- ⌘P finds any tab, or text on any tab's screen
- Copy or filter the last command's output; its command stays in sight while you scroll
- Split layouts, worktree tabs, snippets, and tab colors by folder or SSH host

Boo started from [Ghostty](https://github.com/ghostty-org/ghostty) v1.4.0 and keeps its terminal
core. It is an independent project, not affiliated with or endorsed by Ghostty. Ghostty's authors
keep their copyright; see [LICENSE](LICENSE) (MIT).

## Install

Download `Boo.dmg` from [Releases](https://github.com/haqaliz/boo/releases) and drag Boo to
Applications. The build is not signed with an Apple Developer ID, so macOS blocks the first
launch: open System Settings > Privacy & Security and choose "Open Anyway". Needs macOS 13 or
later.

## Build

Needs Zig 0.17, Xcode with the Metal Toolchain, and `gettext`.

```sh
boo/build.sh            # build
boo/build.sh install    # build and copy to /Applications/Boo.app
```

## Configure

| File | For |
|---|---|
| `~/.config/boo/config` | the terminal: theme, font, opacity, keys |
| `~/.config/boo/snippets.json`, `<repo>/.boo/snippets.json` | `[{"name": "Checkout", "command": "git checkout {branch}"}]` |
| `~/.config/boo/profiles.json` | `[{"folder": "~/work/prod", "color": "red"}, {"host": "prod-*", "config": "~/.config/boo/prod.conf"}]` |

Links for scripts (each asks before doing anything): `open "boo://tab?dir=/path"`,
`open boo://config/<name>`, `open boo://group/<name>`.

Sidebar options are under View > Sidebar Settings.

Pull request badges use `gh` and `az`. Boo does not see your shell's variables, so sign in once
with `gh auth login`, and for Azure DevOps `az devops login`. See [ROADMAP.md](ROADMAP.md) for what comes next.
