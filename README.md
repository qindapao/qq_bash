English | [简体中文](README_CN.md)

# qq_bash

**A pure-Bash toolkit, an ASCII bullet-hell game, and the Lattice tmux workbench.**

[📚 Full documentation](https://qindapao.github.io/qq_bash/en/) | [简体中文](https://qindapao.github.io/qq_bash/zh/)

![Lattice workbench](docs/images/lattice_2.png)

![strafe_bash gameplay](docs/images/strafe_bash.gif)

`qq_bash` is a small standard library, an object system, an `x` tree, and two
applications built with them. Everything is Bash; there is no Node, Python, or
game runtime.

```bash
./src/strafe_bash/strafe_bash.sh --help       # game options and controls
./src/strafe_bash/strafe_bash.sh              # play
./src/lattice_bash/lattice.sh --root "$PWD"   # tmux workbench
```

Lattice needs `tmux`; the game needs a real terminal.

## Documentation

The user guide explains each component in small chapters:

- [Lattice](https://qindapao.github.io/qq_bash/en/lattice/) — file tree, command
  palette, parameters, registers, history, configuration, and security
- [strafe_bash](https://qindapao.github.io/qq_bash/en/strafe_bash/) — controls,
  planes, weapons, bosses, save, and terminal notes
- [Bash library](https://qindapao.github.io/qq_bash/en/library/) — `x`, `xo`,
  strings, arrays, locale, and testing
- [Installation](https://qindapao.github.io/qq_bash/en/installation.html) — no
  package installer; clone and check the requirements
- [Try qq_bash](https://qindapao.github.io/qq_bash/en/try-it.html) — launch Lattice
  or the game

Developer architecture and conventions are in [DEVELOP.md](DEVELOP.md) and
[CONSTITUTION.md](CONSTITUTION.md).

## Building the documentation

The runtime has no Node dependency; building the guide uses mdBook and Pagefind.
For a local preview with working search, run:

```bash
bash docs/serve.sh
```

The script builds both books, runs Pagefind, and serves `docs/` over HTTP.
The underlying build steps are:

```bash
bash docs/build.sh
npx --yes pagefind@1.6.0 --site docs
```

The first command builds `docs/en/` and `docs/zh/`. The second creates the
Pagefind search bundle under `docs/pagefind/`. The GitHub Pages workflow runs
both steps automatically.

## What is inside

| Module | What it does |
|---|---|
| **`xo`** | class templates, inheritance, mixins, object pool, dispatch |
| **`x`** | in-memory JSON-like tree: objects, arrays, paths, walk, JSON |
| **`strafe_bash`** | ASCII shooter with planes, bosses, weapons, drops, save |
| **`lattice_bash`** | tmux TUI workbench with file tree and command palette |
| **`str` / `array` / `float` / `var`** | UTF-8-aware shell utilities |

## Requirements

- Bash 4.4.23 or newer; Bash 5+ is the supported performance target.
- A UTF-8 locale and a terminal with ANSI color support.
- `tmux` for Lattice.
- GNU findutils (`find` with `-printf`) for Lattice's tree listing.
- `gobolt` is optional and is needed only for `x` JSON helpers and JSON tests.
  See [common_tool](https://github.com/qindapao/common_tool).

## Design rule

`qq_bash` is deliberately not a language, a compiler, or a runtime that hides
Bash. Objects are associative arrays, methods are functions, and lifetimes are
explicit. See the developer guide for the full contract.

## License

MIT License. Copyright (c) 2026 qindapao. See [LICENSE](LICENSE).

## Links

- Project: <https://github.com/qindapao/qq_bash>
- Documentation: <https://qindapao.github.io/qq_bash/en/>
- Author: **qindapao** — <https://github.com/qindapao>
