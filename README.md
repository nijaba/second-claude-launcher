# SecundOh

Several Claude accounts on one Mac, side by side. SecundOh is a small Mac app that makes as many extra Claudes as you
need, such as `Claude Work` and `Claude Studio`. Each has its own account, its own data and its own Dock icon. Your
usual Claude stays as it is.

**Unofficial:** not made or supported by Anthropic.

<img src="docs/images/copies.png" width="560" alt="SecundOh's window. The main Claude is listed first, with an Open button. Below it, Claude Work and Claude Studio each have Open, Edit and Remove buttons.">

*Made-up copies, with placeholder icons. On your Mac, a second Claude has Claude's icon, or a picture of yours, with your
badge on it.*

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

Don't want Xcode? The [command line](docs/advanced.md) does everything the app does, without it.

## Add a second Claude

<img src="docs/images/add.png" width="400" alt="The form to add a second Claude: a preview of its icon, its name, icon, badge and badge color, and More options.">

1. Click **Add a Second Claude…**
2. Type a name, such as `Work`. It can't be changed later.
3. Choose what tells its icon apart, then click **Add**:
   - **Icon:** Claude's current icon, its orange one, or a picture of yours, cropped to a square.
   - **Badge** and **Badge color:** the round mark on top of it.

Under **More options**, you can turn off the badged icon or the
[terminal command](docs/advanced.md#terminal-command), and choose where its data goes. If that folder already has files,
SecundOh asks first, and never deletes it.

For a third account or more, do the same again with another name.

## Sign in the first time

SecundOh guides you: the steps stay at the top of its window until the new Claude has the right account, and tick
themselves as you go.

<img src="docs/images/sign-in.png" width="560" alt="The steps to finish setting up Claude Work. The first two, quitting the other Claudes and opening this one, are ticked. The current one is to sign in. The last is to check the account.">

1. **Quit your other Claudes**, so that the sign-in can't end up there. SecundOh says which ones are still open. With
   the [link router](docs/advanced.md#link-router), you can usually leave them open.
2. **Open the new one**, with the button.
3. **Sign in with the account you want there.** Your browser suggests the one that is signed in to claude.ai, so switch
   there first if it's another. SecundOh notices when you're signed in.
4. **Check the email address** in its account menu, and say whether it's the right one.

**Not Now** hides the steps. To get them back, click **Finish setting it up** in the list.

From then on, use all your Claudes at the same time.

## Tell their windows apart

Turn on **Colored borders** at the bottom of SecundOh's window. Each second Claude's windows then get a border in its
badge color and a label with its name. Clicks go through both, and your main Claude stays as it is.

- The borders stay when you close SecundOh, and come back when you log in. macOS may say that a background item was
  added. They need no permission.
- When a window stops or turns suddenly, its border can be off for a moment.
- **Turn them off before you delete SecundOh.** Otherwise a login item that does nothing stays behind.

## Every day

- **Open** starts a Claude, or brings it forward if it's already running. You don't need SecundOh for this: each second
  Claude is an app in `~/Applications`.
- **To keep one in the Dock**, press Cmd+Shift+G in Finder, enter `~/Applications`, and drag `Claude Work` to the Dock.
  Don't use Options > Keep in Dock on its running icon: that may keep your main Claude instead.
- **Edit…** changes the icon, the badge, and whether it has a [terminal command](docs/advanced.md#terminal-command).
  Its data and sign-in aren't touched. The icon doesn't change by itself between light and dark mode.
  While that Claude is quit, it can also change its data folder. Its chats and sign-in stay in the old one.
- **Claude Usage** opens Claude's usage page in your browser, for the account signed in there. That may not be the
  account you want to check.

## Remove a second Claude

Quit it, then click **Remove…**. Its data stays on your Mac, so adding it again with the same name brings it back.

To delete its chats, sign-in and settings from your Mac too, turn on **Also delete its data** and type its name. That
can't be undone.

Your main Claude can't be edited or removed from SecundOh.

## Update

Quit SecundOh. In Terminal, go to the `secundoh` folder and run:

```bash
git pull
app/build.zsh --install
./update.sh
```

The last line updates every second Claude that says **Needs an update**, and keeps its data and settings. If one is
running, quit and reopen it afterwards.

**When Claude itself updates**, one update covers all your Claudes. Any that was open keeps running the old version, and
SecundOh's list says **Claude was updated: quit and reopen it**. Reopen it from its own icon or from SecundOh, not with
a Relaunch button inside Claude: that could make it lose its icon and its separate Code settings. *(Not tried yet with a
real Claude update.)*

Turn on **Remind me after Claude updates**, and a notification says which ones to reopen, about a minute after an update.
macOS asks you to allow SecundOh's notifications, and may say that a background item was added. Nothing keeps running:
macOS starts SecundOh for one check when Claude changes. Turn it off before you delete SecundOh.

## If something goes wrong

- **A link opened in the wrong Claude.** To macOS, they are all the same app. The optional
  [link router](docs/advanced.md#link-router) sends links to the one you used last.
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
