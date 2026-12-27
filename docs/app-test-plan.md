# Test plan: SecundOh, the setup app

Approved by the owner on 2026-12-27. Goes with `app-design.md`. The scripts' tests are in `test-plan.md`. The A rows stay
here, and `app/test.zsh` checks them against the Swift tests, as `tests/run.zsh` does for the scripts.

Swift tests use stand-in scripts and a temporary folder.
They never touch real apps, data, links or the Dock, or use the network.

## Phase 9: the app's trial

`app/test.zsh` fails if one of these has no test, or if a test's ID is in neither table.

| ID | Behavior | Design |
| --- | --- | --- |
| A1 | Each action runs the right script with the right arguments, as a list: a value with spaces, quotes, `;` or `$(...)` arrives unchanged | D34 |
| A2 | Scripts get only the listed environment; `SCL_TEST_TOOLS`, `ANTHROPIC_API_KEY` and `CLAUDE_CONFIG_DIR` set for the app don't reach them; `~/.zshenv` isn't read | D34 |
| A3 | A script that asks for input gets none and ends; the app doesn't hang | D34 |
| A4 | A script with a lot of output on both stdout and stderr finishes, and all of it is received | D34 |
| A5 | A second change can't start while one runs, and quitting waits for it | D34 |
| A6 | The status answer is read for every case of S1 to S4; broken JSON or another `format` shows an error and offers no change | D35 |
| A7 | State `unknown` is never shown as stopped | D35, D13 |
| A8 | Each exit code gives the right next step; an unknown one is shown as a failure, with the script's message | D36 |
| A9 | After a change, successful or not, the state is read again; what is shown comes from that, not from the click | D34 |
| A13 | Data is deleted only when the user typed exactly the copy's name: until then the button is off, and `--delete-data` is never passed without what was typed, unchanged. Removing without it keeps the data | D40, D5 |
| A14 | Remove, for a running copy, asks to quit it; the app sends no quit or other event to Claude | D41 |
| A17 | Outside `/Applications` and `~/Applications`, or run from macOS's temporary place, it only asks to be moved | |
| A20 | With the real scripts, a temporary `HOME` and the stand-in tools: add a copy, see it listed, remove it; its data is kept until its name is typed | D34, D5, D40 |

## Phase 11: every screen

The tests above also cover the actions added then.

| ID | Behavior | Design |
| --- | --- | --- |
| A10 | Update is offered for no version or an older one, and not for the same or a newer one | D37 |
| A11 | Code 11 asks with the folder's name; Cancel runs nothing; accepting runs install again with `--accept-files-in` and that same folder | D39 |
| A21 | Add refuses the name of a listed copy, whatever its case, and points to Edit | D14 |
| A12 | Edit sends only what changed; the name can't be changed | D14 |
| A15 | The router can't be turned on when another app has the links; sign-in choices are those of the status | D31, D24 |
| A16 | No request is made until Check for Updates is clicked, then one, with no name, version or setting in it; no connection, or an answer that can't be read, says so | D42 |
| A18 | The checks while typing agree with the scripts on a shared list of good and bad names, badges and colors | D34, D9 |
| A19 | With the real scripts, a temporary `HOME` and the stand-in tools: add, edit, update, set the router and remove a copy; its data is kept | D34, D5 |
| A22 | Each copy's disk space is shown as `status.sh` gives it, and as unknown, never as zero, without it | D46 |
| A23 | The usage button opens Claude's usage page, a fixed address with nothing about the user or the copy in it | D46 |
| A24 | The main Claude is shown with its state, as unknown if that couldn't be checked; Open runs `open-main.sh`, one at a time, and a failure is shown. No action edits or removes it | D47 |
| A25 | Every Claude shows Claude's own version, which all share. SecundOh's version isn't shown: a second Claude only says when it needs an update, or was made by a newer SecundOh | D49 |
| A26 | The footer names SecundOh and its version, or only the name if the version isn't known, and links to the repository, a fixed address with nothing about the user in it | D50 |
| A27 | Add sends the icon, terminal command and data folder only when they differ from the usual: with nothing changed, install gets the same as before. A folder's name arrives unchanged | D51, D34 |
| A28 | The footer links to the privacy policy, a fixed address with nothing about the user in it | D52 |
| A29 | The guide is shown for a copy that was never signed in, and for no other. Its steps follow the state: other Claudes quit, this one open, signed in; then the user checks the account | D53 |
| A30 | With the link router on, the guide says which Claude to choose instead of asking to quit the others, unless sign-in links always go to another one | D53, D31 |
| A31 | The guide stays, also after the app is reopened, until the user says that it's the right account. Not Now hides it until then. A copy made again after its data was deleted is guided again | D53 |
| A32 | While the guide is shown, the state is read often, without measuring the disk space, which stays as it was | D53 |
| A33 | A Claude that must be reopened says so; the app doesn't quit it | D54, D41 |
| A34 | Add and Edit send the base icon only when it differs: Claude's current one, the orange one, or a picture, whose path arrives unchanged. A picture that is kept isn't sent again | D55 |
| A35 | With the real scripts, a copy made with a picture keeps it through an edit, and another base can be chosen | D55 |
| A36 | Edit can change the data folder, only while that copy isn't running; a folder with files brings the same question as Add; the old data stays | D58, D39 |
| A37 | The reminder names each Claude to reopen, once per update, and says nothing if there is none; the switch shows what `status.sh` says | D57, D54 |
| A38 | The helper reads the list of marks; a line it can't read is left out | D59 |
| A39 | Only normal, visible windows of a marked Claude get a border, not small or transparent ones; a border is raised only when it isn't just above its window | D59 |
| A40 | A border is aimed ahead of a window that moves steadily, and is exactly on one that stopped, jumped or was resized | D59 |
| A41 | The helper knows its program file was replaced, or is gone, and isn't fooled by a file missing for a moment | D59 |
| A42 | The switch runs `borders.sh` and shows the state that is read afterwards, or why it failed; with windOh marking Claudes the app asks first | D59 |

## The build

`app/build.zsh` checks these itself and stops if one fails.

| ID | Behavior | Design |
| --- | --- | --- |
| B1 | The built app holds no personal detail and no path of the build folder (searched before signing), but for the privacy policy's address | D43, D52 |
| B2 | The scripts in the app are the same, byte for byte, as in the commit it was built from | D34 |
| B3 | The version is the same in the app, its scripts and `VERSION` | D37 |
| B4 | Claude's icon isn't in the app or the `.dmg`: the only icon is SecundOh's own, drawn by `app/icon.js` | D4 |
| B5 | No library that doesn't come with macOS is linked or included | D33 |
| B6 | Without `signing.local` it builds an app for this Mac only; its output never has the signing name or team ID | D43 |
| B7 | Signed: `codesign --verify` and `spctl` accept the app and the `.dmg`, and Apple's answer is attached | D32 |
| B8 | `--install` puts the app in `~/Applications` and opens it. It never replaces an app that isn't SecundOh, a link, or a SecundOh that is open. It runs no tests and skips B1, as the app stays on that Mac | D48 |

P1 already searches the repository for personal details. Before phase 10, the organization's name and team ID are added to
its private list, which git ignores.

## By hand on a real Mac

These use a throwaway copy named `Trial`. The owner is told before anything restarts the Dock or takes the links. No
Claude is quit by us.

**Phase 9, unsigned**

- [x] H1: Make, update and remove `Trial` from the app; write down every macOS prompt, word for word. No prompt at all
  (macOS 27.3, built on the same Mac)
- [x] H2: `Trial` has its own Dock icon with the running dot, and a second click brings its window forward
- [x] H3: Copies and the router made earlier with the scripts are listed with the right settings, and are unchanged.
  A copy made by `install.sh` was; the trial doesn't show the router, so H8 checks it
- [x] H4: The main Claude and the other copies keep running, untouched

**Phase 10, signed, on a Mac or user account that never had the project**

- [ ] H5: Download with a browser, open the `.dmg`, drag, open: only macOS's usual question
- [ ] H6: A copy and the router made by it open without a warning, with no quarantine flag on their files
- [ ] H7: The router runs after logging out and in, and a `claude://` link reaches the right copy
- [ ] H8: H1 to H3 again, with the signed app, with Apple's command line tools not installed

**Phase 11, every screen**

- [ ] H9: Everything can be done with the keyboard alone, and with VoiceOver
- [ ] H10: Light and dark mode, larger text, the smallest window size
- [ ] H11: Replace the app with a newer version, then Update All: settings, data and sign-ins are kept
- [ ] H12: Delete the setup app: the copies, commands and router still work
- [ ] H13: Someone who has never seen the project goes from download to signed in with only the app's own text
- [ ] H14: The oldest macOS named in the README, and an Intel Mac if the README says it works there
