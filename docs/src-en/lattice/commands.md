# Defining commands

Commands are defined in Bash configuration files that you trust; Bash runs them
when Lattice starts. The repository's
`src/lattice_bash/config/commands.conf` is loaded by default as the base command
list. Add your own commands or replace shipped ones in
`~/.lattice/commands.user.conf`. The optional
`src/lattice_bash/config/commands.user.example.conf` shows every supported form
and is not loaded automatically; the complete file is reproduced in
[Complete user command example](example-commands.md). The examples on this page
are taken from those two shipped files.

## The `lattice_command` function

```bash
lattice_command NAME SCOPE TARGET COMMAND [SNAPSHOT] [PARAMS]
```

| Argument | Meaning |
|---|---|
| `NAME` | palette label; a leading `@` makes the command insert-only |
| `SCOPE` | `dir`, `file`, or `any`; for display only in 1.0 |
| `TARGET` | which pane receives the command; normally `pane`, the executor |
| `COMMAND` | shell text sent to the executor |
| `SNAPSHOT` | optional help text shown by `p` or right-click |
| `PARAMS` | optional parameter declarations, one argument per parameter |

`scope` is for display only in version 1.0. `target` decides which pane receives
the command; pane-like targets currently use the dedicated executor pane. Use
`pane` unless your configuration has a specific reason for another value.

Examples from the shipped files:

```bash
lattice_command 'git status (current)' 'dir' 'pane' \
  'GIT_TERMINAL_PROMPT=0 git -C {{WB_DIR}} status --short --branch' \
  'Only inspect the current directory.'

lattice_command 'grep current tree' 'dir' 'pane' \
  'grep -rn --color=auto -- {{PATTERN}} {{WB_DIR}}' \
  'Search the current file tree.' \
  'PATTERN'
```

## Insert-only commands

A command whose name starts with `@` appends its text to the current executor
line without pressing Enter:

```bash
lattice_command '@ssh' 'dir' 'pane' 'ssh ' \
  'Insert an SSH skeleton; execute it yourself.'
```

Use this for interactive programs, prompts, and command skeletons. The
inserted skeleton appends to the current executor line and is not written to
history; after pasting, focus moves to the executor so the user can finish
review and press Enter. A raw-placeholder or `$'...'` preview also runs
insert-only, but replaces the current line instead of appending.

`commands.conf` ships the pipeline skeletons `@pipe`, `@grep`, `@awk`, `@sort`,
`@uniq`, `@xargs`, and `@jq`. The optional user example adds `@ssh`; it appears
only after you copy that file or add the line. If you add your own `@` commands,
they use the same rule.

## Pipeline skeletons

Pipeline fragments are insert-only on purpose. Start the left side of the
pipeline in the executor, then insert a fragment; the finished command is
reviewed before it runs.

```bash
lattice_command '@pipe'  'dir' 'pane' '| '
lattice_command '@grep'  'dir' 'pane' '| grep -n '
lattice_command '@awk'   'dir' 'pane' '| awk '
lattice_command '@sort'  'dir' 'pane' '| sort '
lattice_command '@uniq'  'dir' 'pane' '| uniq -c '
lattice_command '@xargs' 'dir' 'pane' '| xargs '
lattice_command '@jq'    'dir' 'pane' '| jq '
```

See [Pipeline skeletons](pipelines.md) for the exact key sequence and a worked
example.

## Command bodies and quoting

A command is a Bash string. The shipped examples show the common quoting forms:

```bash
# single quotes: literal shell text
lattice_command 'pwd' 'dir' 'pane' 'pwd'

# double quotes: used inside the command body in count log lines
lattice_command 'count log lines' 'dir' 'pane' \
  'grep -c . --include="*.log" -r . 2>/dev/null' \
  'Count non-empty .log lines in the current directory.'

# ANSI-C: the doubled backslashes keep \t and \n as text for printf
lattice_command 'printf escaped' 'dir' 'pane' \
  $'printf "name\\tvalue\\n"' \
  'Print name<TAB>value and a newline.'
```

The last example stores the two-character sequences `\t` and `\n` in the
command; `printf` turns them into a tab and a newline when it runs. Use a single
backslash if you want a real tab or newline inside the stored command itself.

The workbench treats configuration as trusted Bash. It is not a sandbox.

Snapshots are display-only help text. They are shown by `p` and right-click and
are included in search, but they are never placeholder-expanded or executed.
The fifth `lattice_command` argument is the snapshot; the sixth and later
arguments are parameters.

## Adding, deleting, and duplicate names

Add commands by editing `commands.user.conf` and pressing `R` in the palette.
There is no in-panel add form. `D` disables a command after confirmation; remove
its name from `commands.disabled` and reload to restore it. `Ctrl-t` moves the
selected command to the top. There is no unpin key; use Alt-Up/Alt-Down to
reorder. A user command may intentionally replace a shipped command with the
same name. Duplicates within the same layer are ignored and reported. Deleted
names are removed from the saved order file during the next load.

## Searching and previewing

Search includes the command name, scope, target, command body, snapshot, and
parameters. The list shows only a short summary; press `p` or right-click to
read the full body and snapshot. See [The command palette](palette.md).

For parameter and placeholder syntax, see [Parameters and placeholders](parameters.md).
