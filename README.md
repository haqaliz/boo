<p align="center"><img src="boo/logo.png" alt="Boo" width="128"></p>

# Boo

A macOS terminal for running many things at once: vertical tabs with colored groups, saved tab
setups, and git branch, diff and pull request details in the sidebar.

Boo started from [Ghostty](https://github.com/ghostty-org/ghostty) v1.4.0 and keeps its terminal
core. It is an independent project, not affiliated with or endorsed by Ghostty. Ghostty's authors
keep their copyright; see [LICENSE](LICENSE) (MIT).

There are no releases or signed builds yet: build it from source.

## Build

Needs Zig 0.17, Xcode with the Metal Toolchain, and `gettext`.

```sh
boo/build.sh            # build
boo/build.sh install    # build and copy to /Applications/Boo.app
```

Config lives at `~/.config/boo/config`. See [ROADMAP.md](ROADMAP.md) for what comes next.
