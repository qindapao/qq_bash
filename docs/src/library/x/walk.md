# Walking, dumping, and rebuilding

## Callback walk

`x_walk` traverses the tree and invokes a callback for each descendant; the start
node itself is not called. The callback receives the node kind, index token/key,
value, physical token/key, node ID, and parent ID.

```bash
x_walk t "" my_callback
```

`x_walk_dict_tree` is the dictionary-oriented walk used by class and tooling
code.

## Iteration

`x_iter` writes child records into an indexed array. It prints nothing:

```bash
x_iter OUT_ARRAY TREE [PREFIX] [BITMAP] [NODE_ID]
```

Use a bitmap to choose fields. The default bitmap is `2#01001` (type and
physical token); `31` selects all five fields:

```text
type   index   value   physical_token   node_id
```

The index is an integer for arrays and a key for objects. For example:

```bash
declare -a row=()
x_iter row t "" 31
for ((i=0; i<${#row[@]}; i+=5)); do
    printf 'type=%s index=%s value=%s phy=%s node=%s\n' \
        "${row[i]}" "${row[i+1]}" "${row[i+2]}" "${row[i+3]}" "${row[i+4]}"
done
```

The fields are stored as separate array elements, so values containing spaces
do not need to be split or re-parsed. `x_iter` is designed for batch and tool
code; tight paths should use direct arrays or `x_walk`.

## Dump and rebuild

```bash
x_dump t '' 4 2
x_rebuild_from_dump t "$dump_text"
```

`x_dump` prints a human-readable tree and is intentionally recursive; it is a
debugging tool. `x_rebuild_from_dump` parses that format into a fresh tree: it
supports escaped keys, multiline keys and values, empty containers, and arrays.
The dump's `max_index` line is ignored; `max_index` and physical IDs are
regenerated.

## Equality and IDs

`x_equals` compares two trees as logical data, including the complete key/value
set. Physical IDs are not part of the comparison. `x_id_rebuild TREE OUT` writes a
compacted copy into OUT; it does not modify TREE. Use it when you need canonical
IDs in dumps, not as a prerequisite for `x_equals`.
