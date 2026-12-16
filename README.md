# Hintcap

**Learn your Mac's shortcuts while you use it.** When you take the slow way, Hintcap shows the fast one, right where you clicked.

![Three Hintcap cards: switch apps with Command-Tab, reopen a closed tab with Command-Shift-T, and show all windows of an app by swiping down with three fingers](docs/hints.png)

Cheat sheets only help if you remember to open them. Hintcap turns up at the moment you reach for the mouse, says one thing, and gets out of the way.

## What it notices

| When you… | Hintcap shows |
| --- | --- |
| Pick a menu command, in any app | That command's own shortcut |
| Open Mission Control, or switch apps in the Dock | ⌘ ⇥ |
| Click an app in the Dock that isn't running | ⌘ space |
| Click a window's close, minimize or full-screen button | ⌘ W, ⌘ H or fn F |
| Click a tab or a search field | ⌘ 1…9 or ⌘ F |
| Use Safari's address bar or toolbar | The shortcut or trackpad gesture |

It also reminds you of one tip every 30 minutes while you're active. Three tips are taught at a time, most useful first. Mark one as learned in the menu bar and the next takes its place. There are 58 in all, including 15 trackpad gestures.

Hints are spaced out, menu hints retire after eight showings, and sound and reminders can be turned off.

## Install

Hintcap needs macOS 26 or later. There are no prebuilt downloads yet, so build it with Xcode 26 or later installed:

```sh
git clone https://github.com/atiarch/hintcap.git
cd hintcap
./scripts/build-app.sh --install
```

This builds the app, copies it to `~/Applications` and opens it. Look for the keyboard icon in the menu bar.

To get hints for what you click, choose **Show shortcuts for what I click** in that menu and grant access in System Settings. Without it, Hintcap still covers Mission Control, Dock switching and reminders.

## Privacy

- **No keystrokes.** Hintcap never reads what you type. That is also why you mark tips as learned yourself.
- **No network.** It contains no networking code.
- **Only what you click.** With accessibility access, it reads the clicked element's type and identifier, up to three enclosing elements, a menu command's title and shortcut, and which app a Dock icon belongs to. Titles are shown on the card and not stored.
- **Little on disk.** It stores your settings, the tips you've learned, and how often each menu shortcut was shown.

macOS's accessibility permission is broader than what Hintcap uses: it lets an app read and control others. Where macOS offers to limit access to apps you choose, that is enough for hints in those apps.

## Languages

Hintcap follows your Mac's language. English and Turkish are included, and anything else falls back to English. See [Contributing](CONTRIBUTING.md#translations) to add one.

## Limitations

- Toolbar hints work in Safari only. Other browsers get menu, tab and window hints.
- Custom buttons inside apps aren't recognized unless they are standard macOS controls.
- macOS has no notification for Mission Control, so Hintcap checks for it several times a second, and less often while the Mac is idle.

## License

[MIT](LICENSE)
