# Test plan: the setup app (draft)

**Status: proposed on 2026-12-27, not approved.** Goes with `app-design.md`. These IDs are kept out of `test-plan.md`
for now, because `tests/run.zsh` fails when an ID there has no test. Each phase moves its script rows there together with
its tests. The A rows stay here, and `app/test.zsh` checks them against the Swift tests in the same way.

Script tests run as today, with a temporary `HOME` and stand-ins. Swift tests use stand-in scripts and a temporary folder.
Neither touches real apps, data, links or the Dock, or uses the network.

## Phase 8: scripts

| ID | Behavior | Design |
| --- | --- | --- |
| S1 | `status.sh --json` is valid JSON with every field of the design, for no copy, one and several, with and without the router; `status.sh` says the same in text | D35 |
| S2 | A home folder with a space, quotes, a backslash or an accent comes out right in the JSON | D35 |
| S3 | `running` is `yes`, `no`, or `unknown` when `ps` fails; `work2` running doesn't make `work` running | D35, D13 |
| S4 | `links` tells apart the router, Claude, none and another app, which is named; if that can't be read, the copies are still listed | D35 |
| S5 | `status.sh` changes no file, reads none inside a data folder (an unreadable one gives the same answer), and lists no app without the marker key | D35, D41 |
| S6 | `signInChoices` are exactly the names that `router.sh sign-in` accepts | D35, D31 |
| S7 | Each case in the exit code table ends with its code, in every script where it can happen, and still says why on stderr | D36 |
| S8 | `VERSION` equals the newest version in `CHANGELOG.md`; install and `router.sh` record it; a reinstall records the new one | D37 |
| S9 | `update.sh` updates every copy and the router, and keeps their data and every recorded setting, `--no-icon`, `--no-command`, a custom folder and the sign-in setting included | D38 |
| S10 | `update.sh`: one failure doesn't stop the others, is named, and the exit code is 1; no router is installed if there was none; nothing to update succeeds | D38 |
| S11 | `update.sh` restarts the Dock once if any icon changed, else not at all; names the running copies to quit and reopen | D38, D21, D13 |
| S12 | `update.sh` leaves a copy or router made by a newer version unchanged, and says so; versions compare as numbers (0.10.0 is newer than 0.9.0) | D37, D38 |
| S13 | `preview.sh` draws with the badge and color given, refuses the same bad values as install, never replaces a file, and changes nothing else | D34 |
| I22 | `--accept-files-in` naming the folder in use makes the copy without a terminal, and the folder stays unmarked; naming another folder, or none, is refused with 11 | D39 |
| I23 | `--accept-files-in` overrides nothing else: the folders of D11, another copy's folder and a symbolic link are still refused | D39, D11 |
| I24 | `--no-path-check`: the command is made, the message says "if Terminal doesn't find it", and a file that isn't ours is still left alone | D30 |
| U8 | `uninstall.sh --delete-data` still refuses without a terminal, whatever other options are given | D40, D5 |
| R19 | Scripts with the quarantine flag make a copy and a router whose files don't have it | D32 |

## Phases 9 to 11: the app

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
| A10 | Update is offered for no version or an older one, and not for the same or a newer one | D37 |
| A11 | Code 11 asks with the folder's name; Cancel runs nothing; accepting runs install again with `--accept-files-in` and that same folder | D39 |
| A12 | Edit sends only what changed; the name can't be changed | D14 |
| A13 | No screen or action passes `--delete-data`; after Remove, the command shown is the one the script printed | D40 |
| A14 | Remove, for a running copy, asks to quit it; the app sends no quit or other event to Claude | D41 |
| A15 | The router can't be turned on when another app has the links; sign-in choices are those of the status | D31, D24 |
| A16 | No request is made until Check for Updates is clicked, then one, with no name, version or setting in it; no connection, or an answer that can't be read, says so | D42 |
| A17 | Outside `/Applications` and `~/Applications`, or run from macOS's temporary place, it only asks to be moved | |
| A18 | The checks while typing agree with the scripts on a shared list of good and bad names, badges and colors | D34, D9 |
| A19 | With the real scripts, a temporary `HOME` and the stand-in tools: add, edit, update, set the router and remove a copy; its data is kept | D34, D5 |

## The build

`app/build.zsh` checks these itself and stops if one fails.

| ID | Behavior | Design |
| --- | --- | --- |
| B1 | The built app holds no personal detail and no path of the build folder (searched before signing) | D43 |
| B2 | The scripts in the app are the same, byte for byte, as in the commit it was built from | D34 |
| B3 | The version is the same in the app, its scripts and `VERSION` | D37 |
| B4 | Claude's icon isn't in the app or the `.dmg` | D4 |
| B5 | No library that doesn't come with macOS is linked or included | D33 |
| B6 | Without `signing.local` it builds an app for this Mac only; its output never has the signing name or team ID | D43 |
| B7 | Signed: `codesign --verify` and `spctl` accept the app and the `.dmg`, and Apple's answer is attached | D32 |

P1 already searches the repository for personal details. Before phase 10, the organization's name and team ID are added to
its private list, which git ignores.

## By hand on a real Mac

These use a throwaway copy named `Trial`. The owner is told before anything restarts the Dock or takes the links. No
Claude is quit by us.

**Phase 9, unsigned**

- [ ] H1: Make, update and remove `Trial` from the app; write down every macOS prompt, word for word
- [ ] H2: `Trial` has its own Dock icon with the running dot, and a second click brings its window forward
- [ ] H3: Copies and the router made earlier with the scripts are listed with the right settings, and are unchanged
- [ ] H4: The main Claude and the other copies keep running, untouched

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
