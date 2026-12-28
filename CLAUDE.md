# SecundOh (formerly second-claude-launcher)

zsh scripts, and a Mac app that runs them, to make further copies of the Claude desktop app, each with its own account,
data and Dock icon. For people with two or more Claude accounts on one Mac.

- `docs/design.md` is the source of truth for behavior. Read the relevant section before changing code.
- `docs/build-plan.md` lists the phases in order. Work on the current phase only, and tick boxes as items pass.
- `docs/test-plan.md` lists every test ID.
- `docs/app-design.md` and `docs/app-test-plan.md`: the setup app, approved; its unsigned trial is phase 9.
- `README.md` is for people who use the app. The command line, link router and windOh are in `docs/advanced.md`.

## Firm constraints

Decided by the owner. Ask before trading one away.

- zsh and tools that ship with macOS only. No Homebrew, no other runtime dependency. The setup app (D33, in `app/`)
  is Swift, with no third-party library.
- Never copy, edit or re-sign `Claude.app`. Never commit Claude's icon or screenshots showing accounts or chats.
- Never read or print tokens, Cookies, `config.json` or `.claude.json` from any Claude data folder. To know whether a
  copy was signed in, only look for a folder named like an account ID, and never give the ID (D53).
- Install and uninstall never touch the data unless `--delete-data` is given and confirmed by typing the name.
- Install refuses to overwrite an app it didn't create.
- No personal data in the repository: no real names, usernames, hostnames, accounts, company names or bundle IDs
  containing them, in code, docs, tests or commit messages. Examples use "Work". Approved exception: the repository's
  GitHub handle in links and LICENSE, its no-reply commit address, and the privacy policy's address (D52).
- Not made or supported by Anthropic: say so wherever it's described.

## Commands

```bash
zsh tests/run.zsh          # all tests, plan-ID check, zsh -n on every script
zsh tests/run.zsh L2       # tests whose ID starts with L2
zsh app/test.zsh           # tests of the setup app (needs Xcode)
zsh app/build.zsh --install   # what the README tells people to run: builds without tests, installs and opens it
zsh app/build.zsh          # builds and checks app/.build/SecundOh.app from the last commit, for this Mac only
```

## Layout

```
install.sh       makes or updates ~/Applications/Claude <Name>.app
uninstall.sh     removes it; --delete-data also removes its data after confirmation
router.sh        turns SecundOh's router for claude:// links on or off, checks it, and sets who gets sign-in links
status.sh        says what is installed, as text or JSON; changes nothing
open-main.sh     opens the main Claude, or brings it forward, and never a copy instead
borders.sh       turns the colored borders on or off
reminder.sh      turns SecundOh's notifications on or off
shortcuts.sh     turns the shortcuts to go to each Claude on or off
update.sh        updates every copy, and moves the router app of earlier versions into SecundOh
self-update.sh   finds, builds and puts in place a new version of SecundOh; only the app runs it
preview.sh       draws an icon preview
VERSION          the version install records; the same as the newest in CHANGELOG.md
launcher.zsh     body of the app's program (install adds its settings and lib/find.zsh)
lib/common.zsh   shared by the scripts: tool paths, name rules, plist reads
lib/find.zsh     finds the running copy for a data folder; also copied into the launcher
lib/forward.js   brings the Claude with a given process ID forward; launcher.zsh has its own, as it must stand alone
lib/setup.zsh    the main Claude's instructions and skills, and their copy into a new one
lib/icon.js      draws the badged icon (JavaScript for Automation)
lib/picture.js   makes the copy of the user's picture that the app keeps
lib/background.zsh   SecundOh's one login item, which also holds what is on; for the scripts above and status.sh
lib/old-router.zsh   recognizes the router app of earlier versions
lib/marks.zsh    the running second Claudes, for the borders
lib/router.js, copies.zsh   which app has claude://; the running copies, for the router
app/             SecundOh: SetupCore runs the scripts, decides, and chooses who gets a link; BordersCore, which
                 windows get a border; SetupApp is the window, and what runs hidden (LinkDesk, BordersDrawer, NoticeDesk, ShortcutDesk)
tests/           run.zsh, stand-ins for Claude, ps, osascript, lsregister, killall, launchctl and mv; answer.exp types answers
```

## Rules that must always hold

- The launcher never starts a second Claude on a data folder that one already uses.
- A running copy is matched on its whole `--user-data-dir` (so `work` never matches `work2`), and only on Claude's
  main process, not its helpers.
- The installed launcher reads no environment overrides. Only the `.sh` scripts read `SCL_TEST_TOOLS`,
  which only tests set; all print a warning when it is set.
- Tests run with a temporary `HOME` and stand-ins: they never touch the real apps, data or Dock.
- The router never logs or shows a link, nor passes one to another program: links can hold sign-in codes.
- Check scripts with `zsh -n`, not bash.

## How to work here

1. Read the matching part of `docs/design.md`. If it's silent or wrong, ask; when the owner decides, update it in the
   same change.
2. Tests land before the code, fail first, check behavior only, and aren't edited to get green. Each test name starts
   with an ID from `docs/test-plan.md`.
3. Before a commit: `zsh tests/run.zsh` passes, and `git grep -i` for the owner's personal details finds nothing.
4. Ask before creating the GitHub repo, pushing, or making it public. Ask before merging each PR.
