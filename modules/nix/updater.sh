# Run in the user's checkout. Never stash, discard local work, or activate
# a local commit that hasn't reached the public main branch.
skip() {
  echo "Skipping dotfiles: $1"
  exit 0
}

head=$(git rev-parse HEAD)
branch=$(git branch --show-current)
[[ $branch == main ]] || skip "not on main"
changes=$(git status --porcelain)
[[ -z $changes ]] || skip "local changes"

# Avoid the agent identity's HTTPS-to-SSH rewrite and interactive key prompts.
GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0 git fetch --no-tags --no-write-fetch-head \
  https://github.com/vandycknick/dotfiles.git +refs/heads/main:refs/dotfiles-upgrade/main
target=$(git rev-parse refs/dotfiles-upgrade/main)
git merge-base --is-ancestor "$head" "$target" || skip "local commits"
marker=$(git rev-parse --git-path dotfiles-upgrade-last-success)
if [[ $head == "$target" && -f $marker && $(<"$marker") == "$target" ]]; then
  exit 0
fi

[[ $(git branch --show-current) == main && $(git rev-parse HEAD) == "$head" ]] ||
  skip "checkout changed during fetch"
changes=$(git status --porcelain)
[[ -z $changes ]] || skip "local changes during fetch"
git merge --ff-only "$target"
./install.sh switch
# A failed activation must be retried even if Git is already up to date.
echo "$target" > "$marker"
