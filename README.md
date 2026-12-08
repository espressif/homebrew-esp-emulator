# Homebrew tap for esp-emulator

This tap installs [esp-emulator](https://github.com/espressif/esp-emulator) from GitHub Releases.

```sh
brew install espressif/esp-emulator/esp-emulator
```

Homebrew 6 and later will refuse the formula until it is trusted. The command above trusts only this formula. After that, short names work:

```sh
brew upgrade esp-emulator
brew uninstall esp-emulator
```

The formula is `esp-emulator`. The command it puts on PATH is `esp-emu`.

```sh
esp-emu --version
esp-emu --chip esp32c3 --firmware build/merged-binary.bin
```

## Upgrade

Use Homebrew, not the emulator's own updater:

```sh
brew upgrade esp-emulator
```

`esp-emu update` writes outside the Cellar and will fight the next `brew upgrade`.

Each install asks GitHub for the newest `vX.Y.Z` release, skips `relay-v*` tags and RCs, and checks the tarball against the asset digest (or `SHA256SUMS` if GitHub has no digest).

## Platforms

Works on macOS Apple Silicon, Linux x86_64, and Linux arm64. There is no Intel macOS build.

## Brewfile

```ruby
brew "espressif/esp-emulator/esp-emulator"
```

You do not need a separate `tap` entry.

## Docs

- [Getting started](https://github.com/espressif/esp-emulator/blob/main/docs/guides/GETTING-STARTED.md)
- [Releases](https://github.com/espressif/esp-emulator/releases)
