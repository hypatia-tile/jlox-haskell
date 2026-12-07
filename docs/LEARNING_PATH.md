# Learning path — from beginner tag to the rewrite

This document is the **commit tour**. Read it with `git log` / `git show`.
Each step is one [Conventional Commit](https://www.conventionalcommits.org/)
on branch `cursor/learnable-rewrite-96d5`.

## Why split this way?

Cognitive load stays lower if you learn **one idea per stop**:

1. Naming and docs first (cheap wins, less qualification noise).  
2. Small AST cleanups next.  
3. Testability (`Host`) before the hardest runtime change (unified store), so
   you can print-capture without stdout tricks while experimenting.  
4. Directory moves **last** — same ideas, new folders — so earlier diffs stay
   comparable to tag `beginner-friendly-v0.1.0`.

Trade-offs of the baseline itself:
[`docs/meetings/004-compromises-brainstorm.md`](meetings/004-compromises-brainstorm.md).

Commit message rules live in
[`.cursor/skills/jlox-conventional-commits/SKILL.md`](../.cursor/skills/jlox-conventional-commits/SKILL.md)
— not as tribal knowledge.

## Prerequisites

```bash
git fetch --tags origin
git checkout beginner-friendly-v0.1.0   # readable baseline
nix develop && cabal test
```

Then walk this branch:

```bash
git checkout cursor/learnable-rewrite-96d5
git log --oneline beginner-friendly-v0.1.0..HEAD
git show <sha>
```

Tip: after each `git show`, skim only the files listed in the commit. Ignore
noise in lockfiles if any.

## Tour (filled SHAs)

| Step | SHA | Subject | What to notice |
|---|---|---|---|
| 0 | tag `beginner-friendly-v0.1.0` | baseline | Flat `Lox.*`, book-shaped interpreter |
| 1 | `1d22274` | `docs: add learning path and conventional commit skill` | How we talk about commits |
| 2 | `86fc92d` | `refactor(syntax)!: rename keyword tokens to Kw* prefix` | C2 — no AST/token clashes |
| 3 | `89b576c` | `refactor(syntax): add Method type and selective ExprId` | C3, C6 |
| 4 | `d72afcd` | `feat(eval): inject Host for print and clock` | C5 — tests without stdout hijack |
| 5 | `4eaadaf` | `refactor(eval): store instances in the unified heap` | C1 — drop `IORef` instances |
| 6 | `86730dc` | `refactor(front): scan source with a remaining-Text cursor` | C4 |
| 7 | `0adbd0c` | `refactor!: reorganize library into Syntax Front Eval Driver` | C10 — navigation only |
| 8 | `a9a11d5` | `docs: record rewrite architecture and filled commit tour` | Map + SHAs |

Rebuild after any intermediate checkout:

```bash
nix build   # or: nix develop -c cabal test
```

## Skills to keep open

- `.cursor/skills/jlox-conventional-commits/SKILL.md`
- `.cursor/skills/jlox-haskell-style/SKILL.md`
- `.cursor/skills/jlox-nix-workflow/SKILL.md`
- `.cursor/skills/jlox-docs-and-problems/SKILL.md`
- `.cursor/skills/jlox-verification/SKILL.md`

## Optional deep dives

After the tour, skim `docs/PROBLEMS.md` (`P-005`, `P-007`, `P-008`, `P-011`)
to see why some of these steps existed.
