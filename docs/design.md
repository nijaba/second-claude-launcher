# Design: SecundOh (formerly second-claude-launcher)

Design approved by the owner on 2026-12-26, with the changes of that day's reviews (D8 to D21).

The setup app, approved on 2026-12-27 and built as an unsigned trial, is in [app-design.md](app-design.md) (D32 to D54).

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
| D3 | Only zsh and tools that ship with macOS. No Homebrew, no other runtime dependency. Narrowed by D33 for the setup app. | Owner, 2026-12-26 (design approval) |
| D4 | The icon is made on the user's Mac at install time from the installed Claude's icon plus a badge. Claude's icon is never committed. | Owner, brief |
| D5 | Install and uninstall never delete data. Only `uninstall.sh --delete-data`, after the user types the name, deletes an instance folder, and only one we can prove is ours (D10). | Owner, brief |
| D6 | MIT licence, like windOh. | Owner, 2026-12-26 |
| D7 | Commits use the GitHub no-reply address of the repo's handle; the handle is the one approved personal detail (links, LICENSE). | Owner, 2026-12-26 |
| D8 | Layout: one instance folder, `~/.claude-instances/<slug>/`, holding `desktop/` and `code/`. A name can no longer land on another's Code folder. The owner's existing hand-made copy is not migrated. | Owner, 2026-12-26 |
| D9 | Names are ASCII letters and digits only, 1 to 30. The slug is the name in lowercase. A name whose slug another name already uses, ignoring case, is refused. | Owner, 2026-12-26 |
| D10 | The marker file goes only in an instance folder that install (or the launcher) created, or found empty, and records the slug. A folder that already has content may be used after the user confirms, but is never deletable by us. Deleting never follows a symbolic link. Amended by D39. | Owner, 2026-12-26 |
| D11 | `--data` refuses the home folder, `~/.claude`, the main Claude's data folder, anything inside them or a parent of them, and a folder another launcher uses (the same, inside it, or containing it). | Owner, 2026-12-26 |
| D12 | Updating builds the new app next to the target, moves the old app aside, moves the new one in, and moves the old one back if that fails. | Owner, 2026-12-26 |
| D13 | If `ps` fails, uninstall refuses: it never assumes the copy is stopped. A reinstall while it runs tells the user to quit and reopen it. | Owner, 2026-12-26 |
| D14 | A reinstall keeps the recorded data folder, badge text, color and icon choice unless an option changes them. If `--data` changes, it says where the old data still is. | Owner, 2026-12-26 |
| D15 | When `SCL_TEST_TOOLS` is set, install and uninstall print a clear warning. A normal install writes only the real system paths into the app. | Owner, 2026-12-26 |
| D17 | Paths are resolved first: the home folder with `pwd -P` (on macOS `/var` and `/tmp` are links), and the real path is what's stored. Symbolic links are refused only in the home folder's subfolders on the way to the data folder, and in the data folder itself. Tests resolve their temporary `HOME` the same way. | Owner, 2026-12-26 |
| D18 | Folders are compared by device and inode when both exist (Mac disks usually ignore case), and by text ignoring case when neither exists. | Owner, 2026-12-26 |
| D19 | `--delete-data` deletes only `desktop/`, `code/` and our marker, then the instance folder if it is then empty. Anything else in it is kept, and it says so. | Owner, 2026-12-26 |
| D20 | `uninstall.sh --delete-data <Name>` also works once the app is gone, on the default folder or on `--data DIR`, with every other check kept: the marker with this slug, the typed name, the link rules, only `desktop/`, `code/` and the marker deleted. It still checks with `ps` that no Claude uses the folder (and refuses if `ps` fails), and refuses if another installed copy uses it. No folder or no valid marker: nothing is deleted and it says why. A normal uninstall prints where the data is and the exact command that deletes it, with `--data` when the folder was custom. | Owner, 2026-12-26, after the real-app check |
| D21 | A reinstall restarts the Dock, or says the old icon may show, only when the new icon file differs from the old one. | Owner, 2026-12-26, after the real-app check |
| D16 | windOh: match `.claude-instances/<slug>/` with the final slash. Copies after the first go in its More Claudes list (windOh 0.20.0 or later). | Owner, 2026-12-26, updated 2026-12-27; checked against windOh 0.19.1's code, and 0.20.0 on a test machine |
| D22 | An optional link router, off by default, with its own script, `router.sh`. Until 0.5.0 it was an app of its own, `Claude Link Router.app`; since D60, SecundOh does it. `install.sh` and `uninstall.sh` never install, change or remove it. | Owner, 2026-12-26 |
| D23 | The router becomes macOS's app for `claude://` links and sends each link to one running copy, by process ID. It never opens a link itself. | Owner, 2026-12-26 |
| D24 | It stays running and starts at login, because Claude takes `claude://` back when its main window loads. It only takes the links back from Claude, never from another app. | Owner, 2026-12-26 |
| D25 | A link goes to the most recently used copy. With two or more copies running, it asks which one gets a sign-in link. | Owner, 2026-12-26 |
| D26 | It never logs, stores or shows a link, nor passes one to another program: links can hold sign-in codes. | Owner, 2026-12-26 |
| D27 | If SecundOh is to run hidden (D60), the launcher makes sure that it does, each time its program runs, so when that copy is started. For a copy already open, macOS may only bring it forward without running the program. It never turns it on, and starts Claude all the same if SecundOh can't be started. | Owner, 2026-12-26 |
| D28 | A link that names a session (`local_` and an ID) goes to the running copy that has that session's file. If none has it, the router says so and asks. It looks only at file names, never in the files. | Owner, 2026-12-26 |
| D29 | After sending a link, the router sends that copy the "reopen" event a click on its Dock icon causes, then brings it forward. A link alone left it behind when its window was closed or in another Space. | Owner, 2026-12-26 |
| D30 | Install also makes a terminal command, `claude-<slug>`, that runs the user's own Claude Code with the copy's `code/` folder. On by default, also for a copy made before this; `--no-command` turns it off and is remembered. | Owner, 2026-12-27 |
| D31 | `router.sh sign-in` chooses who gets a sign-in link: `ask` (the default), `last` (the copy used last) or one named copy. It is recorded in the login item (D60). If that copy isn't running, it asks. | Owner, 2026-12-27 |
| D32 | A Swift app, signed with an organization's Apple Developer account and notarized by Apple, shipped as a `.dmg`. Not on the Mac App Store: its sandbox would block the work. | Owner, 2026-12-27 |
| D33 | D3 is narrowed. The scripts, and what users need, stay "zsh and tools that ship with macOS". Building the app needs Xcode. No third-party library or build tool. | Owner, 2026-12-27 |
| D34 | The scripts hold every rule and do every change. The app only runs them, and never writes, moves or deletes a copy, its data or the router itself. | Owner, 2026-12-27 |
| D35 | A new `status.sh` tells the state of everything made here, as text or as JSON. The app reads nothing else about copies. | Owner, 2026-12-27 |
| D36 | Scripts end with a distinct exit code for each case the app must tell apart. The app shows the script's own message. | Owner, 2026-12-27 |
| D37 | Each copy and the router record the version that made them. | Owner, 2026-12-27 |
| D38 | A new `update.sh` updates every copy and the router, keeping their settings. | Owner, 2026-12-27 |
| D39 | A folder that already has files can be confirmed outside a terminal, only by naming that exact folder again (amends D10). | Owner, 2026-12-27 |
| D40 | The app can delete a copy's data, once the user has typed that copy's name in it. It passes the script exactly what was typed (`--typed-name`), and the script compares it with the name and keeps every other check: D5, D10, D19 and D20 hold. | Owner, 2026-12-27; replaces "the app never deletes data" |
| D41 | The app never quits or signs in a copy of Claude. It reopens one only after the user's click (D64). It never opens a file in a data folder, but to copy the instructions and skills that the user asked for (D65), and to read the usage that Claude recorded (D66). Else it looks only at names there (D28, D53) and sizes (D46). | Owner, 2026-12-27 |
| D42 | It uses the network only when the user clicks to check for a new version, or once a day if they turned that on (D62), and to get the version they chose to install. No tracking, no crash reports, no update without a click. | Owner, 2026-12-27; the daily check with D62 |
| D43 | The organization's name and Apple team ID are never in the repository. They are in the signature of the published app, where anyone can read them. | Owner, 2026-12-27 |
| D44 | The app is signed on the owner's Mac. The signing key is never given to GitHub or any other service. | Owner, 2026-12-27 |
| D45 | The project is called SecundOh (for a few hours, Secundau) in everything people read, and its GitHub repository `secundoh`. The IDs that installed copies depend on keep the earlier name: the `local.second-claude-launcher` bundle IDs, the `.second-claude-launcher` marker, the terminal command's second line and the `SCL` keys. The apps it makes keep their names, `Claude <Name>` and `Claude Link Router`. | Owner, 2026-12-27; the IDs kept so that updates still recognize what they made |
| D46 | The app shows the disk space each copy's data takes. Until D66, a button opened Claude's usage page in the browser. The project never touches sign-in tokens. | Owner, 2026-12-27 |
| D47 | The main Claude is listed first, with its state, version and disk space, and can be opened. It can't be edited or removed: `Claude.app` is never changed, so it gets no badge or color. | Owner, 2026-12-27 |
| D48 | Until there is a signed download, people build the app on their own Mac with one command, `app/build.zsh --install`, which needs Xcode. The README starts with the app; the scripts are in `docs/advanced.md`. | Owner, 2026-12-27: the app first, the command line as advanced. The build command is the way to make that possible today |
| D49 | The app shows Claude's version for every Claude, as they all run the same `Claude.app`. The version of SecundOh that made a copy isn't shown there; the copy only says when it needs an update. A Claude that was open during a Claude update may run the earlier version until it's reopened. | Owner, 2026-12-27 |
| D50 | The window has a footer in small type: SecundOh, its version, a link to the GitHub repository, and that it is unofficial. | Owner, 2026-12-27 |
| D51 | The Add form has the icon, the terminal command and the data folder under "More options". If the folder already has files, the app asks, naming the folder as the script does, and only then passes it back with `--accept-files-in` (D39). The data folder can't be changed in Edit yet. | Owner, 2026-12-27 |
| D52 | SecundOh has a privacy policy on the publisher's website, linked in the footer and the README. It says that nothing is collected or sent. A change to what SecundOh reads, keeps or sends updates it first. | Owner, 2026-12-27 |
| D53 | The main screen guides the first sign-in of a copy until it's done. `status.sh` tells whether a copy was ever signed in: Claude makes a folder named after the account's ID in `claude-code-sessions` and `local-agent-mode-sessions`. It looks only for a folder with such a name: it opens nothing, and never gives the ID. Seen on two accounts, and absent from a copy never signed in, on Claude 20.3155.1. | Owner, 2026-12-27; bends D41 for this only |
| D54 | A Claude that still runs the program file from before a Claude update is told to be quit and reopened. `status.sh` compares the file that the process runs (`lsof`) with the one in `Claude.app`: dates can't tell, as an update can be unpacked before it is put in place. | Owner, 2026-12-27 |
| D55 | The badge goes on one of three base icons: Claude's current one, as macOS shows it at install (the default); the one in the file that `Claude.app` names as its icon, white on orange today; or a picture of the user's. The picture is cropped to the icon's shape, and a copy without its details (place, camera) is kept in the app, so an update needs no original. | Owner, 2026-12-27; extends D4 |
| D56 | The badge stays inside the icon's shape, a square of 824 on 1024 with round corners. macOS shrinks an icon that goes over it and puts it in a frame: seen on macOS 27.3 with the badge that stuck out until 0.5.0. | Owner, 2026-12-27, after comparing the icons |
| D57 | Notifications, off until turned on, only when there is something to do: Claudes to quit and reopen after a Claude update (D54), about a minute after it; second Claudes to update; links that another app took; an account near its weekly limit (D67). Each is given once, until it is done. `reminder.sh` turns them on and off. | Owner, 2026-12-27; the three cases with D60 |
| D58 | Edit can change the data folder, while that copy is quit: otherwise it could be opened twice, on both folders. Nothing is moved: the old data stays, and the new folder starts as it is. | Owner, 2026-12-27; ends D51's limit |
| D59 | SecundOh can draw a colored border and a label over the windows of each second Claude itself, off until turned on. windOh is no longer needed for that. See "Colored borders". | Owner, 2026-12-27, after trying a prototype |
| D60 | One login item: SecundOh itself, hidden, does the borders, the links and the notifications. It has no Dock or menu bar icon while its window is closed. There is no login item when all three are off. So the router needs the app too. See "SecundOh in the background". | Owner, 2026-12-27 |
| D61 | From an independent review of the app. The add form offers a badge from the name and a color, neither used by another second Claude; the scripts' own default stays `C2`. It accepts only names and badges that `install.sh` accepts, so a refusal never costs what was typed. The badge text is black on a light color. Second Claudes are updated from the window. | Owner, 2026-12-27: "fix what fable found" |
| D62 | SecundOh updates itself with one click: it gets the new release from this repository on GitHub, builds it with Xcode, replaces itself and opens again, then updates the second Claudes. A daily check for a newer release is a switch, off at first. Fully automatic updates wait for a signed app. See "SecundOh's own updates". | Owner, 2026-12-27: "Build one-click update", "with the daily check off at first" |
| D63 | Shortcuts to go to each Claude, off until turned on: Control+Option+Command+1 for the main one, then 2 to 9 for the second ones, in the order of the window's list. So windOh isn't needed for that any more. | Owner, 2026-12-27: "see about replacing windoh for the shortcuts"; the keys are windOh's |
| D64 | SecundOh says when a Claude update is waiting. With one click it notes which Claudes are open, waits for the user to quit them, lets Claude's installer finish, then opens the same ones again. It never quits a Claude, never installs the update itself, and opens nothing without a click. It is part of the notifications, with no switch of its own, and Claude's log isn't read. See "Claude updates with several Claudes open". | Owner, 2026-12-28, after a real update with two Claudes open; changes D41 |
| D65 | A new second Claude can start with a copy of the main one's instructions and skills for the Code tab, off at first. Only a fixed list is copied, once, without settings, plugins, hooks or connectors, which can hold keys or lead back to the main folder. See "Starting with the main Claude's instructions and skills". | Owner, 2026-12-28; changes D41 |
| D66 | Claude Usage shows the plan usage of every Claude in one place, with a graph, from what each Claude records on this Mac. SecundOh copies it once a day, so that the graph can go back a year, not 30 days. No sign-in is used and nobody is asked. It replaces the link to the usage page, which showed only the account of the browser. See "Usage of each Claude". | Owner, 2026-12-28; changes D41 and D46 |
| D67 | With notifications on, SecundOh says when a Claude's account has used 80% of its weekly limit, once a week at most. See "Warning before the weekly limit". | Owner, 2026-12-30 |
| D68 | **Proposed, not approved.** A switch of its own, off at first: SecundOh reads Claude's log to say when Claude Code in a Claude needs a new sign-in. See "Claude Code needs a new sign-in". | Would change D64, which leaves the log unread |
| D69 | The switches for the background and the daily check are in a Settings window, and the main window's messages are one line with a button. The list of Claudes always has room for two: before, each message took its height from the list. | Owner, 2026-12-30 |

## Commands

```
./install.sh [options] <Name>
./uninstall.sh [--delete-data [--data DIR] [--typed-name TEXT]] <Name>
```

### Name (D9)

- 1 to 30 ASCII letters and digits; nothing else (no spaces, dashes, dots, quotes, slashes, accents). Refused names
  print why, and nothing is created.
- `Name` gives the app name `Claude <Name>`, the program `claude-<slug>` and the bundle ID
  `local.second-claude-launcher.<slug>`, where the slug is the name in lowercase: `Work` → `work`.
- Install looks at every app in `~/Applications` made by install (marker key in its `Info.plist`). If one has the same
  slug under a different name (`Work` and `WORK`), it refuses. The same name again is an update.
- The bundle ID contains no user or company name, only the name the user chose.

### What install makes (D8)

```
~/Applications/Claude <Name>.app/Contents/
  Info.plist           bundle ID, name, icon, and the recorded settings (below)
  MacOS/claude-<slug>  the launcher: its settings, lib/find.zsh, then launcher.zsh
  Resources/AppIcon.icns   unless the icon is turned off
  Resources/Base.png       a copy of the user's picture, if the icon is made from one (D55)

~/.claude-instances/<slug>/      the instance folder (or --data DIR)
  .second-claude-launcher        the marker, holding "slug=<slug>" (D10)
  desktop/                       the desktop app's data (--user-data-dir)
  code/                          the Code tab's settings (CLAUDE_CONFIG_DIR)

~/.local/bin/claude-<slug>       the terminal command, unless it is turned off (D30)
```

Recorded in `Info.plist`: `SecondClaudeLauncher` (true), `SCLName`, `SCLSlug`, `SCLDataDir` (the instance folder),
`SCLBadge`, `SCLColor`, `SCLBase` (`claude`, `orange` or `picture`; none means `claude`), `SCLIcon` and `SCLCommand`
(true or false).

### Install options

| Option | Default | Meaning |
| --- | --- | --- |
| `--badge TEXT` | `C2`, or the recorded one | Badge text, 1 to 3 ASCII letters or digits |
| `--color HEX` | `#009E94` (teal, windOh's default), or the recorded one | Badge color, `#RRGGBB` |
| `--base claude\|orange` | `claude`, or the recorded one | The icon under the badge (D55) |
| `--picture FILE` | the recorded one | A picture under the badge instead (D55). Of `--base` and `--picture`, the last one counts |
| `--data DIR` | `~/.claude-instances/<slug>`, or the recorded one | The instance folder (D11) |
| `--no-icon` / `--icon` | icon on, or the recorded choice | Make no icon (the generic app icon shows), or make one again |
| `--no-command` / `--command` | command on, or the recorded choice | Make no terminal command and remove ours, or make it again (D30) |
| `--copy-setup` | | Also copies the main Claude's instructions and skills for the Code tab, once (D65) |
| `--accept-files-in DIR` | | For programs: confirms a data folder that has files (D39) |
| `--no-path-check` | | For programs: says nothing of the `PATH` (below) |
| `--no-dock-restart` | | Don't restart the Dock after changing an existing app's icon |
| `-h`, `--help` | | Usage |

### Folder rules (D10, D11)

**Resolving (D17).** The home folder is resolved with `pwd -P`. `--data DIR` must be an absolute path that starts
with the home folder as given (`$HOME`) or as resolved, written plainly: no `.` or `..` parts, no `//`, no trailing
`/`, and only letters, digits, spaces and `._-` in it. Its part after the home folder is put after the resolved home
folder, and that real path is what's checked, recorded and used. Each part of it below the home folder that exists
must be a folder, not a symbolic link; links above the home folder (such as `/var`) are fine.

**Comparing (D18).** Two folders are the same if both exist and have the same device and inode (`stat -L`), or if
neither exists and their paths are equal ignoring case. One is inside another if it or one of its parents is the same
as the other.

The folder is refused if it is, contains, or is inside:

- the home folder itself (it may only be inside it),
- `~/.claude` (the main Claude Code folder),
- `~/Library/Application Support/Claude` (the main Claude's data),
- the instance folder of another app made by install.

So `~/Library` and `~/Library/Application Support` are refused as parents of the main Claude's data, and
`~/.claude-instances` as the parent of other instances. A folder whose name only starts the same
(`~/.claude-instances/workshop` next to `work`) is not an overlap.

Then:

- **Missing**: install creates it and writes the marker. **Exists and empty** (no entries at all, hidden ones
  included): install writes the marker. Either way `--delete-data` can later remove it.
- **Exists with content and no marker**: install says it will use the folder as it is and that `--delete-data` will
  never remove it, and asks to type `yes`. Without a terminal it refuses. It is not marked.
- **Has a marker for another slug**: refused.
- **A symbolic link** below the home folder: refused (D17).
- On a reinstall, the recorded folder is accepted without asking.

The launcher makes `desktop/` and `code/` if missing. If the whole instance folder is missing, it creates it and
writes the marker, since it made it.

### Safety rules for install

- **Only its own apps.** If `Claude <Name>.app` exists and its `Info.plist` lacks `SecondClaudeLauncher`, install
  refuses and changes nothing.
- **Run again = update (D14).** It rewrites the app's launcher, plist and icon, and keeps the data. Settings not
  given as options keep their recorded values. If `--data` names another folder, it prints that the old data is
  still in the old folder and wasn't moved.
- **Running (D13).** If that copy is running, install still updates the app and says: quit it and reopen it from its
  icon for the change to apply. If `ps` fails, it says it couldn't check, and to do the same if it's running.
- `Claude.app` missing from `/Applications`: refused.
- **Replacing the app (D12).** The new app is built in a temporary folder in `~/Applications`, next to the target.
  If an old app exists, it is renamed aside into that temporary folder, then the new app is renamed into place; if
  that fails, the old app is renamed back. `mv` is only given destinations that don't exist, so it can't move one
  app inside the other. The temporary folder is removed at the end, whatever happened.
- Icon: drawn with JavaScript for Automation (AppKit) at 1024 px from the base icon (D55), turned into
  `.icns` with `sips` and `iconutil`. Then the app is registered with `lsregister`. The Dock is restarted only when an
  existing app's icon file changed (D21: compared byte for byte with the old one), and install says so first;
  `--no-dock-restart` skips it.

### The launcher at run time

1. Make the instance folder (with the marker), `desktop/` and `code/` as needed; on failure show an alert (via
   `osascript`) and stop.
2. If SecundOh's login item is there, ask `launchctl` to start it if it isn't running (D27). A failure
   is ignored.
3. List processes with `ps`; keep those whose program path ends in `/Contents/MacOS/Claude` (the app, not its
   helpers); pick the one whose command line contains `--user-data-dir=<desktop>` followed by a space or the end.
   So `work` never matches `work2`, and the main Claude (no `--user-data-dir`) is never matched. If `ps` fails, an
   alert says so and nothing starts.
4. Found: send it a reopen (`aevt/rapp`) event and activate it; exit. On failure, an alert says to click its Dock
   icon.
5. Not found: if `Claude.app` is missing, an alert says so. Otherwise `exec` Claude as in D1.

### The terminal command (D30)

`~/.local/bin/claude-<slug>` sets `CLAUDE_CONFIG_DIR` to the copy's `code/` folder and becomes the `claude` found on the
`PATH`, or `~/.local/bin/claude` if there is none, with the arguments it was given. Anthropic documents this use of
`CLAUDE_CONFIG_DIR` for several accounts, and that it keeps their sign-ins apart.

- **Its own sign-in.** The desktop app's sign-in isn't used: the user signs in once in the terminal.
- **Nothing to run.** Without Claude Code, or if the `code/` folder is gone, it says so and stops. It never creates
  the folder, which would then lack the marker.
- **Only its own file.** Its second line names this project and the slug. Install and uninstall change or remove only a
  regular file with that line. Anything else at that path is left alone, and so is a command of that name elsewhere on
  the `PATH`: install then makes none, says so, and still succeeds.
- **Not part of the app's swap (D12).** It is written after the app is in place. If that fails, install says so and
  still succeeds, as the app works without it.
- If `~/.local/bin` isn't on the `PATH`, install prints the line to add to `~/.zshrc`. It never edits that file.
- Uninstall removes it with the app, and `--delete-data` also when the app is already gone. It can't tell whether a
  terminal session still uses the folder, so `--delete-data` says to close them before it asks for the name.

Limits:

- Keys such as `ANTHROPIC_API_KEY` in the environment come before the signed-in account, in every copy.
- The copy's app passes `CLAUDE_CONFIG_DIR` to its own terminal, so plain `claude` there uses the copy's folder, and
  `claude auth login` there replaces the copy's sign-in, not the main one.

### Tool paths and tests (D15)

The tool paths (`/bin/ps`, `/usr/bin/osascript`, `/bin/mv`, `lsregister`, `/usr/bin/killall`, `/Applications/Claude.app`)
are constants in `lib/common.zsh`, and install writes the ones the launcher needs into its settings. The installed
launcher reads no environment overrides.

Tests set `SCL_TEST_TOOLS=<dir>`: every `.sh` script then takes each tool, and Claude.app, from that folder, and
prints `WARNING: SCL_TEST_TOOLS is set: using stand-in tools from <dir>. This is for tests only.` to stderr.

### Uninstall

- Refuses if the app lacks the marker key, if that copy is running, or if `ps` fails (D13).
- Removes the app (after `lsregister -u`), and prints where the data is kept and the exact command that deletes it:
  the full path of `uninstall.sh`, `--delete-data`, `--data <folder>` if it isn't the default, and the name (D20).
- `--data` only goes with `--delete-data`. With the app installed, it must name the folder the app records.

**With the app gone (D20)**, `--delete-data` works on `--data DIR` (resolved and checked as in D17) or on the default
folder. Before asking anything it refuses, deleting nothing and saying why, if: the folder doesn't exist, has no
marker with this slug, breaks the link rules, is used by another installed copy (overlap, D18), or a Claude is using
its `desktop/` (or `ps` fails). Then it asks for the name as below.
- `--delete-data`: before removing anything, shows the instance folder and its size and asks the user to type the
  name. Any other answer removes nothing. Without a terminal it refuses and removes nothing, unless a program passes
  what the user typed in it with `--typed-name TEXT` (D40): it must be exactly the name, or nothing is removed (code 2).
- The data is deleted only if the instance folder passes the link rules of D17 and holds a marker with this slug;
  otherwise the app is removed, the folder kept, and it says why. Then only `desktop/`, `code/` and the marker are
  deleted (a link there is removed, never followed), and the folder itself if that leaves it empty. Anything else
  in it is kept and listed (D19).

## For programs, and all copies at once (D35 to D39)

For the setup app, and useful without it.

### `status.sh` (D35)

```
./status.sh           a short text for people
./status.sh --json    the same for programs
./status.sh --sizes   also the disk space each copy's data takes (with or without --json)
```

It changes nothing. The JSON is made with `plutil`, so that any character in a path is written correctly:

| Field | Value |
| --- | --- |
| `format` | 1; raised if a field changes meaning or goes away |
| `version` | the scripts' version |
| `claude` | the main Claude: `installed` (true or false) and `version` of `/Applications/Claude.app`, `app`, `data` and `running` (D47) |
| `reminder` | true if the notifications are on (D57) |
| `shortcuts` | true if the shortcuts are on (D63) |
| `copies` | for each app made by install: `name`, `app`, `data`, `dataExists`, `badge`, `color`, `base`, `icon`, `command`, `version`, `update`, `running` |
| `router` | `installed`, `running`, `links` (`router`, `claude`, `none`, `other` or `unknown`), `linksApp`, `signIn`, `version`, `update`, `signInChoices` |
| `borders` | `on`, `running` and `windOh`, each true or false (D59) |
| `claudeUpdate` | `version` of a Claude update that waits, or empty, and `installing` (D64) |

- `running` for a copy is `yes`, `no` or `unknown`. `unknown` means `ps` failed; it is never shown as "not running" (D13).
- `version` is empty for a copy or router made before D37. `update` is `available`, `none` or `newer` (below), so that
  programs don't compare versions themselves.
- `signInChoices` are the copies `router.sh sign-in` would accept now, besides `ask` and `last`. There are none without
  the router, or if `ps` fails.
- `setup`, for the main Claude, is true if `--copy-setup` would find something to copy, from names only (D65).
- `reopen`, for the main Claude and each copy, is true only if it runs and is known to run an earlier `Claude.app` (D54).
- `signedIn`, for each copy: `yes`, `no` or `unknown` (D53). It stays `yes` after a sign-out.
- With `--sizes`, the main Claude and each copy also have `dataBytes`, measured with `du` (D46). It is left out if the folder is missing or can't
  be measured whole. `du` lists the files and their sizes, and opens none. Without the option, nothing in it is listed.
- If one part can't be read, it says so for that part, still gives the rest, and ends with 0.
- It reads `Info.plist` files, `ps` and whether the data folder exists, and nothing inside a data folder, but for `--sizes`.

### `open-main.sh` (D47)

Every copy is the same app to macOS, so asking it to open Claude can bring another copy forward. So this looks for the main
Claude's own process: a Claude without `--user-data-dir`, or with the main folder in it. If it runs, that process is asked to
come forward and show its window, as the launcher does. If not, `open -n` starts one. If `ps` fails, it starts nothing (code
14), as two copies could then use the same data (D13).

### Exit codes (D36)

Same for every script. The text on stderr doesn't change, so it still explains everything to a person.

| Code | Meaning |
| --- | --- |
| 0 | Done |
| 1 | Any other failure |
| 2 | Wrong command, option, name, badge or color |
| 10 | That copy is running |
| 11 | The data folder already has files and needs confirming |
| 12 | `Claude.app` isn't in `/Applications` |
| 13 | Something of that name wasn't made by these scripts |
| 14 | Couldn't check what is running |
| 15 | An app other than Claude has the `claude://` links |
| 16 | SecundOh.app isn't in an Applications folder, and is needed |

### Version (D37)

`VERSION` holds the version, the same as the newest one in `CHANGELOG.md`. Install and `router.sh` record it as
`SCLVersion` in the `Info.plist` they write.

- No recorded version, or an older one: an update is available.
- A newer one, made by a later release: nothing offers to update it, and `update.sh` leaves it alone and says so.

### `update.sh` (D38)

It runs `install.sh` for each copy, then `router.sh install` if the router is installed, all with their recorded settings.

- It also redoes those that have this version already, so it repairs them too.
- One that fails doesn't stop the others. It lists what was updated and what wasn't, and ends with 1 if any failed.
- It never installs a router that isn't there.
- The Dock is restarted at most once, at the end, and only if an icon changed (D21).
- What the other scripts print is shown only when they fail.
- Copies that are running are updated and listed as needing to be quit and reopened (D13).
- In a git clone it doesn't run `git pull`: it updates to the scripts it is part of.

### A folder with files in it (D39)

`install.sh --accept-files-in FOLDER` stands for typing `yes`. It counts only if `FOLDER` is the same folder as the one
being used (D18), so it can't confirm a folder the user wasn't shown. There is no general "yes to everything" option.
Every other rule holds: the folder isn't marked, so it is never deletable by us, and D11 still refuses the main Claude's
folders.

### Icon preview

`preview.sh --badge TEXT --color HEX [--base …] [--picture …] FILE` draws the icon with the same `lib/icon.js` as install, so the preview can't
differ from the result. It checks the badge and color as install does, and refuses to replace a file that exists.
Drawing one took 0.35 seconds in a test.

### Smaller changes needed because an app runs them

- **The `PATH`.** An app doesn't have the user's Terminal `PATH`, so install would wrongly say that `~/.local/bin` isn't on
  it, and couldn't see a command of the same name elsewhere. `install.sh --no-path-check` skips both and says instead:
  "If Terminal doesn't find it, add this line." The app never runs the user's shell files to find out.
- **The "downloaded" flag.** `cp` keeps macOS's quarantine flag, even with `-X` (checked on macOS 27.3). So `router.sh`
  writes `router.js` with `cat`, as install does for the launcher.

## Link router (D22 to D26)

### Why

Every copy is the same app to macOS, so a `claude://` link can open in the wrong one, and the link formats seen in
Claude's code don't name an account. The router can't know the right copy for certain: it picks the likeliest one, and
asks when a mistake would matter.

### What was found (Claude 20.3155.1, 2026-12-26)

Tested on a real Mac with two copies running, using a throwaway router:

- A link sent as a `GURL/GURL` Apple event to a process ID opened in that copy, whichever was in front.
- A link alone didn't bring forward a copy whose window was in another Space, in 1 of 2 tries, though the copy accepted
  it. With the reopen event (`aevt/rapp`) and activation after it, both copies came forward (D29). A closed
  window came back on both copies too.
- `LSSetDefaultHandlerForURLScheme` switched `claude://` to the router and back, without a macOS prompt.
- A newly launched copy took `claude://` back within about 4 seconds. The router could take it again.
- One connector sign-in worked with the router in place. The only link that arrived was `claude.ai/new`, and it went to
  the right copy. Other connectors weren't tried.
- An applet written in JavaScript for Automation didn't receive links; an AppleScript one did.

Tested later, on the same version of Claude (2026-12-28), signing in to a new copy with two others open and the setting
on `ask`:

- With Google: the new copy was signed in, and the router didn't ask.
- With an email link: the router asked, the new copy was in the list, and once chosen it came forward and signed in. The
  other two kept their accounts.

Read in Claude's code. The Google sign-in above fits it; the rest isn't tested:

- When Claude isn't the `claude://` app, account sign-in uses a macOS sign-in window that answers the copy that opened
  it, and connector sign-in inside the app is reported as unavailable.

### Commands

```
./router.sh install      makes or updates the router, starts it, and gives it claude://
./router.sh uninstall    gives claude:// back to Claude, stops the router and removes it
./router.sh status       says whether it is installed and running, which app has claude://, and the sign-in setting
./router.sh sign-in ask|last|<copy>      chooses which copy gets a sign-in link (D31)
```

### Turning it on

`install` adds the links to SecundOh's login item (D60), starts SecundOh, then gives it `claude://`.

- If an app other than Claude has `claude://`, install refuses and changes nothing (D24). If SecundOh can't be started,
  Claude keeps the links.
- **The router made until 0.5.0**, `~/Applications/Claude Link Router.app` with its own login item, is replaced: its
  sign-in setting is taken over, and it is stopped and removed only once SecundOh has the links. Without SecundOh.app
  it is left as it was, and goes on working. `update.sh` does the same.
- SecundOh's `Info.plist` always says that it can open `claude://`. macOS doesn't give a link type to another app once
  one was chosen for it (tried with a made-up type), and Claude chooses itself each time its window loads. A link that
  arrives while the router is off is opened by the same rules, and Claude gets its links back.

### Which copy gets a link (D25)

1. List the running copies: Claude's main processes, not helpers, as the launcher does. If that fails, show an alert.
2. **None running:** open the link with `Claude.app`, as macOS would without the router.
3. **One running:** it gets the link.
4. **Two or more, sign-in link:** ask, unless the sign-in setting chooses (D31, below). The dialog names each copy: "Claude" for the main one, "Claude Work" for one made
   here, or for any other the short name of its data folder: the last part, or the one before it if that is `desktop`.
   If two copies would get the same name, those with a data folder show the whole folder instead. The most recently
   used one is the default. Cancel drops the link.
5. **Two or more, any other link:** the most recently used copy gets it.

**The sign-in setting (D31).** It changes sign-in links only:

- `ask`: steps 2 to 4 as they are.
- `last`: with two or more running, the most recently used copy gets the link, as in step 5. If the router can't tell
  which that is, it asks. Switching to another copy in the middle of a sign-in sends the link to the wrong one.
- One copy, by name: that copy gets the link. If others run but not that one, it asks, even with only one running. With
  none running, `Claude.app` opens the link if the setting is the main copy; if not, an alert says to open the copy it
  names and click the link again.

`sign-in` takes the names the dialog shows, ignoring case, and `Work` for `Claude Work`. The main copy is `Claude`. The
name must be that of the main copy, of an app made by install, or of a copy that is running; anything else is refused,
so that a typing mistake isn't recorded. So is a name that fits two copies. A copy called Ask or Last is `Claude Ask` or
`Claude Last`.

The setting is kept in the login item. `sign-in` needs the links on, and SecundOh reads the change without a restart.
`install` keeps the recorded setting.

**Links to a session (D28).** A session lives in one copy, so these don't follow steps 2 to 5. The link names it as
`local_` and an ID, as a part of its path or as `session=` in its query. The copy that has it is the one with a file
`local_<ID>.json` two folders down in `claude-code-sessions` or `local-agent-mode-sessions`, in its data folder.

- A running copy has it: that copy gets the link, whichever was used last.
- No running copy has it: the dialog says so and asks which copy to use, even if only one is running.
- None running: `Claude.app` opens the link if the main copy has the session. If not, an alert says to open the copy
  that has it and click the link again.

A sign-in link is always treated as one, whatever else it holds.

**Showing the copy (D29).** Once the link is sent, the router sends the same process the reopen event and brings it
forward. If that fails, it says nothing: the link has arrived, and clicking again would open it twice.

Sign-in links are `claude://login/...`, and `claude://claude.ai/` followed by `magic-link`, `sso-callback` or
`mcp-auth-callback`.

"Most recently used" is the copy that was last the active app, which the router notes while it runs. If it hasn't seen
one yet, it takes the copy whose window is most in front. If there is none, it asks.

Just before sending, it checks that the process is still that copy of Claude. If it isn't, or sending fails, an alert
says the link wasn't opened and to click it again.

### Keeping claude:// (D24)

- Every 2 seconds the router checks which app has `claude://`. If it is Claude, the router takes it back.
- If it is any other app, the user or that app chose it: the router leaves it alone, and `status` says so.
- Between a Claude launch and the next check, a link can still go to the wrong copy.

### Privacy (D26)

- The link stays inside SecundOh's own process: it is never an argument of another program, where `ps` would show it.
- The router keeps no log. Dialogs and alerts say what kind of link it is ("a sign-in link"), never the link.

### Turning it off

`uninstall` first takes the links out of the login item, so nothing takes them back, then gives `claude://` to Claude
(only if SecundOh or the earlier router has it). It touches no copy and no data. If SecundOh is deleted by hand, macOS
should go back to Claude, and `router.sh uninstall` still removes the login item.

### Tests

The choice of copy is in `app/Sources/SetupCore/LinkRouter.swift`. It is given the running copies, and who asks and
sends, from outside: tests use made-up ones. `lib/copies.zsh` lists the running copies, and `lib/router.js` asks macOS
which app has `claude://`; neither is ever given a link. The scripts' tests use stand-ins for `launchctl` and
`claude://`, so they never change the real ones.

### To check on a real Mac before release

- Links reach a SecundOh started by its login item, also right after login.
- The router notices which copy was last active, also across Spaces and after a window is closed.
- An account sign-in on the second copy with the main one open, for each sign-in method the owner uses.
- Links from a browser and from Mail, and one with no Claude running.
- windOh and the launcher still work while the router runs.

### Limits

- With the sign-in setting on `last` or a copy, it doesn't ask, so a sign-in for another copy goes to the wrong one.
- It guesses: a link clicked for one account opens in the other if that copy was used last.
- Connector sign-in inside the app is off while the router has the links, so it goes through the browser.
- A Claude update can change its links or how it claims them.
- If an organization turned off Claude's links, don't turn the router on: it would send them anyway.

## Colored borders (D59)

SecundOh, hidden (D60), draws a border and a label over each window of a running second Claude, with the name and badge
color recorded in its app. The main Claude has none.

| Command | What it does |
| --- | --- |
| `borders.sh on` | Turns them on, now and at each login |
| `borders.sh off` | Turns them off; succeeds if they were off |
| `borders.sh status` | Says whether they are on and drawn |

- **What it reads:** which second Claudes run (`lib/marks.zsh`, with the same match as everywhere, on the whole
  `--user-data-dir`), and from macOS the place, size, order and process of the windows on screen. No title, content or
  key is read, nothing is kept or sent, and no macOS permission is needed. It listens for mouse clicks only as a hint
  that a window may be about to move: where the click was isn't looked at.
- **Following a window:** each border is a window that ignores clicks, put just above the one it marks, so that whatever
  covers a Claude covers its border too. macOS shows a move at the next refresh, so while a window moves steadily the
  border is aimed 8 ms ahead. It looks 10 times a second, and fast only while a window moves or the mouse is pressed.
- **When it looks for Claudes:** when an app opens or quits, when `~/Applications` changes (add, edit, remove), and
  once a minute. If `ps` fails, it keeps what it knew (D13).
- **windOh:** its own marking is on if `extras.ClaudeTint.enabled` is true in `~/.config/hammerspoon2/windOh.json`. Only
  that value is read, and the file is never changed. `on` then says that there will be two borders; the app asks first.

`status.sh` gives `borders`: `on`, `running` (SecundOh draws them now) and `windOh` (it marks Claudes too).

## SecundOh in the background (D60)

One login item, `~/Library/LaunchAgents/local.second-claude-launcher.secundoh-background.plist`, starts SecundOh hidden:

```
SecundOh --background [borders] [links] [reminder] [shortcuts] [sign-in=<choice>]
```

- **Its arguments are the settings,** and the only place where they are kept. `lib/background.zsh` writes the file, for
  `borders.sh`, `router.sh`, `reminder.sh` and `shortcuts.sh`; the app only reads it, each second. So a change restarts nothing.
- **All off:** the file goes, and SecundOh ends by itself, or goes on as an ordinary app if its window is open. A file
  of that name that isn't ours is left alone (13).
- **The app is needed**, in `~/Applications` or `/Applications`, and new enough to run hidden (`SCLBackground` in its
  `Info.plist`): without it, turning something on ends with code 16 and changes nothing.
- **One SecundOh at a time.** Opening it shows the window of the one that runs. If the user opened it and then turns
  something on, launchd starts another one: the first ends once it is free, and the other shows the window.
- **Closing the window or quitting** hides it while something is on. A logout ends it.
- **If it crashes,** launchd starts it again. The launcher also starts it if it had stopped (D27).
- **Updating SecundOh:** `app/build.zsh --install` starts the new one. If the app is replaced in another way, it sees
  within seconds that its program file is another one, and ends with an error so that launchd starts the new one. If the
  file is gone it ends normally: the login item stays, harmless, until everything is turned off.
- **The cost:** a fault in one part can stop the others for a few seconds, until launchd starts SecundOh again.

## Shortcuts (D63)

`shortcuts.sh on` or `off`, or the switch in the settings. SecundOh asks macOS for these keys only (Carbon's
`RegisterEventHotKey`), so it needs no permission and never sees what else is typed.

- 1 is the main Claude; the second ones follow in the order of `status.sh`, by name. So adding one can move the numbers of
  those after it. Only as many keys are taken as there are Claudes, up to 9. The list is read again when an Applications
  folder changes.
- One that runs is brought forward as the link router does (D29), also from another Space or with its window closed. One
  that doesn't is opened as from the window: `open-main.sh`, or its own app.
- One press at a time, so that two can't open the same Claude twice.
- windOh has the same keys, and macOS gives them to both. If its Second Claude is on, turning these on asks first, as for the
  borders. It can't tell whether windOh's keys were cleared, so it may ask without need.

## Starting with the main Claude's instructions and skills (D65)

Each second Claude has its own Code folder (D8), so it starts without the `CLAUDE.md` and skills of the main one. From Claude
Code 2.1.347, the main `CLAUDE.md` can also stop loading there
([documentation](https://code.claude.com/docs/en/memory)). `install.sh --copy-setup` copies them, once. It is only for the Code
tab and the terminal command: Cowork uses the skills of the signed-in account, and the documentation doesn't say that Chat reads
any of these files.

| Copied, from `~/.claude` to `code/` | Never copied |
| --- | --- |
| `CLAUDE.md` | `.claude.json`, sign-in files, `history.jsonl`, `projects/`, `sessions/`: sign-in, chats and memory |
| each entry of `skills/`, but for `synced` | `skills/synced`: these come from the signed-in account, and the other account gets its own |
| each entry of `rules/`, `agents/`, `commands/` and `output-styles/` | `settings.json`: can hold keys, and commands that run by themselves |
| | `plugins/`, hooks, connectors: hold full paths to the main folder, and can hold keys |

- The list is fixed. Anything else stays, also what Claude adds later, and names that start with a dot.
- Nothing is overwritten: what has the same name in the new folder stays, and is named. So the option can be given again, for a
  Claude that exists, to add what is missing. Reinstalls and updates copy nothing without it.
- Nothing is written through a link: if `code/` or a folder in it is a link, it is left alone and named.
- An entry that is a link stays one, to the same place, and so does a link inside an entry. If it leads out of the entry, it is
  named, as a change there reaches both Claudes. But if a whole folder of the main Claude is a link, what is in it is copied:
  else each account's `synced` skills would be written to the same place.
- Each entry is copied under a temporary name, then moved in place, so it is there whole or not at all. The app is made first, and
  works without this: a problem here is only told.
- `CLAUDE.md` can load files next to it (`@notes.md`). If one wasn't copied, the report says so, without its name.
- Contents are never shown, logged or sent.

Not shared instead, as an edit in one account would then change the other, and work text would reach a personal account. Another
tool that copied everything but a few names brought chats along, and its copied plugins and hooks still ran from the first account
([its changelog](https://github.com/jmdarre-v/claude-multiprofile/blob/main/CHANGELOG.md)).

## Usage of each Claude (D66)

Claude's desktop app records its account's plan usage in `plan-usage-history.json`, in its own data folder (for a
second Claude, `desktop` in the folder that `status.sh` gives), and keeps 30 days. It isn't documented. Seen in Claude 20.3155.2: `samples`, each with `t` (milliseconds), `org` (the ID of the account's
organization) and `u`, with `fh` and `sd`: the percentages used of the 5-hour and weekly limits. No reset times. Claude writes it
when it opens and now and then after that: about every 2 hours of use on the Mac this was looked at, with gaps of days.

- **Read** when the user opens Claude Usage or clicks Refresh, once a day while SecundOh runs, when it changed with notifications on (D67), and after each change to a second
  Claude. Only the time, the two percentages and `org` are used. Nothing is asked of anyone, and no sign-in is used.
- **Copy:** `~/Library/Application Support/SecundOh/usage.json`, for the user only. For each data folder, the records of the last
  year. `org` is replaced by the start of its SHA-256, which is enough to tell accounts apart and doesn't give the ID (D53).
- **No program of its own for this:** nothing is added at login. If SecundOh runs at least once in 30 days, nothing is lost, as
  Claude's file still has it.
- A data folder that is gone loses its history here too. A removed Claude whose data was kept keeps it.
- A saved file that can't be read, or of another format, is left as it is: the sheet says so, and shows what Claude's files have.
- **One graph for each Claude in the list**, for the account it used last, and no other account (owner, 2026-12-28). It includes
  what the other listed Claudes recorded while they used that account. Not if two of them use it now: `org` is the
  organization's ID, so they may be two people's.
- **Figures:** the last record, always with its age. A 5-hour figure older than 5 hours, or a weekly one older
  than 7 days, is left out: that limit has started again since.
- **Graph:** all on the same dates: 7 days, 30 days or 1 year. A line for the weekly limit, dots for the 5-hour
  one, as it can rise and fall between two records: all of them over 7 days, else each day's highest. The line stops where nothing was recorded for a day, and where the
  figure drops, as the limit started again.

## Warning before the weekly limit (D67)

**What was found** (Claude 20.3155.2, 2026-12-29). SecundOh has the figures (D66), but they can be late. Claude asks for them when
it starts, then every 15 minutes only if its own menu bar icon was opened in the last 24 hours; else it stops. Anthropic can change
that from afar. In the 30 days on one Mac, an account passed 80% three times: the records before and after were 5, 37 and 48 hours
apart, so a warning could have come up to that late.

- **When:** a listed Claude's account has used 80% or more of its weekly limit, in a record less than 24 hours old. An older one may
  be from before the limit started again.
- **Only the weekly limit.** The 5-hour one can fill and start again between two records.
- **Once:** not again for that Claude and account until the limit has started again: a record under 80%, or one 7 days after the
  one it warned about. If two Claudes pass it, each has its own notification.
- **Text:** "Claude Work has used 82% of its weekly limit", then "Recorded 10 minutes ago. It may be higher now." A click opens Claude
  Usage. It never suggests going on with another account.
- **Part of the notifications (D57),** with no switch or setting of its own.
- **How:** while notifications are on, SecundOh looks every 5 minutes at the date of each Claude's record, and reads it only if
  that changed. It then also updates the saved copy. Nobody is asked and no sign-in is used.
- **First:** the privacy policy says "once a day" today, so it changes before a release has this (D52).

## Claude Code needs a new sign-in (D68, proposed)

Not approved, no code.

**What was found** (Claude 20.3155.2, 2026-12-29). Claude's server refuses to renew Claude Code's sign-in when the account's own
sign-in is too old, while chats go on working. Claude shows it in the session that can't start: "Sign in again to continue". Outside
that session, it is only in `~/Library/Logs/Claude/main*.log`, which all Claudes write to:

| In the log | Says |
| --- | --- |
| `persisted sessions from <data folder>/claude-code-sessions/<account>/<organization>` | which organization a Claude uses from then on |
| `fresh exchange failed for orgId=<organization> (session_stale_relogin)` | refused |
| `obtained new token for orgId=<organization>` | it works |

On one Mac, a week of logs has two refusals, both as a Claude changed account. They ended by themselves after 8 seconds and 8
minutes, when that Claude changed again. Neither needed a warning.

- **When:** a Claude was refused, still runs and uses the same organization 10 minutes later, and nothing has worked since for that
  organization. So neither case above would have given one.
- **Which Claude:** the one that the first kind of line names. If two use that organization, both are named, as the log doesn't tell
  them apart.
- **Once** for each refusal, until it works, that Claude changes account or it quits.
- **Text:** "Claude Code in Claude Work needs a new sign-in", then "Chats still work. Finish your sessions and unsent messages, then sign out
  and in again there." A click brings that Claude forward. SecundOh never signs anyone in or out (D41).
- **A switch of its own, off at first,** as it reads a log that also holds IDs, folder names and what Claude did. SecundOh looks
  only for the three lines above, keeps them in memory, and never saves, shows or sends them.
- **How:** every minute, only what was added since. At its start, the newest log and the one before: about 20 MB, once.
- **First:** the privacy policy and `SECURITY.md` say so before a release has this (D52).
- **Weakness:** the log isn't documented. If its words change, there are no warnings any more, and SecundOh can't tell.

Tests, with made-up logs: A82 (given after 10 minutes, for the right Claude, and not in the two cases above), A83 (once, and when it
ends), A84 (nothing is read while it is off, and nothing of the log is saved or shown), S25 and W9 (the switch).

## Claude updates with several Claudes open (D64)

Every Claude runs the same `Claude.app`, so one update covers them all. But Claude's updater expects only one to be open.

### What was found (Claude 20.3155.1 and 20.3155.2, 2026-12-28)

- A downloaded update waits in `~/Library/Caches/com.anthropic.claudefordesktop.ShipIt`, with Claude's installer (`ShipIt`)
  running until every Claude has quit. To macOS a second Claude is `/Applications/Claude.app` too, so it counts.
- With a real update, the two Claudes were quit one after the other. The installer waited for the second one, put the
  update in within about a second, and opened nothing. The main Claude's icon then didn't open it, as a second one was
  already open; `open-main.sh` did.
- An idle Claude quits by itself to install an update, 10 minutes after the download at the earliest seen, but not while
  Remote Control is in use. The installer then opens `Claude.app` with no options: the main Claude.
- `ShipItState.plist` stays after an update, but the app that it names is gone.

From these, not seen happen: with two open, the idle one quits, the other keeps the installer waiting, and the first stays
closed. Someone else [reports this](https://github.com/anthropics/claude-code/issues/18435) with three accounts on a Mac.

### Saying that an update waits

While one waits and a second Claude exists, the window says so above the list, with **Update Claude…**. With the
notifications on, it is also notified once for each version, 15 minutes after it was first seen: by then, a Claude that is
alone has usually updated itself.

### Update Claude…

1. A sheet names the Claudes that are open and asks the user to quit them. Each is ticked as it quits. Cancel forgets it all.
2. Once all have quit, SecundOh waits for the installer to end.
3. It opens those that were open: the main one with `open-main.sh`, each second one with its own app, which never starts
   it twice. One opened by the user meanwhile is waited for and opened again like the others.

| If | Then |
| --- | --- |
| Some are still open after 30 minutes | It stops waiting, says so, and opens nothing |
| All have quit, but the installer isn't done after 2 minutes | It opens nothing, as `Claude.app` may be half replaced, and says so. A Claude that isn't listed may still be open |
| The installer ended without putting the update in | It opens them again, and says that Claude wasn't updated |
| `ps` fails | It assumes nothing, and goes on waiting (D13) |

### A second Claude that closes while an update waits

SecundOh can't tell whether it closed itself or the user quit it. So it asks once, in the window, with a notification that
opens it: **Update Claude…**, which then opens that one again too, **Reopen**, or **Leave It Closed**. If the update goes in
meanwhile, it says that Claude was updated, and the choice is to reopen it or not. Claude's log would tell, but it holds much
more than updates, so it isn't read.

### How it knows

- `status.sh` gives `claudeUpdate`: `version`, empty if none waits, and `installing`: `yes`, `no`, or `unknown` if `ps` fails.
- An update waits if `ShipItState.plist` names an app inside the updater's folder with Claude's app ID and a newer version
  than `Claude.app`. Only that app's place, ID and version are read, and nothing there is changed.
- The installer is `ShipIt` from inside `Claude.app`, in the list of `ps`.
- It looks while the window is open or the notifications are on: every 20 seconds while an update waits, every 2 while it
  waits for the Claudes to quit. Otherwise it only checks whether the updater's file or `Claude.app` changed.
- What was open is kept in memory only: if SecundOh ends meanwhile, nothing is opened again.

## SecundOh's own updates (D62)

`self-update.sh`, which only SecundOh runs. On the command line, updating stays `git pull`, then `app/build.zsh --install`.

- **`check`** makes one request, to a fixed address: GitHub's newest release of this repository. It sends nothing about the
  Mac, its Claudes or the version in use, but as with any request GitHub sees the IP address. It prints the version if it
  is newer. Only a plain `X.Y.Z` counts.
- **`get VERSION`** fetches that tag from the repository's own address, also fixed, into
  `~/Library/Caches/io.github.nijaba.secundoh/update`, and runs its `app/build.zsh --for-update`. The folder that the user
  cloned is never touched, so their changes can't be lost, and it stays at its version until they run `git pull`. What
  was built counts only if it is SecundOh, in that version, with an unbroken signature. A failure changes nothing.
- **`start PID`** leaves the swap running by itself, in its own process group, as launchd ends SecundOh's group with it.
  SecundOh then quits, normally, so launchd doesn't start the old one again.
- **`swap PID APP`** is run from the new version. It waits up to a minute for SecundOh to end, moves the old app aside and
  the new one in, starts the login item's SecundOh, then opens the window. If a step fails, the old app is put back
  and opened, and says why. It replaces only SecundOh, in an Applications folder, and never through a link.

The new SecundOh says that it was updated, and updates the second Claudes (D38). Those that run still have to be quit and
reopened.

The daily check runs only while SecundOh does: it isn't a reason to start at login. Without an answer it says nothing and
tries again an hour later. With notifications on, a new version is one of them (D57).

What protects an update is GitHub's encrypted connection and the repository itself: releases aren't signed. That is the
same trust as in the first install. `--for-update` is run by earlier versions, so it must go on working as it does.

## windOh (D16)

Optional since D59 and D63, and the way to mark windows and have shortcuts without the app.

windOh 0.19.1's Second Claude extra reads each Claude's command line with `ps` and marks it if it contains the text in
"Its data folder" (`bundled/ClaudeTint.js`). For an app made here, set:

- Its data folder: `.claude-instances/work/`, with the final slash, so `work2` doesn't match (its command line has
  `.claude-instances/work2/desktop`).
- App that starts it: `Claude Work`.

With `--data`, use the end of that folder, with a final slash. Each further copy gets a row under More Claudes, with its
own label, data folder and color (windOh 0.20.0 or later).

## Limits (for the README)

- Unofficial; Claude may change in a way that breaks it.
- A Claude update goes in only once every Claude has quit (D64). Reopen a second copy from its icon or from SecundOh, or it
  can lose its icon and its separate Code folder.
- Sign in with the other copy closed: `claude://` links can go to the wrong copy.
- Not a sandbox: both copies run as the same macOS user and can read each other's files.
- An Automator app can't do this: Automator runs its script as a separate process, so even `exec` can't make the
  Automator app become Claude; Claude shows up as another Dock icon.

## Not in scope

Copying or patching Claude.app, sharing a single sign-in, Windows or Linux, more than one main Claude location,
migrating a hand-made copy.
