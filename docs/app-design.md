# Design: the setup app (draft)

**Status: proposed on 2026-12-27, not approved.** Nothing here is built. Until the owner approves it, `design.md` alone
is the source of truth. On approval, the decisions below move there with their date, and the phases to `build-plan.md`.

## What it is

A Mac app that makes, updates and removes second copies of Claude, and sets up the link router, without git or
Terminal. People download a `.dmg` from the GitHub release, drag the app to Applications and open it.

It is a window on top of the existing scripts, which ship inside it and still do all the work. The scripts stay usable on
their own. It is unofficial: not made or supported by Anthropic, and the app says so in its window.

## Proposed decisions

| ID | Decision |
| --- | --- |
| D32 | A Swift app, signed with an organization's Apple Developer account and notarized by Apple, shipped as a `.dmg`. Not on the Mac App Store: its sandbox would block the work. |
| D33 | D3 is narrowed. The scripts, and what users need, stay "zsh and tools that ship with macOS". Building the app needs Xcode. No third-party library or build tool. |
| D34 | The scripts hold every rule and do every change. The app only runs them, and never writes, moves or deletes a copy, its data or the router itself. |
| D35 | A new `status.sh` tells the state of everything made here, as text or as JSON. The app reads nothing else about copies. |
| D36 | Scripts end with a distinct exit code for each case the app must tell apart. The app shows the script's own message. |
| D37 | Each copy and the router record the version that made them. |
| D38 | A new `update.sh` updates every copy and the router, keeping their settings. |
| D39 | A folder that already has files can be confirmed outside a terminal, only by naming that exact folder again (amends D10). |
| D40 | The app never deletes data. It shows the command that does, to run in Terminal, where the name is typed (D5 unchanged). |
| D41 | The app never quits, reopens or signs in a copy of Claude, and never reads inside a data folder. |
| D42 | It uses the network only when the user clicks "Check for updates". No tracking, no crash reports, no automatic update. |
| D43 | The organization's name and Apple team ID are never in the repository. They are in the signature of the published app, where anyone can read them. |
| D44 | The app is signed on the owner's Mac. The signing key is never given to GitHub or any other service. |

## Open questions for the owner

| ID | Question | Proposal |
| --- | --- | --- |
| Q1 | The app's name. "Claude" is Anthropic's trademark, and the app will carry an organization's name. | A name without "Claude", and "for Claude, unofficial" in the description. Read Anthropic's brand rules first. This document says "the setup app" until then. |
| Q2 | The bundle ID, which can't change after the first release without macOS treating it as another app. | `io.github.nijaba.` followed by the name chosen in Q1 |
| Q3 | The oldest macOS it opens on. | macOS 14, for Apple silicon and Intel; the README says which were really tested |
| Q4 | May the repository's public links to the owner's other sites stay, now that the signature names an organization? | Yes, if the owner is fine with the two being connected |

## Parts

```
app/
  Package.swift            a Swift package: no Xcode project file
  Sources/SetupCore/       runs the scripts, reads their answers, decides what each screen offers; no window code
  Sources/SetupApp/        the windows (SwiftUI)
  Tests/SetupCoreTests/    tests of SetupCore, with stand-in scripts
  build.zsh                builds, checks, signs, notarizes and packs the app
  test.zsh                 runs the Swift tests and checks their IDs against the plan
  signing.local            signing name and notarization profile; ignored by git (`*.local`)
VERSION                    the version, read by the scripts and by build.zsh
status.sh, update.sh       new scripts (below)
preview.sh                 draws an icon preview (below)
```

In the built app, the scripts and `lib/` are in `Contents/Resources/scripts/`, in the same layout as the repository. They
are part of what is signed, so they are never changed in place.

A copy or router made by the app doesn't need the app afterwards: everything is copied into it, as today. Deleting the
setup app breaks nothing.

## Changes to the scripts

These come first and are useful without the app.

### `status.sh` (D35)

```
./status.sh           a short text for people
./status.sh --json    the same for programs
```

It changes nothing. The JSON is made with `plutil`, so that any character in a path is written correctly:

| Field | Value |
| --- | --- |
| `format` | 1; raised if a field changes meaning or goes away |
| `version` | the scripts' version |
| `claude` | `installed` (true or false) and `version` of `/Applications/Claude.app` |
| `copies` | for each app made by install: `name`, `app`, `data`, `dataExists`, `badge`, `color`, `icon`, `command`, `version`, `running` |
| `router` | `installed`, `running`, `links` (`router`, `claude`, `none` or `other`), `linksApp`, `signIn`, `version`, `signInChoices` |

- `running` for a copy is `yes`, `no` or `unknown`. `unknown` means `ps` failed; it is never shown as "not running" (D13).
- `version` is empty for a copy or router made before D37.
- `signInChoices` are the names `router.sh sign-in` would accept now.
- If one part can't be read, it says so for that part and still gives the rest.
- It reads `Info.plist` files, `ps` and whether the data folder exists, and nothing inside a data folder.

### Exit codes (D36)

Same for every script. The text on stderr doesn't change, so it still explains everything to a person.

| Code | Meaning |
| --- | --- |
| 0 | Done |
| 1 | Any other failure |
| 2 | Wrong option or name |
| 10 | That copy is running |
| 11 | The data folder already has files and needs confirming |
| 12 | `Claude.app` isn't in `/Applications` |
| 13 | Something of that name wasn't made by these scripts |
| 14 | Couldn't check what is running |
| 15 | An app other than Claude has the `claude://` links |

### Version (D37)

`VERSION` holds the version, the same as the newest one in `CHANGELOG.md`. Install and `router.sh` record it as
`SCLVersion` in the `Info.plist` they write.

- No recorded version, or an older one: an update is available.
- A newer one, made by a later release: nothing offers to update it, and `update.sh` leaves it alone and says so.

### `update.sh` (D38)

It runs `install.sh` for each copy, then `router.sh install` if the router is installed, all with their recorded settings.

- One that fails doesn't stop the others. It lists what was updated and what wasn't, and ends with 1 if any failed.
- It never installs a router that isn't there.
- The Dock is restarted at most once, at the end, and only if an icon changed (D21).
- Copies that are running are updated and listed as needing to be quit and reopened (D13).
- In a git clone it doesn't run `git pull`: it updates to the scripts it is part of.

### A folder with files in it (D39)

`install.sh --accept-files-in FOLDER` stands for typing `yes`. It counts only if `FOLDER` is the same folder as the one
being used (D18), so it can't confirm a folder the user wasn't shown. There is no general "yes to everything" option.
Every other rule holds: the folder isn't marked, so it is never deletable by us, and D11 still refuses the main Claude's
folders.

### Icon preview

`preview.sh --badge TEXT --color HEX FILE` draws the icon with the same `lib/icon.js` as install, so the preview can't
differ from the result. It checks the badge and color as install does, and refuses to replace a file that exists.
Drawing one took 0.35 seconds in a test.

### Smaller changes needed because an app runs them

- **The `PATH`.** An app doesn't have the user's Terminal `PATH`, so install would wrongly say that `~/.local/bin` isn't on
  it, and couldn't see a command of the same name elsewhere. `install.sh --no-path-check` skips both and says instead:
  "If Terminal doesn't find it, add this line." The app never runs the user's shell files to find out.
- **The "downloaded" flag.** `cp` keeps macOS's quarantine flag, even with `-X` (checked on macOS 27.3). `router.sh`
  copies `router.js` that way, so it writes it with `cat`, as install does for the launcher.

## How the app runs a script

- As `/bin/zsh -f <script>`, with the arguments as a list, never as one line of shell text. `-f` skips the user's
  `~/.zshenv`, which could change how the script behaves.
- With a fresh environment: `HOME`, `USER`, `LOGNAME`, `TMPDIR`, `LANG` and the system `PATH`. So nothing else passes
  through, `SCL_TEST_TOOLS` and keys such as `ANTHROPIC_API_KEY` included.
- With no terminal and empty input, so a script can never wait for an answer that won't come.
- One change at a time: other buttons are off until it ends. Quitting waits for it. It is never killed halfway.
- It shows the script's message as it is, and picks what to offer next from the exit code. An unknown code is a failure.
- After each change, and when the app comes forward, it runs `status.sh --json` again. It never assumes a change worked.
- An answer it can't read, or with another `format`, shows an error and offers no change.

It opens a copy by asking macOS to open that copy's app, as a click in Finder does.

## Screens

**Copies**, the first screen. A list with each copy's icon, name, state and version.

- Buttons: Open, Edit, Update, Remove, and Update All when more than one thing can be updated.
- No copy yet: a short explanation and one button, Add a Second Claude.
- `Claude.app` missing: says so, and offers only Remove.
- State unknown: says it couldn't check, not that the copy is stopped.

**Add or edit.** Name, badge, color and a live preview. Under "More options": icon, terminal command and data folder.

- A name can't be changed later, as it names the app and its folder. The form says so.
- The name, badge and color are checked while typing, for quick help only. The script decides.
- Exit code 11 brings a question that names the folder, says it will be used as it is and never deleted by us. Its
  default button is Cancel.
- After an edit that changes the icon, the Dock restarts; the form says so before Save. A checkbox skips it.
- If the data folder changes, it says where the old data still is (D14).

**Remove.** Says that the app and its terminal command go and the data stays, and where. If the copy is running, it asks
the user to quit it. Afterwards it shows the command that deletes the data, with a Copy button (D40). That command needs
the setup app to stay where it is, and the text says so.

**Links.** Router on or off, and who gets sign-in links (D31). Before turning it on, it says that macOS may show a
background item notice, that Claude's connectors then sign in through the browser, and not to use it if the organization
turned off Claude's links. If another app has the links, it names that app and the switch is off.

**First sign-in**, shown after a copy is made and from the Help menu:

1. Quit the other Claude, or turn on the router.
2. Open the new copy and sign in with the other account.
3. Check the email in its account menu.
4. Drag the copy from the list to the Dock to keep it there.

**About.** Version, licence, "not made or supported by Anthropic", a link to the repository, and Check for Updates.

Everything works with the keyboard and VoiceOver, in light and dark mode, and no state is shown by color alone. English
only at first.

## Where the app must be

macOS can run an app opened straight from a disk image or the Downloads folder from a hidden, temporary, read-only
place. The delete command of `uninstall.sh` would then name a path that soon disappears. So if the app isn't in `/Applications` or
`~/Applications`, it asks the user to drag it there and offers nothing else.

## Check for updates (D42)

One request to GitHub's public list of releases for this repository, only on a click. It sends no name, version, ID or
setting beyond what any web request shows. If there is a newer version, it offers to open the release page in the browser.
The user downloads and replaces the app, then clicks Update All.

## Building and signing

`app/build.zsh` runs on the owner's Mac:

1. `zsh tests/run.zsh` and `zsh app/test.zsh` pass, and there are no uncommitted changes.
2. Build for both processors, assemble the app and copy in the scripts.
3. **Search the built app for personal details** (the list used by P1) and for the build folder's path. A Swift program
   holds the full path of its source folder, username included, even after `strip` (checked). So the build
   replaces that path, and stops if any is found.
4. Sign with the hardened runtime and a timestamp, and no special permissions.
5. Make the `.dmg`, sign it, send it to Apple for notarization, attach Apple's answer, and check it with `spctl`.
6. Print its SHA-256 for the release notes.

Without `app/signing.local`, it stops after step 3 with an app for this Mac only, so anyone can build it. The notarization
password is in the login keychain, never in a file. The script doesn't print the signing name or team ID. It never uploads
to GitHub: publishing stays a separate step that the owner approves.

## Privacy

- The app keeps no log and no settings of its own, apart from its window's position.
- Notarization sends the app to Apple. It holds nothing about the user or the owner beyond the signature.
- Everyone who downloads the app can read the organization's name.
- Claude's icon is never in the app, the `.dmg` or the repository. The app shows the installed one, read on that Mac. No
  screenshot of it is published.

## What a trial must prove

Each could change or stop the plan, so they come before the screens. The first group needs no Apple account.

**Unsigned, on the owner's Mac**

- The app can make, update and remove a throwaway copy without a puzzling macOS prompt. Since macOS 13, an app that
  changes other apps can need "App Management" permission. These copies are in `~/Applications` and unsigned, so
  the result isn't known.
- A copy it makes has its own Dock icon, and comes forward on a second click.
- Copies and a router made earlier with the scripts are listed with the right settings.

**Signed, on a Mac or user account that has never had the project**

- The `.dmg` and the app open with only macOS's usual "downloaded from the Internet" question.
- A copy and a router made by it open with no warning, and none of their files have the quarantine flag.
- The router, compiled on that Mac, starts at login and gets the links.
- All of it works without Apple's command line tools.

## Limits

- The user still has to replace the app and click Update All for a new version.
- Deleting data still needs Terminal.
- A copy started outside `~/Applications`, or made by other means, isn't listed, except as a choice for sign-in links.
- If the organization's membership ends, no new version can be signed. The published ones should keep opening.
- Two ways to do the same thing means more to test for each release.

## Not in scope

The Mac App Store, automatic updates, a menu bar item, usage limits, settings for windOh, moving data between copies,
other languages, and everything `design.md` already leaves out.

## Phases

One at a time. Each starts with its tests, which fail first. Publishing, pushing and merging are asked each time.

| Phase | What | Cost | Ends when |
| --- | --- | --- | --- |
| 8 | Scripts: status, exit codes, version, update, D39, preview | None | Tests pass; released as 0.5.0 |
| 9 | Unsigned trial: a bare window that lists, makes and removes a copy | None | The first group above is answered; **the owner decides whether to go on** |
| 10 | Apple account, then the same trial signed | About $99 a year | The second group is answered |
| 11 | Every screen, with tests | None | Tests and the manual checks pass |
| 12 | README, blog post, release | None | Published |

Before phase 10, the owner checks Apple's current rules for organizations. As remembered, not checked: a registered
legal entity, a D-U-N-S number, authority to sign for it, and a website and email address on its own domain. The D-U-N-S
number can take days or longer, so it is worth asking for during phase 8.
