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

This site is built with mdBook as two equal language books, English under `en/`
and Chinese under `zh/`:

```bash
bash docs/build.sh
```

The build output is `docs/en/` and `docs/zh/`; both are ignored by Git. Images
live once in `docs/images/` and are shared by both languages. Search is
generated separately with Pagefind, after the book build:

```bash
npx --yes pagefind@1.6.0 --site docs
```

That writes the search bundle to `docs/pagefind/`. Node with `npx` is required
for this search step; the GitHub Pages workflow runs it after `docs/build.sh`.

For a local preview with working search:

```bash
bash docs/serve.sh
```

To build and open one language directly:

```bash
mdbook build docs/config/en --open
mdbook build docs/config/zh --open
```

These direct mdBook commands build the book HTML only; they do not produce the
Pagefind search bundle. Use `bash docs/serve.sh` for a local search preview.

After building both languages, open `docs/index.html`; it opens English by
default. Every page has an `English | 简体中文` switch at the top. Pagefind
requires an HTTP origin, so search does not run when `docs/index.html` is
opened directly from disk.

`mdbook serve` serves only one book and does not include the shared
`docs/images/` directory in this layout; use `bash docs/serve.sh` for the full
local preview.
