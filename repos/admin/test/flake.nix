{
  description = "Forgejo Actions Nix caching demo";

  outputs = { self }:
    let
      demo = derivation {
        name = "attic-cache-demo";
        system = "x86_64-linux";
        builder = "/bin/bash";
        PATH = "/bin";
        args = [ "-c" ''
          echo "building attic-cache-demo on the NixOS runner"
          mkdir -p $out
          echo "Hello from the NixOS runner! (v2)" > $out/message.txt
        '' ];
      };

      wrapperDemo = derivation {
        name = "wrapper-post-demo";
        system = "x86_64-linux";
        builder = "/bin/bash";
        PATH = "/bin";
        args = [ "-c" ''
          echo "building wrapper-post-demo on the NixOS runner"
          mkdir -p $out
          echo "Pushed by the wrapper post hook!" > $out/message.txt
        '' ];
      };
    in
    {
      packages.x86_64-linux.default = demo;
      packages.x86_64-linux.wrapper-demo = wrapperDemo;
      checks.x86_64-linux.default = demo;
    };
}
