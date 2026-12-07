# Architecture

## Two snapshots

| Tree | Purpose |
|---|---|
| Tag [`beginner-friendly-v0.1.0`](https://github.com/hypatia-tile/jlox-haskell/releases/tag/beginner-friendly-v0.1.0) | Pedagogical baseline: flat `Lox.*` modules, book-shaped code |
| Current rewrite branch | Addresses compromises in [meeting 004](meetings/004-compromises-brainstorm.md) |

## Design stance

Crafting Interpreters implements jlox in Java with the Visitor pattern.
Haskell uses **pattern matching on algebraic data types** instead.

## Pipeline

```
┌──────────┐   tokens   ┌──────────┐   stmts   ┌──────────┐  locals  ┌──────────────┐
│ Scanner  │ ─────────► │  Parser  │ ────────► │ Resolver │ ───────► │ Interpreter  │
└──────────┘            └──────────┘           └──────────┘          └──────────────┘
```

`Lox.Driver.Run` orchestrates the pipeline. Tests call `runSourceCapturing`
so they never redirect stdout.

## Module layout (rewrite)

```
Lox.Syntax.*     Token (Kw*), Expr, Stmt (+ Method)
Lox.Front.*      Scanner, Parser, Resolver
Lox.Eval.*       Env, Store, Value, Host, Interpreter
Lox.Driver.Run   CLI-facing driver
Lox.Error        Shared diagnostics
```

## Rewrite highlights vs baseline

1. **Unified store** — instance fields live in `HeapCell` / `InstanceRecord`, not `IORef`.
2. **`Kw*` tokens** — no `Class`/`Var` name clashes with the AST.
3. **`ExprId` only on resolvable nodes** — literals/groups stay unstamped.
4. **Text-cursor scanner** — `uncons` / `span` on remaining `Text`.
5. **Injected `Host`** — `print` / `clock` for deterministic tests.
6. **Dedicated `Method`** — class bodies are not raw `Function` statements.
7. **`newtype Interp`** — Reader (Host) / Except / State stack with explicit instances.

## Environments and the store

| Concept | Type | Meaning |
|---|---|---|
| Binding | `Env` | name → `Loc` |
| Heap | `Store` | `Loc` → `HeapCell` (`CellVal` or `CellInst`) |

`return` uses `ExceptT` **over** state so the heap is not rolled back.

## Error channels

| Phase | CLI exit |
|---|---|
| Scan / parse / resolve | 65 |
| Runtime | 70 |

## Testing

1. Hspec book-shaped programs via `runSourceCapturing`.
2. QuickCheck laws in `test/Properties.hs`.
3. `nix flake check` builds the package and smokes the binary.
