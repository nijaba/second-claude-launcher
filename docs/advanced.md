# Advanced settings

Everything here is optional and uses Terminal. For normal use, see the [README](../README.md).

- [Command line](#command-line): do what the app does, without Xcode
- [Options](#options): a data folder of your choice, no icon, no terminal command
- [Terminal command](#terminal-command): Claude Code with each account
- [Link router](#link-router): send `claude://` links to the right Claude
- [Colored borders](#colored-borders) from the command line
- [windOh](#windoh): a window manager with shortcuts to each Claude
- [For programs](#for-programs): JSON and exit codes

Unofficial: not made or supported by Anthropic.

## Command line

The app runs these scripts, so you can mix both. They need nothing but macOS, Claude in `/Applications`, and git to get
them:

```bash
git clone https://github.com/nijaba/secundoh.git
cd secundoh
```

| To | Run |
| --- | --- |
| Add a second Claude, or update it | `./install.sh Work` |
| List them, with their disk space | `./status.sh --sizes` |
| Open your main Claude, never a second one instead | `./open-main.sh` |
| Update them all, and the link router (after `git pull`) | `./update.sh` |
| Remove one and keep its data | `./uninstall.sh Work` |
| Remove one and delete its data | `./uninstall.sh --delete-data Work` |
| Remind you after Claude updates, or stop | `./reminder.sh on ~/Applications/SecundOh.app`, `./reminder.sh off` |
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

To macOS, all your Claudes are the same app, so a `claude://` link can open in the wrong one. `Claude Link Router` is a
small app that sends each link to one of them. It's off unless you install it:

```bash
./router.sh install
```

| Link | Where it goes |
| --- | --- |
| Any, with one Claude running | That one |
| Any, with none running | Your main Claude |
| A sign-in link, with several running | It asks you, unless you choose otherwise below. Cancel drops the link |
| A link to a Claude Code session | The running Claude that has that session. If none has it, it asks |
| Any other, with several running | The one you used last |

To stop it asking about sign-in links:

```bash
./router.sh sign-in last
```

Use `last` for the one you used last, a name such as `Work` for always that one, `Claude` for your main one, or `ask` to
be asked again. With `last`, don't switch to the other Claude in the middle of a sign-in. If the one you named isn't
running, it asks, or tells you to open it if none is.

To check it, or remove it and give the links back to Claude:

```bash
./router.sh status
```

```bash
./router.sh uninstall
```

**How it behaves**

- It has no window or Dock icon, and starts at login: macOS may say that a background item was added.
- It never logs or shows a link, as links can hold sign-in codes. For sessions, it looks at the names of Claude's
  session files, and never opens them.
- Claude takes the links back each time it starts, so the router checks every 2 seconds. It never takes them from an app
  other than Claude.
- Opening a second Claude from its icon also starts the router, if it's installed.

**Limits**

- Except for sessions, it can't tell which account a link is for.
- Connectors sign in through the browser rather than inside Claude. One was tried, and worked.
- Signing in to the second Claude with the main one open was tried once, and worked. Other sign-in methods may differ.
- Don't install it if your organization turned off Claude's links: it would send them anyway.
- A Claude update could change its links and break this.

## Colored borders

The switch in SecundOh's window does this too. SecundOh must be in an Applications folder, as a small helper inside it
draws the borders.

| To do this | Run this |
| --- | --- |
| Turn them on, now and at each login | `./borders.sh on` |
| Turn them off, and remove the login item | `./borders.sh off` |
| Check them | `./borders.sh status` |

If you use the command line without the app, windOh can mark the windows instead.

## windOh

[windOh](https://github.com/nijaba/windOh) is an optional window manager. It can also mark a second Claude's windows,
and has shortcuts to go to each Claude. If you use its marks, leave SecundOh's borders off, or you will see two. In its
Extras, turn on Second Claude and set:

- **Its data folder:** `.claude-instances/work/`, with the final slash, so that `work2` doesn't match.
- **Label:** a name, such as `Work`.
- **App that starts it:** `Claude Work`. Then ⌃⌥⌘2 opens it when it isn't running.

For more of them, use More Claudes in the same settings (windOh 0.20.0 or later). Tested with windOh 0.19.1 and 0.20.0.

## For programs

`./status.sh --json` gives the state as JSON; add `--sizes` for disk space. Every script ends with a distinct
[exit code](design.md#exit-codes-d36) for each common problem. The options meant for programs are in each script's
`--help`.
