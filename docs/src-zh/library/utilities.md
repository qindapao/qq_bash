# 字符串、数组、变量和浮点辅助函数

这些模块是小型的辅助函数，而不是完整框架。通用调用约定见 [Bash 库](README.md)：传递值的辅助函数写入 `REPLY`，数组辅助函数读取并修改调用方命名的变量，而退出状态与值相互独立。请直接调用这些辅助函数，不要用 `$(...)` 捕获它们；命令替换会在子 shell 中运行它们，从而丢失 `REPLY` 和变量修改。

每个示例包含两个代码块：一个可运行的 `bash` 代码块，以及同一组命令及其实际输出的 `console` 记录。以 `$` 开头的记录行是命令；以 `>` 开头的行续接上一条命令。通过 `REPLY` 或数组返回结果的辅助函数本身不打印任何内容，因此每个示例都会在调用后使用 `printf` 或 `declare -p` 来显示结果。模块加载行将语法表重定向到 `/dev/null`；如果没有这个重定向，加载时会打印该表。

示例假定当前目录为仓库根目录。结果出现在记录中，而不是代码注释里。在空白或控制字符有影响时，记录中使用 `printf '%q'`。这些记录是在 Bash 5.3.9 和 UTF-8 locale 下捕获的；在其他系统上，`%q` 的引用方式和已安装的 UTF-8 locale 名称可能不同。

字符串辅助函数需要 UTF-8 的 `LC_CTYPE` 才能按字符计算长度和切片；参见 [Locale 要求](locale.md)。`str_bytes` 和 ASCII 数组排序有意使用函数局部的 `LC_ALL=C`，且不改变调用方的 locale。

## 字符串（`str.sh`）

### `str_repeat STRING COUNT`

将 `STRING` 重复 `COUNT` 次。`STRING` 可以是任意字符串；`COUNT` 是非负整数。将结果写入 `REPLY`；返回 0。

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

将 `A` 和 `B` 的最长公共前缀写入 `REPLY`；返回 0。比较基于字符，受 UTF-8 locale 影响。没有公共前缀时，`REPLY` 为空。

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

将 `A` 和 `B` 的最长公共后缀写入 `REPLY`；返回 0。没有公共后缀时，`REPLY` 为空。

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

统计 `NEEDLE` 在 `HAYSTACK` 中不重叠的字面量出现次数。将计数写入 `REPLY`；返回 0。如果任一参数为空，则向 `REPLY` 写入 `-1`，向 stderr 打印一条消息，并返回 1。`NEEDLE` 是文本，而不是扩展正则表达式。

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

### `str_is_decimal_positive_int VALUE` 和 `str_is_decimal_int VALUE`

这些谓词不设置 `REPLY`。当 `VALUE` 有效时返回 0，否则返回 1。结果只显示打印出的状态。

- `str_is_decimal_positive_int` 接受 `0` 或不带前导零的 ASCII 十进制数。它拒绝符号、空白、空输入和非 ASCII 数字。
- `str_is_decimal_int` 接受 `0` 或可带负号且不带前导零的 ASCII 十进制数。它拒绝 `-0`、前导 `+`、空白、空输入和非 ASCII 数字。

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

用拆分出的字段填充由 `OUT_ARRAY` 命名的索引数组；该数组会先被清空。不写入 `REPLY`，并返回 0。`OUT_ARRAY` 是变量名，而不是数组值，并且不能是 `ret_arr`（此辅助函数使用的局部名称）。下面的示例会替换一个包含旧值的数组，因此可以看到操作前后的内容。

分隔符 `SEPARATOR` 非空时按字面量匹配。开头的空字段和中间的空字段会保留；结尾分隔符产生的末尾空字段会被省略（Bash `read -a` 的语义）。分隔符 `SEPARATOR` 为空时，在 UTF-8 locale 下会按 Unicode 码点拆分，而不是按字节或字素簇拆分；在 C/POSIX locale 下按字节拆分。因此组合附加符号和 ZWJ 序列可能变成多个元素，某些 4 字节 emoji 在某些 Bash 构建上也可能会以不同方式拆分。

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

使用非空且按字面量匹配的 `SEPARATOR` 从 `STRING` 中提取一个字段。`COUNT` 为非负时从 0 开始；`-1` 是最后一个字段，`-2` 是倒数第二个，依此类推。不含分隔符的字符串只有一个字段：计数 0 和 -1 返回整个字符串，其他计数返回空字符串。可用范围之外的字段为空。

将字段写入 `REPLY`。找到或未找到字段都返回 0；未找到时 `REPLY` 为空。`SEPARATOR` 为空是错误：打印消息、清空 `REPLY` 并返回 1。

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

反复应用 `str_cut`：上一对参数得到的 `REPLY` 会成为下一对参数的输入。最终结果留在 `REPLY` 中。返回最后一次 `str_cut` 的状态；遇到无效（空）分隔符会停止序列并返回 1。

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

字段索引方式与 `str_cut` 相同，但由 `awk` 使用字面量分隔符执行。适合处理较长的输入。`SEPARATOR` 应当非空。将字段写入 `REPLY`；提取完成时返回 0，包括 `COUNT` 超出可用字段范围的情况（此时 `REPLY` 为空）。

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

与 `awk_cut` 类似，但 `REGEX` 是 `awk` 的扩展正则表达式（在每个匹配处拆分），而不是字面量。元字符会生效。将选中的字段写入 `REPLY`；提取完成时返回 0，包括 `COUNT` 超出范围的情况（此时 `REPLY` 为空）。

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

查找非空字面量 `NEEDLE` 第 `COUNT` 次（整数，默认为 1）出现的位置。将其起始位置的、从 0 开始的字符索引写入 `REPLY`，未找到时写入 `-1`。找到时返回 0，未找到时返回 1；无论输入长短都保持这一约定。`NEEDLE` 为空时返回 1 且 `REPLY=-1`。第三条控制台记录的命令演示了长输入的情况。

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

`awk` 实现的同类搜索。将第 `COUNT` 次出现位置的、从 0 开始的字符索引写入 `REPLY`；如果 `NEEDLE` 为空或未找到，则写入 `-1`。找到时返回 0，`NEEDLE` 为空或未找到时返回 1。行为与 `str_index_of` 一致。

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

将 `STRING` 的字节数写入 `REPLY`；返回 0。它使用函数局部的 `LC_ALL=C`，因此无论调用方的 locale 如何，UTF-8 字符都按其字节长度计数。这不会改变调用方的 locale。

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

为显示或存储而转义 `STRING`。反斜杠变为 `\\`；`\b`、`\f`、`\r` 和 `\t` 使用这些双字符转义；C0、DEL 和 C1 控制字符变为 `\uXXXX`。真实的换行符、可打印的 UTF-8 字符、`"` 和 `}` 保持原样。这是 JSON 风格的值转义，而不是完整的 JSON 字符串编码器：它不会添加外层引号，也不会转义 `"`。将结果写入 `REPLY`；返回 0。它接受一个参数，没有输出变量参数。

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

转义规则与 `str_escape_keep_nl` 相同，另外 `}` 会变为 `\}`，这样当文本用作字典键时，花括号不会产生歧义。将结果写入 `REPLY`；返回 0。它接受一个参数，没有输出变量参数。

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

解码两个转义辅助函数产生的转义序列：`\\`、`\}`、`\n`、`\b`、`\f`、`\r`、`\t` 和 `\uXXXX`（四位十六进制数字）。未知的反斜杠序列和不完整的 `\u` 序列会按字面保留。将结果写入 `REPLY`；返回 0。它接受一个参数，没有输出变量参数。在 Windows Bash 上，BMP 之外的字符（例如许多 emoji）可能无法往返转换；BMP 内的文本则没有问题。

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

将 `STRING` 的终端单元格宽度写入 `REPLY`；返回 0。可打印 ASCII 字符计为 1；CJK/全角字符以及受支持的 emoji 范围计为 2；原始 C0/DEL/C1 控制字符和换行符计为 0。输入通常是已经过 `str_escape_keep_nl` 处理的值，因此像 `\u0001` 这样的已转义控制字符是六个可打印 ASCII 字符，计为 6。对于多行值，请先取最后一行（例如 `${s##*$'\n'}`），再进行测量。它只写入 `REPLY`，没有输出变量参数。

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

逐行扫描 `MULTILINE`，并在遇到第一条匹配扩展正则表达式 `REGEX` 的行时停止。将那次匹配中的捕获组 `GROUP`（默认为 0）写入 `REPLY`。组 0 是匹配到的子串，而不是整行。匹配时返回 0，没有任何行匹配时返回 1。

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

原地去掉一个或多个变量的首尾 ASCII 空白（空格、TAB、CR、LF）。参数是变量名；不设置 `REPLY`，成功返回 0。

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

原地去掉一个或多个变量开头的 ASCII 空白；只处理空格、TAB、CR、LF。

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

原地去掉一个或多个变量结尾的 ASCII 空白；只处理空格、TAB、CR、LF。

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

## 数组（`array.sh`）

接受数组名的数组辅助函数会直接操作调用方的变量；请传入名称，而不是 `"${array[@]}"`。除非对应条目另有说明，否则使用的是索引数组。删除辅助函数会 unset 元素而不重新编号，因此会留下空洞。这些辅助函数都不会打印结果；示例会显式打印操作前后的内容（或 `REPLY` 的值）。原地操作的辅助函数不会设置 `REPLY`。

### `array_sort ARRAY_NAME`

按 C locale 的字节序升序原地排序索引数组；返回 0，不设置 `REPLY`。这是字符串顺序，而不是数值顺序：`'10'` 会排在 `'2'` 前面。小型数组使用 Bash 比较，大型数组则可能使用保持相同顺序的外部排序。如果需要数值顺序，请在外部使用数值排序。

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

将 `VALUE` 插入已经排序的索引数组，并保持排序顺序。它会修改数组，不设置 `REPLY`。返回 0；遇到未知规则时打印 `Unsupported rule: ...` 并返回 1。支持的规则：

```text
>      ascending, C-locale string order (default)
<      descending, C-locale string order
-gt    ascending numeric order
-lt    descending numeric order
```

数组必须已经按同一规则排好序。字符串规则使用 C locale；数值规则使用 Bash 整数算术，不处理浮点值。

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

从索引数组中移除第一个值等于 `VALUE` 的元素并返回 0。其余元素保留原索引，因此数组中可能出现空洞。没有找到 `VALUE` 时什么也不做，也返回 0（幂等删除）。不要对关联数组使用它：其键的顺序未定义，因此“第一个”没有意义。不设置 `REPLY`。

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

从索引数组或关联数组中移除所有值等于 `VALUE` 的元素。索引数组中的空洞会保留；键不会重新编号。不设置 `REPLY`。

返回状态始终为 0；是否找到过匹配项都不影响这个状态，删除是幂等的。如果需要知道是否实际移除了元素，请检查结果数组。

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

在值列表中搜索第一个与 `VALUE` 完全相等的项。将其从 0 开始的位置写入 `REPLY`，未找到时写入 `-1`；两种情况都返回 0。`VALUE` 是要搜索的值，其余参数是候选值，因此请用 `"${items[@]}"` 传入数组；这个辅助函数不接受数组名。有重复匹配时返回第一个位置。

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

将所有数组值用字面量 `SEPARATOR` 连接后写入 `REPLY`；返回 0。空数组会得到空的 `REPLY`。`SEPARATOR` 可以包含 `%`、反斜杠或多个字符；这些都会作为数据处理。输出关联数组的值时，遵循 Bash 未指定的键迭代顺序，因此不要依赖关联数组的顺序。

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

将一系列以空格分隔的 `[key]=value` 片段写入 `REPLY`；返回 0。每个键和值都用 Bash 的 `@Q` 进行 shell 引号转义；该辅助函数不包含目标数组名。空数组会得到空的 `REPLY`。索引键通常按数值顺序排列；关联数组的顺序未指定。具体的 shell 引号写法可能因 Bash 版本而异。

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

## 变量（`var.sh`）

这些是底层辅助函数；普通别名请使用 `local -n`。

### `var_bitmap_unpack BITMAP VAR:BIT [VAR:BIT ...]`

对于每个 `VAR:BIT` 参数，将 `BITMAP` 的第 `BIT` 位（`0` 或 `1`）赋值给 `VAR`。`BITMAP` 是可供 Bash 算术使用的整数；`BIT` 是非负的位位置。写入具名变量，而不是 `REPLY`，并返回 0。按照 Bash 的动态作用域规则，变量会在调用方作用域中创建或赋值，因此如果希望它们是局部变量，请在调用方声明为局部变量。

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

当具名变量是关联数组时返回 0；对于索引数组、标量或未设置的变量返回 1。它接受变量名，而不是变量的值，并且不设置 `REPLY`。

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

## 浮点（`float.sh`）

### `float_compare A B`

使用 `awk` 比较数值字符串 `A` 和 `B`，并采用函数局部的 `LC_ALL=C`，因此小数点不受 locale 影响。它不设置 `REPLY`；结果只通过返回状态表示。该状态表示“A 大于 B”、“A 等于 B”或“A 小于 B”；它不使用通常的“0 表示成功/相等”约定，因此请在分支前保存它。输入不会经过验证；如果两个值不都是数值字符串，会遵循 `awk` 的字符串比较规则，而不是数值转换。这是一个小型辅助函数，而不是高精度数学库；用于金融或科学计算前，请检查精度要求。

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

## 导入

这些文件会防止被加载两次。每个 shell 只 source 一次；不要只 source 模块的一半并忽略错误。`grammar.sh` 会检查基本 Bash 特性，并可能以受控方式调整 locale 设置；参见 [Locale 要求](locale.md)。
