# Security

**What it writes:** SecundOh and each second Claude in `~/Applications`, their data in `~/.claude-instances` (or the
folder you choose), and a command for each in `~/.local/bin`. Colored borders, links, shortcuts and notifications, all
optional, add one login item that keeps SecundOh running, hidden. A year of each Claude's plan usage is in
`~/Library/Application Support/SecundOh/usage.json`, readable by you only.

**What it reads:** never Claude's sign-in data or chats. In the data folders, it measures the size and looks at names
only: of a folder that shows that a Claude was signed in, and, for links, of session files. It opens one file there, the
percentages of plan usage that Claude records, once a day, when you look at them and, with notifications on, when they change. If you ask for a copy of your main
Claude's instructions and skills, it copies those files. It never logs or shows a
`claude://` link, as links can hold sign-in codes. With borders or links on, it sees which app each window on screen
belongs to and where it is, never titles or contents. With
shortcuts on, macOS tells it only of those keys. It reads one setting of windOh: whether that marks Claudes too.

**What goes online:** nothing, unless you ask SecundOh to check for a new version or turn on the daily check. It then asks
GitHub for the newest release, and sends nothing about your Mac or your Claudes. An update is fetched from this repository
and built on your Mac. Releases aren't signed: you trust this repository on GitHub, as when you first installed it.

**What it isn't:** a sandbox. All your Claudes run as the same macOS user and can read each other's files.

To report a problem privately, use "Report a vulnerability" on this repository's Security tab on GitHub. Don't put
sign-in links or screenshots of your chats in a public issue.
