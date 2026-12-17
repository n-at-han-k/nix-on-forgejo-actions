{ config, lib, pkgs, ... }:
let
  cfg = config.services.forgejo-runner;
  cachePort = 42000;
in
{
  options.services.forgejo-runner = {
    enable = lib.mkEnableOption "a Podman-isolated Forgejo Actions runner";
    url = lib.mkOption {
      type = lib.types.str;
      description = "Forgejo base URL.";
    };
    tokenFile = lib.mkOption {
      type = lib.types.path;
      description = "File containing the runner registration token as TOKEN=...";
    };
    labels = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "nixos:docker://localhost:3001/root/nixos-runner:latest" ];
      description = "Runner labels and their OCI images.";
    };
    capacity = lib.mkOption {
      type = lib.types.ints.positive;
      default = 1;
      description = "Maximum concurrent jobs.";
    };
  };

  config = lib.mkIf cfg.enable {
    virtualisation.podman.enable = true;

    services.gitea-actions-runner = {
      package = pkgs.forgejo-runner;
      instances.default = {
        enable = true;
        name = "runner@forgejo";
        inherit (cfg) url tokenFile labels;
        settings = {
          runner.capacity = cfg.capacity;
          cache = {
            enable = true;
            host = "host.containers.internal";
            proxy_port = cachePort;
          };
        };
      };
    };

    networking.firewall.interfaces."podman+".allowedTCPPorts = [ cachePort ];
  };
}
