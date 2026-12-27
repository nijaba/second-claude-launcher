# Secundau

A second Claude on your Mac, for your other account. Secundau makes a small Mac app, such as `Claude Work`, that runs a
second copy of the Claude desktop app with its own account, its own data and its own Dock icon. Your usual Claude keeps
running as it is, and `Claude.app` is never copied or changed.

**Unofficial:** not made or supported by Anthropic.

The name comes from the Latin for "second". The repository, and some files it makes, keep the earlier name,
`second-claude-launcher`.

## Requirements

- macOS. Tested on macOS 27.3 with Claude 20.3155.1.
- Claude installed in `/Applications/Claude.app`.
- git, to clone this repository. The first time you use it, macOS may offer to install Apple's command line tools.
- Nothing else: the scripts use zsh and tools that come with macOS.

## Install

```bash
git clone https://github.com/nijaba/second-claude-launcher.git
cd second-claude-launcher
./install.sh Work
```

- The app goes in `~/Applications/Claude Work.app`. Its icon is Claude's with a "C2" badge, made on your Mac.
- Its data goes in `~/.claude-instances/work/`: `desktop/` for the app, `code/` for the Code tab's settings.
- The name is 1 to 30 letters and digits.

Open it from `~/Applications`. While it runs it has its own Dock icon.

To keep it in the Dock: in Finder, press Cmd+Shift+G, enter `~/Applications`, and drag "Claude Work" to the Dock.
Don't use Options > Keep in Dock on the running copy: it has Claude.app's bundle ID, so that may pin the regular Claude.

Clicking its icon while it runs brings its window forward, also after you closed the window. When opened from its
icon, it never starts a second copy on the same data.

## First sign-in

1. Quit your other Claude first: sign-in links (`claude://`) can open in the wrong copy.
2. Open `Claude Work` and sign in with the other account.
3. Check the email in the account menu, then reopen your other Claude.

## Options

| Option | Default | What it does |
| --- | --- | --- |
| `--badge TEXT` | `C2` | Badge text, 1 to 3 letters or digits |
| `--color #RRGGBB` | `#009E94` | Badge color |
| `--data FOLDER` | `~/.claude-instances/<name>` | Its data folder, inside your home folder. A folder that already has files must be confirmed, and is then never deleted by uninstall |
| `--no-icon` / `--icon` | icon on | Use the generic app icon, or the badged icon again |
| `--no-command` / `--command` | command on | Make no terminal command, or make it again |
| `--no-dock-restart` | | When an update changes the icon, don't restart the Dock to show it |

Run `./install.sh --help` for details. To see an icon before you choose, draw it to a file:

```bash
./preview.sh --badge W --color '#7A3E9D' ~/Desktop/icon.png
```

## Terminal command

Install also makes `~/.local/bin/claude-work`, which runs [Claude Code](https://code.claude.com/docs) with the second
account:

```bash
claude-work
```

- You need Claude Code installed. Sign in the first time: it doesn't use the app's sign-in.
- It uses the same settings as Claude Work's Code tab, in `~/.claude-instances/work/code/`. The plain `claude` command
  keeps your main account.
- If the command isn't found, add `export PATH="$HOME/.local/bin:$PATH"` to `~/.zshrc`, then open a new Terminal window.
- In a terminal opened inside Claude Work, plain `claude` also means the second account, because that app sets the folder
  for everything it starts. To sign in to your main account, use the Terminal app.
- Keys set in your shell, such as `ANTHROPIC_API_KEY`, come before the signed-in account.
- Install never replaces a command that isn't its own. If you have one with that name, it says so and makes none.

## Link router (optional)

macOS sees both copies as the same app, so a `claude://` link can open in the wrong one. `Claude Link Router` is a small
app, off by default, that sends each link to one copy:

```bash
./router.sh install
```

- **With one copy running**, that copy gets the link. With none, your main Claude opens.
- **With two or more**, the copy you used last gets it, and comes forward even if its window was closed. For a sign-in
  link, it asks which copy, unless you choose otherwise (below); Cancel drops the link.
- **A link to a Claude Code session** goes to the running copy that has that session. If none has it, it says so and
  asks. It finds out from the names of Claude's session files, and never opens them.

It has no window or Dock icon, and starts at login: macOS may say that a background item was added. Claude takes the
links back each time it starts, so the router checks every 2 seconds and takes them again. It never takes them from an
app other than Claude. It never logs or shows a link, as links can hold sign-in codes.

To stop it asking about sign-in links, choose who gets them:

```bash
./router.sh sign-in last    # the copy you used last
./router.sh sign-in Work    # always this copy; Claude means the main one
./router.sh sign-in ask     # ask each time, the usual setting
```

With `last`, don't switch to the other copy in the middle of a sign-in, or the link goes to the wrong one. If the copy
you named isn't running, it asks, or tells you to open that copy if none is.

**Limits**

- Except for sessions, it can't tell which account a link is for. A link meant for one opens in the other if you used
  that copy last.
- While it has the links, connectors sign in through the browser rather than inside Claude. One was tried, and worked.
- Don't install it if your organization turned off Claude's links: it would send them anyway.
- Signing in to the second copy with the main one open was tried once, and worked. Other sign-in methods may differ.
- A Claude update could change its links and break this. That isn't tested yet.

```bash
./router.sh status       # is it running, which app has the links, and who gets sign-in links?
./router.sh uninstall    # gives the links back to Claude and removes it
```

Starting a copy from its own icon also starts the router if it is installed but not running. For a copy made before this
was added, run `./install.sh <Name>` again.

`install.sh` and `uninstall.sh` don't touch it. To update it, see [Update and uninstall](#update-and-uninstall).

## windOh

[windOh](https://github.com/nijaba/windOh) is an optional window manager that can mark the second Claude's windows
with a colored border and a label. Tested with windOh 0.19.1 and 0.20.0. In windOh's Extras, turn on Second Claude and set:

- **Its data folder:** `.claude-instances/work/`, with the final slash, so that `work2` doesn't match.
- **Label:** a name such as `Work`.
- **App that starts it:** `Claude Work`. Then ⌃⌥⌘2 opens it when it isn't running.

For more copies, add each one under More Claudes in the same settings (windOh 0.20.0 or later), with its own label,
data folder and color. Tested with two copies, both signed out.

Tested with a copy named Test and `.claude-instances/test/`: its window got the border and the other second Claude's
didn't. Tested with a copy named Work: ⌃⌥⌘2 opened it when it wasn't running.

## Limits

- **After a Claude update**, quit the second copy and reopen it from its own icon. Otherwise it can lose its icon and
  its separate Code folder. *(Not tested.)*
- **Not a sandbox:** both copies run as the same macOS user and can read each other's files.

## Update and uninstall

To update every copy, and the link router if you installed it:

```bash
git pull
./update.sh
```

It keeps the data and your earlier options. If a copy is running, it tells you to quit it and reopen it. If an icon
changed, it restarts the Dock once. To see what is installed, whether it runs and whether an update is available:

```bash
./status.sh
```

To remove a copy:

```bash
./uninstall.sh Work
```

This removes the app and its terminal command, and keeps the data. It refuses while that copy is running. It prints the exact command that
deletes the data:

```bash
./uninstall.sh --delete-data Work
```

You type the name to confirm. It deletes only `desktop/`, `code/` and its own marker file, then the folder if nothing
else is in it. Close any `claude-work` session in Terminal first: it can't check for those. It never deletes a folder it didn't create (or find empty), or one a running Claude is using. If you
installed with `--data`, add the same `--data FOLDER`.

## For programs

`./status.sh --json` gives the same as `./status.sh` as JSON, and every script ends with a distinct
[exit code](docs/design.md#exit-codes-d36) for each common problem. A setup app that uses them is planned.

## Credit and licence

The idea of a launcher that becomes Claude with `exec`, so that Claude gets the launcher's Dock icon, comes from
[liyezhou/claude-desktop-two-accounts-mac](https://github.com/liyezhou/claude-desktop-two-accounts-mac).

MIT licence: see [LICENSE](LICENSE).
