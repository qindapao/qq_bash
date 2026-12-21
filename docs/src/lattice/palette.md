# The command palette

Press `:` from the file tree to open the command palette. The palette is a
searchable list of commands defined in the configuration.

## Moving and searching

```text
j / k / arrows    move the selection
PageUp/PageDown   move through a long list
/                 enter command search
Esc               leave search; Esc again leaves the palette
```

There are no command shortcut keys. Every command is selected through the
palette. While search is active, printable characters go into the query.
Shortcuts such as `p`, `D`, and `R` only apply when search is not active.

Search matches the command name, scope, target, command body, snapshot, and
parameter list. The header shows the visible range, and the tmux status bar
shows the current search text. The palette stays open after you send an ordinary
command, so you can send several commands in one visit.

## Rows and preview

Each row shows:

```text
snapmark usermark command name scope target
```

`*` marks a command with a snapshot. `+` marks a command added by the user; both
can appear on one row. The first line of the selected command body is always
shown on a preview line below the list, and the body is searchable. Press `p` or
right-click a row for the full popup: body plus snapshot. Moving to another row,
clicking elsewhere, or pressing Esc or `q` dismisses it.

## Sending and inserting

- `Enter` sends the selected command; commands with parameters open a form first.
- A command whose name starts with `@` is insert-only: it appends to the current
  executor line without Enter and is not written to history.
- A raw-placeholder (`[{NAME}]`) or `$'...'` preview command is insert-only but
  replaces the current executor line. It is added to history before review, and
  rerunning that history entry executes it immediately.
- An ordinary command is sent and focus stays in the palette.
- An insert-only command moves focus to the executor for review.

Pipeline skeletons such as `@pipe`, `@grep`, and `@sort` use this insert-only
path. See [Pipeline skeletons](pipelines.md) for the workflow.

## Managing commands

```text
Alt-Up / Alt-Down   reorder the selected command
Ctrl-t              pin the selected command to the top
D                   disable the selected command (type y to confirm)
R                   reload commands after editing commands.user.conf
```

A disabled command is added to `commands.disabled`. There is no in-panel
re-enable action; remove its name from that file and reload to restore it.

The list order is stored separately from the command bodies in
`command-order.tsv`. Order changes are saved immediately. New commands missing
from the order file are appended in configuration order. Deleted command names
are removed from the order file on the next load.
