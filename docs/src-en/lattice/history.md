# Recent commands and history

Lattice records commands it sends, and also records raw-placeholder or `$'...'`
preview commands before the user runs them. Commands run directly in the executor
shell are not captured, and `@` insert-only skeletons are not recorded.

## Recent commands

The left-bottom panel shows the last unique recorded commands. Press `Ctrl-r` to
focus it.

```text
j / k       select a recent command
Enter       rerun the selected command
0-9         rerun the corresponding recent entry
p           preview the full command
```

The panel is capped at 10 entries by default and is fully visible. The wheel does
not change its selection. Numeric keys do nothing in tree mode.

## Full history

Press `H` to show history. The default file is:

```text
~/.lattice/history.tsv
```

Move it with `LATTICE_STATE_DIR`; change the cap with `LATTICE_HISTORY_LIMIT` in
`env.conf`. Each entry stores
the expanded command as one line, with tabs and newlines normalized to spaces.
It stores something like:

```bash
grep -n -- '/path/to/file.txt'
```

not the original template. Rerunning an entry runs its stored text again,
including a preview entry that was never executed.

## Searching history

```text
/          enter incremental search
Esc        leave search
Esc again  return to the tree
Enter      rerun the selected entry
Home / End first / last entry
p          preview the full command
```

Right-click previews the same entry. A double-click reruns it. The mouse wheel
scrolls the viewport without changing selection. A list that fits on one page
ignores the wheel.

## Limits and storage

```text
history entries   512 by default
recent commands   10 by default
```

The oldest history entries are pruned when the limit is exceeded.
`LATTICE_HISTORY_LIMIT` changes the history cap for advanced use.

History contains expanded values, including clipboard text when a template uses
`{{WB_CLIP}}`. If that is sensitive, clear or protect `history.tsv`. Registers
are always stored in full because the user put them there explicitly.

## Order is separate

The palette's display order is stored in `command-order.tsv`, not in the command
definitions. Use Alt-Up/Alt-Down to reorder the selected row, or `Ctrl-t` to pin
it to the top. New commands missing from the order file are appended in config
order.
