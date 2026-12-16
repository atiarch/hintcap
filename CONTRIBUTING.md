# Contributing

Bug reports and pull requests are welcome. For anything larger than a fix, please open an issue first.

## Development

```sh
swift test                          # unit tests
./scripts/build-app.sh --install    # build, install to ~/Applications and open
```

- `Sources/HintcapCore` decides what to show, when and where. It has no UI and no system state, and it is where tests belong.
- `Sources/Hintcap` is the app: it watches for slow paths, asks the accessibility API what was clicked, and draws the card.

To see which hints fire and why:

```sh
log stream --level debug --predicate 'subsystem == "io.github.atiarch.hintcap"'
```

Accessibility permission is tied to the code signature. With an Apple Development certificate it survives rebuilds; ad hoc builds need it granted again each time.

## Adding a tip

1. Add it to `TipCatalog`, both in its group and in `teachingOrder`.
2. Add its `tip.<id>` text to every `Localizable.strings`.

## Translations

Copy `Resources/en.lproj` to `Resources/<language>.lproj` and translate the values. Keep tips under about 45 characters. The tests check that nothing is missing.

## Pull requests

- One change per pull request, with tests for changes in `HintcapCore`.
- Write titles in the imperative, such as "Add German translation", and explain why in the description.
- Pull requests are squashed, so each becomes a single commit on `main`.

## Privacy

Hintcap does not read keystrokes or use the network. Changes that would do either won't be accepted.
