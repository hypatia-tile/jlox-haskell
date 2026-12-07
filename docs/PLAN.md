# Project Plan — jlox in Haskell

This document records the intentional plan for implementing the Crafting Interpreters
tree-walk Lox language (`jlox`) in Haskell, using Nix for a reproducible toolchain.

## Goals

1. Implement a working Lox interpreter covering Part II of *Crafting Interpreters*
   (scanner → parser → interpreter → resolver → classes).
2. Prefer idiomatic Haskell (ADTs + pattern matching) over reproducing Java's Visitor
   pattern.
3. Provide beginner-friendly onboarding so a Haskell newcomer can contribute.
4. Include automated tests and *light* formal verification (property tests + documented
   laws), not a full mechanized proof assistant development.
5. Keep all docs, comments, and meeting notes in English.
6. Capture planning decisions and problems encountered along the way.

## Non-goals

- Matching Java package/class structure or Visitor scaffolding.
- Implementing clox / bytecode VM (Part III).
- Full theorem proving in Coq/Agda (too heavy for the stated scope).
- Perfect performance parity with the Java reference.

## Tooling choice

| Concern | Choice | Why |
|---|---|---|
| Package / env | Nix flakes | Reproducible GHC + Cabal + HLS; matches user request |
| Build | Cabal (`jlox.cabal`) driven by Nix | Standard Haskell layout; `nix develop` / `nix build` |
| Tests | Hspec + QuickCheck | Familiar BDD style + property-based “light verification” |
| Error style | `Either` / `ExceptT` | Explicit failures instead of unchecked exceptions |

## Implementation phases

### Phase 0 — Scaffolding

- `flake.nix` / `flake.lock`
- Cabal project skeleton
- Docs: onboarding, architecture, meetings, problems log
- CI-friendly `nix build` / `nix flake check` entry points

### Phase 1 — Front end

- Tokens + scanner (lexing)
- Expression / statement AST
- Recursive-descent parser

### Phase 2 — Runtime core

- Values, environments (store-passing style)
- Interpreter for expressions and statements
- REPL + file runner (`Main`)

### Phase 3 — Language features

- Variables, assignment, blocks
- Control flow (`if`, `while`, `for` desugar)
- Functions + `return`
- Resolver (static scope / locals map)
- Classes, instances, methods, `this`
- Inheritance + `super`

### Phase 4 — Quality

- Golden / unit tests for chapters
- QuickCheck properties (scanner determinism, env laws, etc.)
- Document informal proofs / invariants in `docs/VERIFICATION.md`
- Record friction in `docs/PROBLEMS.md` and meetings

## Architecture sketch

```
source text
   │
   ▼
 Scanner ──► [Token]
   │
   ▼
 Parser ──► Stmt / Expr AST
   │
   ▼
 Resolver ──► locals: ExprId → depth
   │
   ▼
 Interpreter (store + env) ──► side effects / result
```

Haskell mapping:

- Java classes → algebraic data types (`Expr`, `Stmt`, `Token`, `Value`)
- Visitor double-dispatch → pattern matching in pure functions
- Mutable `Environment` objects → immutable env maps + explicit store (`IORef`-free
  store-passing), which is easier to test and reason about
- Runtime exceptions → `ExceptT RuntimeError IO`

## Risk register (pre-build)

| Risk | Mitigation |
|---|---|
| Nix / Cabal friction for beginners | Strong onboarding; pin nixpkgs; provide copy-paste commands |
| Closure + mutation semantics diverge from jlox | Store-passing with locations; tests from the book |
| Resolver edge cases (`this`/`super`) | Dedicated class/inheritance examples + tests |
| Scope creep into clox | Explicit non-goal; stick to tree-walk |

## Success criteria

- `nix develop` yields a working shell with GHC/Cabal.
- `nix build` produces a `jlox` executable.
- `nix flake check` (or `cabal test`) runs unit + property tests green.
- Example `.lox` programs from the book run with expected output.
- Onboarding doc lets a beginner build and run in under one sitting.
- Problems and design decisions are written down in English under `docs/`.
