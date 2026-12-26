# Design: second-claude-launcher

Design approved by the owner on 2026-12-26.

## What it is

A small set of zsh scripts that makes a macOS app, `~/Applications/Claude <Name>.app`. Opening it runs a second
copy of the Claude desktop app with its own account, its own data, and its own Dock icon. It doesn't copy, edit or
re-sign `Claude.app`.

It is unofficial: not made or supported by Anthropic.

## Decisions

| ID | Decision | Who, when |
| --- | --- | --- |
| D1 | The app's program is a zsh script that `exec`s `/Applications/Claude.app/Contents/MacOS/Claude --user-data-dir=<desktop>`, with `CLAUDE_CONFIG_DIR=<code>`. The running Claude then belongs to the launcher's Dock icon. Idea credited to liyezhou/claude-desktop-two-accounts-mac (link only: no licence found there, so nothing is copied). | Owner, brief 2026-12-26 |
| D2 | Before starting, the launcher looks for a running Claude with exactly that `--user-data-dir`. If there is one, it sends it a reopen event and brings it forward, and starts nothing. Claude doesn't stop two copies from sharing a data folder. | Owner, brief |
| D3 | Only zsh and tools that ship with macOS. No Homebrew, no other runtime dependency. | Proposed |
| D4 | The icon is made on the user's Mac at install time from the installed Claude's icon plus a badge. Claude's icon is never committed. | Owner, brief |
| D5 | Installed data is never touched by install or uninstall. Deleting it needs `--delete-data` and typing the name. | Owner, brief |
| D6 | MIT licence, like windOh. | Owner, 2026-12-26 |
| D7 | Commits use the GitHub no-reply address of the repo's handle; the handle is the one approved personal detail (links, LICENSE). | Owner, 2026-12-26 |

## Commands

```
./install.sh [options] <Name>
./uninstall.sh [--delete-data] <Name>
```

### Name

- 1 to 30 characters: letters, digits, spaces and `-`. It must start and end with a letter or digit, with no two spaces
  in a row. Refused: empty, quotes, slashes, `.`, control characters, anything else. Refused names print why.
- `Name` gives the app name `Claude <Name>` and the **slug**: lowercase, spaces turned into `-`. `Work` → `work`,
  `Big Work` → `big-work`.
- Two names with the same slug (`Work` and `work`) are the same instance: the second install updates the first's app
  only if it has the same name; otherwise it is refused, as the app would be a different file name on the same data.

### What install makes

```
~/Applications/Claude <Name>.app/Contents/
  Info.plist           CFBundleIdentifier local.second-claude-launcher.<slug>, name, icon, marker keys
  MacOS/claude-<slug>  the launcher (from launcher.zsh, with its settings filled in)
  Resources/AppIcon.icns   unless --no-icon
```

Data folders, created by the installer if missing, each with a small marker file `.second-claude-launcher`:

- desktop app data: `~/.claude-instances/<slug>` (or `--data DIR`)
- Code tab settings (`CLAUDE_CONFIG_DIR`): the same path with `-code` appended

The bundle ID contains no user or company name, only the slug the user chose.

### Install options

| Option | Default | Meaning |
| --- | --- | --- |
| `--badge TEXT` | `C2` | Badge text, 1 to 3 letters or digits |
| `--color HEX` | `#009E94` (teal, windOh's default) | Badge color, `#RRGGBB` |
| `--data DIR` | `~/.claude-instances/<slug>` | Desktop data folder; must be an absolute path inside the home folder, not the home folder itself, without quotes or newlines. The Code folder is `DIR-code`. |
| `--no-icon` | | Don't make an icon: the app shows the generic app icon |
| `--no-dock-restart` | | Don't restart the Dock after changing an existing app's icon |
| `-h`, `--help` | | Usage |

### Safety rules for install

- **Only its own apps.** If `Claude <Name>.app` exists and its `Info.plist` lacks the marker key
  `SecondClaudeLauncher`, install refuses and changes nothing.
- **Run again = update.** It rewrites the app's launcher, plist and icon, and keeps the data folders and their
  contents. If `--data` is left out on a reinstall, the folder recorded in the app is kept; changing it needs `--data`
  and prints both folders.
- If that copy is running, install still updates the files and says to quit and reopen it for the change to apply.
- `Claude.app` missing from `/Applications`: install refuses (the launcher would fail anyway).
- Writes go to a temporary folder next to the app and are moved into place at the end, so a failed install leaves the
  old app working.
- Icon: drawn with JavaScript for Automation (AppKit) at 1024 px, turned into `.icns` with `sips` and `iconutil`, then
  the app is re-registered with `lsregister`. The Dock is restarted only when an existing app's icon changed, and the
  installer says so before doing it; `--no-dock-restart` skips it and says the icon updates after the next login.

### The launcher at run time

1. Make the data folders if missing (with the marker file); on failure show an alert (via `osascript`) and stop.
2. List processes with `ps`; keep those whose program path ends in `/Contents/MacOS/Claude` (the app, not its helpers);
   pick the one whose command line contains `--user-data-dir=<desktop>` followed by a space or the end. So `work`
   doesn't match `work2`, and the main Claude (no `--user-data-dir`) is never matched.
3. Found: send it a reopen (`aevt/rapp`) event and activate it; exit. On failure, an alert says to click its Dock icon.
4. Not found: if `Claude.app` is missing, an alert says so. Otherwise `exec` Claude as in D1.

Tool paths (`/bin/ps`, `/usr/bin/osascript`, Claude's path) are settings at the top of the generated launcher, filled
in by install. Tests install with stand-ins via an environment variable read **only by install.sh**
(`SCL_TEST_TOOLS=<dir>`); a real install never has it, so the shipped launcher reads no environment overrides.

### Uninstall

- Refuses if the app lacks the marker, or if that copy is running (quit it first).
- Removes the app and re-registers nothing else. Prints where the data is kept.
- `--delete-data`: before removing anything, lists the two folders and their sizes and asks the user to type the name.
  Any other answer removes nothing. It deletes a folder only if it contains the marker file. Without a terminal it
  refuses and removes nothing.

## Limits (for the README)

- Unofficial; Claude may change in a way that breaks it.
- After a Claude update, quit the second copy and reopen it from its icon, or it can lose its icon and its separate
  Code folder.
- Sign in with the other copy closed: `claude://` links can go to the wrong copy.
- Not a sandbox: both copies run as the same macOS user and can read each other's files.
- An Automator app can't do this: its script runs as a separate process, so Claude gets its own Dock icon.
- windOh's Second Claude extra matches part of the command line, so it can't tell `work` from `work2`: pick names
  where neither starts with the other.

## Not in scope

Copying or patching Claude.app, sharing a single sign-in, Windows or Linux, more than one main Claude location.
