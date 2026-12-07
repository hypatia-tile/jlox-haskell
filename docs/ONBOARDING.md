# Onboarding — Haskell beginners welcome

This guide assumes you know some programming, but **not** Haskell.
It gets you from zero to a running Lox interpreter using **Nix**.

> **Pedagogical baseline:** the first complete implementation is tagged
> [`beginner-friendly-v0.1.0`](https://github.com/hypatia-tile/jlox-haskell/releases/tag/beginner-friendly-v0.1.0)
> (annotated tag on `main`). Later branches may optimize structure; that tag
> stays the readable reference. Compromises are listed in
> [`docs/meetings/004-compromises-brainstorm.md`](meetings/004-compromises-brainstorm.md).
>
> **Commit tour:** walk the rewrite one idea at a time via
> [`docs/LEARNING_PATH.md`](LEARNING_PATH.md) (Conventional Commits, low
> cognitive-load ordering).
## What you are looking at

`jlox` is the tree-walk interpreter from Robert Nystrom’s
[*Crafting Interpreters*](https://craftinginterpreters.com/)
([online book](https://craftinginterpreters.com/contents.html),
[Part II — A Tree-Walk Interpreter](https://craftinginterpreters.com/a-tree-walk-interpreter.html)).
This repository reimplements it in Haskell.

You do **not** need to know Java or the [Visitor pattern](https://en.wikipedia.org/wiki/Visitor_pattern).
Haskell code here uses:

* **[algebraic data types](https://en.wikipedia.org/wiki/Algebraic_data_type)** for the AST (`data Expr = ...`)
* **[pattern matching](https://www.haskell.org/tutorial/patterns.html)** instead of visitors
* **pure functions** plus a small monadic stack for errors / store / IO  
  (see [What a Monad is not](https://wiki.haskell.org/What_a_Monad_is_not) if the M-word scares you)

## Prerequisites

1. Install [Nix](https://nixos.org/download/) (any modern version).  
   Flakes overview: [Nix flakes](https://nixos.wiki/wiki/Flakes) · [nix.dev flakes tutorial](https://nix.dev/concepts/flakes.html)
2. Enable flakes (once):

```bash
mkdir -p ~/.config/nix
echo 'experimental-features = nix-command flakes' >> ~/.config/nix/nix.conf
```

That is enough. You do **not** need a global GHC or Cabal install.  
(If you want background: [GHC](https://www.haskell.org/ghc/), [Cabal user guide](https://cabal.readthedocs.io/).)

Optional: [direnv](https://direnv.net/) + [`nix-direnv`](https://github.com/nix-community/nix-direnv) will auto-load `.envrc`.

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

Cabal refresher: [cabal build / run / test](https://cabal.readthedocs.io/en/stable/getting-started.html).

## Mental map of the code

| Path | Role |
|---|---|
| `src/Lox/…` | Library (syntax, front end, evaluator, driver) |
| `app/Main.hs` | CLI / REPL |
| `test/` | [Hspec](https://hspec.github.io/) examples + [QuickCheck](https://hackage.haskell.org/package/QuickCheck) laws |
| `docs/` | Plan, architecture, FAQ, problems, verification |
| `.cursor/skills/` | Agent/reproducible workflow skills for this repo |

Canonical pipeline (same as the book):

```
source → Scanner → Parser → Resolver → Interpreter → print / effects
```

Batch vs REPL **session** lifetimes (globals + heap): see
[FAQ.md](FAQ.md) and the comments in `app/Main.hs`.

Exact module paths may move between the beginner tag and rewrite branches;
start from `Lox.Driver.Run` / `Lox.Run` and follow imports.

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

Deeper dives when you get stuck (lookup, don’t memorize):

| Topic | Link |
|---|---|
| Learn Haskell (gentle) | [Haskellwiki learning resources](https://wiki.haskell.org/Learning_Haskell) |
| `Text` vs `String` | [text package](https://hackage.haskell.org/package/text) |
| `Maybe` / `Either` | [LYAH — Maybe](https://learnyouahaskell.com/a-fistful-of-monads#getting-our-feet-wet-with-maybe) |
| `StateT` / `ExceptT` | [MTL transformers](https://hackage.haskell.org/package/mtl) · [transformers](https://hackage.haskell.org/package/transformers) |
| Maps / sets | [containers](https://hackage.haskell.org/package/containers) |
| Language reference | [Haskell 2010 Report](https://www.haskell.org/onlinereport/haskell2010/) |

If a type signature looks scary (`ExceptT e (StateT s IO) a`), read it as:

> “A computation that can fail with `e`, thread state `s`, and do IO, finally producing `a`.”

## How to make a small change safely

1. Pick a failing example under `examples/` or add a test in `test/`.
2. Run `cabal test` inside `nix develop`.
3. Edit one module; keep comments in English.
4. Re-run tests before committing.
5. Log real friction in `docs/PROBLEMS.md` (see skill `jlox-docs-and-problems`).

## Where to read next

1. [`docs/ARCHITECTURE.md`](ARCHITECTURE.md) — design choices vs. the book’s Java code  
2. [`docs/PLAN.md`](PLAN.md) — phased plan and success criteria  
3. [`docs/VERIFICATION.md`](VERIFICATION.md) — what our “light formal verification” means  
4. [`docs/PROBLEMS.md`](PROBLEMS.md) — real issues we hit while building  
5. [`docs/meetings/`](meetings/) — English decision log  
6. Compromises brainstorm: [`meetings/004-compromises-brainstorm.md`](meetings/004-compromises-brainstorm.md)  
7. Commit tour with SHAs: [`LEARNING_PATH.md`](LEARNING_PATH.md)  
8. Commit rules skill: [`.cursor/skills/jlox-conventional-commits/SKILL.md`](../.cursor/skills/jlox-conventional-commits/SKILL.md)  
9. Format + CI skill: [`.cursor/skills/jlox-ormolu-ci/SKILL.md`](../.cursor/skills/jlox-ormolu-ci/SKILL.md)

## Formatting and CI

Haskell is formatted with **ormolu from the flake** (pinned by `flake.lock`):

```bash
nix develop --command bash scripts/format.sh
nix develop --command bash scripts/check-format.sh
```

GitHub Actions (`.github/workflows/ci.yml`) runs the ormolu check and
`nix flake check` (Hspec/QuickCheck + smoke test) on every PR and push to
`main`.

## Getting help from the book

| Book chapter | Topic |
|---|---|
| [4 Scanning](https://craftinginterpreters.com/scanning.html) | Lexer |
| [5 Representing Code](https://craftinginterpreters.com/representing-code.html) | AST (we use ADTs, not Visitor codegen) |
| [6 Parsing Expressions](https://craftinginterpreters.com/parsing-expressions.html) | Recursive descent |
| [7 Evaluating Expressions](https://craftinginterpreters.com/evaluating-expressions.html) | Interpreter |
| [8 Statements and State](https://craftinginterpreters.com/statements-and-state.html) | Environments |
| [9 Control Flow](https://craftinginterpreters.com/control-flow.html) | `if` / `while` / `for` |
| [10 Functions](https://craftinginterpreters.com/functions.html) | Calls & closures |
| [11 Resolving and Binding](https://craftinginterpreters.com/resolving-and-binding.html) | Resolver |
| [12 Classes](https://craftinginterpreters.com/classes.html) | Methods / `this` |
| [13 Inheritance](https://craftinginterpreters.com/inheritance.html) | Superclasses / `super` |
