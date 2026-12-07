---
name: jlox-nix-workflow
description: Reproducible Nix flakes + Cabal workflow for jlox-haskell. Use when building, testing, entering a shell, or changing flake/cabal tooling in this repo.
---
# jlox Nix workflow

## Defaults

- **Nix flakes are the supported toolchain.** Do not document GHCup as required.
- Enable `nix-command` and `flakes` in `~/.config/nix/nix.conf` when missing.
- Prefer `nix develop` for interactive work; `nix build` / `nix flake check` for CI-like verification.

## Commands

```bash
nix develop          # GHC, Cabal, HLS, ormolu, project deps
cabal build
cabal test
cabal run jlox -- examples/hello.lox
bash scripts/format.sh        # ormolu inplace (flake-pinned)
bash scripts/check-format.sh  # ormolu --mode check
nix build
nix flake check               # tests + smoke + ormolu
```

Format rules: see `jlox-ormolu-ci`. CI: `.github/workflows/ci.yml`.

## Conventions that saved us time

1. **Stage files before flake evaluation** — Nix only sees Git-tracked (or intended) paths; `git add` before `nix flake lock` / `nix build` if you hit “not tracked”.
2. **Smoke-test file mode, not the REPL** — REPL prints `> ` prompts; flake checks should run `jlox prog.lox`.
3. **Pin nixpkgs via `flake.lock`** — do not instruct beginners to chase floating channels.
4. **Cabal describes the package; the flake calls `callCabal2nix`** — change dependencies in `jlox.cabal`, then rebuild with Nix.

## When editing the flake

- Keep `devShells.default` documenting the four commands above in `shellHook`.
- `checks` must stay green: package build (runs tests) + executable smoke on a temp `.lox` file.
