# Espressif Esp-emulator

## How do I install packages?

`brew install espressif/esp-emulator/<package>`

You can also run `brew tap espressif/esp-emulator` and then install by name.
If a formula and a cask share a name, use `brew install --cask` to select the cask.

Or, in a `brew bundle` `Brewfile`:

```ruby
tap "espressif/esp-emulator"
brew "<formula>"
cask "<cask>"
```

## Documentation

`brew help`, `man brew` or check [Homebrew's documentation](https://docs.brew.sh).
