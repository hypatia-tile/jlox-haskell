---
name: jlox-conventional-commits
description: Conventional Commits rules for jlox-haskell. Use when writing git commit messages or splitting work into reviewable/learnable commits.
---
# Conventional Commits (this repo)

Follow [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/).

## Format

```
<type>(optional-scope)!: <description>

[optional body]

[optional footer]
```

## Types we use

| Type | When |
|---|---|
| `feat` | User-visible capability (language feature, Host API, CLI) |
| `fix` | Bug fix |
| `refactor` | Behavior-preserving structure change |
| `test` | Tests only |
| `docs` | Documentation / meetings / onboarding |
| `chore` | Tooling, flake, cabal metadata with no semantic change |
| `perf` | Performance-only change |

## Scopes (optional, prefer these)

`syntax`, `front`, `eval`, `driver`, `nix`, `docs`, `test`

## Rules that stay explicit (not tribal knowledge)

1. **Imperative, lowercase description** after the colon: `rename keyword tokens to Kw*`, not `Renamed…`.
2. **One teaching idea per commit** when the branch is meant for onboarding. Prefer a short series over a megacommits.
3. **Each commit on a learning branch should build** (`nix build` / `cabal test`) unless the commit message body says `WIP:` and why.
4. **Breaking changes** mark `!` after type/scope and explain in the body (e.g. module path moves).
5. **Do not put secrets** in messages; link `docs/PROBLEMS.md` ids (`P-00N`) when relevant.
6. **English messages** — same language as the rest of the project docs.

## Learning-oriented split order (low cognitive load)

When rewriting from the beginner tag, prefer this sequence (see `docs/LEARNING_PATH.md`):

1. docs / skills  
2. naming disambiguation (`Kw*`)  
3. small AST cleanups (`Method`, selective `ExprId`)  
4. testability (`Host`)  
5. harder runtime model (unified store)  
6. local front-end polish (scanner cursor)  
7. directory reorganization last (pure navigation)  
8. docs that list the commit tour  
