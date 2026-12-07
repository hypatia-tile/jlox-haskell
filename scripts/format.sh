#!/usr/bin/env bash
# Rewrite Haskell sources with the flake-pinned ormolu (deterministic for this lock).
set -euo pipefail
cd "$(dirname "$0")/.."

mapfile -t files < <(find app src test -type f -name '*.hs' | sort)
if [[ ${#files[@]} -eq 0 ]]; then
  echo "no Haskell sources found" >&2
  exit 1
fi

echo "ormolu --mode inplace (${#files[@]} files)"
ormolu --version
ormolu --mode inplace --color never "${files[@]}"
echo "ormolu: formatted"
