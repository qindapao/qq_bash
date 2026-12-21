# Installation

There is **no installation step** for qq_bash: no package, no installer, and no
build. It is a source checkout that runs from the directory you clone. The
generated HTML documentation is the only build artifact.

## Requirements

```text
Bash 4.4.23+ (Bash 5+ recommended)
tmux (for Lattice)
GNU findutils (find with -printf, for Lattice's tree)
a UTF-8 terminal
```

Install the missing tools with your operating system's package manager. On
macOS, install GNU findutils with `brew install findutils` and make sure the
`find` command Lattice runs supports `-printf`. If you use a non-system Bash,
make sure it is the one that runs `lattice.sh`.

`gobolt` is optional; it is needed only for the `x` JSON helpers and the tests
that exercise them. See
[common_tool](https://github.com/qindapao/common_tool). `jq` is optional and is
needed only by the `@jq` pipeline skeleton.

## Get the source

```bash
git clone https://github.com/qindapao/qq_bash.git
cd qq_bash
```

No file needs to be copied into `PATH`, `~/.local`, or a system directory. Run
the launchers from the checkout.

## Check the shell

```bash
bash --version      # 4.4.23 or newer
tmux -V             # required for Lattice
find --version      # GNU findutils, required for Lattice's tree
```

## Next

- To use the workbench, continue with [Try Lattice](try-it.md#try-lattice).
- To use the library directly, see the
  [Bash library guide](library/README.md).
