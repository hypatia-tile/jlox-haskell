# Meeting 002 — Design choices

**Date:** 2026-12-07 (Asia/Tokyo)  
**Topic:** Runtime representation, Nix layout, verification depth

## Decisions

1. **Nix flakes + Cabal.** `flake.nix` provides `devShells`, `packages`, and
   `checks`. `jlox.cabal` remains the source of truth for Haskell components.
2. **Store-passing environments.** Prefer `Env` + `Loc` + heap map over
   mimicking Java mutable maps for variables.
3. **ExprId in the parser.** Replace Java object identity for the resolver.
4. **Hspec + QuickCheck** for tests / light verification; document laws in
   `docs/VERIFICATION.md`.
5. **English-only** project writing (docs, comments, meetings).

## Risks called out

* Monad stack ordering for `return` vs. state (must preserve store).  
* Class/`super` scope depth must stay aligned between resolver and interpreter.  
* Output-capturing tests can be brittle on Windows; we target Unix/Nix.

## Follow-ups

* Implement modules through inheritance.  
* Record every build failure in `docs/PROBLEMS.md`.
