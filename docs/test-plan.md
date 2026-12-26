# Test plan

Each test's name starts with its ID. Tests run with `HOME` set to a temporary folder and stand-ins for Claude, `ps`,
`osascript`, `lsregister` and `killall`, so they never touch the real apps, data or Dock. `tests/run.zsh` checks that
every ID here is used and every used ID is here.

| ID | Behavior |
| --- | --- |
| L1 | Fresh start: nothing running → Claude is exec'd with `--user-data-dir=<desktop>` and `CLAUDE_CONFIG_DIR=<code>`; folders exist |
| L2 | Already running → no new Claude; reopen sent to that process ID |
| L3 | Only the main Claude running (no `--user-data-dir`) → starts a new one |
| L4 | `work2` running, launching `work` → starts `work`; `work` running, launching `work2` → starts `work2` |
| L5 | A Claude helper process with the same folder is ignored |
| L6 | Claude.app missing → alert, exit non-zero, nothing exec'd |
| L7 | `ps` fails → alert, nothing exec'd |
| L8 | Reopen fails → alert telling to click the Dock icon |
| I1 | Install makes the app: plist with bundle ID `local.second-claude-launcher.<slug>`, launcher executable, marker; data folders with marker |
| I2 | Odd names refused, nothing created: empty, quotes, slash, `.`, leading or trailing space, double space, newline, too long |
| I3 | Names with an inner space or `-` accepted; slug correct |
| I4 | Reinstall updates the launcher and keeps files in the data folders |
| I5 | Refuses to overwrite an app without the marker; leaves it unchanged |
| I6 | Claude.app missing → refused |
| I7 | `--data`, `--badge`, `--color`, `--no-icon` respected; bad values refused |
| I8 | Reinstall without `--data` keeps the recorded custom folder |
| I9 | Same slug, different name (`Work` installed, then `work`) refused |
| I10 | Every script passes `zsh -n`; the generated launcher too |
| U1 | Uninstall removes the app and keeps the data |
| U2 | Uninstall refuses an app without the marker, and a running copy |
| U3 | `--delete-data` with the right typed name deletes only marked folders; a wrong answer deletes nothing |
| U4 | `--delete-data` without a terminal refuses |
| P1 | No personal details: the repo has no username, home path, account or company names |
