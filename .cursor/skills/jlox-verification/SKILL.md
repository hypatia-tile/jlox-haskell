---
name: jlox-verification
description: Light formal verification conventions (Hspec + QuickCheck laws) for jlox-haskell. Use when adding tests, stating invariants, or extending docs/VERIFICATION.md.
---
# jlox light verification

## What “light” means here

- State invariants in English in `docs/VERIFICATION.md`.
- Encode them as QuickCheck properties under `test/Properties.hs` (or successor).
- Keep Hspec example programs for book-shaped behavior (closures, classes, inheritance).
- **Not** required: Coq/Agda/Liquid Haskell for v1.

## Good property shapes

- Scanner determinism and EOF closure.
- Keyword table soundness.
- Truthiness / equality laws on scalars.
- Environment define/get and shadowing.
- Host-buffered eval: given source, expect printed lines (no stdout redirection).

## When you change semantics

1. Update or add a law in `docs/VERIFICATION.md`.
2. Add/adjust a property or golden Hspec example.
3. Note surprises in `docs/PROBLEMS.md`.
