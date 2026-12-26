# Build plan

Work on one phase at a time; tick items as they pass.

## Phase 1: tests and scripts
- [ ] Project files: CLAUDE.md, README stub, .gitignore, CHANGELOG, LICENSE (after D6), CONTRIBUTING, SECURITY
- [x] docs/test-plan.md and the test runner (`tests/run.zsh`), with stand-ins for Claude, ps, osascript, lsregister, killall, mv
- [x] Tests land first and fail for the right reason
- [x] `launcher.zsh`, `install.sh`, `uninstall.sh`, `lib/` until all tests pass (30 pass)
- [x] `zsh -n` on every script; plan-ID check; personal-details search

## Phase 2: docs
- [x] README: what it is, install, first sign-in, windOh settings, limits, uninstall, credit
- [x] docs/admin-guide.md is the README's troubleshooting section (no server to run): one file, not two

## Phase 3: real-app check (owner told before any Dock restart or Claude quit)
- [x] Install "Test" (default folder, as the owner approved)
- [x] Own Dock icon with the running dot, no extra Claude icon
- [x] Second click brings the same window forward; reopening after closing the window works
- [x] Main Claude and the existing second Claude unaffected
- [x] Uninstall; data deleted by the owner with --delete-data
- [x] Fresh clone installs with one command (temporary HOME, stand-in tools)

## Phase 4: publish (each step asked first)
- [ ] Create the GitHub repo, push, make it public
- [ ] windOh README: link here instead of the Automator script (separate PR)
- [ ] CI on a macOS runner (actions pinned by SHA, at least 14 days old), if the owner wants it
- [ ] Final commands for the blog post
