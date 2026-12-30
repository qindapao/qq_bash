# String, array, var, and float helpers

These modules are small helpers, not a full framework. The general calling
contracts are in [Bash library](README.md): value helpers write `REPLY`, array
helpers read and mutate variables named by the caller, and exit status is
separate from the value. Call these helpers directly instead of capturing them
with `$(...)`; command substitution runs them in a subshell and loses `REPLY`
and variable changes.

Each example has two blocks: a runnable `bash` block and a `console` transcript
of the same commands with the actual output. Transcript lines starting with `$`
are commands; a `>` line continues the previous command. Helpers that return
through `REPLY` or an array print nothing themselves, so each example follows
the call with `printf` or `declare -p` to show the result. The module load line
redirects the grammar table to `/dev/null`; without that redirect, loading prints
the table.

Examples assume the repository root as the current directory. Results appear in
the transcripts rather than in code comments. `printf '%q'` is used in
transcripts where whitespace or control characters matter. The transcripts were
captured under Bash 5.3.9 with a UTF-8 locale; `%q` quoting and the installed
UTF-8 locale name can differ on other systems.

String helpers need a UTF-8 `LC_CTYPE` for character-based length and slicing;
see [Locale requirements](locale.md). `str_bytes` and ASCII array sorting
deliberately use a function-local `LC_ALL=C` and do not change the caller's
locale.

## Strings (`str.sh`)

### `str_repeat STRING COUNT`

Repeats `STRING` `COUNT` times. `STRING` is any string; `COUNT` is a non-negative
integer. Writes the result to `REPLY`; returns 0.

```bash
. ./src/bashlib/str.sh >/dev/null
str_repeat 'ab' 3
printf '%s\n' "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_repeat 'ab' 3
$ printf '%s\n' "$REPLY"
ababab
```

### `str_common_prefix A B`

Writes the longest common prefix of `A` and `B` to `REPLY`; returns 0. The
comparison is character-based under a UTF-8 locale. No common prefix gives an
empty `REPLY`.

```bash
. ./src/bashlib/str.sh >/dev/null
str_common_prefix 'abcdef' 'abcxyz'
printf '%s\n' "$REPLY"
str_common_prefix 'abc' 'xyz'
printf '[%s]\n' "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_common_prefix 'abcdef' 'abcxyz'
$ printf '%s\n' "$REPLY"
abc
$ str_common_prefix 'abc' 'xyz'
$ printf '[%s]\n' "$REPLY"
[]
```

### `str_common_suffix A B`

Writes the longest common suffix of `A` and `B` to `REPLY`; returns 0. No common
suffix gives an empty `REPLY`.

```bash
. ./src/bashlib/str.sh >/dev/null
str_common_suffix 'abcdef' 'xyzdef'
printf '%s\n' "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_common_suffix 'abcdef' 'xyzdef'
$ printf '%s\n' "$REPLY"
def
```

### `str_count HAYSTACK NEEDLE`

Counts non-overlapping, literal occurrences of `NEEDLE` in `HAYSTACK`. Writes
the count to `REPLY`; returns 0. If either argument is empty, writes `-1` to
`REPLY`, prints a message to stderr, and returns 1. `NEEDLE` is text, not an
extended regular expression.

```bash
. ./src/bashlib/str.sh >/dev/null
str_count '我是中文hahah中文文' '中文'
printf 'count=%s\n' "$REPLY"
str_count 'aaaa' 'aa'
printf 'count=%s\n' "$REPLY"
str_count 'abc' '' 2>/dev/null
printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_count '我是中文hahah中文文' '中文'
$ printf 'count=%s\n' "$REPLY"
count=2
$ str_count 'aaaa' 'aa'
$ printf 'count=%s\n' "$REPLY"
count=2
$ str_count 'abc' '' 2>/dev/null
$ printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=1 REPLY=-1
```

### `str_is_decimal_positive_int VALUE` and `str_is_decimal_int VALUE`

These predicates do not set `REPLY`. They return 0 when `VALUE` is valid and 1
otherwise. Only the printed status is shown as the result.

- `str_is_decimal_positive_int` accepts `0` or an ASCII decimal number without
  a leading zero. It rejects signs, whitespace, empty input, and non-ASCII
  digits.
- `str_is_decimal_int` accepts `0` or an optionally negative ASCII decimal
  number without a leading zero. It rejects `-0`, a leading `+`, whitespace,
  empty input, and non-ASCII digits.

```bash
. ./src/bashlib/str.sh >/dev/null
str_is_decimal_positive_int 0; printf '0:%s\n' "$?"
str_is_decimal_positive_int 10; printf '10:%s\n' "$?"
str_is_decimal_positive_int 01; printf '01:%s\n' "$?"
str_is_decimal_positive_int -1; printf -- '-1:%s\n' "$?"
str_is_decimal_int '-10'; printf 'int -10: %s\n' "$?"
str_is_decimal_int '-0'; printf 'int -0: %s\n' "$?"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_is_decimal_positive_int 0; printf '0:%s\n' "$?"
0:0
$ str_is_decimal_positive_int 10; printf '10:%s\n' "$?"
10:0
$ str_is_decimal_positive_int 01; printf '01:%s\n' "$?"
01:1
$ str_is_decimal_positive_int -1; printf -- '-1:%s\n' "$?"
-1:1
$ str_is_decimal_int '-10'; printf 'int -10: %s\n' "$?"
int -10: 0
$ str_is_decimal_int '-0'; printf 'int -0: %s\n' "$?"
int -0: 1
```

### `str_split OUT_ARRAY STRING SEPARATOR`

Fills the indexed array named by `OUT_ARRAY` with the split fields; the array is
cleared first. Writes no `REPLY` and returns 0. `OUT_ARRAY` is a variable name,
not an array value, and must not be `ret_arr` (a local name used by this
helper). The example below replaces a stale array, so the before/after contents
are visible.

A non-empty `SEPARATOR` is matched literally. Leading and interior empty fields
are kept; the trailing empty field produced by a final separator is omitted
(Bash `read -a` semantics). An empty `SEPARATOR` splits into Unicode code points
under a UTF-8 locale, not bytes and not grapheme clusters; in a C/POSIX locale
it splits bytes. Combining marks and ZWJ sequences can therefore become
multiple elements, and some 4-byte emoji split differently on some Bash builds.

```bash
. ./src/bashlib/str.sh >/dev/null
fields=(stale)
declare -p fields
str_split fields 'a,b,,c,' ','
declare -p fields
chars=(old)
declare -p chars
str_split chars '中文' ''
declare -p chars
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ fields=(stale)
$ declare -p fields
declare -a fields=([0]="stale")
$ str_split fields 'a,b,,c,' ','
$ declare -p fields
declare -a fields=([0]="a" [1]="b" [2]="" [3]="c")
$ chars=(old)
$ declare -p chars
declare -a chars=([0]="old")
$ str_split chars '中文' ''
$ declare -p chars
declare -a chars=([0]="中" [1]="文")
```

### `str_cut STRING SEPARATOR COUNT`

Extracts one field from `STRING` using a non-empty, literal `SEPARATOR`. `COUNT`
is 0-based when non-negative; `-1` is the last field, `-2` the second-last, and
so on. A string without a separator is one field: counts 0 and -1 return the
whole string, other counts return empty. Fields outside the available range are
empty.

Writes the field to `REPLY`. Returns 0 for both found and missing fields; a
missing field leaves `REPLY` empty. An empty `SEPARATOR` is an error: it prints a
message, clears `REPLY`, and returns 1.

```bash
. ./src/bashlib/str.sh >/dev/null
str_cut 'a:b:c' ':' 0; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
str_cut 'a:b:c' ':' -1; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
str_cut 'a:;b:;c' ':;' 1; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
str_cut 'abc' ':' 1; printf 'rc=%s REPLY=[%s]\n' "$?" "$REPLY"
str_cut 'a:b' '' 0 2>/dev/null; printf 'bad sep rc=%s\n' "$?"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_cut 'a:b:c' ':' 0; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=0 REPLY=a
$ str_cut 'a:b:c' ':' -1; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=0 REPLY=c
$ str_cut 'a:;b:;c' ':;' 1; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=0 REPLY=b
$ str_cut 'abc' ':' 1; printf 'rc=%s REPLY=[%s]\n' "$?" "$REPLY"
rc=0 REPLY=[]
$ str_cut 'a:b' '' 0 2>/dev/null; printf 'bad sep rc=%s\n' "$?"
bad sep rc=1
```

### `str_cuts STRING SEP COUNT [SEP COUNT ...]`

Applies `str_cut` repeatedly: the `REPLY` from one pair becomes the input to the
next. The final result is left in `REPLY`. Returns the status of the last
`str_cut`; a bad (empty) separator stops the sequence and returns 1.

```bash
. ./src/bashlib/str.sh >/dev/null
str_cuts 'a:b;c:d' ':' 1 ';' -1; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_cuts 'a:b;c:d' ':' 1 ';' -1; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=0 REPLY=c
```

### `awk_cut STRING SEPARATOR COUNT`

Same field indexing as `str_cut`, but run by `awk` with a literal separator.
Useful for long inputs. `SEPARATOR` should be non-empty. Writes the field to
`REPLY`; returns 0 when extraction completes, including when `COUNT` is outside
the available field range (`REPLY` is then empty).

```bash
. ./src/bashlib/str.sh >/dev/null
awk_cut 'aXbXc' 'X' 1; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
awk_cut 'aXbXc' 'X' 9; printf 'rc=%s REPLY=[%s]\n' "$?" "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ awk_cut 'aXbXc' 'X' 1; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=0 REPLY=b
$ awk_cut 'aXbXc' 'X' 9; printf 'rc=%s REPLY=[%s]\n' "$?" "$REPLY"
rc=0 REPLY=[]
```

### `awk_cut_regex STRING REGEX COUNT`

Like `awk_cut`, but `REGEX` is an `awk` extended regular expression (split on
each match), not a literal. Metacharacters are active. Writes the selected field
to `REPLY`; returns 0 when extraction completes, including when `COUNT` is out
of range (`REPLY` is then empty).

```bash
. ./src/bashlib/str.sh >/dev/null
awk_cut_regex 'a1b22c' '[0-9]+' 1; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
awk_cut_regex 'a1b22c' '[0-9]+' 9; printf 'rc=%s REPLY=[%s]\n' "$?" "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ awk_cut_regex 'a1b22c' '[0-9]+' 1; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=0 REPLY=b
$ awk_cut_regex 'a1b22c' '[0-9]+' 9; printf 'rc=%s REPLY=[%s]\n' "$?" "$REPLY"
rc=0 REPLY=[]
```

### `str_index_of HAYSTACK NEEDLE [COUNT]`

Finds the `COUNT`-th (integer, default 1) occurrence of the non-empty literal
`NEEDLE`. Writes the 0-based character index of its start to `REPLY`, or `-1`
when it is not found. Returns 0 when found and 1 when not found, for both short
and long inputs. An empty `NEEDLE` returns 1 with `REPLY=-1`. The third
transcript command shows the long-input case.

```bash
. ./src/bashlib/str.sh >/dev/null
str_index_of 'xgeg中文2233svsg23中文2233' '中文' 2; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
str_index_of 'abc' 'zz'; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
str_index_of "$(printf 'a%.0s' {1..4000})bc" 'zz'; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_index_of 'xgeg中文2233svsg23中文2233' '中文' 2; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=0 REPLY=16
$ str_index_of 'abc' 'zz'; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=1 REPLY=-1
$ str_index_of "$(printf 'a%.0s' {1..4000})bc" 'zz'; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=1 REPLY=-1
```

### `awk_str_index_of HAYSTACK NEEDLE [COUNT]`

`awk` implementation of the same search. Writes the 0-based character index of
the `COUNT`-th occurrence to `REPLY`, or `-1` if `NEEDLE` is empty or not found.
Returns 0 when found and 1 when `NEEDLE` is empty or not found. This matches
`str_index_of`.

```bash
. ./src/bashlib/str.sh >/dev/null
awk_str_index_of 'xgeg中文2233svsg23中文2233' '中文' 2; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
awk_str_index_of 'abc' 'zz'; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ awk_str_index_of 'xgeg中文2233svsg23中文2233' '中文' 2; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=0 REPLY=16
$ awk_str_index_of 'abc' 'zz'; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=1 REPLY=-1
```

### `str_bytes STRING`

Writes the number of bytes in `STRING` to `REPLY`; returns 0. It uses a
function-local `LC_ALL=C`, so UTF-8 characters count as their byte lengths
regardless of the caller's locale. This does not change the caller's locale.

```bash
. ./src/bashlib/str.sh >/dev/null
str_bytes 'ee中中😊😊'; printf 'bytes=%s\n' "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_bytes 'ee中中😊😊'; printf 'bytes=%s\n' "$REPLY"
bytes=16
```

### `str_escape_keep_nl STRING`

Escapes `STRING` for display or storage. Backslashes become `\\`; `\b`, `\f`,
`\r`, and `\t` use those two-character escapes; C0, DEL, and C1 controls become
`\uXXXX`. Real newlines, printable UTF-8, `"`, and `}` are left as they are.
This is a JSON-style value escape, not a complete JSON string encoder: it does
not add outer quotes or escape `"`. Writes the result to `REPLY`; returns 0.
It takes one argument and has no output-variable parameter.

```bash
. ./src/bashlib/str.sh >/dev/null
str_escape_keep_nl $'a\tb\nc\x01'
printf '%q\n' "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_escape_keep_nl $'a\tb\nc\x01'
$ printf '%q\n' "$REPLY"
$'a\\tb\nc\\u0001'
```

### `str_escape_key STRING`

Same escaping as `str_escape_keep_nl`, plus `}` becomes `\}` so braces remain
unambiguous when the text is used as a dictionary key. Writes the result to
`REPLY`; returns 0. It takes one argument and has no output-variable parameter.

```bash
. ./src/bashlib/str.sh >/dev/null
str_escape_key 'a}b'
printf '%s\n' "$REPLY"
str_escape_key 'a\}b'
printf '%s\n' "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_escape_key 'a}b'
$ printf '%s\n' "$REPLY"
a\}b
$ str_escape_key 'a\}b'
$ printf '%s\n' "$REPLY"
a\\\}b
```

### `str_unescape STRING`

Decodes the escapes produced by the two escape helpers: `\\`, `\}`, `\n`, `\b`,
`\f`, `\r`, `\t`, and `\uXXXX` (four hexadecimal digits). Unknown backslash
sequences and incomplete `\u` sequences are kept literally. Writes the result to
`REPLY`; returns 0. It takes one argument and has no output-variable parameter.
On Windows Bash, characters outside the BMP (for example many emoji) may not
round-trip; BMP text is fine.

```bash
. ./src/bashlib/str.sh >/dev/null
str_unescape 'A\\B\}C\nD\u4e2d\q'
printf '%q\n' "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_unescape 'A\\B\}C\nD\u4e2d\q'
$ printf '%q\n' "$REPLY"
$'A\\B}C\nD中\\q'
```

### `str_display_width STRING`

Writes the terminal cell width of `STRING` to `REPLY`; returns 0. Printable ASCII
characters count 1; CJK/fullwidth characters and the supported emoji ranges
count 2; raw C0/DEL/C1 controls and newlines count 0. The input is normally a
value that already went through `str_escape_keep_nl`, so an escaped control such
as `\u0001` is six printable ASCII characters and counts 6. For a multiline
value, take the last line first (for example `${s##*$'\n'}`) before measuring.
It writes only `REPLY` and has no output-variable parameter.

```bash
. ./src/bashlib/str.sh >/dev/null
str_display_width 'abc'; printf 'abc -> %s\n' "$REPLY"
str_display_width '中文'; printf '中文 -> %s\n' "$REPLY"
str_display_width '😊'; printf '😊 -> %s\n' "$REPLY"
str_display_width 'a中b'; printf 'a中b -> %s\n' "$REPLY"
str_display_width '\u0001'; printf '\\u0001 -> %s\n' "$REPLY"
str_display_width $'a\x01b'; printf 'raw control -> %s\n' "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_display_width 'abc'; printf 'abc -> %s\n' "$REPLY"
abc -> 3
$ str_display_width '中文'; printf '中文 -> %s\n' "$REPLY"
中文 -> 4
$ str_display_width '😊'; printf '😊 -> %s\n' "$REPLY"
😊 -> 2
$ str_display_width 'a中b'; printf 'a中b -> %s\n' "$REPLY"
a中b -> 4
$ str_display_width '\u0001'; printf '\\u0001 -> %s\n' "$REPLY"
\u0001 -> 6
$ str_display_width $'a\x01b'; printf 'raw control -> %s\n' "$REPLY"
raw control -> 2
```

### `str_grep_first_line MULTILINE REGEX [GROUP]`

Scans the lines of `MULTILINE` and stops at the first line matching the extended
regular expression `REGEX`. Writes capture group `GROUP` (default 0) from that
match to `REPLY`. Group 0 is the matched substring, not the whole line. Returns
0 on a match and 1 when no line matches.

```bash
. ./src/bashlib/str.sh >/dev/null
text=$'foo 1\nbar 22\nfoo 3'
str_grep_first_line "$text" '^foo ([0-9]+)$' 1; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
str_grep_first_line "$text" 'bar [0-9]+' 0; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
str_grep_first_line "$text" 'zzz'; printf 'rc=%s REPLY=[%s]\n' "$?" "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ text=$'foo 1\nbar 22\nfoo 3'
$ str_grep_first_line "$text" '^foo ([0-9]+)$' 1; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=0 REPLY=1
$ str_grep_first_line "$text" 'bar [0-9]+' 0; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=0 REPLY=bar 22
$ str_grep_first_line "$text" 'zzz'; printf 'rc=%s REPLY=[%s]\n' "$?" "$REPLY"
rc=1 REPLY=[]
```

### `str_trim VAR_NAME [VAR_NAME ...]`

Trims leading and trailing ASCII whitespace (space, tab, CR and LF) from one
or more named variables in place. The arguments are variable names. It does not
set `REPLY`, and returns 0 on success.

```bash
. ./src/bashlib/str.sh >/dev/null
a=$'  hello  '
b=$'\t world \r\n'
str_trim a b
printf '<%s> <%s>\n' "$a" "$b"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ a=$'  hello  '
$ b=$'\t world \r\n'
$ str_trim a b
$ printf '<%s> <%s>\n' "$a" "$b"
<hello> <world>
```

### `str_ltrim VAR_NAME [VAR_NAME ...]`

Trims leading ASCII whitespace (space, tab, CR and LF) from one or more named
variables in place.

```bash
. ./src/bashlib/str.sh >/dev/null
a='  hello  '
str_ltrim a
printf '<%s>\n' "$a"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ a='  hello  '
$ str_ltrim a
$ printf '<%s>\n' "$a"
<hello  >
```

### `str_rtrim VAR_NAME [VAR_NAME ...]`

Trims trailing ASCII whitespace (space, tab, CR and LF) from one or more named
variables in place.

```bash
. ./src/bashlib/str.sh >/dev/null
a='  hello  '
str_rtrim a
printf '<%s>\n' "$a"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ a='  hello  '
$ str_rtrim a
$ printf '<%s>\n' "$a"
<  hello>
```

## Arrays (`array.sh`)

Array helpers that accept an array name operate on the caller's variable; pass
the name, not `"${array[@]}"`. Indexed arrays are used unless the entry says
otherwise. Deletion helpers unset elements without reindexing, so holes remain.
None of these helpers print their result; the examples print before and after
contents (or the `REPLY` value) explicitly. The in-place helpers do not set
`REPLY`.

### `array_sort ARRAY_NAME`

Sorts the indexed array in place in ascending C-locale byte order; returns 0 and
sets no `REPLY`. This is string order, not numeric order: `'10'` sorts before
`'2'`. Bash comparisons are used for small arrays and an external sort with the
same order may be used for large arrays. Use a numeric sort externally if you
need numeric order.

```bash
. ./src/bashlib/array.sh >/dev/null
items=('10' '9' '2' '1')
printf 'before: %s\n' "${items[*]}"
array_sort items
printf 'after: %s\n' "${items[*]}"
```

```console
$ . ./src/bashlib/array.sh >/dev/null
$ items=('10' '9' '2' '1')
$ printf 'before: %s\n' "${items[*]}"
before: 10 9 2 1
$ array_sort items
$ printf 'after: %s\n' "${items[*]}"
after: 1 10 2 9
```

### `array_sorted_insert ARRAY_NAME VALUE [RULE]`

Inserts `VALUE` into an already sorted indexed array, preserving the sort order.
Mutates the array and sets no `REPLY`. Returns 0, or 1 after printing
`Unsupported rule: ...` for an unknown rule. Supported rules:

```text
>      ascending, C-locale string order (default)
<      descending, C-locale string order
-gt    ascending numeric order
-lt    descending numeric order
```

The array must already be sorted by the same rule. String rules use the C
locale; numeric rules use Bash integer arithmetic and do not handle floating
point values.

```bash
. ./src/bashlib/array.sh >/dev/null
items=(1 2 4 5)
printf 'before: %s\n' "${items[*]}"
array_sorted_insert items 3 '-gt'
printf 'after: %s\n' "${items[*]}"
array_sorted_insert items 3 'bad' 2>/dev/null; printf 'bad rule rc=%s\n' "$?"
```

```console
$ . ./src/bashlib/array.sh >/dev/null
$ items=(1 2 4 5)
$ printf 'before: %s\n' "${items[*]}"
before: 1 2 4 5
$ array_sorted_insert items 3 '-gt'
$ printf 'after: %s\n' "${items[*]}"
after: 1 2 3 4 5
$ array_sorted_insert items 3 'bad' 2>/dev/null; printf 'bad rule rc=%s\n' "$?"
bad rule rc=1
```

### `array_delete_first_e ARRAY_NAME VALUE`

Removes the first element whose value equals `VALUE` from an indexed array and
returns 0. Remaining elements keep their original indices, so the array can have
holes. A missing `VALUE` is a no-op and still returns 0 (idempotent deletion).
Do not use this on an associative array: its key order is undefined, so "first"
is not meaningful. Sets no `REPLY`.

```bash
. ./src/bashlib/array.sh >/dev/null
items=(1 2 'a 3' 4 5 'a 3' 6)
printf 'before: %s\n' "${items[*]}"
array_delete_first_e items 'a 3'; printf 'rc=%s\n' "$?"
printf 'after: %s\n' "${items[*]}"
printf 'indices: %s\n' "${!items[*]}"
array_delete_first_e items 'missing'; printf 'miss rc=%s\n' "$?"
```

```console
$ . ./src/bashlib/array.sh >/dev/null
$ items=(1 2 'a 3' 4 5 'a 3' 6)
$ printf 'before: %s\n' "${items[*]}"
before: 1 2 a 3 4 5 a 3 6
$ array_delete_first_e items 'a 3'; printf 'rc=%s\n' "$?"
rc=0
$ printf 'after: %s\n' "${items[*]}"
after: 1 2 4 5 a 3 6
$ printf 'indices: %s\n' "${!items[*]}"
indices: 0 1 3 4 5 6
$ array_delete_first_e items 'missing'; printf 'miss rc=%s\n' "$?"
miss rc=0
```

### `array_delete_e ARRAY_NAME VALUE`

Removes every element whose value equals `VALUE` from an indexed or associative
array. Holes remain in indexed arrays; keys are not renumbered. Sets no `REPLY`.

The return status is always 0; deletion is idempotent whether or not any element
matched. Check the resulting array if you need to know whether anything was
removed.

```bash
. ./src/bashlib/array.sh >/dev/null
items=(1 2 'a 3' 4 5 'a 3' 6)
printf 'before: %s\n' "${items[*]}"
array_delete_e items 'a 3'; printf 'rc=%s\n' "$?"
printf 'after: %s\n' "${items[*]}"
printf 'indices: %s\n' "${!items[*]}"
items=(); array_delete_e items x; printf 'empty rc=%s\n' "$?"
```

```console
$ . ./src/bashlib/array.sh >/dev/null
$ items=(1 2 'a 3' 4 5 'a 3' 6)
$ printf 'before: %s\n' "${items[*]}"
before: 1 2 a 3 4 5 a 3 6
$ array_delete_e items 'a 3'; printf 'rc=%s\n' "$?"
rc=0
$ printf 'after: %s\n' "${items[*]}"
after: 1 2 4 5 6
$ printf 'indices: %s\n' "${!items[*]}"
indices: 0 1 3 4 6
$ items=(); array_delete_e items x; printf 'empty rc=%s\n' "$?"
empty rc=0
```

### `array_index VALUE ITEM ...`

Searches the value list for the first item exactly equal to `VALUE`. Writes its
0-based position to `REPLY`, or `-1` when not found; returns 0 in both cases.
`VALUE` is the search value and the remaining arguments are the candidates, so
pass an array with `"${items[@]}"`; this helper does not take an array name.
Duplicate matches return the first position.

```bash
. ./src/bashlib/array.sh >/dev/null
items=(red green blue)
array_index green "${items[@]}"; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
array_index black "${items[@]}"; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
```

```console
$ . ./src/bashlib/array.sh >/dev/null
$ items=(red green blue)
$ array_index green "${items[@]}"; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=0 REPLY=1
$ array_index black "${items[@]}"; printf 'rc=%s REPLY=%s\n' "$?" "$REPLY"
rc=0 REPLY=-1
```

### `array_join ARRAY_NAME SEPARATOR`

Writes all array values joined by the literal `SEPARATOR` to `REPLY`; returns 0.
An empty array gives an empty `REPLY`. `SEPARATOR` may contain `%`, backslashes,
or multiple characters; those are handled as data. Echoing an associative
array's values follows Bash's unspecified key iteration order, so do not rely on
the order for associative arrays.

```bash
. ./src/bashlib/array.sh >/dev/null
items=('a 2 c  ' '1 2 3 ' degeg '中文')
printf 'input: '; printf '[%s]' "${items[@]}"; printf '\n'
array_join items '|'
printf 'joined: [%s]\n' "$REPLY"
items=(x y)
array_join items '%s'
printf 'joined: [%s]\n' "$REPLY"
```

```console
$ . ./src/bashlib/array.sh >/dev/null
$ items=('a 2 c  ' '1 2 3 ' degeg '中文')
$ printf 'input: '; printf '[%s]' "${items[@]}"; printf '\n'
input: [a 2 c  ][1 2 3 ][degeg][中文]
$ array_join items '|'
$ printf 'joined: [%s]\n' "$REPLY"
joined: [a 2 c  |1 2 3 |degeg|中文]
$ items=(x y)
$ array_join items '%s'
$ printf 'joined: [%s]\n' "$REPLY"
joined: [x%sy]
```

### `array_to_kv_q_str ARRAY_NAME`

Writes a space-separated series of `[key]=value` fragments to `REPLY`; returns 0.
Each key and value is shell-quoted with Bash's `@Q`; the helper does not include
the target array name. An empty array gives an empty `REPLY`. Indexed keys are
normally in numeric order; the order for associative arrays is unspecified. The
exact shell quoting can vary between Bash versions.

```bash
. ./src/bashlib/array.sh >/dev/null
items=([2]='hello world' [0]='x')
printf 'input indices: %s\n' "${!items[*]}"
array_to_kv_q_str items
printf 'REPLY: %s\n' "$REPLY"
```

```console
$ . ./src/bashlib/array.sh >/dev/null
$ items=([2]='hello world' [0]='x')
$ printf 'input indices: %s\n' "${!items[*]}"
input indices: 0 2
$ array_to_kv_q_str items
$ printf 'REPLY: %s\n' "$REPLY"
REPLY: ['0']='x' ['2']='hello world'
```

## Variables (`var.sh`)

These are low-level helpers; use `local -n` for ordinary aliases.

### `var_bitmap_unpack BITMAP VAR:BIT [VAR:BIT ...]`

For each `VAR:BIT` argument, assigns `VAR` the value of bit `BIT` of `BITMAP`
(`0` or `1`). `BITMAP` is an integer usable by Bash arithmetic; `BIT` is a
non-negative bit position. Writes the named variables, not `REPLY`, and returns
0. Variables are created or assigned in the caller's scope under Bash's dynamic
scoping, so declare them local in the caller when you want them local.

```bash
. ./src/bashlib/var.sh >/dev/null
bitmap=$((2#1011010))
unset a b c d
printf 'before: a=%s b=%s c=%s d=%s\n' "${a-}" "${b-}" "${c-}" "${d-}"
var_bitmap_unpack "$bitmap" a:0 b:1 c:4 d:7
printf 'after: a=%s b=%s c=%s d=%s\n' "$a" "$b" "$c" "$d"
```

```console
$ . ./src/bashlib/var.sh >/dev/null
$ bitmap=$((2#1011010))
$ unset a b c d
$ printf 'before: a=%s b=%s c=%s d=%s\n' "${a-}" "${b-}" "${c-}" "${d-}"
before: a= b= c= d=
$ var_bitmap_unpack "$bitmap" a:0 b:1 c:4 d:7
$ printf 'after: a=%s b=%s c=%s d=%s\n' "$a" "$b" "$c" "$d"
after: a=0 b=1 c=1 d=0
```

### `var_is_associative_array VAR_NAME`

Returns 0 when the named variable is an associative array and 1 for an indexed
array, scalar, or unset variable. It takes the variable name, not its value, and
sets no `REPLY`.

```bash
. ./src/bashlib/var.sh >/dev/null
declare -A map=([k]=v)
var_is_associative_array map; printf 'assoc rc=%s\n' "$?"
items=(a b)
var_is_associative_array items; printf 'indexed rc=%s\n' "$?"
```

```console
$ . ./src/bashlib/var.sh >/dev/null
$ declare -A map=([k]=v)
$ var_is_associative_array map; printf 'assoc rc=%s\n' "$?"
assoc rc=0
$ items=(a b)
$ var_is_associative_array items; printf 'indexed rc=%s\n' "$?"
indexed rc=1
```

## Floating point (`float.sh`)

### `float_compare A B`

Compares numeric strings `A` and `B` with `awk`, using a function-local
`LC_ALL=C` so the decimal point is locale-independent. It sets no `REPLY`; the
result is only the return status. The status means "A is greater", "equal", or
"A is less"; it does not use the usual 0-means-success/equality convention, so
save it before branching. The inputs are not validated; values that are not both
numeric strings follow `awk`'s string comparison rules, not numeric conversion.
This is a small helper, not a high-precision math library; check precision
requirements before using it for financial or scientific calculations.

```bash
. ./src/bashlib/float.sh >/dev/null
for pair in '2.5 1.5' '1.5 1.5' '1.5 2.5'; do
    set -- $pair
    float_compare "$1" "$2"
    status=$?
    if (( status == 0 )); then
        printf '%s vs %s: A > B (rc=%s)\n' "$1" "$2" "$status"
    elif (( status == 1 )); then
        printf '%s vs %s: A = B (rc=%s)\n' "$1" "$2" "$status"
    else
        printf '%s vs %s: A < B (rc=%s)\n' "$1" "$2" "$status"
    fi
done
```

```console
$ . ./src/bashlib/float.sh >/dev/null
$ for pair in '2.5 1.5' '1.5 1.5' '1.5 2.5'; do
>     set -- $pair
>     float_compare "$1" "$2"
>     status=$?
>     if (( status == 0 )); then
>         printf '%s vs %s: A > B (rc=%s)\n' "$1" "$2" "$status"
>     elif (( status == 1 )); then
>         printf '%s vs %s: A = B (rc=%s)\n' "$1" "$2" "$status"
>     else
>         printf '%s vs %s: A < B (rc=%s)\n' "$1" "$2" "$status"
>     fi
> done
2.5 vs 1.5: A > B (rc=0)
1.5 vs 1.5: A = B (rc=1)
1.5 vs 2.5: A < B (rc=2)
```

## Importing

The files guard against being loaded twice. Source them once per shell; do not
source half a module and ignore an error. `grammar.sh` checks basic Bash
features and may adjust locale settings in a controlled way; see
[Locale requirements](locale.md).
