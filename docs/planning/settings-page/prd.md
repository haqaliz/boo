# Settings page

## Why

Settings are a text file today. The page should let them be seen and changed in Boo, laid out
like Warp's.

## Decided

- ⌘, opens a **Settings tab**: a sidebar row that can be switched to, grouped, dragged, closed.
- **Sections** with proper controls for the common options, plus a searchable **All settings**
  page with every option and its help text.
- A change **applies at once**: that line is written to the existing config file and reloaded.
- **Open settings file** stays.

## Layout

A search box and section list on the left, the section on the right.

| Section | Holds |
|---|---|
| Appearance | Theme, light/dark follow, background opacity and blur, app icon |
| Text | Font family and size, cursor style, colour and blink |
| Window | Padding, starting size, restore on launch, title bar style |
| Tabs & sidebar | Vertical tabs, view options, where new tabs open, restore scrollback |
| Terminal | Shell integration, scrollback size, copy on select, clipboard access, mouse |
| Notifications | Desktop notifications, bell |
| Keyboard | Shortcuts: list, search, change |
| All settings | Every option (211 today), help text, current and default value |
| About | Version, links |

Account, billing, teams, cloud and AI pages are left out: Boo has none of those things.

## How

- **Tab:** an ordinary tab whose terminal runs an idle command, with the page drawn over it.
- **Option list:** read at run time from `boo +show-config --default --docs`, so it stays
  current. A true/false default gets a switch; anything else a text field.
- **Saving:** replace the option's line in the config file, or append it. Comments and order are
  kept. Resetting removes the line. Repeatable options (`keybind`, `palette`, `font-family`)
  edit one entry, never the whole set.
- **Bad values:** checked with Boo's config validation before they are kept. A rejected value
  is shown with the reason and the file is left as it was.

## Side effects and blast radius

| Touches | Handling |
|---|---|
| The user's config file | Write atomically, follow a symlink, keep permissions; tests for comments, repeats and unknown lines |
| Close and quit confirmation | The idle command must not ask "a process is running" |
| Session restore, scrollback save | The Settings tab is not saved or restored |
| Splits, command blocks, agent badges, tab configs | Off or skipped for the Settings tab |
| Keyboard focus | Typing goes to the page, not the hidden terminal |
| Settings in more than one file (`config-file`, themes, profiles) | Only the main file is written; the page says when a value is overridden elsewhere |
| Options that need a restart | Labelled from their help text |

## Not in this

Settings sync, theme editor, importing Warp settings.

## Order

1. Config file writing, with tests.
2. The tab itself.
3. All settings page (makes everything reachable early).
4. Section pages.
5. Keyboard shortcuts page.
