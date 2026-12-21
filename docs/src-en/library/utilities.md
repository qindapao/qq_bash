# String, array, var, and float helpers

These modules are small helpers, not a full framework. Read a function's comment
before using it in a tight loop; some helpers are simple and safe, while some
assume the caller has already checked the input.

## Strings (`str.sh`)

Common jobs include UTF-8-aware length and slicing, escaping, unescaping,
field cutting, and display-width calculation.

```bash
. ./src/bashlib/str.sh

str_escape_key "$key"; out=$REPLY
str_escape_keep_nl "$value"; out=$REPLY
str_unescape "$escaped"; raw=$REPLY
```

The escape helpers take one argument and write the result to `REPLY`; they do
not take an output argument.

`str_bytes` and ASCII sorting deliberately use a function-local `LC_ALL=C`.
General string operations depend on a UTF-8 `LC_CTYPE`; see
[Locale requirements](locale.md).

## Arrays (`array.sh`)

The array module provides insertion, removal, search, join, and conversion
helpers. `array_index` performs a linear lookup and writes the index to `REPLY`,
or `-1` when not found; it is intended for small arrays. `array_delete_first_e`
removes the first matching element and is for indexed arrays only.

## Variables (`var.sh`)

`var_bitmap_unpack` unpacks bits from an integer into named variables.
`var_is_associative_array` reports whether a variable is an associative array.
These are low-level helpers; use `local -n` for ordinary aliases.

## Floating point (`float.sh`)

`float_compare A B` compares two numeric strings using `awk`. It returns:

```text
0   A is greater than B
1   A equals B
2   A is less than B
```

The return codes are not the usual "0 means equal" convention. This is a small
helper, not a high-precision math library; check precision requirements before
using it for financial or scientific calculations.

## Importing

The files guard against being loaded twice. Source them once per shell; do not
source half a module and ignore an error. `grammar.sh` checks basic Bash
features and may adjust locale settings in a controlled way.
