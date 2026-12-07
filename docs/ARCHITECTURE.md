# Architecture

## Design stance

Crafting Interpreters implements jlox in Java with the Visitor pattern so each
AST operation can live in its own class. Haskell already has the tool that
Visitor approximates: **pattern matching on algebraic data types**.

So this project:

* keeps the *language semantics* of jlox
* does **not** keep the Java class/Visitor shape
* uses Nix to freeze the toolchain

## Pipeline

```
┌──────────┐   tokens   ┌──────────┐   stmts   ┌──────────┐  locals  ┌──────────────┐
│ Scanner  │ ─────────► │  Parser  │ ────────► │ Resolver │ ───────► │ Interpreter  │
└──────────┘            └──────────┘           └──────────┘          └──────────────┘
```

`Lox.Run.runSource` is the only orchestration point the CLI needs.

## AST identity without object pointers

Java’s resolver keys off expression object identity. Haskell values are not
reference-identical in that sense, so the parser stamps every expression with
an `ExprId`. The resolver builds `Map ExprId Int` (depth), and the interpreter
consults that map for locals.

## Environments and the store

Java mutates `Environment` maps in place. We split the idea in two:

| Concept | Type | Meaning |
|---|---|---|
| Binding | `Env` | name → `Loc` (may form a parent chain) |
| Storage | `IntMap Value` inside interpreter state | `Loc` → current `Value` |

This **store-passing** style makes scoping laws easy to test and keeps most of
the interpreter referentially transparent aside from IO (printing, `clock`,
instance field `IORef`s).

### Why instance fields still use `IORef`

The book’s instances have mutable fields that methods can write. Modelling
those through the same store is possible, but `IORef LoxInstance` matches the
book’s mental model closely and keeps property tables local to the object.

## Error channels

| Phase | Type | CLI exit code |
|---|---|---|
| Scan / parse / resolve | printed diagnostics | 65 |
| Runtime | `RuntimeError` | 70 |

`return` statements are implemented as a control-flow exception
(`ExReturn`) on the same `ExceptT` layer as runtime errors. The function
caller catches `ExReturn` and turns it into a value. The monad stack is:

```text
ExceptT InterpException (StateT InterpState IO)
```

State sits *under* Except so a `return` does not roll back store updates.

## Modules (responsibility sketch)

* `Token` — lexeme kinds  
* `Scanner` — maximal munch lexer  
* `Ast` — `Expr` / `Stmt`  
* `Parser` — recursive descent + `for` desugaring  
* `Resolver` — scopes, `this` / `super`, locals map  
* `Environment` — lexical frames  
* `Value` — runtime universe  
* `Interpreter` — evaluation  
* `Run` / `Main` — UX  

## Testing layers

1. **Hspec examples** — book-shaped programs (closures, classes).  
2. **QuickCheck properties** — laws in `test/Properties.hs`.  
3. **Nix checks** — `nix flake check` builds the package and smokes the binary.

## Deliberate non-goals

* Bytecode VM / clox  
* Java Visitor code generation  
* Full theorem proving (Coq/Agda/Liquid Haskell) in v1  
