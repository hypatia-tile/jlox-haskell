#!/usr/bin/env bash
# Fail if any Haskell source is not formatted with the flake-pinned ormolu.
set -euo pipefail
cd "$(dirname "$0")/.."

mapfile -t files < <(find app src test -type f -name '*.hs' | sort)
if [[ ${#files[@]} -eq 0 ]]; then
  echo "no Haskell sources found" >&2
  exit 1
fi

echo "ormolu --mode check (${#files[@]} files)"
ormolu --version
ormolu --mode check --color never "${files[@]}"
echo "ormolu: ok"
