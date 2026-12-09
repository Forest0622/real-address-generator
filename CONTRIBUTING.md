# Contributing

## Development setup

```bash
git clone https://github.com/Forest0622/real-address-generator.git
cd real-address-generator
cp config.example.json config.json
make run          # build + launch
```

Requirements: macOS 11+, Xcode Command Line Tools.

## Project conventions

- Swift only, no third-party dependencies.
- Keep `src/main.swift` self-contained; the whole app is one file on purpose.
- Config keys are additive; never silently change defaults.
- The app must never store address data locally.

## Before opening a PR

1. `make build` succeeds and the app launches.
2. Manually verify: country switch, random generate, copy a field, favorites, IP-region generation (same country and cross-country), map embed stays in-app.
3. Update `CHANGELOG.md` under an `Unreleased` or version heading.
4. Describe the user-visible change, not just the code change.

## Reporting bugs

Use the issue template and include:

- macOS version and whether the Mac is Intel or Apple Silicon
- app version (`plutil -p .../Info.plist | grep Version`)
- `config.json` with the backend host (redact tokens)
- exact steps, expected vs. actual behavior
- a screenshot of the window if the UI is involved

## Security

Addresses are real records. Do not post lists of generated addresses in issues; describe the country/region only.
