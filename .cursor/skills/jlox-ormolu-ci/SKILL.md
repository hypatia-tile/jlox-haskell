---
name: jlox-ormolu-ci
description: Deterministic ormolu formatting and CI checks for jlox-haskell. Use when formatting Haskell, editing CI, or explaining how style is enforced.
---
# Ormolu + CI

## Determinism rule

- **Always** run ormolu through the flake: `nix develop --command …` or a flake `check`.
- Do **not** install a global ormolu from Cabal/GHCup for “official” format — version drift breaks CI.
- Version is fixed by `flake.lock` → nixpkgs → `pkgs.ormolu` (currently documented via `ormolu --version` in CI logs).

## Local commands

```bash
nix develop --command bash scripts/format.sh       # rewrite
nix develop --command bash scripts/check-format.sh # fail if dirty
nix flake check                                    # tests + smoke (+ ormolu check when wired)
```

## CI

GitHub Actions workflow `.github/workflows/ci.yml`:

1. Ormolu `--mode check` on `app/` `src/` `test/`
2. `nix flake check` (Cabal test suite + binary smoke)

## When formatting fights you

1. Re-run `scripts/format.sh` under `nix develop`.
2. If CI still disagrees, compare `ormolu --version` locally vs the CI log — lockfile mismatch.
3. Commit format-only changes as `style:` or `chore:` Conventional Commits.
