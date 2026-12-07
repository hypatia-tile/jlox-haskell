# Meeting 005 — Rewrite kickoff

**Date:** 2026-12-07 (Asia/Tokyo)  
**Branch:** `cursor/rewrite-eval-host-96d5`  
**Baseline:** tag `beginner-friendly-v0.1.0` on `main`

## Intent

Rebuild the interpreter applying meeting 004 compromises C1–C8 and C10 while
keeping book semantics and the Nix workflow / skills on `main`.

## Done in this branch

- Module split: `Syntax` / `Front` / `Eval` / `Driver`
- `Kw*` token constructors; dedicated `Method`
- Unified heap cells for values and instances
- `Host` injection + `runSourceCapturing`
- Remaining-`Text` scanner
- Selective `ExprId`
- Docs: architecture updated; problems/onboarding already on `main`

## Still optional later

- Parser panic-mode recovery (C9)
- Deeper formal methods beyond QuickCheck (C11)
