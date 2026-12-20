{
  config,
  lib,
  pkgs,
  machineIdentity,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
  # GnuPG always enforces the maximum even with an unlimited idle TTL.
  # Use a signed-int-safe lifetime (~68 years) on dedicated agent machines.
  sshCache = if machineIdentity == "agent" then 2147483647 else 86400;
  # Starts gpg-agent if it isn't running, in ~10 ms; `gpgconf --launch` takes
  # ~360 ms even when the agent is already up.
  startAgent = "${config.programs.gpg.package}/bin/gpg-connect-agent --quiet /bye";
in
{
  # Keyrings and trust stay mutable state in the home directory (git-ignored).
  programs.gpg = {
    enable = true;
    homedir = "${config.xdg.dataHome}/gnupg";

    # Home Manager's defaults already match drduh's YubiKey-Guide gpg.conf
    # (cipher/digest preferences, long key ids, no comments or version, ...).
    settings = {
      no-greeting = true;
      armor = true;
      # Disable recipient key ID in messages (breaks Mailvelope).
      throw-keyids = true;
    };
  };

  # One agent for everything: the YubiKey through scdaemon, and the agent SSH
  # key, imported once with `ssh-add ~/.ssh/agent_ed25519` and kept
  # passphrase-protected in the agent's key store. sshAuthSock points shells
  # at it unless an agent was forwarded. Socket-activated by systemd on Linux.
  services.gpg-agent = {
    enable = true;
    enableSshSupport = true;

    # https://github.com/drduh/YubiKey-Guide/blob/master/config/gpg-agent.conf
    defaultCacheTtl = 60;
    maxCacheTtl = 120;

    # In-memory only; a restart or cache flush still requires an unlock.
    defaultCacheTtlSsh = sshCache;
    maxCacheTtlSsh = sshCache;

    # Headless machines prompt in the SSH terminal.
    pinentry.package =
      if !config.dotfiles.desktop then
        pkgs.pinentry-curses
      else if isDarwin then
        pkgs.pinentry_mac
      else
        pkgs.pinentry-gnome3;
    # Not set before; pinentry-mac and Wayland ignore it anyway.
    grabKeyboardAndMouse = false;
  };

  # gpg-agent only accepts systemd-style sockets (LISTEN_FDS), and Home
  # Manager's launchd agent binds them under /private/var/run instead of the
  # directory gpgconf reports. On macOS the agent starts on demand instead:
  # every shell (and with-agent) connects to it, which starts it. Interactive
  # Fish already does so through Home Manager's updatestartuptty hook.
  launchd.agents.gpg-agent.enable = lib.mkForce false;
  programs.fish.shellInit = lib.mkIf isDarwin ''
    status is-interactive; or ${startAgent}
  '';

  home.packages = [ pkgs.yubikey-manager ];
}
