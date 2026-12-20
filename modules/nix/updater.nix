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
        Description = "Apply merged dotfiles on nixner";
        X-SwitchMethod = "keep-old";
      };
      Service = {
        Type = "oneshot";
        WorkingDirectory = "%h/.dotfiles";
        ExecStart = "${updater}/bin/dotfiles-upgrade";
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
