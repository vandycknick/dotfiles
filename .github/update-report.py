"""Compare nixner's Home Manager generation to a proposed flake.lock."""

import json
import re
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

HOME = '.#homeConfigurations."nickvd@nixner"'
INVENTORY = """
h: builtins.listToAttrs (map (p: { name = p.pname; value = p.version; })
  (builtins.filter (p: p ? pname && p ? version)
    (h.config.home.packages ++ [ h.pkgs.neovim ])))
"""
GROUPS = {
    "Coding agents": "claude-code codex omp opencode pi-coding-agent",
    "Editor": "neovim",
    "Shell and navigation": "fish atuin zoxide tmux wtp eza bat ripgrep fd fzf direnv",
    "Development": "git git-lfs gh lazygit hunk ShellCheck",
    "Infrastructure": (
        "awscli2 ssm-session-manager-plugin google-cloud-sdk terraform kubectl "
        "kubernetes-helm k9s coder docker docker-compose gcx ansible-core"
    ),
}
RELEASES = {
    "claude-code": "anthropics/claude-code",
    "codex": "openai/codex",
    "opencode": "anomalyco/opencode",
    "neovim": "neovim/neovim",
    "fish": "fish-shell/fish-shell",
    "gh": "cli/cli",
    "terraform": "hashicorp/terraform",
}


def snapshot(lock, link):
    flags = ["--reference-lock-file", lock, "--no-write-lock-file"]
    subprocess.run(["nix", "build", HOME + ".activationPackage", "-o", link, *flags], check=True)
    packages = subprocess.check_output(
        ["nix", "eval", HOME, "--json", "--apply", INVENTORY, *flags]
    )
    return json.loads(packages)


def table(title, rows, old, new):
    if not rows:
        return
    print(f"\n### {title}\n\nPackage | Current | Proposed\n--- | --- | ---")
    for name in sorted(rows, key=str.lower):
        label = (
            f"[{name}](https://github.com/{RELEASES[name]}/releases)" if name in RELEASES else name
        )
        print(f"{label} | `{old.get(name, '—')}` | `{new.get(name, '—')}`")


def inputs(path):
    lock = json.loads(path.read_text())
    nodes = lock["nodes"]
    return {key: nodes[node]["locked"] for key, node in nodes[lock["root"]]["inputs"].items()}


current, candidate = Path("flake.lock"), Path(sys.argv[1])
with TemporaryDirectory() as tmp:
    before, after = Path(tmp) / "before", Path(tmp) / "after"
    old, new = snapshot(current, before), snapshot(candidate, after)
    diff = subprocess.check_output(["nix", "store", "diff-closures", before, after], text=True)
    diff = re.sub(r"\x1b\[[0-9;]*m", "", diff)

changed = {p for p in old.keys() | new.keys() if old.get(p) != new.get(p)}
print(f"## Home Manager · `nickvd@nixner`\n\n**{len(changed)} direct package changes** on Linux.")
print("After merge, the hourly timer applies `main` when the checkout is clean.")
if "opencode" in changed:
    print("\n> Restart `opencode` with `systemctl --user restart opencode` when ready.")
for group, members in GROUPS.items():
    rows = changed.intersection(members.split())
    table(group, rows, old, new)
    changed -= rows
table("Other tools", changed, old, new)

# Neovim wraps these dependencies rather than exposing them in home.packages.
editor = {}
for line in diff.splitlines():
    name, _, versions = line.partition(": ")
    if " → " not in versions:
        continue
    if (
        name.startswith("vimplugin-")
        or name.endswith(("-language-server", "-ls"))
        or name
        in {
            "rust-analyzer",
            "gopls",
            "pyright",
            "nixd",
            "nixfmt",
            "oxlint",
            "stylua",
            "typescript",
            "vscode-langservers-extracted",
            "prettierd",
            "harper",
            "gofumpt",
            "gotools",
        }
    ):
        versions = re.sub(r", -?[\d.]+ [KMGT]?i?B$", "", versions)
        editor[name.removeprefix("vimplugin-")] = versions
if editor:
    print("\n### Neovim plugins and tools\n\nPackage | Current | Proposed\n--- | --- | ---")
    for name, versions in sorted(editor.items()):
        a, b = versions.split(" → ")
        print(f"{name} | `{a}` | `{b}`")

print("\n### Flake inputs\n")
previous = inputs(current)
for name, node in inputs(candidate).items():
    if node != previous[name]:
        a, b = previous[name]["rev"], node["rev"]
        url = f"https://github.com/{node['owner']}/{node['repo']}/compare/{a}...{b}"
        print(f"- **{name}**: [`{a[:8]}` → `{b[:8]}`]({url})")

print("\n<details><summary>Full dependency diff (∅ = absent)</summary>\n\n```")
# Leave room for the package tables within GitHub's 65,536-character limit.
if len(diff) > 48000:
    print(diff[:48000].rsplit("\n", 1)[0], "\n… truncated; see Actions log")
    print(diff, file=sys.stderr)
else:
    print(diff.rstrip() or "No closure changes reported.")
print("```\n</details>\n")
