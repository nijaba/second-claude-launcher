# Advanced settings

Everything here is optional and uses Terminal. For normal use, see the [README](../README.md).

- [Command line](#command-line): do what the app does, without Xcode
- [Options](#options): a data folder of your choice, no icon, no terminal command
- [Terminal command](#terminal-command): Claude Code with each account
- [Link router](#link-router): send `claude://` links to the right Claude
- [Borders and notifications](#borders-and-notifications) from the command line
- [windOh](#windoh): a window manager with shortcuts to each Claude
- [For programs](#for-programs): JSON and exit codes

Unofficial: not made or supported by Anthropic.

## Command line

The app runs these scripts, so you can mix both. They need macOS, Claude in `/Applications`, and git to get them: the
first time, macOS offers to install it, with Apple's command line tools. Or download the ZIP from GitHub's **Code**
button. The link router, borders, shortcuts and notifications also need the app, as SecundOh does that work itself, hidden.

```bash
git clone https://github.com/nijaba/secundoh.git
cd secundoh
```

| To | Run |
| --- | --- |
| Add a second Claude, or update it | `./install.sh Work` |
| List them, with their disk space | `./status.sh --sizes` |
| Open your main Claude, never a second one instead | `./open-main.sh` |
| Update them all (after `git pull`) | `./update.sh` |
| Remove one and keep its data | `./uninstall.sh Work` |
| Remove one and delete its data | `./uninstall.sh --delete-data Work` |
| Draw an icon to a file, to try it | `./preview.sh --badge W --color '#7A3E9D' ~/Desktop/icon.png` |

Each has `--help`. Good to know:

- `install.sh` makes `~/Applications/Claude Work.app`, with its data in `~/.claude-instances/work/`: `desktop/` for the
  app, `code/` for the Code tab's settings. It never replaces an app it didn't make.
- `uninstall.sh` refuses while that Claude runs. With `--delete-data`, you type the name to confirm. It deletes only
  what it made, and never a folder that already had files when you chose it. Close any `claude-work` session in
  Terminal first, as it can't check for those.
- When an icon changes, the Dock restarts, which takes a second.
- Keep the pictures `preview.sh` draws to yourself, as they contain Claude's icon.

## Options

For `install.sh`. When you run it again, options you leave out keep their earlier value.

| Option | Usual value | What it does |
| --- | --- | --- |
| `--badge TEXT` | `C2` | Badge text, 1 to 3 letters or digits |
| `--color #RRGGBB` | `#009E94` | Badge color. Put it in quotes: `'#7A3E9D'` |
| `--base claude`, `--base orange` | `claude` | The icon under the badge: Claude's as macOS shows it now, or the one in Claude's own file, white on orange |
| `--picture FILE` | | A picture of yours under the badge instead, cropped to a square. The app keeps a copy |
| `--data FOLDER` | `~/.claude-instances/<name>` | Its data folder, inside your home folder. If it already has files, you confirm, and uninstall then never deletes it |
| `--no-icon`, `--icon` | with icon | Use the generic app icon, or the badged one again |
| `--no-command`, `--command` | with command | Make no terminal command, or make it again |
| `--copy-setup` | | Copy your main Claude's `CLAUDE.md`, rules, skills, agents, commands and output styles for the Code tab, once. What is there already stays |
| `--no-dock-restart` | | Don't restart the Dock when an icon changes |

If you installed with `--data`, give `uninstall.sh --delete-data` the same `--data FOLDER`.

## Terminal command

Each second Claude also gets a command, such as `claude-work`, that runs
[Claude Code](https://code.claude.com/docs) with that account:

```bash
claude-work
```

- You need Claude Code installed. Sign in the first time, as it doesn't use the app's sign-in.
- It shares its settings with that Claude's Code tab. The plain `claude` command keeps your main account.
- If the command isn't found, add `export PATH="$HOME/.local/bin:$PATH"` to `~/.zshrc`, then open a new Terminal window.
- In a terminal inside Claude Work, plain `claude` also means that account. For your main account, use the
  Terminal app.
- Keys set in your shell, such as `ANTHROPIC_API_KEY`, come before the signed-in account.
- If you already have a command with that name, yours is kept and none is made.

## Link router

To macOS, all your Claudes are the same app, so a `claude://` link can open in the wrong one. SecundOh can send each
link to one of them. Turn on **Send links to the right Claude** in its window, or run:

```bash
./router.sh install
```

Until version 0.5.0, a separate app did this, `Claude Link Router`. The same command, `./update.sh` or **Move Into
SecundOh** in the window replaces it and keeps your setting.

| Link | Where it goes |
| --- | --- |
| Any, with one Claude running | That one |
| Any, with none running | Your main Claude |
| A sign-in link, with several running | It asks you, unless you choose otherwise below. Cancel drops the link |
| A link to a Claude Code session | The running Claude that has that session. If none has it, it asks |
| Any other, with several running | The one you used last |

To stop it asking about sign-in links, choose in the window, or run:

```bash
./router.sh sign-in last
```

Use `last` for the one you used last, a name such as `Work` for always that one, `Claude` for your main one, or `ask` to
be asked again. With `last`, don't switch to the other Claude in the middle of a sign-in. If the one you named isn't
running, it asks, or tells you to open it if none is.

To check it, or turn it off and give the links back to Claude:

```bash
./router.sh status
```

```bash
./router.sh uninstall
```

**How it behaves**

- It never logs or shows a link, as links can hold sign-in codes. For sessions, it looks at the names of Claude's
  session files, and never opens them.
- Claude takes the links back each time it starts, so SecundOh checks every 2 seconds. It never takes them from an app
  other than Claude.
- Opening a second Claude from its icon also starts SecundOh, hidden, if it had stopped.

**Limits**

- Except for sessions, it can't tell which account a link is for.
- Connectors sign in through the browser rather than inside Claude. One was tried, and worked.
- Signing in to a new Claude with others open was tried once with Google and once with an email link, and both worked.
  With Google, no link was sent on and nothing was asked. Other sign-in methods may differ.
- Don't turn it on if your organization turned off Claude's links: it would send them anyway.
- A Claude update could change its links and break this.

## Borders, shortcuts and notifications

The switches in SecundOh's settings do this too. SecundOh must be in an Applications folder.

| To | Run |
| --- | --- |
| Turn the colored borders on or off, or check them | `./borders.sh on`, `./borders.sh off`, `./borders.sh status` |
| Turn the shortcuts on or off | `./shortcuts.sh on`, `./shortcuts.sh off` |
| Turn the notifications on or off | `./reminder.sh on`, `./reminder.sh off` |

Allow the notifications first: the switch in the settings asks macOS for that, the command can't.

The borders, shortcuts, notifications and link router share one login item, in
`~/Library/LaunchAgents/local.second-claude-launcher.secundoh-background.plist`. It goes when all four are off.

If you use the command line without the app, windOh can mark the windows and give you shortcuts instead.

## windOh

[windOh](https://github.com/nijaba/windOh) is an optional window manager. It can also mark a second Claude's windows,
and has shortcuts to go to each Claude. SecundOh does both too, so use one or the other: with both, you see two borders,
and both answer a shortcut. In its
Extras, turn on Second Claude and set:

- **Its data folder:** `.claude-instances/work/`, with the final slash, so that `work2` doesn't match.
- **Label:** a name, such as `Work`.
- **App that starts it:** `Claude Work`. Then ⌃⌥⌘2 opens it when it isn't running.

For more of them, use More Claudes in the same settings (windOh 0.20.0 or later). Tested with windOh 0.19.1 and 0.20.0.

## For programs

`./status.sh --json` gives the state as JSON; add `--sizes` for disk space. Every script ends with a distinct
[exit code](design.md#exit-codes-d36) for each common problem. The options meant for programs are in each script's
`--help`.
