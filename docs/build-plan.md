# Build plan

Work on one phase at a time; tick items as they pass.

## Phase 1: tests and scripts
- [x] Project files: CLAUDE.md, README stub, .gitignore, CHANGELOG, LICENSE (after D6), CONTRIBUTING, SECURITY
- [x] docs/test-plan.md and the test runner (`tests/run.zsh`), with stand-ins for Claude, ps, osascript, lsregister,
  killall, mv
- [x] Tests land first and fail for the right reason
- [x] `launcher.zsh`, `install.sh`, `uninstall.sh`, `lib/` until all tests pass (30 pass)
- [x] `zsh -n` on every script; plan-ID check; personal-details search

## Phase 2: docs
- [x] README: what it is, install, first sign-in, windOh settings, limits, uninstall, credit
- [x] No docs/admin-guide.md (no server to run): the README's Limits section covers known problems

## Phase 3: real-app check (owner told before any Dock restart or Claude quit)
- [x] Install "Test" (default folder, as the owner approved)
- [x] Own Dock icon with the running dot, no extra Claude icon
- [x] Second click brings the same window forward; reopening after closing the window works
- [x] Main Claude and the existing second Claude unaffected
- [x] Uninstall; data deleted by the owner with --delete-data
- [x] Fresh clone installs with one command (temporary HOME, stand-in tools)

## Phase 4: publish (each step asked first)
- [x] Create the GitHub repo, push, make it public
- [x] windOh README: link here instead of the Automator script (separate PR)
- [ ] CI on a macOS runner (actions pinned by SHA, at least 14 days old), if the owner wants it
- [x] Final commands for the blog post

## Phase 5: link router (optional app)
- [x] Prototype on a real Mac: forwarding, taking `claude://` and giving it back, one connector sign-in
- [x] Owner approves the design (D22 to D26)
- [x] Tests R1 to R13 land first and fail for the right reason
- [x] `router.sh`, `lib/route.applescript` and the applet, until all tests pass
- [x] Real-Mac checks listed in the design, owner told before `claude://` is switched (one sign-in method tried)
- [x] README (what it does, limits, uninstall) and CHANGELOG

## Phase 6: terminal command
- [x] Owner decides how it is offered (D30)
- [x] Tests I18 to I21 and U7 land first and fail for the right reason
- [x] `install.sh`, `uninstall.sh` and `lib/common.zsh` until all tests pass
- [x] README and CHANGELOG
- [x] Real-Mac check: the command signs in and works with the second account, at the same time as the main one (a
  command of the same form, made by hand for an existing copy)

## Phase 7: sign-in setting of the link router
- [x] Owner approves it (D31)
- [x] Tests R17 and R18 land first and fail for the right reason
- [x] `router.sh`, `lib/route.applescript` and the applet, until all tests pass
- [x] README and CHANGELOG
- [x] Real-Mac check: a connector sign-in with `last`
- [x] Real-Mac check: a sign-in link without a code reaches the named copy while the other was used last, both ways, and
  the copy used last with `last`, both ways

## Phase 8: scripts for the setup app, useful without it (0.5.0)
- [x] Owner approves the design and test plan (D32 to D44)
- [x] Tests S1 to S13, I22 to I24, U8 and R19 land first and fail for the right reason
- [x] Exit codes, recorded version, `--accept-files-in`, `--no-path-check`, no quarantine flag
- [x] `status.sh`, `update.sh`, `preview.sh`
- [x] README and CHANGELOG
- [x] Real-Mac check: `status.sh` and `preview.sh`
- [x] Real-Mac check: `update.sh` on a Mac with only the link router: updated and restarted, setting and links kept,
  other apps and running copies untouched. Updating a copy there is only covered by the tests
- [x] Release 0.5.0 (asked first)

## Phase 9: unsigned trial of the setup app
- [x] A bare window that lists, makes and removes a copy; tests first
- [x] Checks H1 to H4 of `app-test-plan.md`
- [ ] The owner decides whether to go on

## Phase 10: signed trial (about $99 a year)
- [ ] Anthropic's brand rules read, for how the app may mention Claude
- [ ] Open questions Q1 to Q4 of `app-design.md` answered
- [ ] The owner checks Apple's current rules for organizations. As remembered, not checked: a registered legal entity, a
  D-U-N-S number (can take days or longer, so worth asking for early), authority to sign, a website and email address on
  its own domain
- [ ] Checks H5 to H8, on a Mac or user account that never had the project

## Phase 11: every screen
- [x] Add refuses the name of a copy that is there (A21)
- [x] Edit a copy's badge, color, icon and terminal command (A12)
- [x] SecundOh's own icon
- [x] Disk space of each copy (A22), and a button to Claude's usage page, until D66
- [x] The main Claude in the list (A24)
- [x] More options when adding a copy: icon, terminal command and data folder, with a question if it has files (A11,
  A27)
- [x] The guided first sign-in (A29 to A32), and the reminder after a Claude update (A33)
- [x] Three base icons, and the badge inside the icon's shape (I25 to I27, S19, A34, A35)
- [x] Colored borders drawn by SecundOh (W1 to W5, S22, A38 to A42), tried on a test window: moving, resizing,
  minimizing, hiding, full screen
- [ ] Real-Mac check: the borders on a real second Claude, a swipe between Spaces, a second display, log out and in,
  an update of SecundOh while they are on, then off with nothing left behind
- [x] Edit can change the data folder (A36)
- [x] One SecundOh, hidden, with one login item, for the borders, the link router and the notifications (D60: R1 to
  R20, W1 to W7, S20, A15, A37 to A56). Tried on a Mac: hiding, reopening, an update while it runs, everything off,
  moving the earlier router in, and a made-up sign-in link to a stand-in for Claude
- [x] Real-Mac check: a link brings its Claude forward (a stand-in, three times)
- [x] What an independent review of the app and docs found (D61, A57 to A60, I28), and the forms' buttons, which More
  options pushed out of sight: the form measured 449 points before and 549 after, with its buttons. Version 0.6.0, not
  published
- [x] SecundOh updates itself with one click, with an optional daily check (D62, V1 to V7, A61 to A65). Tried on a Mac with a
  separate trial app and a stand-in for the release: with and without the login item, and a release that can't be built
- [x] Shortcuts to go to each Claude (D63, W8, A66 to A68). Tried with two stand-ins for Claude: brought forward, opened
  when closed, the keys follow the list. The events were sent to SecundOh, not typed
- [x] Real-Mac check: the shortcuts typed on the keyboard, with real Claudes
- [x] Real-Mac check: the same with a real release, from GitHub, with a second Claude to update after it (0.6.0 to 0.7.0)
- [x] Real-Mac check: a real sign-in to a new copy with two others open, with Google and with an email link
- [ ] Real-Mac check: the same from another Space; a real notification
- [ ] Real-Mac check: a real first sign-in with the guide
- [ ] Real-Mac check: the reminder after a real Claude update
- [x] Claude updates with several Claudes open (D64, S23, A69 to A74). Tried with a separate trial app and stand-ins for Claude,
  its installer and an update: a whole update, a second Claude that closes, and one that the update overtakes
- [x] A copy of the main Claude's instructions and skills for a new one (D65, I29 to I33, S24, A75). Tried with a throwaway
  Claude that wasn't opened: the right files, identical, and the main folder unchanged
- [ ] Real-Mac check: a new Claude's Code tab uses the copied `CLAUDE.md` and skill
- [x] The usage of every Claude, with a graph and a daily copy (D66, A76 to A78). Drawn with made-up figures, light and dark
- [x] A warning at 80% of a Claude's weekly limit (D67, A79 to A81)
- [ ] Real-Mac check: that warning, and that a click opens Claude Usage
- [x] Release 0.7.0, with new pictures of the window (asked first)
- [x] A Settings window for the switches, and short messages that leave the list its room (D69, A85). Measured with made-up
  Claudes at the smallest window size: 318 points with three messages, where two left 58 before
- [x] Real-Mac check: Update Claude with a real update and two Claudes open
- [x] Release 0.7.1, with new pictures and one of Claude Usage (asked first)
- [ ] Real-Mac check: a second Claude that closes by itself for an update
- [ ] The A tests, the build checks, then H9 to H14

## Phase 12: publish (each step asked first)
- [ ] README, blog post, release
