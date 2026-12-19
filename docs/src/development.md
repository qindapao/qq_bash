# Development

The user guide intentionally explains behavior, not every implementation
tradeoff. The deeper material lives in the repository:

- [`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md) —
  architecture, object/tree contracts, rendering, performance, and terminal notes
- [`CONSTITUTION.md`](https://github.com/qindapao/qq_bash/blob/main/CONSTITUTION.md)
  — project rules and conventions
- [`TODO.txt`](https://github.com/qindapao/qq_bash/blob/main/TODO.txt) — ongoing
  work and deferred cleanup
- [`HANDOFF.md`](https://github.com/qindapao/qq_bash/blob/main/HANDOFF.md) —
  environment and session handoff notes

## Build and test

The repository ships Bash scripts. To run the tests:

```bash
./test.sh
```

For a report:

```bash
./test.sh -r
```

The library requires Bash 4.4.23 or newer; Bash 5+ is the performance target.
The optional `gobolt` command is needed only for JSON interop and its tests.

## Documentation build

This site is built with mdBook:

```bash
mdbook build docs
mdbook serve docs --open
```

The build output is `docs/book/`, which is intentionally ignored by Git.
