{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
  inherit (config.dotfiles) roles;
  agentEnv = import ../git/identity.nix { inherit config lib; };
  gpgconf = "${config.programs.gpg.package}/bin/gpgconf";

  # The same Git environment as an agent login, even outside a shell.
  with-agent = pkgs.writeShellApplication {
    name = "with-agent";
    text = ''
      if [ "$#" -eq 0 ]; then
        echo 'Usage: with-agent COMMAND [ARG ...]' >&2
        exit 2
      fi

      # Callers outside a login shell (GUI apps, launchd on macOS) may lack the
      # session variables or carry another agent's socket; keep only a socket
      # forwarded by sshd.
      export GNUPGHOME="''${GNUPGHOME:-${config.programs.gpg.homedir}}"
      if [ -z "''${SSH_CONNECTION:-}" ] || [ ! -S "''${SSH_AUTH_SOCK:-}" ]; then
        SSH_AUTH_SOCK=$(${gpgconf} --list-dirs agent-ssh-socket)
        export SSH_AUTH_SOCK
      fi
    ''
    + lib.optionalString isDarwin ''
      # No socket activation on macOS (modules/gpg): connecting starts the agent.
      ${config.programs.gpg.package}/bin/gpg-connect-agent --quiet /bye
    ''
    + ''

      export MACHINE_IDENTITY=agent
      ${agentEnv.sh}
      exec "$@"
    '';
  };

  # Coding-agent CLIs run in the agent context on agent machines, or wherever
  # the agent key is present; otherwise as the user. The wrapper shadows the
  # package's own binary (hiPrio) while its man pages and completions stay.
  agentClis = [
    {
      name = "claude";
      package = pkgs.claude-code;
    }
    {
      name = "codex";
      package = pkgs.codex;
      # Updates come from nixpkgs; the built-in updater would install a curl
      # copy into ~/.local/bin.
      args = [
        "-c"
        "check_for_update_on_startup=false"
      ];
    }
    {
      name = "opencode";
      package = pkgs.opencode;
      init = lib.optionalString (!isDarwin) ''
        if [[ -e /etc/systemd/user/opencode.service ]]; then
          systemctl=${pkgs.systemd}/bin/systemctl
          jq=${pkgs.jq}/bin/jq
          ${builtins.readFile ./scripts/opencode-client.sh}
        fi
      '';
    }
  ];

  mkAgentCli =
    {
      name,
      package,
      args ? [ ],
      init ? "",
    }:
    let
      exec = "${lib.getExe' package name} ${lib.escapeShellArgs args}";
    in
    pkgs.writeShellApplication {
      inherit name;
      text = ''
        ${init}
        key="$HOME/.ssh/agent_ed25519"
        if [ "''${MACHINE_IDENTITY:-}" = agent ] || [ -e "$key" ] || [ -L "$key" ] ||
          [ -e "$key.pub" ] || [ -L "$key.pub" ]; then
          exec ${lib.getExe with-agent} ${exec} "$@"
        fi
        exec ${exec} "$@"
      '';
    };

  # Personal commands, shellchecked at build time with their tools pinned.
  mkScript =
    name: args:
    pkgs.writeShellApplication (
      {
        inherit name;
        text = builtins.readFile ./scripts/${name}.sh;
      }
      // args
    );

  scripts =
    lib.optionals (roles.cloud && roles.development) [
      (mkScript "ecr-docker-login" {
        runtimeInputs = with pkgs; [
          awscli2
          docker-client
        ];
        bashOptions = [
          "errexit"
          "pipefail"
        ];
      })
    ]
    ++ lib.optionals roles.kubernetes [
      (mkScript "kubectl-ctx" {
        runtimeInputs = with pkgs; [
          gnugrep
          gum
          kubectl
        ];
      })
    ]
    ++ lib.optionals (roles.kubernetes && roles.cloud) [
      (mkScript "kubectl-ec2" {
        runtimeInputs = with pkgs; [
          awscli2
          coreutils
          gawk
          kubectl
          ssm-session-manager-plugin
          yq-go
        ];
      })
    ];
in
{
  home.packages = [
    with-agent
  ]
  ++ lib.optionals roles.agents (
    lib.concatMap (cli: [
      cli.package
      (lib.hiPrio (mkAgentCli cli))
    ]) agentClis
  )
  ++ scripts;
}
