# qq_bash

**A tmux workbench, a pure-Bash toolkit, and an ASCII shooter — all in Bash.**

![Lattice running in a real project directory](../images/lattice_2.png)

If you already work in tmux, type shell commands all day, and keep forgetting the
exact flags of a command you use once a month, start with **Lattice**. It puts a
file tree, a searchable command palette, and a normal Bash executor in one
session. Save a command once, find it later, add the path or register you need,
review the result, then send it.

`qq_bash` is also the library Lattice is built from (`bashlib`: the `x` tree,
the `xo` object system, strings, arrays, and more), plus `strafe_bash`, an ASCII
bullet-hell game used as a stress test for that library. There is no Node,
Python, or game runtime; everything is Bash.

## Try it

- [Installation](installation.md) — there is no package installer; clone the
  repository and check the requirements.
- [Try Lattice](try-it.md#try-lattice) — launch the workbench.
- [Try strafe_bash](try-it.md#try-strafe_bash) — launch the game.
- [Lattice user guide](lattice/README.md) — what the workbench does and how to
  drive it.
- [strafe_bash user guide](strafe_bash/README.md) — controls and gameplay.
- [Bash library guide](library/README.md) — `x`, `xo`, and utility modules.

## What is in this repository?

- **lattice_bash** — a tmux workbench with a file tree, a command palette, and
  an executor pane.
- **strafe_bash** — an ASCII bullet-hell shooter used to exercise the library.
- **bashlib** — reusable shell helpers, including the `x` tree and the `xo`
  object system.

You should know basic Bash and how to use a terminal. Each guide explains the
rest. The project is not a general-purpose desktop environment or a replacement
for your existing shell.

The root repository [README](https://github.com/qindapao/qq_bash) is kept
short. The developer-oriented material lives in the repository's `DEVELOP.md`
and `CONSTITUTION.md` files.
