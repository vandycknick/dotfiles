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

The `development`, `cloud`, `kubernetes` and `agents` tool groups default to
enabled. Override them per `mkHome` target, e.g. `roles = { cloud = false;
kubernetes = false; };`. These are independent of `desktop` and `machineIdentity`.
See `modules/roles/default.nix` for membership. The k9s configuration is seeded
once from `modules/roles/k9s-defaults.yaml`; k9s owns the writable copy.

To pull and apply dotfiles changes:

```sh
git -C ~/.dotfiles pull --ff-only
dot switch
```

Edit managed files in this checkout, not their installed links. Add new files
with `git add` before applying. Use `dot update` to update Nix dependencies and
apply them; it does not pull this repository.

SSH keys require separate provisioning. On each machine, import the agent key
into gpg-agent once (it stays passphrase-protected there):

```sh
ssh-add ~/.ssh/agent_ed25519
```

Agent SSH sessions use only the agent key for GitHub and Codeberg. On dedicated
agent machines the SSH cache lasts for the agent's practical lifetime (GnuPG
requires a finite cap; about 68 years). Restarting the agent, rebooting or
flushing the cache requires another unlock. This applies to **all software SSH
keys** in that agent. Personal machines retain the 24-hour limit. If signing
from a background tool needs an unlock, run this from an interactive terminal:

```sh
gpg-connect-agent updatestartuptty /bye
ssh-add -T ~/.ssh/agent_ed25519.pub
```

### macOS apps

`dot switch` reconciles Brewfile membership without requesting cask upgrades.
Run `dot apps` to refresh Homebrew metadata and list outdated Brewfile casks,
then `dot apps upgrade ghostty slack` to upgrade just the selected casks.
Homebrew versions are independent of `flake.lock`.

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
`~/.dotfiles` before switching. It skips dirty checkouts, other branches and
local commits. Failed switches retry on the next run. The timer starts a
transient worker in the same checkout so replacing the scheduler cannot
interrupt activation. Other machines still use the manual commands above.

```sh
systemctl --user list-timers dotfiles-upgrade
journalctl --user -u dotfiles-upgrade -u dotfiles-activation -n 50
systemctl --user start dotfiles-upgrade  # check now
```

OpenCode Desktop on macOS updates separately with `dot apps upgrade opencode-desktop`.
The CLI and server come from the pinned nixpkgs master input. The 2.6.6 Nix
package supports native clients and the TUI but omits the embedded browser UI.

On hosts with the OpenCode user service, the local TUI attaches explicitly
to the systemd process. Use `systemctl --user restart opencode` when ready
to use a new version. If a terminal already owns the server, follow the
one-time handoff in the machine's private development guide first.
To hold a rollback, stop `dotfiles-upgrade.timer` and revert the change on
`main` before starting the timer again.
