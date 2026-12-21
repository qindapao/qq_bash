# Security and trust

Lattice is a personal workbench, not a sandbox. This page explains what it
trusts and what it does not.

## What is trusted

These files are configuration files:

```text
commands.conf
commands.user.conf
env.conf
env.d/*.conf
executor/rc.sh
the custom file named by LATTICE_EXECUTOR_RC, if set
```

They are Bash files that Lattice loads when it starts. They can run any command.
Only use files you trust. A bad command file has the same power as any other
Bash script you run.

## What is not trusted

These values come from the user or another program:

```text
values typed into a form
paths selected in the tree
text selected in tmux copy mode
clipboard contents
```

Ordinary values from these sources are treated as plain text: Lattice wraps each
value in shell quotes and puts it into the command; it does not evaluate the
value. Two explicit exceptions bypass normal quoting: a complete `$'...'` value
is inserted as ANSI-C syntax, and a raw `[{NAME}]` value is inserted verbatim.
Both cases force insert-only review. The editor and file-manager helpers check that a path exists
before opening it; that check is for convenience, not a security guarantee.

## Insert-only commands

Some commands should never run the moment they are selected. For a command whose
name starts with `@`, Lattice pastes the text into the executor without pressing
Enter. The user reads the finished command and presses Enter. This is the main
safety rule for interactive or dangerous commands:

```bash
lattice_command '@ssh' 'dir' 'pane' 'ssh '
```

Other `@` commands, including the shipped pipeline skeletons `@pipe`, `@grep`,
`@awk`, `@sort`, `@uniq`, `@xargs`, and `@jq`, work the same way.

Commands containing raw `[{NAME}]` placeholders are also insert-only. Do not try
to guess which commands are dangerous by matching strings; a human presses
Enter.

## Terminal escape codes

Command text in configuration may contain plain UTF-8 text, tabs, newlines from
`printf`, and color/style codes. It must not change terminal state, input mode,
the cursor, or the screen. Do not use:

```text
bracketed-paste mode
mouse reporting modes
alternate screen
cursor hide/show
erase display/line
terminal queries
OSC links or clipboard access
```

These codes can break the TUI or the tmux paste used to send the command. If a
command needs that kind of terminal control, put it in a script and run the
script instead.

## Insert-only is a guard, not a sandbox

An `@` command is sent in insert mode: Lattice pastes it into the executor
without pressing Enter, then moves focus there. That reduces accidental
submission, but it is not a guarantee or a security boundary. A user can still
press Enter, a command without `@` can run when sent, and configuration files
are trusted Bash. Treat the executor as the user's normal shell.
