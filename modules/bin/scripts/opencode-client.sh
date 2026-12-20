# Included in the Linux wrapper only on hosts with a systemd user unit.
# Explicit connections, private servers and the unit's own `serve` bypass it.
local_client=true
for arg in "$@"; do
  case "$arg" in
    --server|--server=*|--standalone|--help|-h|--version|-v|--completions) local_client=false ;;
  esac
done
case "${1:-}" in
  serve|debug|upgrade|update|uninstall) local_client=false ;;
  service)
    if "$local_client" && [[ $# -eq 2 ]]; then
      case "$2" in
        start|restart) exec "$systemctl" --user "$2" opencode.service ;;
        stop)
          if "$systemctl" --user is-active --quiet opencode.service; then
            exec "$systemctl" --user stop opencode.service
          fi
          ;;
      esac
    fi
    local_client=false
    ;;
esac
if "$local_client"; then
  "$systemctl" --user start opencode.service
  case "${1:-}" in
    # Short-lived commands use normal service discovery after readiness.
    acp|api|auth|mcp|plugin|models|stats|mini|run|session|reload|machine|pair) ;;
    *)
      # Explicitly attach the TUI so it cannot start a server inside a Rex
      # terminal when disconnected. Only use the registered local owner's key.
      pid=$("$systemctl" --user show --value -p MainPID opencode.service)
      url=http://127.0.0.1:49374
      # shellcheck disable=SC2016 # jq variables, not shell variables
      OPENCODE_PASSWORD=$("$jq" -er --argjson pid "$pid" --arg url "$url" \
        'select(.pid == $pid and $pid > 0 and .url == $url) | .password | strings | select(length > 0)' \
        "${XDG_STATE_HOME:-$HOME/.local/state}/opencode/service.json")
      export OPENCODE_PASSWORD
      set -- --server "$url" "$@"
      ;;
  esac
fi
