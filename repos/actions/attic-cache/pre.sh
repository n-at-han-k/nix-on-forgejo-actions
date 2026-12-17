#!/usr/bin/env bash
set -euo pipefail

attic login --set-default attic "$INPUT_ENDPOINT" "$INPUT_TOKEN"
attic cache create "$INPUT_CACHE" --public 2>/dev/null || true
attic cache configure "$INPUT_CACHE" --priority "${INPUT_PRIORITY:-30}" --public >/dev/null 2>&1 || true
attic use "$INPUT_CACHE"

find /nix/store -mindepth 1 -maxdepth 1 -name '*-*' -not -name '.*' -printf '%p\n' \
  | sort > /tmp/attic-cache-before
