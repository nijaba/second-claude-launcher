# Build plan

Work on one phase at a time; tick items as they pass.

## Phase 1: tests and scripts
- [x] Project files: CLAUDE.md, README stub, .gitignore, CHANGELOG, LICENSE (after D6), CONTRIBUTING, SECURITY
- [x] docs/test-plan.md and the test runner (`tests/run.zsh`), with stand-ins for Claude, ps, osascript, lsregister, killall, mv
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
- [x] Real-Mac check: the command signs in and works with the second account, at the same time as the main one (a command
  of the same form, made by hand for an existing copy)

## Phase 7: sign-in setting of the link router
- [x] Owner approves it (D31)
- [x] Tests R17 and R18 land first and fail for the right reason
- [x] `router.sh`, `lib/route.applescript` and the applet, until all tests pass
- [x] README and CHANGELOG
- [x] Real-Mac check: a connector sign-in with `last`
- [x] Real-Mac check: a sign-in link without a code reaches the named copy while the other was used last, both ways, and
  the copy used last with `last`, both ways
