---
name: jlox-docs-and-problems
description: Documentation, meetings, and PROBLEMS.md journaling for jlox-haskell. Use when finishing a debugging session, making design decisions, or updating onboarding.
---
# jlox docs and problem journal

## Where things live

| Kind | Path |
|---|---|
| Onboarding | `docs/ONBOARDING.md` |
| Architecture | `docs/ARCHITECTURE.md` |
| FAQ (batch/REPL state, …) | `docs/FAQ.md` |
| Verification laws | `docs/VERIFICATION.md` |
| Problem journal | `docs/PROBLEMS.md` |
| Meetings | `docs/meetings/NNN-title.md` |
| Pedagogical snapshot | git tag `beginner-friendly-v0.1.0` |
| Commit tour | `docs/LEARNING_PATH.md` |
| Commit message rules | `.cursor/skills/jlox-conventional-commits/SKILL.md` |

## Rules that worked

1. **Look-up-able facts get links** in onboarding (book chapters, Nix flakes, Hackage, LYAH) instead of long pasted tutorials.
2. **Every real build/runtime failure gets a `P-XXX` entry** with Symptom / Impact / Resolution while context is fresh.
3. **Meetings are English decision logs**, not chat transcripts. Record decisions, risks, action items.
4. **Compromises for beginners are explicit** (`docs/meetings/004-compromises-brainstorm.md`) so rewrites do not silently discard pedagogy.
5. When merging a pedagogical milestone to `main`, **tag it** so later rewrites can point newcomers at a stable tree.

## Onboarding link policy

- Link the book chapter that corresponds to a module.
- Link Nix/Cabal/Hspec/QuickCheck primary docs once; do not duplicate their tutorials inline.
- Link the beginner tag when describing the “readable baseline.”
