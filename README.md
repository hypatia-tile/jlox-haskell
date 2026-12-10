# jlox-haskell

Haskell reimplementation of **jlox**, the tree-walk Lox interpreter from
[*Crafting Interpreters*](https://craftinginterpreters.com/).

This project uses **Nix flakes** for a reproducible GHC/Cabal toolchain,
idiomatic Haskell ADTs instead of Java’s Visitor pattern, and a mix of
example tests plus QuickCheck properties as light formal verification.

## Tags

| Tag | Meaning |
|---|---|
| [`beginner-friendly-v0.1.0`](https://github.com/hypatia-tile/jlox-haskell/releases/tag/beginner-friendly-v0.1.0) | Pedagogical flat-module baseline |
| [`v0.2.0`](https://github.com/hypatia-tile/jlox-haskell/releases/tag/v0.2.0) | Learnable rewrite + ormolu/CI |

```bash
git checkout beginner-friendly-v0.1.0   # book-shaped code
git checkout v0.2.0                     # current layout + CI
```

Trade-offs of the baseline are in
[docs/meetings/004-compromises-brainstorm.md](docs/meetings/004-compromises-brainstorm.md).
Walk the rewrite **one commit at a time** via
[docs/LEARNING_PATH.md](docs/LEARNING_PATH.md).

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

* [docs/ONBOARDING.md](docs/ONBOARDING.md) — beginner path (with reference links)  
* [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — how the pieces fit  
* [docs/FAQ.md](docs/FAQ.md) — batch vs REPL state and related questions  
* [docs/PLAN.md](docs/PLAN.md) — build plan  
* [docs/VERIFICATION.md](docs/VERIFICATION.md) — property laws  
* [docs/PROBLEMS.md](docs/PROBLEMS.md) — issues found while building  
* [docs/meetings/](docs/meetings/) — English decision notes  
* [`.cursor/skills/`](.cursor/skills/) — reproducible agent/workflow skills  

## Status

Implements Part II of the book: scanning, parsing, variables, control flow,
functions, resolver, classes, and inheritance.
