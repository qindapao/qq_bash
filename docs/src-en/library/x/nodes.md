# Node model and paths

An `x` tree is an associative array containing a root node, its descendants,
and one `max_index` bookkeeping entry. The root node has the constant ID
`X_ROOT_ID`. Values are stored at the end of a path; objects and arrays are nodes
with children. All API functions take the **name** of the tree array, not the
array value.

## Tokens

A path is a sequence of tokens separated and terminated by the global separator
`$X`. User-facing examples write `$X` instead of the literal control character:

```text
{name}             object key "name"
[1]                second array element (zero-based)
[-1]               last array element; resolved when used
(0)                insert at array position 0 (head insertion)
<12>               physical node token for the node with ID 12
```

A non-empty path must end with `$X`:

```bash
declare -A t=()
x_init t "$X_TYPE_OBJ"
printf '%s\n' '--- before ---'
x_dump t
x_insert t "{a}$X{b}$X" "value"
printf '%s\n' '--- after ---'
x_dump t
```

Output:

```text
--- before ---
t(1) ->
    {}\u001c
    max_index => 2
--- after ---
t(1) ->
    {a}(2)
        {b}(3) => value
    max_index => 4
```

Changed: the object path was created and `{a}{b}` was set to `value`.

An empty path (`""`) means the root and is valid for APIs that allow a start
node. `x_key_is_valid` checks separator placement: it rejects an empty string,
a leading `$X`, adjacent separators, and a missing final `$X`. It does not
validate the shape of every token. APIs that parse tokens use
`X_RET_ENUM_KEY_IS_INVALID` for a bad token and `X_RET_ENUM_KEY_IS_NULL` for a
bad separator/empty required key.

The token `{}` is **not** an empty object key. It is rejected as an invalid key
token. Empty containers are value markers described below, not path tokens.
Likewise, `[]` is a value marker and `[i]` is an array-index token; `<>` is the
token shape for a physical node ID. Raw `$X` is never allowed inside a key.

### Physical and index paths

Both forms are strings ending in `$X`:

- An **index path** uses `{key}` for object children and `[i]` for array
  children. It is the normal caller-facing form and remains meaningful when an
  array element shifts after a delete, pop, or unshift.
- A **physical path** uses `{key}` for object children and `<id>` for array
  children. It identifies the current stored node by ID. `x_walk` supplies it as
  its sixth callback argument, `x_iter` returns it as the physical-token field,
  and `x_dump` prints node IDs; the dump header shows the selected node's
  physical full key.

Most APIs resolve either form when they look up a path. The fast writers are
deliberate exceptions: `x_insert_dict` accepts only `{key}` and existing `<id>`
tokens and rejects `[i]`/`()`, while `x_insert_token_dict` does not interpret
array tokens at all (it would store them as literal object keys). Use index
paths for normal code and `x_insert` when a path may contain arrays.

Some APIs accept an array insertion token: `(0)` prepends, and `(n)` inserts at
position `n`, shifting later elements. `[n]` addresses position `n` instead:
it replaces an existing element or extends the array with `null` leaves up to
that position. Negative indexes are valid for `[...]` but not for `(...)`.
See [Reading and writing](write.md#arrays) for examples and return constants.

## Value markers

A leaf value is an ordinary string unless it is one of these markers. The
constants include the trailing separator, which is why they must be used as
values, not concatenated by hand.

| Constant | Stored value | JSON meaning |
|---|---|---|
| `X_VALUE_NULL` | `"null$X"` | `null` |
| `X_VALUE_TRUE` | `"true$X"` | `true` |
| `X_VALUE_FALSE` | `"false$X"` | `false` |
| `X_VALUE_NULL_OBJ` | `"{}"$X` | empty object |
| `X_VALUE_NULL_ARR` | `"[]"$X` | empty array |

An ordinary string that happens to end in `$X` is a typed scalar for JSON
conversion. For example, `"42$X"` becomes the JSON number `42`, while `"42"`
becomes the JSON string `"42"`. Only use forms that you intend to be valid JSON
numbers, and never append `$X` to a normal string value.

`x_get_leaf` returns the raw stored value, including a marker's trailing
separator. `x_get_node_type` reports a null leaf as `X_NODE_KIND_LEAF_NULL`.
An empty object or array is a container: it has its own node kind, and
`x_get_leaf` returns `X_RET_ENUM_KEY_IS_NOT_LEAF` for it. Adding a child through
the empty container's path converts it into a normal object or array.

## Node kinds

`x_get_node_type` returns one of these constants in its **exit status**; it does
not write `REPLY` or another output variable.

| Node kind constant | Meaning |
|---|---|
| `X_NODE_KIND_OBJ` | non-empty object |
| `X_NODE_KIND_ARR` | non-empty array |
| `X_NODE_KIND_OBJ_EMPTY` | empty object |
| `X_NODE_KIND_ARR_EMPTY` | empty array |
| `X_NODE_KIND_LEAF` | ordinary leaf |
| `X_NODE_KIND_LEAF_NULL` | null leaf |
| `X_NODE_KIND_UNKNOWN` | invalid/missing node |

The third argument selects the lookup form. The default is a node ID:

```bash
declare -A t=()
x_init t "$X_TYPE_OBJ"
x_insert t "{a}$X" "1"
x_get_node_type t "{a}$X" path
case $? in
    "$X_NODE_KIND_LEAF") printf 'node kind: leaf\n' ;;
    "$X_NODE_KIND_OBJ")  printf 'node kind: object\n' ;;
    *)                   printf 'other kind\n' ;;
esac
```

Output:

```text
node kind: leaf
```

`x_get_node_type t "$node_id"` looks up an ID. The `X_NODE_KIND_*` constants
are also passed to `x_walk` callbacks and returned by `x_iter` when its type
field is enabled; compare them against the constants, not their raw values.

## Node IDs

- The root ID is `X_ROOT_ID`. `x_init` initializes `max_index` for the next new
  node.
- Each newly created non-root node takes the current `max_index` and advances
  it. Object keys, array elements, and empty containers all consume IDs.
- Deleting a node removes it and its descendants but does not renumber
  siblings or reuse IDs.
- IDs are local to one tree. An ID from tree `t` is meaningless in tree `u`.
- `x_get_tree` copies a subtree into a new tree; the copy root has
  `X_ROOT_ID`, while copied child IDs are left unchanged and the source
  `max_index` is retained (so the IDs may be sparse). It does not compact IDs.
- `x_graft`, `x_insert`, `x_flat_to_tree`, and the push helpers allocate new
  IDs in the destination tree.
- `x_rebuild_from_dump` and `x_id_rebuild` generate fresh, compact IDs.

IDs are matching/bookkeeping tokens, not stable business identifiers. Persist
logical paths, dump text, or JSON rather than physical IDs. If an array element
shifts, its ID stays the same but its logical index changes.

## Rebuilding

`x_id_rebuild TREE OUT` writes a compacted copy of `TREE` into the already
declared associative array `OUT`. IDs are reassigned in `x_walk` visit order
after `X_ROOT_ID`, and `OUT[max_index]` is set to the next free ID. The input
tree is unchanged. **This is not an in-place operation:** `OUT` must be a different
array. Passing the same name for both arguments would clear the input before it
can be walked.

`x_equals A B` compares logical data: root kind, every logical index path, node
kind, and leaf value, including array order. It ignores physical IDs and
`max_index`. A rebuild is therefore not required for equality; use
`x_id_rebuild` only when you need compact/canonical IDs. See [Walking, dumping,
and rebuilding](walk.md#equality-and-ids).

## Rebuilding from dump

`x_dump` emits a readable representation of logical tree data plus node IDs.
`x_rebuild_from_dump OUT DUMP` parses that representation into a fresh tree.
The dump's `max_index` line is ignored; IDs and `max_index` are regenerated.
Rebuild handles escaped keys, multiline keys and values, empty containers, and
arrays. A dump used as interchange data should be passed as a single string, for
example captured with `dump=$(x_dump t)`.

## Validation and platform limits

- `$X` is a reserved structural character. Once a tree exists, do not change
  `X`; it is only mutable so tests can override it in a subshell.
- Raw carriage return (`0x0D`) in keys is unsupported on MSYS2 Bash builds, and
  NUL cannot be represented in Bash variables. Keep tree keys and values free
  of both. CR in values is not a portable contract either.
- Keep the default `IFS` while calling `x` APIs. Token lists are stored with
  the default space separator.
- A tree is plain associative-array data, but do not serialize it with
  `declare -p`: use JSON or the dump format. `declare -p` output is an internal
  representation and is not a compatibility contract.
