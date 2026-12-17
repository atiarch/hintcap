# Hintcap

**Learn your Mac's shortcuts while you use it.** When you take the slow way, Hintcap shows the fast one, right where you clicked.

![Three Hintcap cards: switch apps with Command-Tab, reopen a closed tab with Command-Shift-T, and show all windows of an app by swiping down with three fingers](docs/hints.png)

Cheat sheets only help if you remember to open them. Hintcap turns up at the moment you reach for the mouse, says one thing, and gets out of the way.

## What it notices

| When you… | Hintcap shows |
| --- | --- |
| Pick a menu command, in any app | That command's own shortcut |
| Click a button that does the same as a menu command, in any app | That command's shortcut |
| Open Mission Control, or switch apps in the Dock | ⌘ ⇥ |
| Click an app in the Dock that isn't running | ⌘ space |
| Click a window's close, minimize or full-screen button | ⌘ W, ⌘ H or fn F |
| Arrange a window from the full-screen button's panel | fn ⌃ ←, fn ⌃ F and so on |
| Click a tab or a search field | ⌘ 1…9 or ⌘ F |
| Use Safari's address bar or toolbar | The shortcut or trackpad gesture |
| Drag a window to half of the screen, or make it fill the screen | fn ⌃ ← or fn ⌃ F |

Rest the pointer on a button or a Dock icon for half a second and the hint comes before the click. It leaves when the pointer does.

Hintcap also reminds you of one tip every 30 minutes while you're active, preferably something you keep clicking in the app you're using. Three tips are taught at a time: what you often do the slow way, then the most useful ones. Click one in the menu when you know it and the next takes its place. Some retire by themselves once you've used them on several days, such as ⌘ ⇥ and ⌘ H, and return if you go back to clicking. **Shortcuts and Settings…** has the full, searchable list: 73 for macOS itself, including 15 trackpad gestures, and all the shortcuts of any app that's open.

App shortcuts come from each app's own menus, so they're in your language and right for your keyboard and version. Their icons are the ones macOS and the app itself use. Trackpad gestures are shown with the animations from System Settings, read from your Mac. Changes show up without restarting Hintcap. The built-in list is checked against your Mac too: macOS's active shortcuts, the menus of Safari and Finder, and the key bindings for text. If you changed a shortcut Hintcap teaches the new one, and if you turned it off it isn't taught.

Hints are spaced out, menu hints retire after eight showings, and gestures you've turned off in System Settings aren't taught. You choose when hints appear, where, how large, how long and how often. To silence them in one app, bring it to the front and choose **Mute Hints in …** in Hintcap's menu.

## Install

Hintcap needs macOS 27 or later.

With [Homebrew](https://brew.sh):

```sh
brew tap atiarch/hintcap https://github.com/atiarch/hintcap
brew install --cask atiarch/hintcap/hintcap
```

Or download `Hintcap.zip` from the [latest release](https://github.com/atiarch/hintcap/releases/latest), unzip it and move Hintcap to your Applications folder.

Hintcap isn't notarized by Apple, so macOS blocks it the first time you open it. If you trust it, go to System Settings > Privacy & Security, scroll down and click **Open Anyway**. You can also [build it yourself](CONTRIBUTING.md#development).

Look for the keyboard icon in the menu bar.

To get hints for what you click, choose **Turn On Hints for Clicks…** in that menu and grant access in System Settings. Without it, Hintcap still covers Mission Control, Dock switching and reminders.

## Privacy

- **No keystrokes.** Hintcap never reads what you type. It recognizes a few shortcuts by their effect: an app was hidden, and the keyboard was used a moment before.
- **One network request.** Once a day Hintcap asks GitHub for the latest version, and sends nothing about you or your Mac beyond what any web request does. When there is a new version, it downloads that too. You can turn both off in its settings.
- **Only what you point at.** With accessibility access, it reads the type and identifier of the element you click or rest the pointer on, a button's name, the elements that enclose it, and which app a Dock icon belongs to. It also reads the titles and shortcuts in the menus of the app you're using, and that app's menu files for their icons. None of these names are stored.
- **Little on disk.** It stores your settings, the tips you've learned, the apps you've muted, how often each menu shortcut was shown, and how often you used a shortcut or clicked instead, by app. **Start Over…** deletes the tips and counts.

macOS's accessibility permission is broader than what Hintcap uses: it lets an app read and control others. Where macOS offers to limit access to apps you choose, that is enough for hints in those apps.

## Updates

Hintcap updates itself while you're away from your Mac. To update sooner, choose **Install Hintcap … and Reopen** in its menu. Before replacing itself, Hintcap checks that the download is signed with the same certificate as the running app and is newer. Otherwise it leaves everything as it was.

## Languages

Hintcap follows your Mac's language. English and Turkish are included, and anything else falls back to English, with Apple's own names for shortcuts and gestures where macOS has them. See [Contributing](CONTRIBUTING.md#translations) to add one.

## Limitations

- A button is recognized when the app gives it the same name as a menu command. Many apps don't do this for every button.
- Shortcuts that an app doesn't list in its menus can't be read.
- A few built-in tips can't be checked against the system, such as dragging with ⌥ or pressing space in Finder.

## License

[MIT](LICENSE)
