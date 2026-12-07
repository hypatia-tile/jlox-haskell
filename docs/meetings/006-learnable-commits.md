# Meeting 006 — Learnable commit series

**Date:** 2026-12-07 (Asia/Tokyo)  
**Branch:** `cursor/learnable-rewrite-96d5`  
**Supersedes megacommit approach on:** `cursor/rewrite-eval-host-96d5` (PR #2)

## Decision

Re-land the rewrite as a **pedagogical Conventional Commit series** from `main`,
documented in `docs/LEARNING_PATH.md`, instead of one large rewrite commit.

Ordering optimizes for low cognitive load (docs → naming → AST → Host →
store → scanner → directory move), not for minimizing commit count.

## Explicit mechanisms

- `.cursor/skills/jlox-conventional-commits/SKILL.md` — message format + split order  
- `docs/LEARNING_PATH.md` — SHA tour for onboarding  

## Note on PR #2

Keep PR #2 closed or superseded; this branch is the preferred review/learning
path onto `main`.
