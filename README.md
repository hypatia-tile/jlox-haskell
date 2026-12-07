# jlox-haskell

Haskell reimplementation of **jlox**, the tree-walk Lox interpreter from
[*Crafting Interpreters*](https://craftinginterpreters.com/).

This project uses **Nix flakes** for a reproducible GHC/Cabal toolchain,
idiomatic Haskell ADTs instead of Java’s Visitor pattern, and a mix of
example tests plus QuickCheck properties as light formal verification.

## Quick start

```bash
nix develop          # enter the tool shell
cabal run jlox -- examples/hello.lox
cabal test
```

Or without a shell:

```bash
nix build
./result/bin/jlox examples/hello.lox
nix flake check
```

## Learn the codebase

Start here if you are new to Haskell or this repo:

* [docs/ONBOARDING.md](docs/ONBOARDING.md) — beginner path  
* [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — how the pieces fit  
* [docs/PLAN.md](docs/PLAN.md) — build plan  
* [docs/VERIFICATION.md](docs/VERIFICATION.md) — property laws  
* [docs/PROBLEMS.md](docs/PROBLEMS.md) — issues found while building  
* [docs/meetings/](docs/meetings/) — English decision notes  

## Status

Implements Part II of the book: scanning, parsing, variables, control flow,
functions, resolver, classes, and inheritance.
