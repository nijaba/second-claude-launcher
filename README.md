# SecundOh

Several Claude accounts on one Mac, side by side. SecundOh is a small Mac app that makes as many extra Claudes as you
need, such as `Claude Work` and `Claude Studio`. Each has its own account, its own data and its own Dock icon. Your
usual Claude stays as it is.

**Unofficial:** not made or supported by Anthropic.

<img src="docs/images/copies.png" width="560" alt="SecundOh's window. The main Claude is listed first, with an Open button. Below it, Claude Work and Claude Studio each have Open, Edit and Remove buttons. Below the list: a line that says what is on in the background, then Settings, Claude Usage and Add a Second Claude.">

*Made-up copies, with placeholder icons. On your Mac, a second Claude has Claude's icon, or a picture of yours, with
your badge on it.*

## Install SecundOh

There is no download yet: you build the app on your Mac, with one command. You need:

- macOS 14 or later. Tested on macOS 27.3, on a Mac with Apple silicon.
- Claude, in your Applications folder.
- [Xcode](https://apps.apple.com/app/xcode/id497799835), free in the App Store. Open it once after installing it.

Then open Terminal and run these three lines:

```bash
git clone https://github.com/nijaba/secundoh.git
cd secundoh
app/build.zsh --install
```

SecundOh opens when it's ready. It's in the Applications folder inside your home folder, `~/Applications`. Keep the
`secundoh` folder, as updates need it.

Don't want Xcode? The [command line](docs/advanced.md) makes and manages second Claudes without it. Only the four
switches [in the background](#let-secundoh-help-in-the-background) need the app.

## Add a second Claude

<img src="docs/images/add.png" width="400" alt="The form to add a second Claude: a preview of its icon, its name, icon, badge and badge color, and More options.">

1. Click **Add a Second Claude…**
2. Type a name, such as `Work`: letters and digits, with no spaces. It can't be changed later.
3. Choose what tells its icon apart, then click **Add**:
   - **Icon:** Claude's current icon, its orange one, or a picture of yours, cropped to a square.
   - **Badge** and **Badge color:** the round mark on top of it. SecundOh offers ones that your other Claudes don't
     have.

Under **More options**, you can turn off the badged icon or the
[terminal command](docs/advanced.md#terminal-command), and choose where its data goes. If that folder already has files,
SecundOh asks first, and never deletes it.

There, you can also **copy instructions and skills from the main Claude**, as a new one starts without them. It takes your
`CLAUDE.md`, rules, skills, agents, commands and output styles for the Code tab, once: later changes aren't shared. Chats,
sign-in, settings, plugins and connectors are never copied. If you wrote a password or key in one of those files, it is copied
too. For a Claude you already have, use [`--copy-setup`](docs/advanced.md#options).

For a third account or more, do the same again with another name.

## Sign in the first time

SecundOh guides you: the steps stay at the top of its window until the new Claude has the right account, and tick
themselves as you go.

<img src="docs/images/sign-in.png" width="560" alt="The steps to finish setting up Claude Work. The first two, quitting the other Claudes and opening this one, are ticked. The current one is to sign in. The last is to check the account.">

1. **Quit your other Claudes**, so that the sign-in can't end up there. SecundOh says which ones are still open. With
   links [sent to the right Claude](#let-secundoh-help-in-the-background), you can usually leave them open.
2. **Open the new one**, with the button.
3. **Sign in with the account you want there.** Your browser suggests the one that is signed in to claude.ai, so switch
   there first if it's another. SecundOh notices when you're signed in.
4. **Check the email address** in its account menu, and say whether it's the right one.

**Not Now** hides the steps. To get them back, click **Finish setting it up** in the list.

From then on, use all your Claudes at the same time.

## Let SecundOh help in the background

Click **Settings…**, or press Cmd+comma. The four switches are all off at first.

<img src="docs/images/settings.png" width="560" alt="SecundOh's settings: switches for colored borders, links, with who gets sign-in links, shortcuts, notifications, and a daily check for new versions with a Check Now button.">

- **Colored borders** tell the windows apart: each second Claude's get a border in its badge color and a label with its
  name. Clicks go through both. Your main Claude stays as it is.
- **Send links to the right Claude.** Some links open in the Claude app, such as those that finish a sign-in. To macOS
  all your Claudes are the same app, so they can open in the wrong one. SecundOh sends them on, and asks you which
  Claude a sign-in link is for. [What it can and can't tell](docs/advanced.md#link-router).
- **Shortcuts:** Ctrl+Option+Cmd+1 goes to your main Claude, and the same with 2, 3 and so on to the others, in the order
  of the list. One that isn't running opens.
- **Notifications** say when a Claude update is waiting, when a Claude must be reopened after one, when a second Claude
  needs an update, when another app took Claude's links, or when a Claude's account has used 80% of its weekly limit. That
  one can come hours late: Claude keeps its figure up to date only if you opened its own menu bar icon in the last day.
  macOS asks you to allow them.

While one of them is on, SecundOh starts when you log in and keeps running, with no window or Dock icon. macOS may say
that a background item was added. Closing the window or quitting SecundOh then only hides it. To get the window back,
open SecundOh again: press Cmd+Space and type its name. To stop it, turn all four off.

## Every day

- **Open** starts a Claude, or brings it forward if it's already running. You don't need SecundOh for this: each second
  Claude is an app in `~/Applications`.
- **To keep one in the Dock**, press Cmd+Shift+G in Finder, enter `~/Applications`, and drag `Claude Work` to the Dock.
  Don't use Options > Keep in Dock on its running icon: that may keep your main Claude instead.
- **Edit…** changes the icon, the badge, and whether it has a [terminal command](docs/advanced.md#terminal-command).
  Its data and sign-in aren't touched. The icon doesn't change by itself between light and dark mode.
  While that Claude is quit, it can also change its data folder. Its chats and sign-in stay in the old one.

## See how much each account has used

Click **Claude Usage…**.

<img src="docs/images/usage.png" width="540" alt="The Claude Usage window, with made-up figures. For each Claude: how much of its weekly and 5-hour limits its account has used, when that was recorded, and a graph of the last 30 days. Buttons at the top choose 7 days, 30 days or 1 year.">

It shows how much of its weekly and 5-hour limits each Claude's account has used, with a graph of up to a year. There is
nothing to sign in to: the figures are the ones each Claude records on your Mac now and then while it's open. They can be
hours old, so SecundOh says when each was recorded.

SecundOh saves a copy once a day while it runs, as Claude keeps only 30 days. Open SecundOh at least once a month, or leave
something on in the background.

## Remove a second Claude

Quit it, then click **Remove…**. Its data stays on your Mac, so adding it again with the same name brings it back.

To delete its chats, sign-in and settings from your Mac too, turn on **Also delete its data** and type its name. That
can't be undone.

Your main Claude can't be edited or removed from SecundOh.

## Update

In SecundOh's settings, click **Check Now**, or turn on **Check for new versions of SecundOh** to have it look once a day.
When there is one, click **Update SecundOh…** in the main window. It gets the new version from GitHub, builds it with
Xcode, which can take a few minutes, then closes and opens again. Your Claudes keep running.

It then updates your second Claudes too, and keeps their data and settings. If one was running, quit and reopen it.

In SecundOh 0.6.0 and 0.7.0, which have no Settings window, **Check Now** is in the main window.

SecundOh 0.5.0 and earlier can't update themselves. For those, or if the button doesn't work, quit SecundOh, go to the
`secundoh` folder in Terminal and run:

```bash
git pull
app/build.zsh --install
```

**When Claude itself updates**, one update covers all your Claudes, but it can only be installed once all of them have
quit. SecundOh tells you when one is waiting: click **Update Claude…**, quit them, and it opens them again.

Open a Claude again from its own icon or from SecundOh, not with a Relaunch button inside Claude: that could make it lose
its icon and its separate Code settings. If one still runs the old version, SecundOh's list says so.

## Remove SecundOh

**Turn the four switches in its settings off first**, so that Claude gets its links back and no login item stays behind.
Then quit SecundOh and drag it from `~/Applications` to the Trash. Your second Claudes go on working without it.

## If something goes wrong

- **A link opened in the wrong Claude.** Turn on **Send links to the right Claude**. If it was on: except for links to a
  session, SecundOh sends them to the Claude you used last.
- **Your main Claude doesn't open.** If a second Claude is already open, macOS may show that one instead. Click **Open**
  next to the main Claude in SecundOh, or press its shortcut.
- **The borders are a little off** for a moment when a window stops or turns suddenly. That's a limit of drawing them
  from outside.
- **"Quit Claude Work yourself, then try again."** SecundOh never quits a Claude for you, and doesn't remove one that is
  running.
- **"Use a folder that already has files?"** SecundOh found files that it didn't put there. If you don't know
  them, click **Cancel** and choose another name or folder.
- **A second Claude isn't in the list.** SecundOh only lists those it made.
- Anything else: [open an issue](https://github.com/nijaba/secundoh/issues). Leave out sign-in links and screenshots of
  your chats.

## Good to know

- **The borders only look at windows from outside:** where they are and which Claude they belong to, never what is in
  them.
- **Your data stays on your Mac.** Each second Claude has its own folder in `~/.claude-instances`. SecundOh never opens
  Claude's sign-in files or chats, never changes the Claude app itself, and collects nothing: see the
  [privacy policy](https://nijalabs.com/privacy/secundoh).
- **Cowork takes a lot of disk space.** Claude downloads what it needs again for each Claude where you use it: 7 to 10 GB
  each on the Mac this was tried on. SecundOh's list shows how much each one takes.
- **It isn't a wall between accounts.** They all run as the same macOS user, so each could read the others' files.
- **A Claude update could break it**, as it relies on how Claude works today.

## More

- [Advanced settings](docs/advanced.md): the command line, terminal command, link router, borders, windOh and use from
  programs
- [Changes in each version](CHANGELOG.md), [how it works](docs/design.md), [contributing](CONTRIBUTING.md) and
  [security](SECURITY.md)

The name comes from the Latin for "second". The project was called `second-claude-launcher` until version 0.5.0, and
some files it makes keep that name.

The idea of a launcher that becomes Claude, so that Claude gets the launcher's Dock icon, comes from
[liyezhou/claude-desktop-two-accounts-mac](https://github.com/liyezhou/claude-desktop-two-accounts-mac).

MIT licence: see [LICENSE](LICENSE).
