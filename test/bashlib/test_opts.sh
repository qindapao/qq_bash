#!/usr/bin/env bash
# opts_parse / opts_list 行为与边界测试。

. ../../src/bashlib/opts.sh >/dev/null

FAILS=0
SEP=$'\034'

declare -A O=()
declare -a R=() L=()

check () {
    local label=$1 want=$2 got=$3
    if [[ "$want" == "$got" ]] ; then
        printf '  ok   %s\n' "$label"
    else
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: want=<%q> got=<%q>\n' "$label" "$want" "$got"
    fi
}

check_opt () {
    local label=$1 key=$2 want=$3
    if [[ -n "${O[$key]+_}" ]] ; then
        check "$label" "$want" "${O[$key]}"
    else
        check "$label" "$want" '<absent>'
    fi
}

check_arr_item () {
    local label=$1 array_name=$2 index=$3 want=$4
    local -n _ca=$array_name
    if [[ -n "${_ca[$index]+_}" ]] ; then
        check "$label" "$want" "${_ca[$index]}"
    else
        check "$label" "$want" '<absent>'
    fi
}

parse () {
    local _parse_spec=$1
    shift
    O=(); R=()
    if ! opts_parse "$_parse_spec" O R "$@" ; then
        FAILS=$((FAILS + 1))
        printf '  FAIL parse unexpectedly failed: spec=%q args=%q\n' \
            "$_parse_spec" "$*"
        return 1
    fi
}

expect_fail () {
    local label=$1 needle=$2
    shift 2
    local err rc
    err=$("$@" 2>&1 >/dev/null) ; rc=$?
    if ((rc == 0)) ; then
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: expected failure, got success\n' "$label"
    elif [[ -n "$needle" && "$err" != *"$needle"* ]] ; then
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: stderr missing %q; got %q\n' \
            "$label" "$needle" "$err"
    else
        printf '  ok   %s\n' "$label"
    fi
}

# ---------------------------------------------------------------------------
# 定义格式：3 种别名形态 x 3 种后缀，全部合法。
# ---------------------------------------------------------------------------
for spec in 'v|verbose' 'f|file:' 'i|include+' 'q|' 'o|:' 'n|+' \
            '|dry-run' '|timeout:' '|tag+' '|x' ; do
    O=(); R=()
    if opts_parse "$spec" O R ; then
        check "valid spec $spec" 0 0
    else
        check "valid spec $spec" 0 1
    fi
done

# 多个空格、首尾空格：SPEC 只按空格分词。
parse '  v|verbose   f|file:  ' -v --file=x
check_opt 'spaced spec: v' v 1
check_opt 'spaced spec: canonical short' f x
check_opt 'spaced spec: no long key' file '<absent>'

# 空 SPEC 和纯空格 SPEC：不解析选项，全部参数原样进入剩余数组。
parse '' --unknown -x -- tail
check_opt 'empty spec: no options' unknown '<absent>'
check_arr_item 'empty spec: first arg' R 0 '--unknown'
check_arr_item 'empty spec: last arg' R 3 'tail'
check 'empty spec: rest length' 4 "${#R[@]}"

parse '   ' --unknown -x -- tail
check_opt 'spaces-only spec: no options' unknown '<absent>'
check 'spaces-only spec: rest length' 4 "${#R[@]}"

parse '' -- -x
check_arr_item 'empty spec keeps terminator arg: 0' R 0 --
check_arr_item 'empty spec keeps terminator arg: 1' R 1 -x
check 'empty spec keeps terminator arg: length' 2 "${#R[@]}"

# ---------------------------------------------------------------------------
# 名称格式：显式数字、边界名称、非法名称、重复定义。
# ---------------------------------------------------------------------------
parse '|a1_-.9' --a1_-.9
check_opt 'long name with digits and punctuation' 'a1_-.9' 1
parse '|1a' --1a
check_opt 'long name starts with digit' '1a' 1
parse '1|x' -1
check_opt 'short digit name' 1 1
check_opt 'digit short with long alias has no long key' x '<absent>'
parse '|x' --x
check_opt 'single-character long name' x 1

expect_fail 'missing pipe' "must contain '|'" opts_parse 'v' O R
expect_fail 'missing pipe with single suffix' "must contain '|'" opts_parse 'f:' O R
expect_fail 'missing pipe with repeat suffix' "must contain '|'" opts_parse 'f+' O R
expect_fail 'both sides empty' 'option name can not be empty' opts_parse '|' O R
expect_fail 'both sides empty single' 'option name can not be empty' opts_parse '|:' O R
expect_fail 'both sides empty repeat' 'option name can not be empty' opts_parse '|+' O R
expect_fail 'invalid short: two chars' 'invalid short option name' opts_parse 'a1|x' O R
expect_fail 'invalid short: dash' 'invalid short option name' opts_parse '-|x' O R
expect_fail 'invalid short: underscore' 'invalid short option name' opts_parse '_|x' O R
expect_fail 'invalid long: slash' 'invalid long option name' opts_parse '|a/b' O R
expect_fail 'invalid long: leading dash' 'invalid long option name' opts_parse '|-a' O R
expect_fail 'invalid long: at sign' 'invalid long option name' opts_parse '|a@b' O R
expect_fail 'invalid long: colon' 'invalid long option name' opts_parse '|a:b' O R
expect_fail 'invalid long: plus inside' 'invalid long option name' opts_parse '|a+b' O R
expect_fail 'extra pipe' 'invalid long option name' opts_parse 'v|file|extra' O R
expect_fail 'extra pipe in long name' 'invalid long option name' opts_parse 'v||x' O R
expect_fail 'duplicated suffix' 'invalid long option name' opts_parse 'f|file::' O R
expect_fail 'duplicated suffix with plus' 'invalid long option name' opts_parse 'f|file:+' O R
expect_fail 'duplicate short name' 'duplicate short option' opts_parse 'f|file: f|other:' O R
expect_fail 'duplicate long name' 'duplicate long option' opts_parse 'f|file: g|file:' O R
expect_fail 'duplicate pure short name' 'duplicate short option' opts_parse 'q| q|' O R
expect_fail 'duplicate pure long name' 'duplicate long option' opts_parse '|dry-run |dry-run' O R

# TAB/换行不是 SPEC 分隔符，也不允许混入名称。
expect_fail 'tab between definitions' 'invalid long option name' \
    opts_parse $'v|verbose\tf|file:' O R
expect_fail 'tab-only spec' "must contain '|'" opts_parse $'\t' O R
expect_fail 'newline between definitions' 'invalid long option name' \
    opts_parse $'v|verbose\nf|file:' O R
expect_fail 'tab inside long name' 'invalid long option name' \
    opts_parse $'|a\tb' O R

# ---------------------------------------------------------------------------
# 布尔选项。
# ---------------------------------------------------------------------------
parse 'v|verbose' -v
check_opt 'bool short v' v 1
check_opt 'bool short has no long key' verbose '<absent>'

parse 'v|verbose' --verbose
check_opt 'bool long writes short key' v 1
check_opt 'bool long has no long key' verbose '<absent>'

parse 'v|verbose' -v --verbose -v
check_opt 'bool repeated remains 1' v 1
check_opt 'bool repeated long leaves no long key' verbose '<absent>'

expect_fail 'bool long rejects value' 'does not take an argument' \
    opts_parse 'v|verbose' O R --verbose=1
expect_fail 'unknown long' 'unknown option --missing' \
    opts_parse 'v|verbose' O R --missing
expect_fail 'unknown short' 'unknown option -z' opts_parse 'v|verbose' O R -z
expect_fail 'long abbreviation unsupported' 'unknown option --verb' \
    opts_parse 'v|verbose' O R --verb
expect_fail 'invalid long option at parse time' 'invalid long option --a/b' \
    opts_parse 'v|verbose' O R --a/b

# ---------------------------------------------------------------------------
# 短选项粘连：布尔选项可以任意排列，值选项排在最后时消费剩余部分。
# ---------------------------------------------------------------------------
parse 'a|alpha b|beta c|gamma' -abc
check_opt 'cluster abc: a' a 1
check_opt 'cluster abc: alpha has no long key' alpha '<absent>'
check_opt 'cluster abc: b' b 1
check_opt 'cluster abc: beta has no long key' beta '<absent>'
check_opt 'cluster abc: c' c 1
check_opt 'cluster abc: gamma has no long key' gamma '<absent>'

parse 'a|alpha b|beta c|gamma' -bac
check_opt 'cluster bac: c' c 1
check_opt 'cluster bac: gamma has no long key' gamma '<absent>'

# 纯短定义：a|、b|、c| 三个定义用空格分隔；CLI 才会出现 -abc。
parse 'a| b| c|' -abc
check_opt 'pure-short cluster: a' a 1
check_opt 'pure-short cluster: b' b 1
check_opt 'pure-short cluster: c' c 1
check_opt 'pure-short cluster has no long alias' alpha '<absent>'

parse 'v|verbose' -vv
check_opt 'cluster repeated bool' v 1
check_opt 'cluster repeated bool leaves no long key' verbose '<absent>'

parse 'v|verbose q| f|file:' -vqfhello
check_opt 'cluster bool+bool+attached value: v' v 1
check_opt 'cluster bool+bool+attached value: q' q 1
check_opt 'cluster bool+bool+attached value: f' f hello
check_opt 'cluster bool+bool+attached value: no long key' file '<absent>'

parse 'v|verbose q| f|file:' -vqf hello
check_opt 'cluster bool+bool+separate value: f' f hello
check_opt 'cluster bool+bool+separate value: no long key' file '<absent>'

parse 'v|verbose q| f|file:' -vfhello
check_opt 'cluster bool+attached value: v' v 1
check_opt 'cluster bool+attached value: f' f hello
check_opt 'cluster bool+attached value: q absent' q '<absent>'

parse 'v|verbose q| f|file:' -fvq
check_opt 'value option stops clustering: f' f vq
check_opt 'value option stops clustering: v absent' v '<absent>'
check_opt 'value option stops clustering: q absent' q '<absent>'

parse 'v|verbose q| f|file:' -vqf-x
check_opt 'attached value may start with dash' f -x

parse 'v|verbose q| f|file:' -vqf ''
check_opt 'cluster value may be empty: v' v 1
check_opt 'cluster value may be empty: q' q 1
check_opt 'cluster value may be empty: f' f ''
check_opt 'cluster value may be empty: no long key' file '<absent>'

parse 'a| b| c|:' -abc val
check_opt 'cluster ending with pure-short value: a' a 1
check_opt 'cluster ending with pure-short value: b' b 1
check_opt 'cluster ending with pure-short value: c' c val

parse 'a|alpha b|beta c|gamma' -abc tail
check_opt 'cluster followed by operand: a' a 1
check_arr_item 'cluster followed by operand' R 0 tail

parse 'v|verbose i|include+' -vi a -i b
check_opt 'cluster bool+repeat value: v' v 1
check_opt 'cluster bool+repeat value: i' i $'a\034b'
check_opt 'cluster bool+repeat leaves no long key' include '<absent>'

parse 'v|verbose i|include+' -via
check_opt 'cluster bool+repeat attached value: v' v 1
check_opt 'cluster bool+repeat attached value: i' i a
check_opt 'cluster bool+repeat attached leaves no long key' include '<absent>'

parse 'a|alpha b|beta c|gamma' -abc -- -x
check_arr_item 'cluster followed by --' R 0 -x

parse 'a|alpha b|beta c|gamma f|file:' -abcfvalue
check_opt 'three bools + value cluster: a' a 1
check_opt 'three bools + value cluster: b' b 1
check_opt 'three bools + value cluster: c' c 1
check_opt 'three bools + value cluster: f' f value
check_opt 'three bools + value cluster: no long key' file '<absent>'

parse 'a|alpha b|beta f|file:' -ab --file=x
check_opt 'cluster then long option: a' a 1
check_opt 'cluster then long option: b' b 1
check_opt 'cluster then long option: canonical short' f x
check_opt 'cluster then long option: no long key' file '<absent>'

expect_fail 'cluster ends with missing value' 'requires an argument' \
    opts_parse 'v|verbose q| f|file:' O R -vqf
expect_fail 'fallback shorthand needs argument' 'requires an argument' \
    opts_parse 'f|file:' O R -f
expect_fail 'unknown option after bool cluster' 'unknown option -z' \
    opts_parse 'a|alpha b|beta' O R -abz

# ---------------------------------------------------------------------------
# 单值选项：覆盖、别名同步、空值、值形态。
# ---------------------------------------------------------------------------
parse 'f|file:' -f a --file b
check_opt 'single last wins f' f b
check_opt 'single last wins no long key' file '<absent>'

parse 'f|file:' --file=one -f two
check_opt 'single long then short: f' f two
check_opt 'single long then short: no long key' file '<absent>'

parse 'f|file:' -fabc
check_opt 'single attached short value' f abc
parse 'f|file:' -f abc
check_opt 'single separate short value' f abc
parse 'f|file:' --file abc
check_opt 'single separate long value writes short' f abc
parse 'f|file:' --file=abc
check_opt 'single attached long value writes short' f abc
parse 'f|file:' --file=a=b
check_opt 'single value contains equals writes short' f a=b

parse 'f|file:' --file=
check_opt 'single empty long value: f' f ''
check_opt 'single empty long value: no long key' file '<absent>'
parse 'f|file:' -f ''
check_opt 'single empty short value: f' f ''
check_opt 'single empty short value: no long key' file '<absent>'

parse 'f|file:' --file -x
check_opt 'long value starts with dash' f -x
parse 'f|file:' -f -y
check_opt 'short value starts with dash' f -y
parse 'f|file:' --file --
check_opt 'long value is terminator-looking value' f --
check 'long terminator-looking value leaves no rest' 0 "${#R[@]}"
parse 'f|file:' -f --
check_opt 'short value is terminator-looking value' f --

parse 'f|file:' --file='a b'
check_opt 'single value with space' f 'a b'
parse 'f|file:' --file=$'a\nb'
check_opt 'single value with newline' f $'a\nb'
parse 'f|file:' --file='*'
check_opt 'single value with glob' f '*'

weird_value="a'b\"c\\d\$e"
parse 'f|file:' --file="$weird_value"
check_opt 'single value with quotes/backslash/dollar' f "$weird_value"

parse '|tag+' --tag='a b' --tag=$'c\nd'
opts_list L "${O[tag]}"
check 'repeat values with spaces/newlines length' 2 "${#L[@]}"
check_arr_item 'repeat values with spaces/newlines [0]' L 0 'a b'
check_arr_item 'repeat values with spaces/newlines [1]' L 1 $'c\nd'

parse 'f|file:' --file="a${SEP}b"
check_opt 'single value may contain list separator: f' f "a${SEP}b"
check_opt 'single value may contain list separator: no long key' file '<absent>'

# ---------------------------------------------------------------------------
# 重复选项：顺序拼接、覆盖边界、空值、防呆。
# ---------------------------------------------------------------------------
parse 'i|include+' -i a --include b -i c
check_opt 'repeat aliases preserve order: i' i $'a\034b\034c'
check_opt 'repeat aliases preserve order: no long key' include '<absent>'
opts_list L "${O[i]}"
check 'opts_list repeat length' 3 "${#L[@]}"
check_arr_item 'opts_list repeat [0]' L 0 a
check_arr_item 'opts_list repeat [1]' L 1 b
check_arr_item 'opts_list repeat [2]' L 2 c

parse '|tag+' --tag=a --tag=b
check_opt 'pure long repeat' tag $'a\034b'
check_opt 'pure long repeat has no short' t '<absent>'
parse 'n|+' -n a -n b
check_opt 'pure short repeat' n $'a\034b'
opts_list L "${O[n]}"
check 'pure short repeat list length' 2 "${#L[@]}"

parse '|tag+' --tag=
check_opt 'single repeated empty value' tag ''
opts_list L "${O[tag]}"
check 'single empty repeat list length' 1 "${#L[@]}"
check_arr_item 'single empty repeat list element' L 0 ''

parse '|tag+' --tag=a --tag=
check_opt 'trailing empty repeat value' tag $'a\034'
opts_list L "${O[tag]}"
check 'trailing empty list length' 2 "${#L[@]}"
check_arr_item 'trailing empty list [0]' L 0 a
check_arr_item 'trailing empty list [1]' L 1 ''

parse '|tag+' --tag= --tag=a
check_opt 'leading empty repeat value' tag $'\034a'
opts_list L "${O[tag]}"
check 'leading empty list length' 2 "${#L[@]}"
check_arr_item 'leading empty list [0]' L 0 ''
check_arr_item 'leading empty list [1]' L 1 a

parse '|tag+' --tag= --tag=
check_opt 'two empty repeat values' tag $'\034'
opts_list L "${O[tag]}"
check 'two empty values length' 2 "${#L[@]}"
check_arr_item 'two empty values [0]' L 0 ''
check_arr_item 'two empty values [1]' L 1 ''

parse '|tag+' --tag=a --tag= --tag=b
opts_list L "${O[tag]}"
check 'empty middle list length' 3 "${#L[@]}"
check_arr_item 'empty middle [0]' L 0 a
check_arr_item 'empty middle [1]' L 1 ''
check_arr_item 'empty middle [2]' L 2 b

expect_fail 'repeat value with separator: long attached' 'reserved list separator' \
    opts_parse '|tag+' O R --tag="a${SEP}b"
expect_fail 'repeat value with separator: long detached' 'reserved list separator' \
    opts_parse '|tag+' O R --tag "a${SEP}b"
expect_fail 'repeat value with separator: short' 'reserved list separator' \
    opts_parse 'i|include+' O R -i"a${SEP}b"

expect_fail 'repeat missing argument: long' 'requires an argument' \
    opts_parse '|tag+' O R --tag
expect_fail 'repeat missing argument: short' 'requires an argument' \
    opts_parse 'n|+' O R -n

# ---------------------------------------------------------------------------
# '&' 安全重复值：%q 最小转义等于原文才接受，按空格拼接。
# ---------------------------------------------------------------------------
parse 'f|file&' -f one --file=two -f three
check_opt 'safe repeat joins with spaces' f 'one two three'
check_opt 'safe repeat has no long key' file '<absent>'

parse '|tag&' --tag=one --tag two
check_opt 'pure long safe repeat joins' tag 'one two'

parse 'n|&' -n one -n two
check_opt 'pure short safe repeat joins' n 'one two'

parse 'f|file&' -f 'a#b' --file='a~b' \
    -f 'foo/bar:baz=qux@host%pct+1-2_3.4'
check_opt 'safe values with shell punctuation' f \
    'a#b a~b foo/bar:baz=qux@host%pct+1-2_3.4'

parse 'f|file&' -f '%' --file='+' -f '=' -f '@'
check_opt 'safe single-character values' f '% + = @'

parse 'f|file&' --file -- --
check_opt 'safe value may be terminator-looking' f --
check 'safe terminator-looking value leaves no rest' 0 "${#R[@]}"

O=([file]=one)
opts_parse 'f|file&' O R --file two
check_opt 'safe default migrates and appends' f 'one two'
check_opt 'safe default long key removed' file '<absent>'

O=([file]='a b')
opts_parse 'f|file&' O R
check_opt 'safe space-separated default stays' f 'a b'

O=([file]='')
expect_fail 'empty safe default' 'default must not be empty' \
    opts_parse 'f|file&' O R
O=([tag]='')
expect_fail 'empty safe default pure long' 'default must not be empty' \
    opts_parse '|tag&' O R
O=()

O=([file]='*')
expect_fail 'safe default glob' 'default requires a shell-safe value' \
    opts_parse 'f|file&' O R
O=([tag]='*')
expect_fail 'safe default glob pure long' 'default requires a shell-safe value' \
    opts_parse '|tag&' O R
O=()

expect_fail 'safe empty value' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R --file=
expect_fail 'safe space value' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f 'a b'
expect_fail 'safe tab value' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f $'a\tb'
expect_fail 'safe newline value' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f $'a\nb'
expect_fail 'safe leading hash' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f '#a'
expect_fail 'safe leading tilde' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f '~a'
expect_fail 'safe tilde after colon' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f 'a:~b'
expect_fail 'safe tilde after equals' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f 'a=~b'
expect_fail 'safe glob' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f 'a*b'
expect_fail 'safe quotes' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f "a'b"
expect_fail 'safe backslash' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f 'a\b'
expect_fail 'safe separator' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f "a${SEP}b"
expect_fail 'safe extglob at' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f '@(a|b)'
expect_fail 'safe extglob star' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f '*(a)'
expect_fail 'safe extglob question' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f '?(a)'
expect_fail 'safe extglob plus' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f '+(a)'
expect_fail 'safe extglob bang' 'requires a shell-safe value' \
    opts_parse 'f|file&' O R -f '!(a)'

expect_fail 'safe error label dual' 'option -f/--file requires' \
    opts_parse 'f|file&' O R -f 'a b'
expect_fail 'safe error label short' 'option -n requires' \
    opts_parse 'n|&' O R -n 'a b'
expect_fail 'safe error label long' 'option --tag requires' \
    opts_parse '|tag&' O R --tag 'a b'

parse '|foo.' --foo.
check_opt 'long name may end with dot' foo. 1

# ---------------------------------------------------------------------------
# 只有短名 / 只有长名的输出键规则。
# ---------------------------------------------------------------------------
parse 'q|' -q
check_opt 'pure short bool writes short key' q 1
check_opt 'pure short bool has no long key' long '<absent>'

parse 'o|:' -o val
check_opt 'pure short value writes short key' o val
check_opt 'pure short value has no long key' long '<absent>'

parse '|dry-run' --dry-run
check_opt 'pure long bool writes long key' dry-run 1
check_opt 'pure long bool has no short key' d '<absent>'

parse '|timeout:' --timeout 30
check_opt 'pure long value writes long key' timeout 30
check_opt 'pure long value has no short key' t '<absent>'

parse '|tag+' --tag a --tag=b
check_opt 'pure long repeat writes long key' tag $'a\034b'

# ---------------------------------------------------------------------------
# 选项与操作数的边界、-- 结束符。
# ---------------------------------------------------------------------------
parse 'v|verbose' -v tail
check_opt 'options before operand' v 1
check_arr_item 'operand after options' R 0 tail

parse 'v|verbose' -v tail -v
check_opt 'option after operand is not parsed' v 1
check_arr_item 'operand keeps later option (0)' R 0 tail
check_arr_item 'operand keeps later option (1)' R 1 -v

parse 'v|verbose' tail -v
check_opt 'first operand stops parsing' v '<absent>'
check_arr_item 'first operand kept' R 0 tail
check_arr_item 'option after first operand kept' R 1 -v

parse 'v|verbose' -v -
check_opt 'dash operand: v' v 1
check_arr_item 'dash operand: rest' R 0 -

parse 'v|verbose' -v ''
check_opt 'empty operand: v' v 1
check 'empty operand: length' 1 "${#R[@]}"
check_arr_item 'empty operand: value' R 0 ''

parse 'v|verbose' -v -- '' '' x
check_opt 'multiple empty operands: v' v 1
check 'multiple empty operands: length' 3 "${#R[@]}"
check_arr_item 'multiple empty operands: [0]' R 0 ''
check_arr_item 'multiple empty operands: [1]' R 1 ''
check_arr_item 'multiple empty operands: [2]' R 2 x

parse 'v|verbose' -v -- -x
check_opt 'terminator: v' v 1
check_arr_item 'terminator: -x' R 0 -x
check 'terminator: length' 1 "${#R[@]}"

parse 'v|verbose' -- -v
check_opt 'terminator stops -v parsing' v '<absent>'
check_arr_item 'terminator keeps -v' R 0 -v

parse 'v|verbose' --
check_opt 'terminator alone: v' v '<absent>'
check 'terminator alone: rest empty' 0 "${#R[@]}"

parse 'v|verbose' -v tail -- -x
check_opt 'terminator after operand: v' v 1
check 'terminator after operand: length' 3 "${#R[@]}"
check_arr_item 'terminator after operand: tail' R 0 tail
check_arr_item 'terminator after operand: --' R 1 --
check_arr_item 'terminator after operand: -x' R 2 -x

parse 'v|verbose' tail -z
check_opt 'unknown option after operand is not parsed' v '<absent>'
check_arr_item 'unknown option after operand kept' R 1 -z

expect_fail 'unknown short before operand' 'unknown option -z' \
    opts_parse 'v|verbose' O R -z tail
expect_fail 'unknown long before operand' 'unknown option --bad' \
    opts_parse 'v|verbose' O R --bad tail

# ---------------------------------------------------------------------------
# 输出数组：保留已有键与默认值、键存在性、空值。
# ---------------------------------------------------------------------------
O=([stale]=x) R=(stale1 stale2)
opts_parse 'v|verbose' O R
check 'output assoc preserves existing keys' 1 "${#O[@]}"
check 'output assoc preserves existing value' x "${O[stale]}"
check 'output rest cleared' 0 "${#R[@]}"

O=([file]=default)
opts_parse 'f|file:' O R
check_opt 'long default migrates to short' f default
check_opt 'long default key removed' file '<absent>'
opts_parse 'f|file:' O R --file=actual
check_opt 'explicit option overrides default' f actual
check_opt 'explicit long option leaves no long key' file '<absent>'

O=([f]=default)
opts_parse 'f|file:' O R
check_opt 'short default remains when option absent' f default
check_opt 'short default leaves no long key' file '<absent>'

O=([tag]=default)
opts_parse '|tag+' O R
check_opt 'pure long default remains when option absent' tag default

O=([q]=1)
opts_parse 'q|' O R
check_opt 'pure short default remains when option absent' q 1

# 重复选项的默认值本身就是拼接形式；再次出现时追加。
O=([i]=$'a\034b')
opts_parse 'i|include+' O R --include c
check_opt 'repeat joined default appends' i $'a\034b\034c'
check_opt 'repeat joined default leaves no long key' include '<absent>'
opts_list L "${O[i]}"
check 'repeat joined default list length' 3 "${#L[@]}"
check_arr_item 'repeat joined default list [0]' L 0 a
check_arr_item 'repeat joined default list [1]' L 1 b
check_arr_item 'repeat joined default list [2]' L 2 c

O=([include]=$'a\034b')
opts_parse 'i|include+' O R --include c
check_opt 'long repeat default migrates and appends' i $'a\034b\034c'
check_opt 'long repeat default key removed' include '<absent>'

O=([tag]=$'a\034b')
opts_parse '|tag+' O R --tag c
check_opt 'pure long repeat default appends' tag $'a\034b\034c'

O=([f]=same [file]=same)
opts_parse 'f|file:' O R
check_opt 'equal short/long defaults keep short' f same
check_opt 'equal short/long defaults remove long' file '<absent>'

O=([f]=short [file]=long)
expect_fail 'conflicting short/long defaults' 'conflicting defaults' \
    opts_parse 'f|file:' O R

parse '|file:' --file=
check_opt 'empty single option key exists' file ''
check_opt 'empty single option no stale key' stale '<absent>'

parse 'v|verbose' -v
check_opt 'present bool key writes short' v 1
check_opt 'present bool option has no long key' verbose '<absent>'

# ---------------------------------------------------------------------------
# 调用方 shell 状态：IFS/OPTIND/OPTARG/OPTERR 不应被污染。
# ---------------------------------------------------------------------------
save_ifs=$IFS save_optind=$OPTIND
save_optarg=${OPTARG-unset} save_opterr=${OPTERR-unset}

IFS=':' OPTIND=99 OPTARG=keep OPTERR=3
parse 'v|verbose' -v
check_opt 'state test parse v' v 1

# 注意：parse 内部会重置 O/R，但不影响这里对 shell 变量的检查。
if [[ "$IFS" == ':' && "$OPTIND" == 99 && "$OPTARG" == keep && "$OPTERR" == 3 ]] ; then
    check 'opts_parse leaves caller shell state' 0 0
else
    check 'opts_parse leaves caller shell state: IFS' ':' "$IFS"
    check 'opts_parse leaves caller shell state: OPTIND' 99 "$OPTIND"
    check 'opts_parse leaves caller shell state: OPTARG' keep "$OPTARG"
    check 'opts_parse leaves caller shell state: OPTERR' 3 "$OPTERR"
fi

IFS=$save_ifs OPTIND=$save_optind
if [[ "$save_optarg" == unset ]] ; then unset OPTARG ; else OPTARG=$save_optarg ; fi
if [[ "$save_opterr" == unset ]] ; then unset OPTERR ; else OPTERR=$save_opterr ; fi

# ---------------------------------------------------------------------------
# opts_list：空值、尾随空字段、空白/换行/glob、状态恢复、清空。
# ---------------------------------------------------------------------------
L=()
opts_list L ''
check 'opts_list empty string length' 1 "${#L[@]}"
check_arr_item 'opts_list empty string element' L 0 ''

opts_list L "$SEP"
check 'opts_list single separator length' 2 "${#L[@]}"
check_arr_item 'opts_list single separator [0]' L 0 ''
check_arr_item 'opts_list single separator [1]' L 1 ''

opts_list L "a${SEP}"
check 'opts_list trailing sep length' 2 "${#L[@]}"
check_arr_item 'opts_list trailing sep [0]' L 0 a
check_arr_item 'opts_list trailing sep [1]' L 1 ''

opts_list L "${SEP}a"
check 'opts_list leading sep length' 2 "${#L[@]}"
check_arr_item 'opts_list leading sep [0]' L 0 ''
check_arr_item 'opts_list leading sep [1]' L 1 a

opts_list L "a${SEP}${SEP}b${SEP}"
check 'opts_list multiple empty/trailing length' 4 "${#L[@]}"
check_arr_item 'opts_list multiple empty/trailing [0]' L 0 a
check_arr_item 'opts_list multiple empty/trailing [1]' L 1 ''
check_arr_item 'opts_list multiple empty/trailing [2]' L 2 b
check_arr_item 'opts_list multiple empty/trailing [3]' L 3 ''

opts_list L "a b${SEP}c"$'\n'"d"
check 'opts_list keeps spaces/newlines length' 2 "${#L[@]}"
check_arr_item 'opts_list keeps spaces/newlines [0]' L 0 'a b'
check_arr_item 'opts_list keeps spaces/newlines [1]' L 1 $'c\nd'

opts_list L "x${SEP}${weird_value}"
check 'opts_list quotes/backslash/dollar length' 2 "${#L[@]}"
check_arr_item 'opts_list quotes/backslash/dollar [1]' L 1 "$weird_value"

L=(old1 old2)
opts_list L "x${SEP}y"
check 'opts_list replaces previous contents length' 2 "${#L[@]}"
check_arr_item 'opts_list replaces previous contents [0]' L 0 x
check_arr_item 'opts_list replaces previous contents [1]' L 1 y

# IFS 和 glob 状态在 opts_list 返回后应恢复。
save_ifs=$IFS
save_noglob=0
[[ $- == *f* ]] && save_noglob=1

IFS=':'
set +f
opts_list L "a${SEP}b"
check 'opts_list restores IFS' ':' "$IFS"
if [[ $- == *f* ]] ; then
    check 'opts_list does not enable noglob' 0 1
else
    check 'opts_list does not enable noglob' 0 0
fi

set -f
opts_list L "a${SEP}b"
if [[ $- == *f* ]] ; then
    check 'opts_list preserves caller noglob' 0 0
else
    check 'opts_list preserves caller noglob' 0 1
fi

set +f
IFS=$save_ifs
((save_noglob)) && set -f

# opts_list 必须防止 glob 展开；用真实存在的文件验证。
tmpdir=$(mktemp -d) || { echo 'FAIL: mktemp failed' >&2; exit 1; }
: > "$tmpdir/match"
old_pwd=$PWD
cd "$tmpdir" || exit 1
L=()
opts_list L "a${SEP}*"
cd "$old_pwd" || exit 1
check 'opts_list glob length' 2 "${#L[@]}"
check_arr_item 'opts_list glob literal' L 1 '*'
rm -rf -- "$tmpdir"

expect_fail 'opts_list missing all args' 'OUT_ARRAY JOINED required' opts_list
expect_fail 'opts_list missing joined arg' 'OUT_ARRAY JOINED required' opts_list L

# ---------------------------------------------------------------------------
# 参数个数和解析错误。
# ---------------------------------------------------------------------------
expect_fail 'opts_parse missing all args' 'required' opts_parse
expect_fail 'opts_parse missing two args' 'required' opts_parse 'v|verbose'
expect_fail 'opts_parse missing output args' 'required' opts_parse 'v|verbose' O
expect_fail 'long option missing value' 'requires an argument' \
    opts_parse 'f|file:' O R --file
expect_fail 'short option missing value' 'requires an argument' \
    opts_parse 'f|file:' O R -f
expect_fail 'bool long option with value' 'does not take an argument' \
    opts_parse 'v|verbose' O R --verbose=1
expect_fail 'unknown long option' 'unknown option --nope' \
    opts_parse 'v|verbose' O R --nope
expect_fail 'unknown short option' 'unknown option -n' \
    opts_parse 'v|verbose' O R -n

# 选项定义缓存：默认关闭，只有显式 enable 后才复用 metadata。
cache_spec='z|cache:'
check 'cache default disabled' 0 "${OPTS_CACHE_ENABLED}"
parse "$cache_spec" --cache=before-enable
check_opt 'cache disabled parse result' z before-enable
check 'cache stays empty while disabled' 0 "${#_OPTS_CACHE_IDS[@]}"

opts_cache_enable
check 'cache enabled' 1 "${OPTS_CACHE_ENABLED}"
parse "$cache_spec" --cache=first
check_opt 'cache miss result' z first
cache_id=${_OPTS_CACHE_IDS[$cache_spec]-}
if [[ -n "$cache_id" ]] ; then
    printf '  ok   cache id recorded\n'
else
    FAILS=$((FAILS + 1))
    printf '  FAIL cache id recorded\n'
fi
parse "$cache_spec" --cache=second
check_opt 'cache hit result' z second
check 'cache id stable' "$cache_id" "${_OPTS_CACHE_IDS[$cache_spec]-}"
if [[ -n "$cache_id" ]] ; then
    check 'cache short string stable' ':z:-:' \
        "${_OPTS_CACHE_SHORT_STR[$cache_id]-}"
fi

opts_cache_disable
check 'cache disabled' 0 "${OPTS_CACHE_ENABLED}"
parse "$cache_spec" --cache=after-disable
check_opt 'cache after disable result' z after-disable
check 'cache retained after disable' "$cache_id" \
    "${_OPTS_CACHE_IDS[$cache_spec]-}"

opts_cache_clear
check 'cache clear ids' 0 "${#_OPTS_CACHE_IDS[@]}"
check 'cache clear counter' 0 "${_OPTS_CACHE_NEXT}"
parse "$cache_spec" --cache=third
check_opt 'cache after clear result' z third
check 'cache stays empty while disabled after clear' 0 \
    "${#_OPTS_CACHE_IDS[@]}"

opts_cache_enable
parse "$cache_spec" --cache=fourth
check_opt 'cache after re-enable result' z fourth
check 'cache id after clear' 1 "${_OPTS_CACHE_IDS[$cache_spec]-}"

# 局部化 OPTS_CACHE_ENABLED 只影响当前调用链，不改变全局开关。
local_cache_parse () {
    local -i OPTS_CACHE_ENABLED=1
    opts_parse "$cache_spec" O R "$@"
}

opts_cache_clear
OPTS_CACHE_ENABLED=0
O=(); R=()
local_cache_parse --cache=local
check_opt 'local cache override result' z local
if [[ -n "${_OPTS_CACHE_IDS[$cache_spec]-}" ]] ; then
    printf '  ok   local cache override creates entry\n'
else
    FAILS=$((FAILS + 1))
    printf '  FAIL local cache override creates entry\n'
fi
check 'local cache override leaves global disabled' 0 \
    "${OPTS_CACHE_ENABLED}"

if ((FAILS)) ; then
    printf '%d assertion(s) failed\n' "$FAILS" >&2
    exit 1
fi
echo 'PASS: opts_parse and opts_list contract tests'
