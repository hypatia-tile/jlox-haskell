---
name: jlox-haskell-style
description: Haskell style and architecture conventions for the jlox-haskell interpreter. Use when editing AST, scanner, parser, resolver, interpreter, or renaming Token/Ast constructors.
---
# jlox Haskell style

## Semantics first

- Match *Crafting Interpreters* Part II (jlox) semantics.
- Prefer ADTs + pattern matching; **do not** recreate Java Visitors.

## Naming (avoid P-005)

Keyword / punctuation token constructors must **not** collide with statement/expression constructors.

- Prefer `KwClass`, `KwVar`, `KwWhile`, … for reserved words.
- Keep AST names book-like: `Class`, `Var`, `While`, …
- If a clash remains, qualify tokens as `Tok.` — never leave ambiguous imports.

## Evaluation model

- Environments map names → `Loc`; a **store** maps `Loc` → cells/values.
- Prefer a **unified store** for variables and instance fields (avoid mixing `IORef` instances with a pure variable store unless there is a documented reason).
- Monad stack for interpretation: `ExceptT` **over** state so `return` does not roll back the store.
- Inject host effects (`print`, `clock`) for tests; do not rely on capturing stdout.

## Front end

- Scanner: prefer a remaining-`Text` cursor over repeated `Text.index` from offset 0.
- Parser: recursive descent is fine; stop at EOF like the book (`check(EOF)` is always false in jlox).
- Assign `ExprId` only where the resolver needs identity (variables, assigns, `this`, `super`), unless a rewrite documents otherwise.

## Docs language

All comments, meetings, and user-facing docs stay **English**.
