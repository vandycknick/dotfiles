# Test generated shell, Git and OpenSSH configuration without contacting a host.
# shellcheck disable=SC2088 # compare literal unexpanded identity paths
set -euo pipefail
: "${personal:?}" "${agent:?}" "${coder:?}" "${out:?}"
export HOME="$TMPDIR" SSH_CONNECTION=forwarded SSH_AUTH_SOCK="$TMPDIR/forwarded"
check_login() {
  local files="$1/home-files" expected="$2"
  local actual
  actual=$(bash -c '. "$1"; echo "$MACHINE_IDENTITY:$GIT_CONFIG_GLOBAL:$SSH_AUTH_SOCK"' bash "$files/.zprofile")
  test "$actual" = "$expected:$SSH_AUTH_SOCK"
  # shellcheck disable=SC2016 # Expanded in the child Fish process
  actual=$(fish --no-config -c 'source $argv[1]; echo "$MACHINE_IDENTITY:$GIT_CONFIG_GLOBAL:$SSH_AUTH_SOCK"' "$files/.config/fish/config.fish")
  test "$actual" = "$expected:$SSH_AUTH_SOCK"
}
check_login "$personal" personal:
check_login "$agent" agent:/home/nickvd/.config/git/agent
check_login "$coder" agent:/home/coder/.config/git/agent
MACHINE_IDENTITY=agent check_login "$personal" agent:/home/nickvd/.config/git/agent

gitdir="$agent/home-files/.config/git"
test "$(git config --file "$gitdir/config" --get gpg.format)" = openpgp
test "$(git config --file "$gitdir/agent" --includes --get gpg.format)" = ssh
test "$(git config --file "$gitdir/agent" --includes --get user.signingkey)" = '~/.ssh/agent_ed25519.pub'
for host in github.com codeberg.org; do
  for identity in personal agent; do
    expected=id_rsa
    if [[ $identity == agent ]]; then expected=agent_ed25519.pub; fi
    keys=$(MACHINE_IDENTITY=$identity ssh -G -F "$agent/home-files/.ssh/config" "$host" |
      awk '$1 == "identityfile" && $2 != "none" {print $2}')
    test "$keys" = "~/.ssh/$expected"
  done
done
touch "$out"
