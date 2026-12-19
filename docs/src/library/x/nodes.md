# Node model and paths

## Tokens

A path is a sequence of tokens separated by the global separator `$X`. The
sentinel is a control character, so user-facing examples use `$X` rather than a
literal control character.

```text
{name}           object key "name"
[0]              first array element
[-1]             last array element, normalized when resolved
<12>             physical node token
```

A path must end with a separator when it is passed to the path-based APIs:

```bash
x_insert t "{a}$X{b}$X" value
x_delete t "{a}$X{q}$X{b}$X"
```

`x_key_is_valid` checks the separator placement; `x_insert` also checks token
syntax. The separator is not a user-visible key character and raw CR/NUL are not
supported in keys or values on MSYS2/Bash.

## Node kinds

The public type query returns one of:

```text
object
object-empty
array
array-empty
leaf
leaf-null
```

Empty containers are leaf values in the JSON model: an empty object is `{}` and
an empty array is `[]`. Inserting a child into an empty container upgrades it to
a normal object or array.

## Node IDs

Internal IDs are assigned from `max_index` and are not reused automatically.
Deleting a node does not renumber its siblings. For an ordered array, deleting
index 1 leaves the remaining elements in logical order; their internal IDs stay
as they are.

## Rebuilding

`x_id_rebuild` compacts internal IDs. Use it when you need stable IDs in a dump
or stable handles. `x_equals` compares logical data, including the complete
key/value set, and does not require rebuilt IDs.
