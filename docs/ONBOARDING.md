# Onboarding — Haskell beginners welcome

This guide assumes you know some programming, but **not** Haskell.
It gets you from zero to a running Lox interpreter using **Nix**.

## What you are looking at

`jlox` is the tree-walk interpreter from Robert Nystrom’s
[*Crafting Interpreters*](https://craftinginterpreters.com/).
This repository reimplements it in Haskell.

You do **not** need to know Java or the Visitor pattern.
Haskell code here uses:

* **algebraic data types** for the AST (`data Expr = ...`)
* **pattern matching** instead of visitors
* **pure functions** plus a small monadic stack for errors / store / IO

## Prerequisites

1. Install [Nix](https://nixos.org/download/) (any modern version).
2. Enable flakes (once):

```bash
mkdir -p ~/.config/nix
echo 'experimental-features = nix-command flakes' >> ~/.config/nix/nix.conf
```

That is enough. You do **not** need a global GHC or Cabal install.

## First 10 minutes

From the repository root:

```bash
# Enter a shell with GHC, Cabal, HLS, and project deps
nix develop

# Build the library + jlox executable
cabal build

# Run a sample program
cabal run jlox -- examples/hello.lox

# Start a REPL (type Lox statements, Ctrl-D to exit)
cabal run jlox

# Run unit + property tests
cabal test
```

Without entering the shell you can also:

```bash
nix build          # creates ./result/bin/jlox
./result/bin/jlox examples/hello.lox
nix flake check    # build + smoke test
```

## Mental map of the code

| Path | Role |
|---|---|
| `src/Lox/Scanner.hs` | Characters → tokens |
| `src/Lox/Parser.hs` | Tokens → AST |
| `src/Lox/Ast.hs` | Expression / statement types |
| `src/Lox/Resolver.hs` | Static scope analysis |
| `src/Lox/Interpreter.hs` | Tree-walk evaluation |
| `src/Lox/Environment.hs` | Name → store location |
| `src/Lox/Value.hs` | Runtime values |
| `src/Lox/Run.hs` | Glue: scan→parse→resolve→interpret |
| `app/Main.hs` | CLI / REPL |
| `test/` | Hspec examples + QuickCheck laws |
| `docs/` | Plan, architecture, problems, verification |

Pipeline:

```
source → Scanner → Parser → Resolver → Interpreter → print / effects
```

## Tiny Haskell cheat-sheet (only what you need here)

```haskell
-- A sum type (like an enum + payloads)
data Color = Red | Green | Blue

-- Pattern matching replaces long if/else chains
area shape = case shape of
  Circle r -> pi * r * r
  Rect w h -> w * h

-- Maybe is optional values: Just x or Nothing
-- Either is success/failure: Right ok or Left err

-- Text is an efficient Unicode string (we use it for source code)
```

If a type signature looks scary (`ExceptT e (StateT s IO) a`), read it as:

> “A computation that can fail with `e`, thread state `s`, and do IO, finally producing `a`.”

## How to make a small change safely

1. Pick a failing example under `examples/` or add a test in `test/`.
2. Run `cabal test` inside `nix develop`.
3. Edit one module; keep comments in English.
4. Re-run tests before committing.

## Where to read next

1. `docs/ARCHITECTURE.md` — design choices vs. the book’s Java code  
2. `docs/PLAN.md` — phased plan and success criteria  
3. `docs/VERIFICATION.md` — what our “light formal verification” means  
4. `docs/PROBLEMS.md` — real issues we hit while building  
5. `docs/meetings/` — English decision log  

## Getting help from the book

Chapters that map cleanly onto this repo:

| Book chapter | Module(s) |
|---|---|
| 4 Scanning | `Lox.Scanner` |
| 5–6 Representing & Parsing Expressions | `Lox.Ast`, `Lox.Parser` |
| 7–8 Evaluating / Statements | `Lox.Interpreter` |
| 9–10 Control flow & Functions | `Lox.Interpreter`, `Lox.Parser` |
| 11 Resolving and Binding | `Lox.Resolver` |
| 12–13 Classes & Inheritance | `Lox.Interpreter`, `Lox.Resolver` |
