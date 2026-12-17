#!/usr/bin/env bash
set -uo pipefail

valid_paths=$(
  find /nix/store -mindepth 1 -maxdepth 1 -name '*-*' -not -name '.*' \
    | head -1000 \
    | xargs -I {} -P "$(nproc)" sh -c 'nix path-info "$1" >/dev/null 2>&1 && echo "$1" || true' _ {} \
    | tr '\n' ' '
)

if [ -n "$valid_paths" ]; then
  for i in 1 2 3 4 5 6 7 8 9 10; do
    if attic push "$INPUT_CACHE" $valid_paths; then
      break
    fi
    [ "$i" -eq 10 ] && exit 1
    sleep 5
  done
fi
