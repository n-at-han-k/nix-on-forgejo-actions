# actions-test

Experimenting with Forgejo Actions on a custom NixOS runner image, with
Attic as a Nix binary cache.

The workflow builds a small derivation on the first job, pushes it to Attic,
then proves a second fresh job container can substitute it from Attic.
