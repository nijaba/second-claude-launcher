# Security

**What it writes:** SecundOh and each second Claude in `~/Applications`, their data in `~/.claude-instances` (or the
folder you choose), and a command for each in `~/.local/bin`. Colored borders, links and notifications, all optional,
add one login item that keeps SecundOh running, hidden.

**What it reads:** never Claude's sign-in data or chats. It measures the size of the data folders, and the link router
looks at the names of session files, not inside them. It never logs or shows a `claude://` link, as links can hold
sign-in codes.

**What it isn't:** a sandbox. All your Claudes run as the same macOS user and can read each other's files.

To report a problem privately, use "Report a vulnerability" on this repository's Security tab on GitHub. Don't put
sign-in links or screenshots of your chats in a public issue.
