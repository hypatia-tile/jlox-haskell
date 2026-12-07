# Meeting 004 — Compromises brainstorm (beginner baseline → rewrite)

**Date:** 2026-12-07 (Asia/Tokyo)  
**Context:** Tag `beginner-friendly-v0.1.0` on `main` preserves the pedagogical
implementation. This note lists deliberate trade-offs and what a rewrite should
change. Implementation work continues on a **separate branch**.

## Why the baseline looked “beginner-friendly”

- Hand-written recursive descent mirrors the book’s control flow page-for-page.
- Plain ADTs + pattern matching instead of Visitors / typeclasses-as-dispatch.
- Heavy English comments and a linear `docs/ONBOARDING.md`.
- Few dependencies (base, containers, mtl, text, hspec, QuickCheck).
- Store-passing explained as “Env finds the box; Store holds the value.”

Those choices are **kept on the tag**. They are not wrong; they optimize for
teachability.

## Compromises we accepted (and want to revisit)

| # | Compromise | Cost | Rewrite direction |
|---|---|---|---|
| C1 | Hybrid mutability: variable store is pure map, instances use `IORef` | Harder to test; two mental models | **Unified store** for fields too (`Loc` → value, instances hold field maps of locs or a record loc) |
| C2 | Overlapping constructor names (`Class`, `Var`, …) between Token and Ast | Chronic `Tok.` / `Ast.` noise; P-005 | Rename keyword tokens to `Kw*` / keep AST book-like, or split `Lox.Syntax.*` with non-overlapping exports |
| C3 | Every `Expr` carries `ExprId` | Noise for literals/groups; IDs for Java identity emulation | IDs only on resolvable nodes, or `Ann ExprId expr` / cofree later |
| C4 | Scanner uses `Text.index` in a loop | Easy to read, potentially quadratic | Cursor on remaining `Text` (`uncons` / takeWhile) |
| C5 | Interpreter prints via `putStrLn`; tests redirect stdout | Brittle on Windows; races | **Host** record: `printLine`, `clock` injected; tests use a buffer |
| C6 | Methods reused `Stmt.Function` | Awkward pattern matches; easy to put non-methods in a class body | Dedicated `Method` type |
| C7 | Number stringify via `show` + strip `".0"` | Locale/scientific edge cases | Explicit formatting helper with QuickCheck |
| C8 | Bare `type Interp = ExceptT …` | Inference / FlexibleContexts friction | `newtype Interp a` + deriving |
| C9 | No parser panic-mode recovery | One error and stop (fine for v1) | Optional sync points later; not blocking rewrite |
| C10 | Monolithic `src/Lox/*` | Fine at this size | Group `Syntax` / `Front` / `Eval` / `Driver` for navigation |
| C11 | Light verification only | No mechanized semantics | Keep QuickCheck; add more eval laws + golden files; still no Coq |

## Non-goals for the rewrite

- Porting to clox / bytecode.
- Introducing Liquid Haskell or a proof assistant (still “light” verification).
- Matching Java package layout.
- Breaking the Nix-first workflow.

## Decision for the rewrite branch

1. Keep language semantics aligned with the book and the tagged baseline’s tests.
2. Apply C1, C2, C4, C5, C6, C7, C8, C10 immediately.
3. Preserve / extend onboarding with **reference links** for look-up-able topics.
4. Encode workflow conventions as **repo skills** under `.cursor/skills/`.

## Action items

- [x] Merge baseline + meetings to `main`; tag `beginner-friendly-v0.1.0`
- [x] Enrich onboarding with external references
- [x] Author project skills (Nix workflow, Haskell style, verification)
- [x] Implement rewrite on `cursor/rewrite-eval-host-96d5`
