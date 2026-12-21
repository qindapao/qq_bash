# Pipeline skeletons

A pipeline connects commands with `|`:

```bash
find . -type f | grep -n 'x' | sort
```

Lattice sends shell text, so pipelines are ordinary Bash. Use the directory shown
in your executor prompt; the examples below use `find .` so they do not depend on
a particular project root. The useful Lattice feature is the **insert-only
pipeline skeleton**: it pastes a pipe fragment without pressing Enter, so you can
finish and review the pipeline first.

## Shipped fragments

`config/commands.conf` ships these insert-only commands:

| Command | Inserts | Use |
|---|---|---|
| `@pipe` | `| ` | any custom filter |
| `@grep` | `| grep -n ` | search the previous output |
| `@awk` | `| awk ` | select fields |
| `@sort` | `| sort ` | sort output |
| `@uniq` | `| uniq -c ` | count adjacent equal lines |
| `@xargs` | `| xargs ` | pass arguments to another command |
| `@jq` | `| jq ` | filter JSON; requires `jq` installed |

The optional user example also adds `@ssh`, another skeleton but not a pipeline
fragment. See [Command kinds and examples](builtin-commands.md) for all examples.

## Workflow

1. Type the **left side** of the pipeline in the executor, for example:

   ```text
   find . -type f
   ```

   Do not press Enter yet.

2. Move focus from the executor to the Lattice TUI:

   ```text
   Ctrl-b, then Left arrow
   ```

   The executor line stays in place.

3. Open the palette with `:`.

4. Select `@grep`; Lattice pastes `| grep -n ` and returns focus to the
   executor.

5. Type the rest of the filter, for example `'x'`.

6. Press Enter in the executor.

The finished command is:

```bash
find . -type f | grep -n 'x'
```

Use `@pipe` when you need a filter that is not shipped. For example, after
typing `find . -type f`, insert `@pipe`, then type:

```text
head -20
```

The result is:

```bash
find . -type f | head -20
```

You can chain the fragments. With `find . -type f` on the executor line, insert
`@grep`, type `'x'`, insert `@sort`, and press Enter. The result is:

```bash
find . -type f | grep -n 'x' | sort
```

## Why insert-only

The command is not executed when the fragment is inserted. You can inspect the
completed pipeline, fix a missing quote, or add another stage before pressing
Enter. This is the intended safety model for interactive shell work.

- Use `@pipe` or one of the specific filters; do not assemble two leading pipes
  accidentally.
- `@uniq -c` counts runs of adjacent equal lines. Sort first when order does not
  matter.
- `@jq` requires the `jq` program on your `PATH`.
- Read the finished line before pressing Enter.

For how to define your own skeleton, see [Defining commands](commands.md).
For the general insert-only behavior, see [The command palette](palette.md).
