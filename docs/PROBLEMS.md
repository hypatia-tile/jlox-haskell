# Problems Encountered

A running journal of friction, bugs, and design traps while building this project.
Entries are chronological. Times are Asia/Tokyo.

## 2026-12-07 — Toolchain bootstrap

### P-001: Empty repository, no Haskell toolchain

**Symptom:** Workspace only contained `README.md` and `LICENSE`. No `ghc` / `cabal`
on `PATH`.

**Impact:** Could not compile anything until a toolchain existed.

**Resolution:** User clarified that **Nix** should be used. Installed Nix
(single-user) and enabled `nix-command` + `flakes` instead of relying on GHCup as
the primary workflow.

### P-002: Initial GHCup attempt superseded

**Symptom:** An early bootstrap started GHCup before the Nix requirement was stated.

**Impact:** Potential duplicate toolchains and confusing docs.

**Resolution:** Treat Nix as the supported path. GHCup is not required for this
repo. Document only `nix develop` / `nix build` / `nix flake check` in onboarding.

### P-003: Nix flakes require tracked files

**Symptom:** `nix flake lock` failed with “Path flake.nix is not tracked by Git.”

**Impact:** Could not evaluate the flake until files were staged.

**Resolution:** `git add` the project files (Nix only sees Git-tracked / intended
additions). Documented in onboarding implicitly via normal git workflow.

### P-004: `OverloadedStrings` required for `Text` keyword patterns

**Symptom:** GHC rejected `"and" -> Just And` style patterns against `Text`.

**Impact:** Scanner keyword table would not compile.

**Resolution:** Enabled `OverloadedStrings` as a Cabal `default-extension`.

### P-005: AST vs Token constructor name clashes

**Symptom:** Ambiguous occurrences of `Class`, `Var`, `While`, `If`, `Print`,
`Return`, `Super`, `This` (and later QuickCheck’s `Fun` vs `TokenType.Fun`).

**Impact:** Parser, interpreter, and property tests failed to compile.

**Resolution:** Qualify `Lox.Token` as `Tok` in modules that also import AST
constructors; construct AST nodes as `Ast.Class` etc. in the parser. Qualify
token types in `Properties.hs` the same way.

### P-006: `Data.Text.slice` does not exist

**Symptom:** Scanner called `T.slice`, which is not exported by `text`.

**Impact:** Compile failure in `Lox.Scanner`.

**Resolution:** Local helper `slice start len = T.take len (T.drop start source)`.
Recorded so beginners do not copy Java/Kotlin APIs blindly.

### P-007: `return` must not roll back the store

**Symptom:** An early design put `StateT` *over* `ExceptT`. Returning from a
function would discard heap updates performed before the return.

**Impact:** Closures that mutate captured variables then `return` would be wrong.

**Resolution:** Stack is `ExceptT InterpException (StateT InterpState IO)` so
state commits survive `ExReturn`. Documented in `ARCHITECTURE.md`.

### P-008: Parser tried to `consume Eof`

**Symptom:** Every successful-looking program failed with
`Expect end of expression.` at the EOF token.

**Impact:** All interpreter / parser / resolver integration tests failed.

**Resolution:** jlox’s `check(EOF)` is always false because `isAtEnd()` short-
circuits. The book’s parser simply loops `while (!isAtEnd())`. Removed the
extra `consume Eof` from `parseProgram`.

### P-009: Flake smoke test used the REPL

**Symptom:** `echo 'print "ok";' | jlox` failed `nix flake check` because the
REPL prints `> ` prompts into stdout.

**Impact:** Spurious check failure despite a healthy binary.

**Resolution:** Smoke test writes a temporary `.lox` file and runs file mode.

### P-010: `Either` bind across scan/parse error types

**Symptom:** `scanTokens src >>= parse` rejected in tests (`[ScanError]` vs
`ParseError`).

**Impact:** ParserSpec would not compile.

**Resolution:** Explicit nested `case` with a shared `Either String` channel in
tests.

### P-011: Beginner baseline preserved via git tag

**Symptom:** Rewrites risk erasing the most readable tree for newcomers.

**Impact:** Onboarding would point at moving targets.

**Resolution:** Merged pedagogical implementation to `main` and tagged
`beginner-friendly-v0.1.0`. Compromises brainstormed in meeting 004; rewrite
continues on a separate branch.

### P-012: Rewrite module moves break old import paths

**Symptom:** Flat `Lox.Scanner` etc. no longer exist after the rewrite layout.

**Impact:** External notes / the beginner tag still use old paths.

**Resolution:** Document both layouts in `ARCHITECTURE.md`; onboarding tells
readers to follow `Lox.Driver.Run` imports on rewrite branches.

## Template for new entries

```
### P-XXX: Short title

**Symptom:**
**Impact:**
**Resolution:**
```
