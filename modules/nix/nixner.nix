{ pkgs, ... }:
let
  deploy = pkgs.writeShellApplication {
    name = "dotfiles-deploy";
    runtimeInputs = with pkgs; [
      coreutils
      git
      nix
    ];
    text = builtins.readFile ./deploy.sh;
  };
in
{
  systemd.user = {
    services.dotfiles-deploy = {
      Unit = {
        Description = "Apply merged dotfiles on nixner";
        X-SwitchMethod = "keep-old";
      };
      Service = {
        Type = "oneshot";
        WorkingDirectory = "%h/.dotfiles";
        ExecStart = "${deploy}/bin/dotfiles-deploy";
      };
    };

    timers.dotfiles-deploy = {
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
