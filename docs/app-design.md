# Design: SecundOh, the setup app

Approved by the owner on 2026-12-27. An unsigned trial is built, with part of the screens below. The scripts it uses
are described in `design.md`, and the phases, with what is done, are in `build-plan.md`. The open questions below are
still open.

## What it is

A Mac app that makes, updates and removes second copies of Claude, and sets up the link router, without git or
Terminal. People download a `.dmg` from the GitHub release, drag the app to Applications and open it.

It is a window on top of the existing scripts, which ship inside it and still do all the work. The scripts stay usable
on their own. It is unofficial: not made or supported by Anthropic, and the app says so in its window.

## Decisions

D32 to D54, in [design.md](design.md).

## Open questions for the owner

| ID | Question | Proposal |
| --- | --- | --- |
| Q1 | The app's name. It will carry an organization's name, and "Claude" is Anthropic's trademark. | **SecundOh**, chosen by the owner on 2026-12-27, from the Latin for "second", and used for the whole project since (D45). Always shown with a description that says what it does and that it is unofficial. A quick web, App Store, GitHub and domain search found no other use of that exact name; that isn't legal clearance, and the owner decided on 2026-12-27 to go without a trademark check or a domain. Anthropic's brand rules are read before phase 10. The app is `SecundOh.app`; this document calls it "the setup app", to tell it from the scripts. |
| Q2 | The bundle ID, which can't change after the first public release without macOS treating it as another app. | `io.github.nijaba.secundoh`, if the name stays |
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
status.sh, update.sh       the state of every copy, and updating them all
preview.sh                 draws an icon preview
```

In the built app, the scripts and `lib/` are in `Contents/Resources/scripts/`, in the same layout as the repository.
They are part of what is signed, so they are never changed in place.

A copy or router made by the app doesn't need the app afterwards: everything is copied into it, as today. Deleting the
setup app breaks nothing.

## What the scripts offer

In [design.md](design.md), under "For programs, and all copies at once": `status.sh`, `update.sh`, `preview.sh`, the
exit codes, `--accept-files-in` and `--no-path-check`.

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

**Copies**, the first screen. The main Claude first, with an Open button only (D47). Then a list with each
copy's icon, name, state, Claude's version (D49) and disk space (D46).

- Buttons: Open, Edit and Remove for each. When some need an update, a line above them names them, with Update, or
  Update All for several. It runs `update.sh`, which updates them all.
- No copy yet: a short explanation and one button, Add a Second Claude.
- `Claude.app` missing: says so, and only Remove works.
- State unknown: says it couldn't check, not that the copy is stopped.
- Claude Usage… opens a sheet with the 5-hour and weekly usage of each Claude's account, when Claude recorded it, and a graph
  of 7 days, 30 days or 1 year (D66). Refresh reads it again.
- Messages, such as a new version, are above the list or below it: a title and its buttons, with the explanation after a click
  (D69). They never take the list's room for two Claudes.
- One line below the list says what is on in the background, or what needs the user there, next to Settings….

**Add or edit.** Name, base icon (D55), badge, badge color and a live preview. Under "More options": icon, terminal
command and data folder. When adding, if the main Claude has any: a box to copy its instructions and skills, off at first (D65).

- A name can't be changed later, as it names the app and its folder. The form says so.
- The name and badge are checked while typing: the button stays off and the rule stands out (D61). The script still
  decides. The badge follows the name until the user types one.
- A name that a listed copy already has is refused, pointing to Edit: installing again would reset its badge and color.
- Exit code 11 brings a question that names the folder, says it will be used as it is and never deleted by us. Its
  default button is Cancel.
- After an edit that changes the icon, the Dock restarts; the form says so before Save.
- The data folder can be changed in Edit while that copy is quit (D58). It says where the old data still is (D14).

**Remove.** Says that the app and its terminal command go and the data stays, and where. If the copy is running, it
asks the user to quit it, and the button stays off. A box, off at first, also deletes its data: the chats, sign-in and
settings. It names the folder, says that this can't be undone, and the button stays off until the copy's name is typed
(D40). After a removal that kept the data, the same can be done with Delete Its Data.

**Settings** (D69), a window of its own, from Settings… or Cmd+comma. It has the four switches below, under "In the
background", and the daily check for new versions. It says that SecundOh then starts at login and keeps running, and how to get
its window back. One that is on while SecundOh's hidden part doesn't run has a button that starts it. It closes with the main
window.

**Links** (D22, D60), a switch, with who gets sign-in links (D31) under it. Before turning it on,
it says that Claude's connectors then sign in through the browser, and not to use it if the organization turned off
Claude's links. If another app has the links, it names that app and says to quit and reopen Claude, which takes them
back; until then the switch can't be turned on. If the router app of earlier versions is there, a button moves it into
SecundOh.

**First sign-in** (D53), at the top of the first screen for a copy that was never signed in, until the user says that it
has the right account:

1. Quit the other Claudes: names those that run. Left out when the link router makes it unnecessary, with what to choose
   or avoid instead.
2. Open the new copy.
3. Sign in. Detected from the shape of a folder's name; a button says it otherwise.
4. Check the email address in its account menu, with what to do if it's another account.

Then a card offers to open the main Claude, and to show the copy's app in Finder for the Dock. Not Now hides the steps,
and the list keeps a link to them. While they are shown, the state is read every 2 seconds, without the disk space.

**Colored borders** (D59), a switch. If windOh marks second Claudes too, the app asks before turning them on, as there
would be two borders, and Cancel is the default.

**Notifications** (D57), a switch. Turning it on asks macOS to allow them, and does nothing more if that is refused. A click on
the one about a weekly limit (D67) opens Claude Usage; on any other, the window.

**Claude updates** (D64), above the list while one waits, with Update Claude…, which opens a sheet that says what to do and
names the Claudes to quit. A second Claude that closed meanwhile is named there, with Reopen and Leave It Closed.

**Shortcuts** (D63), a switch that names the keys. If windOh marks second Claudes, the app asks before turning them on, as
both would answer.

**About.** At the bottom of the window: the version, "not made or supported by Anthropic", and links to the repository
and the privacy policy. The menus have Add a Second Claude (Cmd+N), Check for Updates, Help and Privacy
Policy.

Everything works with the keyboard and VoiceOver, in light and dark mode, and no state is shown by color alone. English
only at first.

## Where the app must be

macOS can run an app opened straight from a disk image or the Downloads folder from a hidden, temporary, read-only
place, which soon disappears with the scripts in it. So if the app isn't in `/Applications` or
`~/Applications`, it asks the user to drag it there and offers nothing else.

## Check for updates (D42, D62)

**Check for new versions of SecundOh**, in Settings, is off at first: when on, GitHub is asked once a day while
SecundOh runs. **Check Now** beside it, and **Check for Updates…** in the menu, ask at once and always answer.

If there is a newer version, a line at the top of the window names it, with **Update SecundOh…**. That says what will happen,
with What's New, which opens the release page, and Update. While it is fetched and built, nothing else can be changed. SecundOh then closes and opens again, says
that it was updated, and updates the second Claudes. If it fails, the version in use stays, and an alert says why. How it
works is in `design.md`, "SecundOh's own updates".

A signed app, in phase 10, would be downloaded ready-made instead of built.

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

Without `app/signing.local`, it stops after step 3 with an app for this Mac only, so anyone can build it. The
notarization password is in the login keychain, never in a file. The script doesn't print the signing name or team ID.
It never uploads to GitHub: publishing stays a separate step that the owner approves.

## Privacy

- The app keeps no log. Of its own, it keeps its window's position, which copies' setup is finished (D53) and the last
  notifications given (D57), and a year of each Claude's usage (D66). What runs hidden is kept in the login item (D60).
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
- A copy started outside `~/Applications`, or made by other means, isn't listed, except as a choice for sign-in links.
- If the organization's membership ends, no new version can be signed. The published ones should keep opening.
- Two ways to do the same thing means more to test for each release.

## Not in scope

The Mac App Store, automatic updates, a menu bar item, usage limits, settings for windOh, moving data between copies,
other languages, and everything `design.md` already leaves out.

## Phases

8 to 12, in [build-plan.md](build-plan.md). The owner decides whether to go on after the unsigned trial (phase 9),
before anything is paid.
