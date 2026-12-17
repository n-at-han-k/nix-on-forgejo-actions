{
  description = "Forgejo Actions NixOS runner image with Attic binary cache";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";
  };

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];

      # Passed by ./bin/start after it creates the Attic cache. Build with
      # `nix build --impure .#nixos` when setting this.
      atticPublicKey = builtins.getEnv "ATTIC_PUBLIC_KEY";

      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs:
        let
          inherit (pkgs)
            runCommandLocal
            buildEnv
            writeTextDir
            cacert
            ;

          # Same lean Nix profile approach as the article: only the CLI
          # binaries jobs need, not the whole nix package closure.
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
              pkgs.bashInteractive
              pkgs.coreutils
              pkgs.diffutils
              pkgs.git
              pkgs.git-lfs
              pkgs.curl
              pkgs.cacert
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
              pkgs.nodejs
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

          # Nix configuration baked into the image. The Attic cache is
          # configured as a substituter alongside cache.nixos.org; its public
          # key is injected when bin/start builds the image.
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

          sslCerts = runCommandLocal "ssl-certs" { } ''
            mkdir -p $out/etc/ssl/certs
            ln -s ${cacert}/etc/ssl/certs/ca-bundle.crt $out/etc/ssl/certs/ca-certificates.crt
          '';

          rootDirs = runCommandLocal "root-dirs" { } ''
            mkdir -p $out/tmp
            mkdir -p $out/var/tmp
            mkdir -p $out/root
            mkdir -p $out/nix/var/nix
            mkdir -p $out/etc
            mkdir -p $out/usr/bin
            mkdir -p $out/home/runner
            ln -s ${pkgs.coreutils}/bin/env $out/usr/bin/env

            echo "root:x:0:0:root:/root:/bin/bash" > $out/etc/passwd
            echo "runner:x:1000:1000:runner:/home/runner:/bin/bash" >> $out/etc/passwd
            echo "root:x:0:" > $out/etc/group
            echo "runner:x:1000:" >> $out/etc/group
          '';
          nixosImage = pkgs.dockerTools.buildImage {
            name = "nixos";
            tag = "latest";

            copyToRoot = [
              rootEnv
              nixConf
              sslCerts
              rootDirs
            ];

            extraCommands = ''
              mkdir -p tmp home/runner
              chmod 1777 tmp
              chmod 0777 home/runner
            '';

            config = {
              Cmd = [ "/bin/bash" ];
              Env = [
                "PATH=/bin"
                "SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt"
                "NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt"
                "NIX_PATH=nixpkgs=channel:nixpkgs-unstable"
                "HOME=/root"
                "ATTIC_URL=http://attic:8080"
                "ATTIC_CACHE=ci"
              ];
              WorkingDir = "/root";
            };
          };
        in
        {
          nixos = nixosImage;
          default = nixosImage;

          # Host-side tools used by bin/start.
          attic-client = pkgs.attic-client;
          skopeo = pkgs.skopeo;
        });
    };
}
