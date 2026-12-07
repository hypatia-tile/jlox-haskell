# Light Formal Verification

We use the phrase “light formal verification” for **stated invariants** plus
**executable property tests**. This is weaker than a mechanized proof in Coq
or Agda, but stronger than “we tried a few examples.”

## Claimed laws

### Scanner

1. **Determinism.** `scanTokens src = scanTokens src` for all `src`.  
   *Justification:* the scanner is a pure function of its input with no
   hidden entropy or `IO`.
2. **EOF closure.** A successful scan ends with an `Eof` token.  
   *Justification:* the scanner’s final step always conses `Eof`.

### Keywords

3. **Table soundness.** Every reserved word in the book maps to the matching
   `TokenType` via `keyword`.

### Truthiness & equality (scalar fragment)

4. Only `nil` and `false` are falsey.  
5. `valuesEqual` is reflexive and symmetric on numbers; `nil` equals only
   `nil`.

### Environments

6. **Define/get agreement.** After `define name loc env`, `getLoc name env`
   returns `loc`.  
7. **Shadowing.** Defining the same name in a child frame does not change the
   parent’s location.

These are checked in `test/Properties.hs` with QuickCheck.

## What we do *not* claim

* Full semantic equivalence with Oracle jlox for every program.  
* Progress/preservation theorems for the whole language.  
* Absence of all interpreter bugs around inheritance edge cases.

Those would need a larger formalization effort (operational semantics + proof
assistant). The property suite is intentionally a *starter* verification layer
a Haskell beginner can extend.

## How to extend

1. State the law in English in this file.  
2. Add a QuickCheck property next to its peers.  
3. If the law is only true for a subset (e.g. closed terms), document the
   subset and encode it in the generator.
