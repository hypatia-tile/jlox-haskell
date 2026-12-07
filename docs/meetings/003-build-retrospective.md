# Meeting 003 — Build retrospective

**Date:** 2026-12-07 (Asia/Tokyo)  
**Topic:** What broke while bringing up Nix + the interpreter, and what we locked in

## Summary

The interpreter now builds under `nix build`, passes 29 Hspec/QuickCheck examples,
and runs the sample programs under `examples/`. Most friction was tooling and
Haskell/Java impedance mismatches rather than Lox semantics.

## Locked-in practices

1. Nix flake is the supported entry point; Cabal describes the package.
2. Problems are logged in `docs/PROBLEMS.md` as they appear (P-001…).
3. AST/Token clashes are handled by qualification (`Tok.` / `Ast.`), not by
   renaming the language concepts away from the book.
4. Light verification = documented laws + QuickCheck, not a proof assistant.

## Remaining watch-outs

* Inheritance / `super` depth alignment if the environment model changes.
* Haddock coverage is uneven (acceptable for v1).
* Name shadowing warnings around record fields (`line`) — mitigated by renaming
  locals to `lineNo` / `lexemeTxt`.
