# Build plan

Work on one phase at a time; tick items as they pass.

## Phase 1: tests and scripts
- [ ] Project files: CLAUDE.md, README stub, .gitignore, CHANGELOG, LICENSE (after D6), CONTRIBUTING, SECURITY
- [ ] docs/test-plan.md and the test runner (`tests/run.zsh`), with stand-ins for Claude, ps, osascript, lsregister, killall
- [ ] Tests land first and fail for the right reason
- [ ] `launcher.zsh`, `install.sh`, `uninstall.sh`, `lib/icon.zsh` until all tests pass
- [ ] `zsh -n` on every script; plan-ID check; personal-details search

## Phase 2: docs
- [ ] README: what it is, install, first sign-in, windOh settings, limits, uninstall, credit
- [ ] docs/admin-guide.md is the README's troubleshooting section (no server to run): one file, not two

## Phase 3: real-app check (owner told before any Dock restart or Claude quit)
- [ ] Install "Test" with `--data` in a throwaway folder
- [ ] Own Dock icon with the running dot, no extra Claude icon
- [ ] Second click brings the same window forward; reopening after closing the window works
- [ ] Main Claude and the existing second Claude unaffected
- [ ] Uninstall; ask before deleting its data
- [ ] Fresh clone into a temp folder installs with one command

## Phase 4: publish (each step asked first)
- [ ] Create the GitHub repo, push, make it public
- [ ] windOh README: link here instead of the Automator script (separate PR)
- [ ] Final commands for the blog post
