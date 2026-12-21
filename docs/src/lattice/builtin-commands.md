# Command kinds and shipped examples

A Lattice command is a shell command plus a few optional pieces. Before reading
the examples, separate two questions:

1. **What does the command need before it can run?**  
   Nothing, the current tree context, registers, a form value, or a raw value.
2. **How is it sent?**  
   Immediately, through a form, or only as an insert-only skeleton.

`config/commands.conf` is the shipped base example.  
`config/commands.user.example.conf` is an annotated user example and is not
loaded automatically.

## Quick map

| Kind | What it uses | How it is sent |
|---|---|---|
| Literal | no placeholder | immediately |
| Dynamic context | `{{WB_ROOT}}`, `{{WB_DIR}}`, `{{WB_FILE}}` | immediately |
| Registers / clipboard | `{{WB_A}}`, `{{WB_B}}`, `{{WB_C}}`, `{{WB_CLIP}}` | immediately |
| Parameterized | a named form value, e.g. `{{PATTERN}}` | form, then send |
| Raw parameter | `[{NAME}]` | insert-only |
| Skeleton | command name starts with `@` | insert-only |
| Combined | more than one of the above | follows each rule |

These kinds can be combined. For example, a parameterized command can also use
`{{WB_DIR}}`, and a command containing `[{NAME}]` is insert-only even when its
name does not start with `@`.

## Literal

The command body is already complete. Selecting it and pressing Enter sends it.

```bash
lattice_command 'pwd' 'dir' 'pane' 'pwd'
```

Shipped literal examples include `pwd`, `git log`, `run tests`, and `build`.

## Dynamic context

Use these placeholders when the command should follow the tree:

```text
{{WB_ROOT}}   project root
{{WB_DIR}}    current tree directory
{{WB_FILE}}   selected file; empty for a directory
```

```bash
lattice_command 'enter current directory' 'dir' 'pane' 'cd {{WB_DIR}}'
```

Selecting the command sends it immediately. Lattice replaces the placeholder
with the value wrapped in shell quotes. `WB_ROOT` is supported but no shipped
example uses it.

## Registers and clipboard

Registers hold full paths or other values the user explicitly placed there:

```text
{{WB_A}} {{WB_B}} {{WB_C}}
```

Registers are runtime values. The tree keys `@a`, `@b`, and `@c` fill A/B/C;
the tmux prefix keys `Ctrl-b a/b/c` fill them from the system clipboard from any
pane, and `Ctrl-b v` refreshes the clipboard preview. For exact filling steps and
a worked example, see [Registers and clipboard](registers.md).

```bash
lattice_command 'diff A B' 'dir' 'pane' 'diff -u {{WB_A}} {{WB_B}}'
```

These are runtime values, not settings and not form parameters.

## Parameterized commands

A parameter is a value the user types into a form when selecting the command.
Declare one parameter per argument after the snapshot:

```bash
lattice_command 'grep current tree' 'dir' 'pane' \
  'grep -rn --color=auto -- {{PATTERN}} {{WB_DIR}}' \
  'Search the current tree.' \
  'PATTERN'
```

Selecting it opens a form instead of sending immediately. The entered value is
plain text; Lattice quotes it so shell metacharacters stay literal.

### Defaults

```text
NAME          no default (starts empty)
NAME=value    default value
```

A parameter with no default is not enforced as required: Lattice currently
accepts an empty value. Check the form value before sending.

For example:

```bash
lattice_command 'grep in target' 'dir' 'pane' \
  'grep -n --color=auto -- {{PATTERN}} {{TARGET_DIR}}' \
  'Search a target directory.' \
  'PATTERN' 'TARGET_DIR=.'
```

The declaration `TARGET_DIR=.` pre-fills the form with `.`. The default is
everything after the first `=`. Use one argument per parameter; do not combine
several declarations in one string.

Parameter names are case-sensitive and follow
`[A-Za-z_][A-Za-z0-9_]*`. The reserved context names cannot be parameters:

```text
WB_ROOT WB_DIR WB_FILE WB_CLIP WB_A WB_B WB_C
```

A complete `$'...'` value is treated as already quoted and forces preview-only
insertion.

## Raw parameters

A raw placeholder uses square brackets:

```text
[{NAME}]
```

The value is inserted verbatim, without shell quoting. This is intended for
globs and brace expansion:

```bash
lattice_command 'list txt' 'dir' 'pane' \
  'printf "%s\n" [{PATTERN}]' \
  '' \
  'PATTERN=*.txt'
```

Raw values are not validated. Any command containing a raw placeholder is
**insert-only**: it is pasted for review and never runs automatically.

## Insert-only skeletons

A command whose name starts with `@` is a skeleton:

```bash
lattice_command '@ssh' 'dir' 'pane' 'ssh '
```

It is pasted without Enter and is not written to history. Finish it in the
executor and press Enter yourself. `commands.conf` ships the pipeline fragments
`@pipe`, `@grep`, `@awk`, `@sort`, `@uniq`, `@xargs`, and `@jq`. The optional
user example adds `@ssh`; it is not loaded until you copy it. See
[Pipeline skeletons](pipelines.md) for the pipeline workflow.

## Combined examples

These are ordinary commands with more than one mechanism:

| Example | Uses |
|---|---|
| `grep current tree` | parameter + dynamic context |
| `grep recursive regex` | three parameters + dynamic context |
| `grep literal needle` | parameter + dynamic context |
| `printf validation matrix` | parameters, raw values, dynamic context, registers and clipboard |

`printf validation matrix` is the broad smoke test. Because it contains raw
placeholders, it is insert-only as well as parameterized.

## Snapshots, scope, and target

The optional fifth `lattice_command` argument is a **snapshot**. It is
display-only help text: shown by `p` or right-click, included in search, and
never executed. It is not a command kind; any command may have one.

`scope` (`dir`, `file`, `any`) is a label for humans; it does not change what
runs. `target` says which pane receives the command. In this version, use
`pane`; it means the executor. Neither field changes the command kind.

## How commands are sent

```text
literal / dynamic / register / parameterized
    -> Enter sends; parameterized opens the form first

raw parameter / @ skeleton
    -> insert-only; the user presses Enter in the executor

snapshot
    -> display/search only; no effect on sending
```

## Reference: all shipped examples

This is the complete list of examples in `commands.conf` and
`commands.user.example.conf`, grouped by primary kind. Entries from
`commands.user.example.conf` appear only after you copy that file to
`commands.user.conf` or add the definition yourself.

| Kind | Examples |
|---|---|
| Literal | `git diff cached`, `git log`, `git show HEAD`, `pwd`, `run tests`, `build`, `grep complex errors`, `printf escaped`, `grep dotted numbers`, `literal metachars`, `find log files`, `awk first column`, `shell expansions`, `snapshot metachars`, `count log lines` |
| Dynamic | `enter current directory`, `git status (current)`, `git check all repos`, `git diff`, `list directory`, `view file`, `edit file`, `disk usage`, `find files` |
| Registers / clipboard | `diff A B`, `git diff A B`, `git diff A...B`, `diff3 A B C`, `print CLIP A B C` |
| Parameterized | `grep in target`, `printf two params` |
| Raw | `list txt`, `brace range` |
| Skeleton | `@ssh`, `@pipe`, `@grep`, `@awk`, `@sort`, `@uniq`, `@xargs`, `@jq` |
| Combined | `grep current tree`, `grep recursive regex`, `grep literal needle`, `printf validation matrix` |

For the full parameter and placeholder rules, see
[Parameters and placeholders](parameters.md). For the syntax of
`lattice_command`, see [Defining commands](commands.md).
