# Dotfiles

Personal [Home Manager](https://github.com/nix-community/home-manager) setup for Linux and Apple Silicon macOS.

## Install

```sh
git clone https://github.com/vandycknick/dotfiles.git ~/.dotfiles
~/.dotfiles/install.sh
```

Start a new login session after installation.

## Apply changes

```sh
git -C ~/.dotfiles pull --ff-only
dot switch
```

Edit files in `~/.dotfiles` and `git add` new files before switching.

| Command | Action |
| --- | --- |
| `dot switch` | Apply the local checkout |
| `dot update` | Update Nix dependencies and apply them |
| `dot apps` | List outdated macOS apps |
| `dot apps upgrade CASK...` | Upgrade selected macOS apps |

## Review dependency updates

The [daily workflow](.github/workflows/update-flake.yml) opens a PR with dependency changes.
`nixner` applies merged changes hourly. On other machines, pull and run `dot switch`.
