# Contributing

Thanks for helping. SecundOh has two parts: zsh scripts that do all the work, and a small Mac app in `app/` that runs
them. The scripts use only zsh and tools that come with macOS. The app is Swift, with no third-party library.

1. Read the matching part of [docs/design.md](docs/design.md), or [docs/app-design.md](docs/app-design.md) for the app.
   A change of behavior updates it in the same pull request.
2. Add a row to [docs/test-plan.md](docs/test-plan.md) or [docs/app-test-plan.md](docs/app-test-plan.md), and a test
   whose name starts with that ID. Tests never use your real Claude.
3. Run the tests. The second command needs Xcode:

   ```bash
   zsh tests/run.zsh
   ```

   ```bash
   zsh app/test.zsh
   ```

4. If what people see changes, update the [README](README.md) for the app, or [docs/advanced.md](docs/advanced.md) for
   the command line.
5. Don't commit Claude's icon, screenshots of accounts or chats, or anything from a Claude data folder. Pictures of the
   app use made-up copies and placeholder icons.
