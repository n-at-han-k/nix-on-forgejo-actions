{
  description = "Forgejo Actions NixOS runner image with Attic binary cache";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";
    nix-fast-build = {
      url = "github:Mic92/nix-fast-build";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, nix-fast-build }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];

      # Passed by ./bin/start after it creates the Attic cache. Build with
      # `nix build --impure .#nixos` when setting this.
      atticPublicKey = builtins.getEnv "ATTIC_PUBLIC_KEY";

      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      nixosModules.forgejo-runner = import ./nixos/forgejo-runner.nix;

      packages = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          inherit (pkgs)
            runCommandLocal
            buildEnv
            writeTextDir
            cacert
            ;

          nixFastBuild = nix-fast-build.packages.${system}.default;

          # Lean Nix profile: only the CLI binaries jobs need.
          nixProfile = runCommandLocal "nix-profile" { } ''
            mkdir -p $out/bin
            ln -s ${pkgs.nix}/bin/nix $out/bin/nix
            ln -s ${pkgs.nix}/bin/nix-store $out/bin/nix-store
            ln -s ${pkgs.nix}/bin/nix-build $out/bin/nix-build
            ln -s ${pkgs.nix}/bin/nix-shell $out/bin/nix-shell
            ln -s ${pkgs.nix}/bin/nix-env $out/bin/nix-env
            ln -s ${pkgs.nix}/bin/nix-instantiate $out/bin/nix-instantiate
            ln -s ${pkgs.nix}/bin/nix-hash $out/bin/nix-hash
            ln -s ${pkgs.nix}/bin/nix-copy-closure $out/bin/nix-copy-closure
          '';

          asRunner = pkgs.writeShellScriptBin "as-runner" ''
            exec ${pkgs.util-linux}/bin/setpriv \
              --reuid=1000 --regid=1000 --clear-groups \
              env HOME=/home/runner "$@"
          '';

          rootEnv = buildEnv {
            name = "root-env";
            paths = [
              nixProfile
              nixFastBuild
              pkgs.bashInteractive
              pkgs.busybox
              pkgs.coreutils
              pkgs.diffutils
              pkgs.git
              pkgs.git-lfs
              pkgs.curl
              pkgs.cacert
              pkgs.cachix
              pkgs.gnutar
              pkgs.gzip
              pkgs.bzip2
              pkgs.xz
              pkgs.zstd
              pkgs.openssh
              pkgs.gnugrep
              pkgs.gnused
              pkgs.gawk
              pkgs.findutils
              pkgs.which
              pkgs.file
              pkgs.gnumake
              pkgs.just
              pkgs.jq
              pkgs.cpio
              pkgs.sqlite
              pkgs.sudo
              pkgs.forgejo-cli
              pkgs.nodejs_24
              pkgs.skopeo
              pkgs.attic-client
              asRunner
            ];
            pathsToLink = [
              "/bin"
              "/etc"
              "/lib"
              "/share"
            ];
          };

          nixConf = writeTextDir "etc/nix/nix.conf" ''
            build-users-group =
            experimental-features = nix-command flakes
            sandbox = false
            substituters = http://attic:8080/ci https://cache.nixos.org
            trusted-public-keys = ${pkgs.lib.concatStringsSep " " (
              pkgs.lib.optional (atticPublicKey != "") atticPublicKey
              ++ [ "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=" ]
            )}
            fallback = true
            connect-timeout = 5
          '';

          rootDirs = runCommandLocal "root-dirs" { } ''
            mkdir -p $out/tmp $out/var/tmp $out/root $out/nix/var/nix $out/etc
            mkdir -p $out/usr/bin $out/home/runner $out/home/runneradmin
            mkdir -p $out/etc/pam.d $out/etc/containers
            ln -s ${pkgs.coreutils}/bin/env $out/usr/bin/env

            cat > $out/etc/passwd <<'EOF'
            root:x:0:0:root:/root:/bin/bash
            runner:x:1000:1000:runner:/home/runner:/bin/bash
            runneradmin:x:1001:1001:runneradmin:/home/runneradmin:/bin/bash
            EOF
            cat > $out/etc/group <<'EOF'
            root:x:0:
            runner:x:1000:
            runneradmin:x:1001:
            EOF

            printf 'runner ALL=(ALL) NOPASSWD: ALL\nrunneradmin ALL=(ALL) NOPASSWD: ALL\n' \
              > $out/etc/sudoers
            chmod 0440 $out/etc/sudoers
            printf 'auth sufficient pam_rootok.so\nauth required pam_deny.so\naccount required pam_permit.so\nsession required pam_permit.so\n' \
              > $out/etc/pam.d/sudo

            cat > $out/etc/gitconfig <<'EOF'
            [filter "lfs"]
            	clean = git-lfs clean -- %f
            	smudge = git-lfs smudge -- %f
            	process = git-lfs filter-process
            	required = true
            EOF

            cat > $out/etc/containers/policy.json <<'EOF'
            {
              "default": [{"type": "insecureAcceptAnything"}]
            }
            EOF
          '';
        in
        {
          nixos = pkgs.dockerTools.buildLayeredImageWithNixDb {
            name = "nixos";
            tag = "latest";

            contents = [
              rootEnv
              nixConf
              rootDirs
            ];

            extraCommands = ''
              mkdir -p tmp var/tmp home/runner home/runneradmin
              chmod 1777 tmp var/tmp
              chmod 0777 home/runner home/runneradmin
            '';

            config = {
              Cmd = [ "/bin/bash" ];
              Env = [
                "PATH=/bin"
                "SSL_CERT_FILE=/etc/ssl/certs/ca-bundle.crt"
                "NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-bundle.crt"
                "NIX_PATH=nixpkgs=channel:nixpkgs-unstable"
                "HOME=/root"
                "ATTIC_URL=http://attic:8080"
                "ATTIC_CACHE=ci"
              ];
              WorkingDir = "/root";
            };
          };

          default = self.packages.${system}.nixos;

          # Host-side tools used by bin/start.
          attic-client = pkgs.attic-client;
          skopeo = pkgs.skopeo;
          nix-fast-build = nixFastBuild;
        });
    };
}
