{ pkgs, ... }:
let
  updater = pkgs.writeShellApplication {
    name = "dotfiles-upgrade";
    runtimeInputs = with pkgs; [
      coreutils
      git
      nix
    ];
    text = builtins.readFile ./updater.sh;
  };
in
{
  systemd.user = {
    services.dotfiles-upgrade = {
      Unit = {
        Description = "Apply merged dotfiles";
        X-SwitchMethod = "keep-old";
      };
      Service = {
        Type = "oneshot";
        WorkingDirectory = "%h/.dotfiles";
        # A switch can remove this unit. Give the worker its own cgroup
        # and journal, but wait for its result during normal upgrades.
        ExecStart = "${pkgs.systemd}/bin/systemd-run --user --wait --collect --same-dir --unit=dotfiles-activation ${updater}/bin/dotfiles-upgrade";
      };
    };

    timers.dotfiles-upgrade = {
      Unit.Description = "Check for merged dotfiles hourly";
      Timer = {
        OnCalendar = "hourly";
        RandomizedDelaySec = "10min";
        Persistent = true;
      };
      Install.WantedBy = [ "timers.target" ];
    };
  };
}
