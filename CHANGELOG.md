# Changelog

All notable changes are listed here, in the format of [Keep a Changelog](https://keepachangelog.com/).

## 0.7.1 (2026-12-31)

### Changed
- The four background switches and the daily check for new versions moved to a Settings window: click **Settings…** or press
  Cmd+comma. A line in the main window says what is on, and what needs you there.

### Fixed
- Messages in the main window no longer squeeze the list of Claudes. They are one line now, with the explanation after a click.

## 0.7.0 (2026-12-30)

### Added
- SecundOh says when a Claude update is waiting, as it can't be installed while any Claude is open. **Update Claude…** waits
  for you to quit them, then opens the same ones again. It also asks what to do about a second Claude that closed
  meanwhile. It never quits a Claude.
- `status.sh` says whether a Claude update is waiting.
- A new second Claude can start with a copy of the main one's `CLAUDE.md`, rules, skills, agents, commands and output styles,
  for the Code tab: a box under More options, or `install.sh --copy-setup`. Chats, sign-in, settings, plugins and connectors
  are never copied.
- **Claude Usage…** shows the plan usage of all your Claudes in one place, with a graph of 7 days, 30 days or 1 year. It comes
  from what each Claude records on your Mac, with no sign-in. SecundOh saves a copy once a day, as Claude keeps only 30 days.
- With notifications on, SecundOh says when a Claude's account has used 80% of its weekly limit, once a week at most. It can come
  late, as Claude records usage only now and then.

### Changed
- Claude Usage no longer opens the usage page in the browser, which showed only the account signed in there.
- The window no longer says "(trial)" after the version.

## 0.6.0 (2026-12-27)

### Added
- The SecundOh app lists your Claudes, and adds, opens, edits and removes the second ones. There is no download yet:
  `app/build.zsh --install` builds it on your Mac, with Xcode. When adding one, you can choose its data folder.
- SecundOh can run hidden, with one login item, for four things that are off until you turn them on in its window:
  - Colored borders: a border and a label over each second Claude's windows, in its badge color. windOh isn't needed for that
    any more.
  - Links: the link router is now part of SecundOh.
  - Shortcuts: Control+Option+Command+1 goes to the main Claude, 2 to 9 to the others.
  - Notifications: when a Claude must be reopened after an update, a second Claude needs an update, or another app took the
    links.
- SecundOh updates itself with one click: it gets the new version from GitHub, builds it and opens again. It can look for
  one once a day, if you turn that on. The folder you cloned isn't touched.
- The app updates your second Claudes with one click, when this version is newer than the one that made them.
- The app's form offers each new Claude a badge from its name, and a color that none of the others has.
- The badge can go on Claude's current icon, on its orange one, or on a picture of yours: in the app's forms, or with
  `--base` and `--picture` in `install.sh` and `preview.sh`.
- The app guides the first sign-in of a new Claude, step by step, until you say that it has the right account.
- The app and `status.sh` say when a Claude must be quit and reopened after a Claude update, and `status.sh` whether a
  copy was ever signed in.
- `status.sh` also says whether the main Claude is running, and `status.sh --sizes` how much disk space each one's data
  takes.
- Edit in the app can change the data folder of a Claude that is quit. Its old data stays where it is.
- `open-main.sh` opens the main Claude, or brings it forward, even while copies run.
- `uninstall.sh --delete-data --typed-name NAME`, for a program that asks the user to type the name itself.

### Changed
- The link router needs the SecundOh app. `./router.sh install` or `./update.sh` replaces `Claude Link Router` and keeps its
  setting. Without SecundOh.app, the earlier one is left as it is, and keeps working.
- The README is rewritten around the app. The command line, terminal command, link router and windOh are in
  `docs/advanced.md`.
- `status.sh` says "made by SecundOh 0.6.0", so that it can't be taken for Claude's version.
- The project is now called SecundOh, after a few hours as Secundau, and its repository is `nijaba/secundoh`. Commands,
  files and installed apps keep their names. GitHub sends the earlier addresses to the new one, so an existing clone
  keeps working.

### Fixed
- macOS showed a second Claude's icon small, inside a dark frame, because the badge went over the icon's edge. The badge
  is now inside it. Click **Update** in the app, or run `./update.sh`, to fix the ones you have.
- Wide badge text, such as WWW, went over its disc, and text on a light color was hard to read.

## 0.5.0 (2026-12-27)

### Added
- `status.sh` lists your copies and the link router: their version, whether they run, and whether an update is available.
  `--json` gives the same for programs.
- `update.sh` updates every copy, and the link router if installed. It keeps their settings and data, and restarts the
  Dock at most once.
- `preview.sh` draws an icon to a file, to try a badge and color before installing.
- Copies and the link router record the version that made them.
- `install.sh`, for programs: `--accept-files-in` confirms a data folder that already has files, by naming it again, and
  `--no-path-check` says nothing of the `PATH`.

### Changed
- Every script ends with a distinct exit code for each common problem, listed in the design. It was always 1.

### Fixed
- The link router no longer passes on macOS's "downloaded" flag from the scripts to one of its files.

## 0.4.0 (2026-12-27)

### Added
- `router.sh sign-in` chooses which copy gets a sign-in link: `ask` (as before), `last` (the copy you used last) or one
  copy, such as `Work`. If you already have the router, run `./router.sh install` again first.

## 0.3.0 (2026-12-27)

### Added
- `install.sh` also makes a terminal command, such as `claude-work`, that runs Claude Code with that copy's settings and
  its own sign-in. `--no-command` turns it off. For a copy you already have, run `./install.sh <Name>` again.

### Changed
- README: windOh 0.20.0 can mark several copies, each with its own label and color.

## 0.2.0 (2026-12-26)

### Added
- `router.sh` installs, checks and removes Claude Link Router, an optional app that sends each `claude://` link to the
  copy of Claude used last, and asks which copy a sign-in link is for. A link to a session goes to the copy that has
  that session. The copy that gets a link comes forward, also from another Space or with its window closed.
- Starting a copy also starts the link router if it is installed but not running.

### Changed
- README: the first sign-in and windOh's "App that starts it" (⌃⌥⌘2 opening the copy) are now tested, so their
  not-tested marks are gone.

## 0.1.0 (2026-12-26)

### Added
- `install.sh` makes `~/Applications/Claude <Name>.app`, a second Claude with its own data and Dock icon.
- `uninstall.sh` removes it and keeps the data; `--delete-data` removes the data after confirmation, also once the
  app is gone.
