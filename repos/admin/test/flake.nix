{
  description = "Forgejo Actions Nix caching demo";

  outputs = { self }: {
    packages.x86_64-linux.default = derivation {
      name = "attic-cache-demo";
      system = "x86_64-linux";
      builder = "/bin/bash";
      PATH = "/bin";
      args = [ "-c" ''
        echo "building attic-cache-demo on the NixOS runner"
        mkdir -p $out
        echo "Hello from the NixOS runner!" > $out/message.txt
      '' ];
    };
  };
}
