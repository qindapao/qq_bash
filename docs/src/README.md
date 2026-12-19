# qq_bash

qq_bash is a pure-Bash toolkit and a set of applications built on it. It does
not require a Node, Python, or game runtime; the code is Bash, and the generated
HTML documentation is the only non-Bash artifact.

## What is in this repository?

- **lattice_bash** — a tmux workbench with a file tree, a command palette, and
  an executor pane.
- **strafe_bash** — an ASCII bullet-hell shooter used to exercise the library.
- **bashlib** — reusable shell helpers, including the `x` tree and the `xo`
  object system.

The project is aimed at readers who are comfortable with Bash and terminals.
It is not a general-purpose desktop environment or a replacement for your
existing shell.

## Requirements

- Bash 4.4.23 or newer. Bash 5+ is the supported performance target.
- A UTF-8 locale for text and character-width behavior.
- `tmux` for Lattice.
- `gobolt` is optional; it is needed only by the JSON helpers and the tests
  that exercise them.

## Start here

- [Quick start](quick-start.md) — the shortest path to running Lattice and the
  game.
- [Lattice user guide](lattice/README.md) — intended for users of the
  workbench.

The root repository [README](https://github.com/qindapao/qq_bash) is kept
short. The developer-oriented material lives in the repository's `DEVELOP.md`
and `CONSTITUTION.md` files.
