# Walking, dumping, and rebuilding

## Callback walk

`x_walk` traverses the tree and invokes a callback with node metadata:

```bash
x_walk t "" my_callback
```

The callback receives the node kind, index token, index full key, value,
physical token, physical full key, node ID, and parent ID. The exact callback
rules are in the implementation comment and in `x_cb_print`, which is a
demonstration only.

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
debugging tool. `x_rebuild_from_dump` parses that format back into a tree. It
supports escaped keys, multiline keys and values, empty containers, arrays, and
`max_index` handling. See the focused rebuild test for the accepted examples.

## Equality and IDs

`x_equals` compares two trees as logical data, including the complete key/value
set. Physical IDs are not part of the comparison. `x_id_rebuild` compacts
physical IDs; use it when you need canonical IDs in dumps or stable handles, not
as a prerequisite for `x_equals`.
