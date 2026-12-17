# Contributing

Bug reports and pull requests are welcome. For anything larger than a fix, please open an issue first.

## Development

```sh
swift test                          # unit tests
./scripts/build-app.sh --install    # build, install to ~/Applications and open
```

- `Sources/HintcapCore` decides what to show, when and where. It has no UI and no system state, and it is where tests belong.
- `Sources/Hintcap` is the app: it watches for slow paths, asks the accessibility API what is under the pointer, and draws the card.

Hintcap runs all day, so it must cost nothing while the Mac is idle. Wait for events instead of polling, and measure changes to anything that follows the pointer.

To see which hints fire and why:

```sh
log stream --level debug --predicate 'subsystem == "io.github.atiarch.hintcap"'
```

You need Xcode 27 or later. Accessibility permission is tied to the code signature. With an Apple Development certificate it survives rebuilds; ad hoc builds need it granted again each time. Only copies signed with the release certificate can install official updates.

## Adding a tip

App shortcuts are read from the apps' menus, so don't add those. Tips are for macOS itself, for trackpad gestures, and for the few shortcuts worth teaching everyone. The keys in `TipCatalog` are only the starting point, because `TipLibrary` corrects them with what the Mac reports. So also add the tip to the source that knows it: `SystemHotKeys`, `MenuTips` or `TextKeyBindings`. Icons come from AppKit or from the app's menu file, so don't pick any by hand.

1. Add it to `TipCatalog`, both in its group and in `teachingOrder`.
2. Add its `tip.<id>` text to every `Localizable.strings`.

## Translations

Copy `Resources/en.lproj` to `Resources/<language>.lproj` and translate the values. Keep tips under about 45 characters. The tests check that nothing is missing.

## Releases

1. Set the version in `Resources/Info.plist`.
2. Describe what changed for users at the top of `CHANGELOG.md` and its translations. The app shows this under "What's New", and it becomes the text of the GitHub release.
3. Push a tag such as `v0.2.0`.

The release workflow then tests, builds, signs and publishes that version. It needs two repository secrets:

- `SIGNING_CERTIFICATE`: the "Hintcap" certificate and key as a base64-encoded `.p12` file
- `SIGNING_CERTIFICATE_PASSWORD`: its password

Installed copies accept only updates signed with this certificate, so losing it means that everyone has to reinstall by hand.

To try an update locally, open the app with `HINTCAP_RELEASE_URL` set to a file that looks like GitHub's "latest release" response:

```sh
open --env HINTCAP_RELEASE_URL=file:///path/to/release.json ~/Applications/Hintcap.app
```

## Pull requests

- One change per pull request, with tests for changes in `HintcapCore`.
- Write titles in the imperative, such as "Add German translation", and explain why in the description.
- Pull requests are squashed, so each becomes a single commit on `main`.

## Privacy

Hintcap does not read keystrokes, and uses the network only to check for and download its own updates. Changes that go beyond that won't be accepted.
