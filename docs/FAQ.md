# FAQ

Short answers to questions that come up while reading this codebase.

## Does batch mode and REPL mode each have their own state?

Yes — both modes run Lox code inside a `Session`, but the **lifetime** differs
and is meant to be obvious from the call sites:

| Mode | Who owns the session? | Lifetime |
|---|---|---|
| Batch (`jlox script.lox`) | `runSource` / `interpret` | One session for the whole file, then dropped |
| REPL (`jlox`) | `Main.runPrompt` | One session created with `newRunSession`, reused every prompt via `runSourceInSession` |

Read in this order:

1. `app/Main.hs` — chooses batch vs REPL and shows the session lifetime.
2. `src/Lox/Driver/Run.hs` — module header documents the two entry styles.
3. `src/Lox/Eval/Interpreter.hs` — `Session`, `newSession`, `interpretInSession`.

### What is inside a `Session`?

| Field | Role |
|---|---|
| `sessionGlobals` | Top-level name → store location |
| `sessionStore` | Heap (`Loc` → value / instance record) |
| `sessionLocals` | Accumulated resolver depths (`ExprId` → distance) |
| `sessionNextExprId` | Next free id so REPL chunks never collide |

Native `clock` is installed **once** when the session is created, not on every REPL line.

### Why are resolver locals part of the session?

Crafting Interpreters’ jlox keeps one `Map<Expr, Integer> locals` on the
`Interpreter` for the whole process. Expr nodes are Java objects, so identity
never collides across prompts.

We stamp resolvable nodes with `ExprId` instead. If each REPL line restarted ids
at zero and replaced the locals map, a closure defined on an earlier line would
look up the **wrong** depth when called later. So the REPL:

1. Parses with `parseFrom sessionNextExprId` (monotonic ids).
2. Unions the chunk’s locals into `sessionLocals`.
3. Interprets using the accumulated map.

Batch mode still starts at id `0` with a throwaway session — same code path, short lifetime.

### What should work in the REPL?

```text
> var a = 1;
> print a;
1
> fun make() { var i = 0; fun inc() { i = i + 1; return i; } return inc; }
> var c = make();
> print c();
1
```

If someone calls `runSource` per line (fresh session every time), the first
example fails. The REPL must use `runSourceInSession`.

### What about errors?

- Compile error on a prompt: session unchanged; next prompt still sees prior bindings.
- Runtime error mid-chunk: store mutations and top-level bindings from **earlier
  statements in that chunk** (and prior prompts) remain; see `runTopLevel`
  updating `stGlobals` after each statement.

## Why not put every `Env` frame only in monad state?

Lexical environments are still **passed as arguments** through `execute` /
`evaluate` so block/function scopes stay local to the call stack. Only the
**top-level** environment is mirrored into `stGlobals` so a REPL session can
publish definitions after each successful statement without confusing nested frames.
