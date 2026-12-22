{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.dotfiles) roles;
  role =
    description:
    lib.mkOption {
      type = lib.types.bool;
      default = true;
      inherit description;
    };
in
{
  options.dotfiles.desktop = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Whether this machine runs a graphical session.";
  };

  options.dotfiles.roles = {
    development = role "Install Neovim, development tools and container clients.";
    cloud = role "Install AWS, Google Cloud and Ansible tools.";
    kubernetes = role "Install Kubernetes tools and k9s configuration.";
    agents = role "Install coding-agent CLIs, wrappers and client configuration.";
  };

  config = {
    home.packages =
      with pkgs;
      lib.optionals roles.development [
        docker-client
        docker-compose
        # We only use the Coder client. Skip the wrapper that adds the provisioner to PATH.
        (coder.overrideAttrs (_: {
          postInstall = "";
        }))
        shellcheck
        (import ../../.config/nvim/package.nix { inherit pkgs; })
      ]
      ++ lib.optionals roles.cloud [
        awscli2
        ssm-session-manager-plugin
        google-cloud-sdk
        gcx
        python3Packages.ansible-core
      ]
      ++ lib.optionals roles.kubernetes [
        kubectl
        kubernetes-helm
        k9s
      ];

    # k9s rewrites config.yaml. Seed it after Home Manager removes any old
    # managed link, then leave the user's file alone on subsequent switches.
    home.activation.k9sDefaults = lib.mkIf roles.kubernetes (
      lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        if [[ ! -e "${config.xdg.configHome}/k9s/config.yaml" && ! -L "${config.xdg.configHome}/k9s/config.yaml" ]]; then
          run install -Dm600 ${./k9s-defaults.yaml} "${config.xdg.configHome}/k9s/config.yaml"
        fi
      ''
    );
  };
}
