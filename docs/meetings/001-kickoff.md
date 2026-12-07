# Meeting 001 — Kickoff

**Date:** 2026-12-07 (Asia/Tokyo)  
**Attendees:** Project agent (solo planning session)  
**Topic:** Scope, language choice, and Nix-first workflow

## Agenda

1. Confirm scope relative to *Crafting Interpreters* Part II (jlox).
2. Decide whether to mirror Java Visitor patterns.
3. Choose packaging/tooling (Nix vs. GHCup-only).
4. Decide documentation language and onboarding depth.
5. Decide testing / light formal verification approach.

## Decisions

1. **Scope:** Tree-walk interpreter for Lox through classes and inheritance.
2. **Style:** Idiomatic Haskell ADTs + pattern matching. No Visitor code generation.
3. **Tooling:** Nix flakes as the primary entry point. Cabal project remains the
   Haskell package definition consumed by Nix.
4. **Language:** All docs, comments, and meeting notes in English.
5. **Verification:** Hspec for examples; QuickCheck properties for laws; a short
   `VERIFICATION.md` for informal invariants. No Coq/Agda in v1.
6. **Runtime model:** Store-passing environments (locations in an explicit store)
   instead of mutable Java-style objects, to keep evaluation easier to test.

## Open questions

- Exact nixpkgs pin (channel vs. commit) — prefer flake lock for reproducibility.
- Whether to vendor book examples or write our own minimal suite — lean toward our
  own suite plus a few book-shaped scripts under `examples/`.

## Action items

- [x] Write `docs/PLAN.md`
- [ ] Scaffold flake + Cabal
- [ ] Implement scanner → parser → interpreter path
- [ ] Keep `docs/PROBLEMS.md` updated as issues appear
