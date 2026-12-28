# Test plan

Each test's name starts with its ID. Tests run with `HOME` set to a temporary folder and stand-ins for Claude, `ps`,
`osascript`, `lsregister`, `killall`, `launchctl` and `mv`, so they never touch the real apps, data or Dock. `tests/run.zsh` checks
that every ID here is used and every used ID is here. `<inst>` is `~/.claude-instances/<slug>`. The temporary `HOME` is resolved with `pwd -P`, as install does.

| ID | Behavior | Design |
| --- | --- | --- |
| L1 | Fresh start: Claude is exec'd with `--user-data-dir=<inst>/desktop` and `CLAUDE_CONFIG_DIR=<inst>/code`; a missing instance folder is recreated with a marker | D1, D8, D10 |
| L2 | Already running → no new Claude; reopen sent to that process ID | D2 |
| L3 | Only the main Claude running (no `--user-data-dir`) → starts a new one | D2 |
| L4 | `work2` running, launching `work` → starts `work`; and the other way round | D2 |
| L5 | A Claude helper process with the same folder is ignored | D2 |
| L6 | Claude.app missing → alert, exit non-zero, nothing exec'd | |
| L7 | `ps` fails → alert, nothing exec'd | D13 |
| L8 | Reopen fails → alert telling to click the Dock icon | |
| L9 | SecundOh runs in the background: the app's program starts it if it was stopped or not loaded, also when that copy is already running; no login item: nothing; can't be started: Claude opens all the same | D27, D60 |
| I1 | Install makes the app (bundle ID, name, program, recorded settings), `<inst>/desktop`, `<inst>/code` and a marker holding the slug; registers it; no Dock restart | D8, D10 |
| I2 | Names other than 1 to 30 ASCII letters and digits refused, nothing created | D9 |
| I3 | Valid names: case kept in the app name, lowercase slug; 30 characters accepted | D9 |
| I4 | Reinstall updates the program and keeps files in the data folders | D5 |
| I5 | Refuses to overwrite an app without the marker key; leaves it unchanged | |
| I6 | Claude.app missing → refused | |
| I7 | `--data`, `--badge`, `--color`, `--no-icon` respected; bad values refused; the icon is drawn with the badge and color; no picture drawn → stops before resizing, nothing changed | |
| I8 | Reinstall keeps the recorded folder, badge, color and icon choice; a new `--data` says where the old data is | D14 |
| I9 | A name whose slug another name uses, ignoring case, refused (`Work` then `WORK`) | D9 |
| I10 | Every script passes `zsh -n`; the generated program too | |
| I11 | `--data` refused, compared by inode or ignoring case (`~/.Claude`, a removed folder typed in another case): home, `~/.claude` and inside it, the main Claude's data and inside it, their parents, another app's folder, inside it, or containing it; a name that only starts the same is fine | D11, D18 |
| I12 | Marker only on a folder install created or found empty; a folder with content needs `yes` typed in a terminal, isn't marked, and is refused without a terminal or with another answer; a marker for another slug and a symbolic link below the home folder are refused | D10, D17 |
| I13 | A failed move of the new app puts the old app back unchanged; no temporary folder left | D12 |
| I14 | Reinstall while that copy runs says to quit and reopen; when `ps` fails it says it couldn't check | D13 |
| I15 | With `SCL_TEST_TOOLS` set, install and uninstall warn; without it the launcher gets only the real system paths | D15 |
| I16 | A home folder given through a symbolic link: the real paths are recorded and used, and `--data` under the link's name is accepted | D17 |
| U1 | Uninstall removes the app, unregisters it, keeps the data, and prints the exact delete command (with `--data` when custom) | D5, D20 |
| U2 | Uninstall refuses an app without the marker key, a running copy, and when `ps` fails | D13 |
| U3 | `--delete-data` with the name typed deletes `desktop/`, `code/` and the marker, then the empty folder; another file in it is kept and named; another answer removes nothing | D5, D19 |
| U4 | `--delete-data` without a terminal refuses and removes nothing | D5 |
| U5 | `--delete-data` keeps a folder without our marker, with another slug's marker, or that is a symbolic link (and its target) | D10 |
| U6 | With the app gone, `--delete-data` (default folder or `--data`) deletes only what's ours after the typed name; refuses, deleting nothing, if a Claude uses the folder, `ps` fails, another installed copy uses it, the folder is missing, unmarked, marked for another slug or a link; `--data` without `--delete-data` refused | D20 |
| I17 | A reinstall with the same icon neither restarts the Dock nor mentions it; a changed icon restarts it, or with `--no-dock-restart` says the old one may show | D21 |
| I18 | Install and update make `~/.local/bin/claude-<slug>`: it runs the `claude` on the `PATH`, else the one in `~/.local/bin`, with `CLAUDE_CONFIG_DIR=<inst>/code`, the arguments and other variables unchanged, and its exit code; a folder with a space works; if that bin folder isn't on the `PATH`, install says what to add and edits nothing | D30 |
| I19 | `--no-command` makes none and removes ours, and is kept by a reinstall; `--command` makes it again | D30 |
| I20 | A file, link or folder of that name that isn't ours, another copy's command, or a command of that name elsewhere on the `PATH`: left alone, none made, install says so and succeeds | D30 |
| I21 | The command without Claude Code, or with the `code/` folder gone: says why, fails, creates nothing | D30 |
| U7 | Uninstall removes our command and leaves one that isn't ours; `--delete-data` with the app gone removes it too; a refused or canceled uninstall keeps it | D30 |
| R1 | `install` makes the login item with the links on, starts SecundOh and takes `claude://`; again, nothing is restarted; without SecundOh it ends with 16 and changes nothing; if it can't start, Claude keeps the links | D22, D24, D60 |
| R2 | `install` and `uninstall` refuse a login item of that name that isn't ours, and leave alone an app that isn't the earlier router | D22 |
| R3 | `uninstall` turns the links off, then gives `claude://` back; SecundOh goes on running if something else is on; copies and data untouched | D22, D60 |
| R4 | `uninstall` leaves `claude://` alone if another app has it, and works when SecundOh is already gone | D24 |
| R5 | `status` tells apart off, stopped, running, and another app having `claude://` | D24 |
| R11 | `install` never takes `claude://` from another app (15) | D24 |
| R13 | `install.sh` and `uninstall.sh` ignore the login item. The list of running copies ignores Claude's helpers, gives each one's data folder, and names a copy made elsewhere by its short folder name, or the whole folder if two names match | D22, D25, D28 |
| R18 | `router.sh sign-in` records `ask`, `last` or a known copy, without a restart; an unknown or ambiguous name, or the links off, is refused and changes nothing; `install` keeps it, `status` says it, `uninstall` forgets it | D31 |
| R20 | `install` replaces the router made until 0.5.0: SecundOh first runs, then the earlier app and login item go, with the sign-in setting kept; without SecundOh, or if it can't start, the earlier one stays as it was; `uninstall` removes it too | D60 |
| S1 | `status.sh --json` is valid JSON with every field of the design, for no copy, one and several, with and without the router; `status.sh` says the same in text | D35 |
| S2 | A home folder with a space, quotes, a backslash or an accent comes out right in the JSON | D35 |
| S3 | `running` is `yes`, `no`, or `unknown` when `ps` fails; `work2` running doesn't make `work` running | D35, D13 |
| S4 | `links` tells apart the router, Claude, none and another app, which is named; if that can't be read it is `unknown`, and the copies are still listed | D35 |
| S5 | `status.sh` changes no file, reads none inside a data folder (an unreadable one gives the same answer), and lists no app without the marker key | D35, D41 |
| S6 | `signInChoices` are exactly the copies that `router.sh sign-in` accepts; none without the router or when `ps` fails | D35, D31 |
| S7 | Each case in the exit code table ends with its code, in every script where it can happen, and still says why on stderr | D36 |
| S8 | `VERSION` equals the newest version in `CHANGELOG.md`; install and `router.sh` record it; a reinstall records the new one | D37 |
| S9 | `update.sh` updates every copy and the router, and keeps their data and every recorded setting, `--no-icon`, `--no-command`, a custom folder and the sign-in setting included | D38 |
| S10 | `update.sh`: one failure doesn't stop the others, is named, and the exit code is 1; no router is installed if there was none; nothing to update succeeds | D38 |
| S11 | `update.sh` restarts the Dock once if any icon changed, else not at all; names the running copies to quit and reopen | D38, D21, D13 |
| S12 | `update.sh` leaves a copy or router made by a newer version unchanged, and says so; versions compare as numbers (0.10.0 is newer than 0.9.0) | D37, D38 |
| S13 | `preview.sh` draws with the badge and color given, refuses the same bad values as install, never replaces a file, and changes nothing else | D34 |
| S14 | `status.sh --sizes` gives the space each copy's data takes, in both answers; none for a folder that is missing or can't be measured whole; without the option it isn't given | D46 |
| S15 | `status.sh` gives the main Claude's folder and state: `yes` only for a Claude without `--user-data-dir` or with the main folder, `no` when only copies run, `unknown` when `ps` fails; `--sizes` measures it | D47, D13 |
| S16 | `open-main.sh` brings the main Claude's own process forward, not a copy's; starts a new one if only copies run; starts nothing if it already runs, if `ps` fails (14) or without `Claude.app` (12) | D47, D13 |
| S17 | `status.sh` says that a copy was signed in only if a folder named after an account ID is there, `unknown` if it can't look, and never gives the ID | D53 |
| S18 | `status.sh` asks to reopen a Claude only if it runs another program file than the one in `Claude.app`; not if it's stopped or that can't be checked | D54 |
| I22 | `--accept-files-in` naming the folder in use makes the copy without a terminal, and the folder stays unmarked; naming another folder, or none, is refused with 11 | D39 |
| I23 | `--accept-files-in` overrides nothing else: the folders of D11, another copy's folder and a symbolic link are still refused | D39, D11 |
| I24 | `--no-path-check`: the command is made, the message says "if Terminal doesn't find it", and a file that isn't ours is still left alone | D30 |
| I25 | `--base` and `--picture` choose what is under the badge: Claude's current icon by default, the one in the file `Claude.app` names, or the picture, cropped to the icon's shape; the last one given counts; a bad value, a missing file and a file that isn't a picture are refused, with nothing changed | D55 |
| I26 | A reinstall and `update.sh` keep the base icon, also when the original picture is gone, and with the icon turned off and on; the kept copy holds no details of the original; another base removes it | D55, D14 |
| I27 | Nothing is drawn outside the icon's shape, the badge included, with any badge text | D56 |
| I28 | The badge text is black on a light color, white on a dark one | D61 |
| S19 | `status.sh` gives the base icon, `claude` for a copy made before that choice; `preview.sh` draws each one and refuses the same bad values | D55 |
| S20 | `reminder.sh` turns the notifications on and off, and `status.sh` says which; doing either twice is fine | D57 |
| U8 | `uninstall.sh --delete-data` still refuses without a terminal, whatever other options than `--typed-name` are given | D40, D5 |
| U9 | `--typed-name` stands for typing the name: only the exact name counts, anything else removes nothing (code 2); a running copy and a folder that isn't provably ours are still kept; it only goes with `--delete-data` | D40, D5, D10 |
| R19 | Scripts with the quarantine flag make a copy and a router whose files don't have it | D32 |
| P1 | No personal details in tracked files or commit authors, but for the privacy policy's address | D52 |
| S22 | `status.sh` says whether the borders are on, drawn, and whether windOh marks Claudes too, which it doesn't if its file is missing, damaged or says no | D59 |
| W1 | `borders.sh on` puts the borders in the login item and starts SecundOh; it doesn't touch the links; `status` says so | D59, D60 |
| W2 | `borders.sh off` leaves nothing behind when nothing else is on; it succeeds if they were off, or if SecundOh is gone | D59, D60 |
| W3 | Without a SecundOh that can run hidden in an Applications folder, `on` ends with 16; a login item that isn't ours is left alone (13); if starting fails, it says so and nothing is left | D60, D22 |
| W4 | `lib/marks.zsh` gives the running second Claudes, with name and color: not the main one, helpers, stopped ones or a longer folder name; it fails if `ps` does | D59, D13 |
| W5 | With windOh marking Claudes, `on` says there will be two borders, and windOh's file is unchanged | D59 |
| W6 | Borders, links and notifications share one login item: each is turned on and off without changing the others or restarting SecundOh; the last one off removes it; a SecundOh that moved or had stopped is started | D60 |
| W7 | Everything turned off while SecundOh's window is open: the login item goes, the window stays | D60 |
| W8 | `shortcuts.sh` turns the shortcuts on and off beside the others; `status.sh` says so; with windOh's it says that both have them | D63, D60 |
| S23 | `status.sh` gives a Claude update that waits only if the updater's file names an app in its own folder, with Claude's ID and a newer version; a missing or damaged file, or an odd version, is none; `installing` follows Claude's own installer, `unknown` if `ps` fails; nothing there is changed | D64 |
| I29 | `--copy-setup` copies `CLAUDE.md` and each skill, rule, agent, command and output style, with permissions; never sign-in, chats, settings, plugins, `skills/synced`, hidden or unknown names; the main folder is unchanged, and no file's text is shown | D65 |
| I30 | Without the option, or if the install is refused, nothing is copied; with nothing to copy, it says so; an update copies nothing | D65 |
| I31 | What is already there is kept and named, and the rest is added; nothing is written through a link in the new folder | D65 |
| I32 | An entry that is a link stays one to the same place, also a relative one, and is named; a whole folder that is a link has its contents copied | D65 |
| I33 | An entry that can't be copied leaves nothing behind, is named, and the rest and the app are made; a file that `CLAUDE.md` loads and wasn't copied is told | D65 |
| S24 | `status.sh` says whether there is something to copy, only if there is | D65 |

## SecundOh's own updates

| ID | Behavior | Design |
| --- | --- | --- |
| V1 | `self-update.sh check` prints the newest release's version only if it is newer; one request to a fixed address, with nothing of this Mac in it; nothing is changed | D62 |
| V2 | No answer, or one that names no plain version, fails and says so | D62 |
| V3 | `get` fetches that release from the project's address and builds it apart: the installed app isn't touched | D62 |
| V4 | `get` refuses a version that isn't newer, a release or app that isn't what it says, and a failed build, and says why; without Xcode it says so | D62 |
| V5 | `swap` waits for SecundOh to end, replaces it, notes the version, starts the login item again and opens it | D62, D60 |
| V6 | If SecundOh doesn't end or can't be replaced, the old one stays and is opened again with the reason. Another app, a link or another place is left alone | D62 |
| V7 | `start` returns before SecundOh ends, and the swap goes on without it | D62 |
