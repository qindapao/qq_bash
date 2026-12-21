# Parameters and placeholders

There are two kinds of values that fill in a command: values Lattice already
knows (the current file, directory, registers, and clipboard), and values you
type into a form when you send the command.

## Context placeholders

```text
{{WB_ROOT}}     project root
{{WB_DIR}}      current directory in the tree
{{WB_FILE}}     selected file (empty when a directory is selected)
{{WB_CLIP}}     current system clipboard
{{WB_A}}        register A
{{WB_B}}        register B
{{WB_C}}        register C
```

Lattice replaces each placeholder with text wrapped in shell quotes before
sending the command. Put placeholders outside quotes:

```bash
grep -- {{PATTERN}} {{WB_DIR}}      # correct
grep -- "{{PATTERN}}" {{WB_DIR}}    # wrong: placeholder is inside quotes
```

The exact reserved names are:

```text
WB_ROOT WB_DIR WB_FILE WB_CLIP WB_A WB_B WB_C
```

They cannot be declared as user parameters. Do not write `$WB_DIR` or `$LP_*`
in a template; those names are rejected when you send the command. The executor
receives the final command text; parameter values are not passed through
environment variables.

## Parameters

The arguments after the snapshot are parameters. Each argument is one
parameter:

```bash
lattice_command 'grep current tree' 'dir' 'pane' \
  'grep -rn --color=auto -- {{PATTERN}} {{WB_DIR}}' \
  'Search the current tree.' \
  'PATTERN'
```

When the command is selected, a form opens instead of sending immediately.
Values are plain input strings, not shell fragments. Lattice normally wraps each
value with Bash's `${value@Q}` quoting and substitutes it; the `$'...'` and raw
exceptions are described below. It does not use `eval`; there is no `LP_`
variable family. The form shows one field per parameter; defaults are prefilled,
and the active field uses the terminal cursor. Confirm the form to send; Escape
cancels it.

Defaults use `NAME=default`. For example, the shipped `printf two params`
command declares one parameter with no default and one with a default:

```bash
lattice_command 'printf two params' 'dir' 'pane' \
  'printf "A=%s B=%s\n" {{A}} {{B}}' \
  '' \
  'A' 'B=default'
```

The default is everything after the first `=`, kept verbatim. If a default needs
a tab, use an ANSI-C argument such as `B=$'a\tb'`; do not use a real newline in
the parameter declaration.

Do not combine multiple parameter declarations into one argument. All arguments
after the snapshot are parameters, one argument per parameter.

## Quoted form values and insert-only mode

If you type a complete `$'...'` word into a form field, Lattice treats it as an
already-quoted literal and inserts it verbatim. The command is then insert-only:
it is not executed automatically, even when the template normally sends
immediately. The preview is shown first so you can inspect it and press Enter.
This is a form-value behavior, not a command-line option.

A raw placeholder also makes the command insert-only. Its value is inserted
without `@Q` and is not validated; use it only for globs, brace ranges, and other
values the shell is meant to expand. The raw form is always preview-only.

Parameter values are single-line in the form. Do not use a real newline as a
parameter default. A tab can be represented with ANSI-C syntax.

Placeholder names are case-sensitive and follow
`[A-Za-z_][A-Za-z0-9_]*`. A placeholder must be declared, and the same name may
appear more than once; it receives the same value each time.

## Raw placeholders

Square brackets insert the value without the shell-quoting operator:

```bash
lattice_command 'list txt' 'dir' 'pane' \
  'printf "%s\n" [{PATTERN}]' \
  '' \
  'PATTERN'

lattice_command 'brace range' 'dir' 'pane' \
  'echo {[{START}]..[{END}]}' \
  '' \
  'START' 'END'
```

Raw values are for globs and brace expansion. They are not validated. A command
containing a raw placeholder is forced to insert-only mode; the user reviews it
in the executor and presses Enter. Raw-placeholder and `$'...'` previews replace
the current executor line; `@` skeletons append to it.

Do not write `{{{NAME}}}`. A malformed placeholder is an error and the command
is not sent.

## Preview and history

A parameterized command is sent only after the form is confirmed. The final
expanded text is what appears in Lattice history, not the template. For
example, history stores the literal grep command with the actual directory and
pattern. Raw-insertion commands are recorded as preview text and are not run
automatically.

See [Security and trust](security.md) for why form values are treated carefully
while configuration files are trusted Bash.
