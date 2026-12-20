# Shared by login shells and with-agent (including GUI-launched clients).
{ config, lib }:
let
  env = {
    GIT_CONFIG_GLOBAL = "${config.xdg.configHome}/git/agent";
    GIT_SSH_COMMAND = "ssh";
  };
  exports =
    prefix: separator:
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (k: v: "${prefix} ${k}${separator}${lib.escapeShellArg v}") env
    );
in
{
  sh = exports "export" "=";
  fish = exports "set -gx" " ";
}
