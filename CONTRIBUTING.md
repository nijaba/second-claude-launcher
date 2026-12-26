# Contributing

Thanks for helping. Keep it small: zsh and tools that ship with macOS only.

1. Read `docs/design.md`. A change of behavior updates it in the same pull request.
2. Add a row to `docs/test-plan.md` and a test whose name starts with that ID. Tests use a temporary `HOME` and the
   stand-ins in `tests/`, never your real Claude.
3. Run `zsh tests/run.zsh`. It also checks every script with `zsh -n`.
4. Don't commit Claude's icon, screenshots of accounts or chats, or anything from a Claude data folder.
