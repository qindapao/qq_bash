declare -gA _BASHLIB_IMPORTED
((_BASHLIB_IMPORTED[str]++)) && return 0

. "${BASH_SOURCE[0]%/*}/grammar.sh"

# Locale contract:
# - Character-oriented helpers (${#s}, ${s:i:1}, character classes, or awk
#   character indexing) require UTF-8 LC_CTYPE. grammar.sh configures it and
#   warns if LC_ALL overrides it.
# - Do not add local LC_ALL=C to those helpers: byte slicing can split UTF-8
#   characters (e.g. str_common_prefix over two different CJK letters).
# - Only explicitly byte-oriented helpers use local LC_ALL=C, e.g. str_bytes.

readonly _STR_BUILT_IN_THRESHOLDS=3000
# readonly _STR_BUILT_IN_THRESHOLDS=-1

#-------------------------------------------------------------------------------

# The current function is much faster than the following way of writing
# printf -v REPLY '%*s' "$2" "" ; REPLY=${REPLY// /"$1"}
str_repeat ()
{
    local str=$1 ; local -i len=$(($2*${#str}))
    while ((${#str} < len)) ; do str+=$str ; done
    REPLY=${str::len}
}

#-------------------------------------------------------------------------------

# $1: a string
# $2: b string
# REPLY
str_common_prefix ()
{
    local a=$1 b=$2
    ((${#a}>${#b})) && local a=$b b=$a
    b=${b::${#a}}
    if [[ $a == "$b" ]] ; then
        REPLY=$a ; return 0
    fi

    local l=0 u=${#a} m
    while ((l+1<u)); do
        ((m=(l+u)/2))
        if [[ ${a::m} == "${b::m}" ]]; then
            ((l=m))
        else
            ((u=m))
        fi
    done

    REPLY=${a::l}
}

#-------------------------------------------------------------------------------

# $1: a string
# $2: b string
# REPLY
str_common_suffix ()
{
    local a=$1 b=$2
    ((${#a}>${#b})) && local a=$b b=$a
    b=${b:${#b}-${#a}}
    if [[ $a == "$b" ]]; then
        REPLY=$a ; return 0
    fi

    local l=0 u=${#a} m
    while ((l+1<u)); do
        ((m=(l+u+1)/2))
        if [[ ${a:m} == "${b:m}" ]]; then
            ((u=m))
        else
            ((l=m))
        fi
    done

    REPLY=${a:u}
}

#-------------------------------------------------------------------------------

str_count ()
{
    [[ -z "$1" || -z "$2" ]] && {
        echo "null haystack or null needle!" >&2
        REPLY=-1 ; return 1
    }
    ((${#1}>_STR_BUILT_IN_THRESHOLDS)) && {
        # -z Treat the input as a whole (because there are no nulls in shell
        #    variables)
        # --null Output with null delimiter
        # -F Search according to literals, not according to regular rules
        # -dc Only keep empty characters
        REPLY=$( printf '%s' "$1" |
                 grep -zFo --null -- "$2" |
                 tr -dc '\0' |
                 wc -c )
        return 0
    }
    local text=${1//"$2"}
    ((REPLY=(${#1}-${#text})/${#2}))
    return 0
}

#-------------------------------------------------------------------------------

# 非负十进制整数：只接受 ASCII 数字，不允许前导零；"0" 单独允许。
# pattern 使用 [[ ]] 内建 extglob（Bash 4.1+）。
# @ret 0=是  1=不是
str_is_decimal_positive_int () { [[ $1 == @(0|[123456789]*([0123456789])) ]] ; }

#-------------------------------------------------------------------------------

# 十进制整数：可选一个负号，不允许前导零；不接受 "-0"、加号、空白。
# @ret 0=是  1=不是
str_is_decimal_int () { [[ $1 == @(0|?(-)[123456789]*([0123456789])) ]] ; }

#-------------------------------------------------------------------------------

# str_split out_arr str sep
# 非空 sep 按 Bash read -a 语义拆：保留开头/中间空字段，省略末尾分隔符产生的
# 最后一个空字段。例如 "xxyy" 按 "yy" 拆是 ["xx"]，不是 ["xx", ""]。
str_split ()
{
    local -n ret_arr=$1 ; ret_arr=()

    [[ -z "$3" ]] && {
        # 空 sep：按 Unicode 码点拆分，不是按字节，也不是按字素簇。
        # - UTF-8 locale 下，中文（3 字节/码点）每个汉字一个元素；
        # - C/POSIX locale 下 read -N1 按字节，中文会被拆碎；
        # - 4 字节码点（如简单 emoji）：Linux 常见 UTF-8 Bash 通常一个元素，
        #   当前 MSYS2 Bash 可能拆成 3+1，这是该环境的实现限制；
        # - ZWJ/组合字符在所有平台都会拆成多个码点，例如家庭 emoji
        #   会拆成 👨、ZWJ、👩、ZWJ……；需要字素簇请用 Unicode 库。
        # here-string 不 fork；末尾 LF 是 here-string 补的，删除。
        local ch
        while IFS= read -r -N1 ch ; do
            ret_arr+=("$ch")
        done <<< "$2"
        unset -v 'ret_arr[-1]'
        return
    }

    if [[ "$2" != *$'\034'* ]] ; then
        local - IFS=$'\034' ; set -f
        ret_arr=(${2//"$3"/"$IFS"})
        return
    elif [[ "$2" != *$'\035'* ]] ; then
        local - IFS=$'\035' ; set -f
        ret_arr=(${2//"$3"/"$IFS"})
        return
    elif [[ "$2" != *$'\036'* ]] ; then
        local - IFS=$'\036' ; set -f
        ret_arr=(${2//"$3"/"$IFS"})
        return
    elif [[ "$2" != *$'\037'* ]] ; then
        local - IFS=$'\037' ; set -f
        ret_arr=(${2//"$3"/"$IFS"})
        return
    else
        local str=$2
        while [[ $str == *"$3"* ]]; do
            ret_arr+=("${str%%"$3"*}") str=${str#*"$3"}
        done
        [[ -n "$str" ]] && ret_arr+=("$str")
    fi
}

#-------------------------------------------------------------------------------

awk_cut ()
{
    REPLY=
    local str=$1 sep=$2 cnt=$3
    local tmp_sep=$(mktemp) tmp_str=$(mktemp)
    printf '%s' "$sep" >"$tmp_sep"
    printf '%s' "$str" >"$tmp_str"

    REPLY=$(
        awk -v cnt="$cnt" '
        function split_literal(str, sep, arr, cnt,    pos, m, idx)
        {
        m = length(sep)
        idx = 1

        # Forward index: stop when splitting reaches the target segment
        if (cnt >= 0)
            {
            while ((pos = index(str, sep)) > 0)
                {
                arr[idx++] = substr(str, 1, pos - 1)
                if (idx > cnt + 1) {
                    # We have reached the target section and there is no need
                    # to continue dismantling it.
                    arr[idx] = substr(str, pos + m)
                    return idx
                }
                str = substr(str, pos + m)
                }
            arr[idx] = str
            return idx
            }
        else
            {
            # Negative index: must be split completely
            while ((pos = index(str, sep)) > 0)
                {
                arr[idx++] = substr(str, 1, pos - 1)
                str = substr(str, pos + m)
                }
            arr[idx] = str
            return idx
            }
        }

        BEGIN {
            RS = "\0"
            if ((getline s < ARGV[1]) > 0)
                {
                close(ARGV[1])
                }
            if ((getline str < ARGV[2]) > 0)
                {
                close(ARGV[2])
                }
            
            n = split_literal(str, s, a, cnt)

            if (cnt >= 0)
                idx = cnt + 1
            else
                idx = n + cnt + 1

            if (idx >= 1 && idx <= n)
                printf "%s ", a[idx]
            }
        ' "$tmp_sep" "$tmp_str")
    rm -f -- "$tmp_sep" "$tmp_str"
    # awk 用 "%s " 在字段末尾加空格哨兵，防止 command substitution 吃掉
    # 字段自身的尾随换行；这里去掉哨兵，字段内容保持原样。
    if [[ -n "$REPLY" ]] ; then
        REPLY=${REPLY::-1}
    fi
    return 0
}

#-------------------------------------------------------------------------------

awk_cut_regex ()
{
    REPLY=
    local str=$1 sep=$2 cnt=$3
    # Using temporary file syntax is more stable than process replacement
    # Because process replacement <(cmd) relies more on OS features
    local tmp_sep=$(mktemp) tmp_str=$(mktemp)
    printf '%s' "$sep" >"$tmp_sep"
    printf '%s' "$str" >"$tmp_str"

    REPLY=$(
        awk -v cnt="$cnt" '
        BEGIN {
            RS = "\0"
            if ((getline s < ARGV[1]) > 0)
                {
                close(ARGV[1])
                }
            if ((getline str < ARGV[2]) > 0)
                {
                close(ARGV[2])
                }
            n = split(str, a, s)
            if (cnt >= 0) idx = cnt + 1
            else idx = n + cnt + 1
            if (idx >= 1 && idx <= n) printf "%s ", a[idx]
            }
        ' "$tmp_sep" "$tmp_str")
    rm -f -- "$tmp_sep" "$tmp_str"
    # awk 用 "%s " 在字段末尾加空格哨兵，防止 command substitution 吃掉
    # 字段自身的尾随换行；这里去掉哨兵，字段内容保持原样。
    if [[ -n "$REPLY" ]] ; then
        REPLY=${REPLY::-1}
    fi
    return 0
}

#-------------------------------------------------------------------------------

# str_cut
# ----------
# Extract a field from a string using a multi character separator.
#
# Arguments:
#   $1: str   – input string
#   $2: sep   – separator (must not be empty)
#   $3: count – field index
#
# Field indexing rules:
#   count >= 0 : 0-based forward indexing
#   count < 0  : -1 = last field, -2 = second last, etc.
#
# Behavior:
#   . A string without sep is one field:
#       count 0 / -1 -> the whole string
#       other counts -> empty string
#   . A field outside the available range -> empty string
#   . Multi-character separators are fully supported
#   . No external commands are used (pure Bash, high performance)
#
# Return values:
#   0  – success (field extracted OR field not found but no error)
#        REPLY contains the field or empty string if not found
#   1  – error (separator is empty)
#
# Performance notes:
#   . Cutting ~400,000 characters takes ~0.16 seconds
#   . For strings < 3000 characters, str_cut is significantly faster than awk
#       (no fork)
#   . For very large strings (> 3000 characters), awk becomes faster (C engine)
#
# Examples:
#   str_cut "$str" ':' 0     # first field
#   str_cut "$str" ':' 2     # third field
#   str_cut "$str" ':' -1    # last field
str_cut ()
{
    REPLY=
    local str=$1 sep=$2 cnt=$3
    [[ -z "$sep" ]] && { echo "sep:$sep can not be null!" >&2 ; return 1 ; }

    # 无分隔符时整串就是唯一字段；与 awk 字段语义一致。
    if [[ "$str" != *"$sep"* ]] ; then
        case $cnt in
        0|-1) REPLY=$str ;;
        esac
        return 0
    fi

    if ((${#str}>_STR_BUILT_IN_THRESHOLDS)) ; then
        awk_cut "$@"
        return 0
    fi

    local transformed=$str
    if ((cnt>0)) ; then
        str_repeat '*"$sep"' "$cnt" ; local repeat_str=$REPLY
        eval -- "transformed=\${str#$repeat_str}"
        # Length comparison takes much less time than direct string comparison
        ((${#transformed}==${#str})) && transformed=
        REPLY=${transformed%%"$sep"*}
    elif ((cnt<0)) ; then
        ((cnt!=-1)) && {
            str_repeat '"$sep"*' "$((-cnt-1))" ; local repeat_str=$REPLY
            eval -- "transformed=\${str%$repeat_str}"
            (("${#transformed}"=="${#str}")) && transformed=
        }
        REPLY=${transformed##*"$sep"}
    else
        REPLY=${transformed%%"$sep"*}
    fi
}

#-------------------------------------------------------------------------------

awk_str_index_of ()
{
    local haystack=$1 needle=$2 count=${3:-1}
    [[ -z "$needle" ]] && { REPLY=-1; return 1; }
    local tmp_needle=$(mktemp) tmp_haystack=$(mktemp)
    printf '%s' "$needle" > "$tmp_needle"
    printf '%s' "$haystack" > "$tmp_haystack"

    REPLY=$(
        awk -v c="$count" '
        BEGIN {
            RS = "\0"
            if ((getline n < ARGV[1]) > 0)
                {
                close(ARGV[1])
                }
            if ((getline h < ARGV[2]) > 0)
                {
                close(ARGV[2])
                }

            pos = 0
            start = 1
            len_n = length(n)

            for (i = 1; i <= c; i++)
                {
                idx = index(substr(h, start), n)
                if (idx == 0)
                    {
                    print -1
                    exit
                    }
                pos = start + idx - 1
                start = pos + len_n
                }
            print pos - 1
            }
        ' "$tmp_needle" "$tmp_haystack")
    rm -f -- "$tmp_needle" "$tmp_haystack"
    [[ "$REPLY" == -1 ]] && return 1
    return 0
}

#-------------------------------------------------------------------------------

# Find the index of the count-th occurrence of a substring in a string
function str_index_of
{
    REPLY=
    local haystack=$1 needle=$2 count=${3:-1}
    [[ -n "$needle" ]] || { REPLY=-1 ; return 1 ; }
    if ((${#haystack}>_STR_BUILT_IN_THRESHOLDS||
      ${#needle}>_STR_BUILT_IN_THRESHOLDS)) ; then
        awk_str_index_of "$@"
        return $?
    fi
    
    str_repeat '*"$needle"' "$count" ; local repeat_str=$REPLY
    eval -- "local transformed=\${haystack#$repeat_str}"
    ((REPLY=${#haystack}-${#transformed}-${#needle},
    REPLY<0&&(REPLY=-1),REPLY>=0))
}

#-------------------------------------------------------------------------------

# str_cuts "$str" ':' 2 ';' -1
str_cuts ()
{
    REPLY=
    local str=$1
    local i sep cnt
    for((i=2;i<$#;i++)) ; do
        sep=${!i} ; ((i++)) ; cnt=${!i}
        str_cut "$str" "$sep" "$cnt" || return $?
        str=$REPLY
    done
    REPLY=$str
}

#-------------------------------------------------------------------------------

# e  -> 1
# 中 -> 3
# 😊 -> 4
str_bytes () { local LC_ALL=C; REPLY=${#1}; }

#-------------------------------------------------------------------------------

# 值用：通用 JSON 风格转义，不转义 }。
# @in  $1=原始字符串
# @out REPLY=转义结果
# @ret 0
str_escape_keep_nl () { _str_escape_impl "$1" 0 ; }

#-------------------------------------------------------------------------------

# 字典键用：在通用转义基础上额外把 } 转成 \}，保证 { ... } 定界无歧义。
# 反斜杠先于 } 转义（顺序不可颠倒，否则注入的 \} 会被二次转义）。
# @in  $1=原始字符串
# @out REPLY=转义结果
# @ret 0
str_escape_key ()     { _str_escape_impl "$1" 1 ; }

#-------------------------------------------------------------------------------

# 转义字符串反解。是 str_escape_keep_nl 和 str_escape_key 的共同逆函数。
#
# 反转：\\ \} \n \b \f \r \t \uXXXX（4位hex，大小写均可）
# 未知 \X 宽松保留为 \X。
#
# 【分支配对说明】
#   \}  仅 str_escape_key 会产生（字典键定界用）。对值侧（str_escape_keep_nl
#       的输出）是"死分支"——值 escape 不产生裸 \}，此分支永不命中，安全无害。
#
# 【执行机制】
#   1. 无反斜杠直接返回。
#   2. 出现 \n / \t / \} 且不含 \\ \u \r \b \f 时，用 C 层模式替换
#      处理这三个高频转义；其他情况走下面的逐反斜杠扫描。
#   3. 普通路径逐反斜杠扫描：head 取第一个 \ 之前的内容原样搬走，
#      然后识别 \ 后的转义单元翻译。逐字符消费保证 \\ 先于 \n / \u
#      被吃，不会二次转义（如 \\u4e2d 正确还原为字面 \u4e2d 而非"中"）。
#
# 【Windows 限制】BMP 外字符（U+10000 以上，如 emoji 😊）在 Windows Bash
# 下会被 wchar_t=16bit 拆成 UTF-16 代理对，导致 ${#s} 计数偏大、
# ${s:i:1} 切分错位、printf '%d' "'$ch" 返回代理值，转义/往返可能失败。
# 中文、日文、韩文、C0/C1 控制符均在 BMP 内，不受影响。
# 如需处理 emoji 等 BMP 外字符，请改用字节语义版本（local LC_ALL=C
#   + 手动 UTF-8 解码）。
#
# 【未来性能方向：Bash 4.4+ 的 ${var@E}】
#  对“值侧”的规范转义集合（\\ \n \b \f \r \t \uXXXX），@E 与当前实现
#  等价，实测可快约 30 倍以上。但暂时不能整体替换本函数：
#    1. str_escape_key 会生成 \}，@E 不会把它还原成 }；
#    2. @E 还会额外解释 \a \e \xHH \0 \cX 和非 4 位的 \u，
#       破坏“未知 \X 原样保留”的契约。
#  如果未来反解成为瓶颈，正确方向是拆成：
#      str_unescape_key   → 保留本函数（处理 \}）
#      str_unescape_value → 走 @E（值侧规范转义）
#  不要局部替换成 @E 后继续用同一个公共函数。
#
# @in  $1=转义字符串
# @out REPLY=反解后的原始字符串
# @ret 0
str_unescape ()
{
    REPLY=
    # 快速路径：无反斜杠直接原样返回
    [[ $1 != *\\* ]] && { REPLY=$1 ; return 0 ; }

    # 只有出现 \n / \t / \}，且没有 \\ \u \r \b \f 时才走快速路径。
    # 三次 C 层替换比逐反斜杠切片快，连单个常见转义也更快；
    # 不需要反斜杠计数阈值，也不需要 extglob。
    if [[ $1 != *\\[\\ubrf]* && $1 == *\\[nt}]* ]] ; then
        REPLY=${1//'\n'/$'\n'} REPLY=${REPLY//'\t'/$'\t'}\
        REPLY=${REPLY//'\}'/\}}
        return 0
    fi

    local rest=$1 head ch hex ch_out
    while [[ $rest == *\\* ]]; do
        head=${rest%%\\*}
        REPLY+=$head
        # 吃掉 head 和一个 '\'
        rest=${rest:${#head}+1}
        [[ -z $rest ]] && { REPLY+='\' ; break ; }
        ch=${rest:0:1}
        case $ch in
            '\')  REPLY+='\'   ; rest=${rest:1} ;;
            '}')  REPLY+='}'   ; rest=${rest:1} ;;
            'n')  REPLY+=$'\n' ; rest=${rest:1} ;;
            'b')  REPLY+=$'\b' ; rest=${rest:1} ;;
            'f')  REPLY+=$'\f' ; rest=${rest:1} ;;
            'r')  REPLY+=$'\r' ; rest=${rest:1} ;;
            't')  REPLY+=$'\t' ; rest=${rest:1} ;;
            'u')
                hex=${rest:1:4}
                if ((${#hex}==4)) && [[ $hex != *[!0-9a-fA-F]* ]] ; then
                    printf -v ch_out '%b' "\\u$hex"
                    REPLY+=$ch_out ; rest=${rest:5}
                else
                    REPLY+='\u' ; rest=${rest:1}
                fi
                ;;
            *) REPLY+="\\$ch" ; rest=${rest:1} ;;
        esac
    done
    REPLY+=$rest ; return 0
}

#-------------------------------------------------------------------------------

# 计算字符串在终端下的显示宽度（以终端字符单元格为准）
# 用法: str_display_width <字符串>
# 输出: REPLY=显示宽度
# 返回: 0
#
# 【计算规则】
#   - 纯 ASCII 字符：宽度 = 字符数（例如已转义的 \u0001 序列是 6 个
#     ASCII 字符，宽度为 6）。
#   - CJK / 全角 / Emoji：宽度 = 2。
#   - 原始控制字符（C0/DEL/C1）：宽度 = 0。
#   - 残留的真换行 \n：宽度 = 0（换行表示上一行结束）。
#
# 【注意】入参通常应是已经过 str_escape_keep_nl 转义的字符串：
#   - 转义后，原始控制字符已变成 \uXXXX 这 6 个可打印 ASCII 字符，
#     宽度为 6 而非 0。
#   - str_escape_keep_nl 唯一保留的原始控制字符是真换行 \n，宽度按 0 计。
#   - 若值多行，调用方应先取最后一行（例如 ${s##*$'\n'}）再计算宽度。
#   - 若直接传入未转义的原始控制字符，慢速路径虽按码点算 0 宽，但
#     会造成终端显示混乱，属用法错误。建议先过 str_escape_keep_nl 再传。
#
# 该函数只写 REPLY，不接收输出变量名。
str_display_width ()
{
    REPLY=0

    # 快速路径：排除非 ASCII 和控制字符后，剩下的只能是 0x20..0x7E。
    # 这些字符每个正好占一个终端单元格，所以 ${#1} 就是显示宽度。
    # 用 [[:ascii:]] 而非 [ -~] 或 [[:print:]]：后两者在多字节 locale 下
    # 会漏判或误判中文；[[:ascii:]] 是 Bash 支持的 GNU 扩展，按 ASCII 判断，
    # 但不是 POSIX 标准字符类，不能当作跨 shell 可移植写法。
    if [[ $1 != *[![:ascii:]]* && $1 != *[[:cntrl:]]* ]] ; then
        REPLY=${#1}
        return
    fi

    # 慢速路径：跳过 ASCII 连续段，只对非 ASCII 字符做码点判断。
    # 宽字符（宽度 2）范围：
    #   0x1100-0x115F   Hangul Jamo
    #   0x2E80-0x303E   CJK 部首扩展、符号
    #   0x3041-0x33FF   Hiragana, Katakana, Bopomofo, 兼容
    #   0x3400-0x4DBF   CJK 扩展 A
    #   0x4E00-0x9FFF   CJK 统一表意文字
    #   0xA000-0xA4CF   Yi
    #   0xAC00-0xD7A3   Hangul 音节
    #   0xF900-0xFAFF   CJK 兼容表意文字
    #   0xFE30-0xFE4F   CJK 兼容形式
    #   0xFF00-0xFF60   全角 ASCII
    #   0xFFE0-0xFFE6   全角符号
    #   0x1F300-0x1F64F Emoji
    #   0x1F900-0x1F9FF 补充 Emoji
    #   0x20000-0x3FFFD CJK 扩展 B+
    # Slow path. Control characters are zero-width; remove ASCII controls once
    # instead of checking every ASCII run. Non-ASCII controls still fall through
    # to the codepoint path below.
    local s=$1 run ch cp
    if [[ "$s" == *[[:cntrl:]]* ]] ; then
        s=${s//[[:cntrl:]]/}
    fi
    if [[ "$s" != *[![:ascii:]]* ]] ; then
        REPLY=${#s}
        return
    fi
    while [[ -n "$s" ]] ; do
        run=${s%%[![:ascii:]]*}
        (( REPLY += ${#run} ))
        s=${s:${#run}}
        [[ -n "$s" ]] || break

        ch=${s:0:1}
        printf -v cp '%d' "'$ch"

        # The one-pass control cleanup normally removes C0/C1 already.
        # Keep this as a locale/byte fallback; control characters are
        # zero-width by contract.
        if (( cp < 32 || (cp >= 127 && cp < 160) )); then
            :
        elif (( (cp >= 0x1100  && cp <= 0x115F) ||
                (cp >= 0x2E80  && cp <= 0x303E) ||
                (cp >= 0x3041  && cp <= 0x33FF) ||
                (cp >= 0x3400  && cp <= 0x4DBF) ||
                (cp >= 0x4E00  && cp <= 0x9FFF) ||
                (cp >= 0xA000  && cp <= 0xA4CF) ||
                (cp >= 0xAC00  && cp <= 0xD7A3) ||
                (cp >= 0xF900  && cp <= 0xFAFF) ||
                (cp >= 0xFE30  && cp <= 0xFE4F) ||
                (cp >= 0xFF00  && cp <= 0xFF60) ||
                (cp >= 0xFFE0  && cp <= 0xFFE6) ||
                (cp >= 0x1F300 && cp <= 0x1F64F) ||
                (cp >= 0x1F900 && cp <= 0x1F9FF) ||
                (cp >= 0x20000 && cp <= 0x3FFFD) )); then
            ((REPLY+=2))
        else
            ((REPLY+=1))
        fi
        s=${s:1}
    done
}

#-------------------------------------------------------------------------------

# str_grep_first_line — 多行字符串里找第一个匹配行，命中即停。
#
# 必须逐行：[[ =~ ]] 的 (.*) 会跨行，直接对多行串匹配会吞掉后续行。
# 用 while read 而非 mapfile：命中即 return，不读剩余行。
#
# @in  $1=多行字符串  $2=ERE 正则  $3=捕获组号（默认 0）
#       group=0 → BASH_REMATCH[0]（匹配部分，非整行）
#       group=N → 第 N 个捕获组
# @out REPLY=命中的部分
# @ret 0=命中  1=未命中
#
# 例：
#   str_grep_first_line "$tpl" '^([ ]+)\{SUP\} => (.*)$' 2 ; super=$REPLY
#   str_grep_first_line "$cfg" 'enable_[a-z]+'            ; echo "$REPLY"
str_grep_first_line ()
{
    REPLY=
    local str=$1 re=$2 group=${3:-0}
    local line
    while IFS= read -r line ; do
        if [[ "$line" =~ $re ]] ; then
            REPLY=${BASH_REMATCH[group]}
            return 0
        fi
    done <<< "$str"
    return 1
}

#-------------------------------------------------------------------------------

# JSON 风格转义内部实现，不直接调用。
# 公开包装：str_escape_keep_nl（值用，不动 }）/ str_escape_key（key 用，额外转 }）
#
# 输出：保留 \n 真换行；\b \f \r \t 用简写；反斜杠转 \\；
#       C0(0x00-0x1F) / DEL(0x7F) / C1(0x80-0x9F) 转 \uXXXX；
#       双引号、中文等可打印字符原样（不转义 "，不输出外层引号）；
#       $2=1 时额外把 } 转成 \}（供字典键定界用）。
#
# 【执行机制】
#   1. 快速路径：若字符串不含反斜杠，且除换行外全为可打印字符，
#      且（值版）无需处理 } / （key 版）不含裸 }，直接原样返回。
#   2. 中速路径：使用 Bash 内置模式替换（C 底层实现，极快）处理
#      高频字符（反斜杠、}、\b \f \r \t）。反斜杠必须排在第一位，
#      防止后续插入的字面量被二次转义；} 紧随其后，仅 key 版执行。
#   3. 慢速路径：替换后若仍残留罕见控制字符（C0/DEL/C1），
#      跳过可打印段，只对残留控制字符逐字符计算码点并转为 \uXXXX。
#
# 【注意】C1 中 0x9B=CSI、0x9D=OSC、0x90=DCS，终端安全风险高于 C0。
#
# @in  $1=原始字符串  $2=1 表示额外转义 }（默认 0）
# @out REPLY=转义结果
# @ret 0
_str_escape_impl ()
{
    REPLY=
    local s=$1 ch code hex head
    local escape_rbrace=${2:-0}

    # 快速路径：无反斜杠、无非打印（除换行）；key 版还需无裸 }
    if [[ $s != *\\* && $s != *[!$'\n'[:print:]]* ]] &&
       { ((!escape_rbrace)) || [[ $s != *'}'* ]]; } ; then
        REPLY=$s ; return
    fi

    s=${s//'\'/'\\'}
    ((escape_rbrace)) && s=${s//'}'/'\}'}
    s=${s//$'\b'/'\b'} s=${s//$'\f'/'\f'} s=${s//$'\r'/'\r'} s=${s//$'\t'/'\t'}

    # 如果替换后只剩可打印字符和换行，直接返回
    [[ $s != *[!$'\n'[:print:]]* ]] && { REPLY=$s ; return ; }

    # 慢速路径：字符串中至少有一个非换行的不可打印字符。
    # 可打印段和换行先整段搬走，只对残留控制字符逐字符计算码点。
    # 换行包含在 head 的字符类中，原样保留，不参与 \u 编码。
    while [[ $s == *[!$'\n'[:print:]]* ]]; do
        head=${s%%[!$'\n'[:print:]]*} REPLY+=$head s=${s:${#head}} ch=${s:0:1}

        # 这里 ch 不可能是换行：head 已将换行包含在可打印段内。
        # 显式按码点判断，不依赖 [[:cntrl:]] 对 C1 的 locale 行为：
        printf -v code '%d' "'$ch"
        if (( code < 32 || (code >= 127 && code <= 159) )); then
            printf -v hex '\\u%04x' "$code"
            REPLY+=$hex
        else
            REPLY+=$ch
        fi
        s=${s:1}
    done
    REPLY+=$s
}

#-------------------------------------------------------------------------------
# 原地去掉一个或多个变量的首尾空白（只处理 ASCII 空格、TAB、CR、LF）。
# @in  $1..=变量名
# @out $1..=去掉首尾 ASCII 空白后的对应变量
# @ret 0
str_trim () { str_ltrim "$@" ; str_rtrim "$@" ; }

#-------------------------------------------------------------------------------
# 原地去掉一个或多个变量的开头 ASCII 空白。
# @in  $1..=变量名
# @out $1..=去掉开头 ASCII 空白后的对应变量
# @ret 0
str_ltrim ()
{
    for((;$#;)) ; do
        printf -v "$1" '%s' "${!1#"${!1%%[!$' \t\r\n']*}"}"
        shift
    done
}

#-------------------------------------------------------------------------------
# 原地去掉一个或多个变量的结尾 ASCII 空白。
# @in  $1..=变量名
# @out $1..=去掉结尾 ASCII 空白后的对应变量
# @ret 0
str_rtrim ()
{
    for((;$#;)) ; do
        printf -v "$1" '%s' "${!1%"${!1##*[!$' \t\r\n']}"}"
        shift
    done
}

#-------------------------------------------------------------------------------

return 0

