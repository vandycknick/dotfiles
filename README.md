# Dotfiles

Personal Linux and Apple Silicon macOS configuration managed with standalone
Home Manager. Includes Fish, Neovim, terminal and desktop settings, CLI tools,
and separate personal YubiKey and coding-agent SSH/Git identities.

`flake.nix` selects the machine configuration; `home.nix` declares packages and
links tracked configuration files into your home directory. Coder workspaces
default to the agent identity; personal machines keep their YubiKey setup.
Private keys are never stored here.

## Getting started

On a new machine:

```sh
git clone https://github.com/vandycknick/dotfiles.git ~/.dotfiles
~/.dotfiles/install.sh
```

The installer installs Nix (and, on macOS, Homebrew for desktop apps) if
needed, applies the configuration for your user and machine, and
sets Fish as the login shell (on NixOS, interactive bash hands off to Fish
instead). Linux requires systemd and `sudo`. It uses a
`<user>@<hostname>` target when `flake.nix` has one, otherwise the generic
`coder@nixos`, `nickvd@nixos`, `nickvd@linux` (headless), or `nickvd@darwin`
(desktop). Host-specific targets: `nickvd@nixner` (Hetzner NixOS dev box,
agent identity like Coder workspaces). To make a Linux machine a desktop, add a
`<user>@<hostname>` entry with `desktop = true`. Open a fresh login session
afterward.

To pull and apply dotfiles changes:

```sh
git -C ~/.dotfiles pull --ff-only
dot switch
```

Edit managed files in this checkout, not their installed links. Add new files
with `git add` before applying. Use `dot update` to update Nix dependencies and
apply them; it does not pull this repository.

SSH keys require separate provisioning. On each machine, import the agent key
into gpg-agent once (it stays passphrase-protected there and is unlocked about
once a day):

```sh
ssh-add ~/.ssh/agent_ed25519
```

## Review dependency updates

**Actions → Review Home Manager updates** runs daily at 04:17 UTC or on
**Run workflow** from `main`. Enable **Settings → Actions → General → Workflow
permissions → Allow GitHub Actions to create and approve pull requests**.
The workflow only opens or refreshes one PR (`automation/flake-update`), never
approves or merges it. It commits only `flake.lock`. If the lock hasn't changed
it skips the builds. Failed checks leave any previous proposal untouched.

The report compares the current and proposed `nickvd@nixner` Linux generations,
including the underlying tools behind the coding-agent wrappers. CI builds the
Linux checks and evaluates the other platforms. Preview the report locally on
x86_64 Linux without switching or modifying the checkout:

```sh
candidate=$(mktemp -d)
nix flake update --output-lock-file "$candidate/flake.lock"
nix shell --inputs-from . nixpkgs#python3 -c python3 .github/update-report.py "$candidate/flake.lock"
```

### Deployment on nixner

After merging the timer configuration, pull and run `dot switch` once on
`nixner` as above. Only `nickvd@nixner` gets the hourly user timer. It fetches
public `main` over HTTPS with up to 10 minutes of jitter and fast-forwards
`~/.dotfiles` before switching. It skips dirty checkouts (including changes
made by k9s or pi), other branches and local commits. Failed switches retry on
the next run. Other machines still use the manual commands above.

```sh
systemctl --user list-timers dotfiles-deploy
journalctl --user -u dotfiles-deploy -n 50
systemctl --user start dotfiles-deploy  # check now
```

Restart a running OpenCode server manually when ready to use a new version.
To hold a rollback, stop `dotfiles-deploy.timer` and revert the change on
`main` before starting the timer again.
