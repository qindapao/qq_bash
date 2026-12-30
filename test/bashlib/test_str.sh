#!/usr/bin/env bash

. ../../src/bashlib/str.sh
. ../libs/test_utils.sh

test_case1 ()
{
    local demo_str='*1*a*b'
    str_count "$demo_str" '*' ; local str_count=$REPLY
    if [[ "$str_count" == '3' ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi

    local demo_str="我是中文hahah中文文"
    str_count "$demo_str" '中文' ; local str_count=$REPLY
    if [[ "$str_count" == '2' ]] ; then
        log_test 1 2
    else
        log_test 0 2 ; return 1
    fi

    local demo_str="我是中文hahah中文文"
    str_count "$demo_str" '中x文' ; local str_count=$REPLY
    if [[ "$str_count" == '0' ]] ; then
        log_test 1 3
    else
        log_test 0 3 ; return 1
    fi

    local demo_str=""
    str_count "$demo_str" '中x文' ; local str_count=$REPLY
    if [[ "$str_count" == '-1' ]] ; then
        log_test 1 4
    else
        log_test 0 4 ; return 1
    fi

    return 0
}

test_case2 ()
{
    local str1=''
    local sep1=''
    local str2='xxyykkyy23'
    local sep2="904"
    local sep3='yy'
    local str3='xxyy'
    local str4='m1m2mmm'
    local sep4='m'
    local str5=$'\034\035\036\037m1m2mmm'
    local sep5='m'
    
    local -a arr1=() arr2=() arr3=() arr4=()
    local -a arr5=() arr6=() arr7=() arr8=() arr9=() arr10=()

    str_split arr1 "$str1" "$sep1"
    str_split arr2 "$str1" "$sep2"
    str_split arr3 "$str2" "$sep1"
    str_split arr4 "$str2" "$sep2"
    str_split arr5 "$str2" "$sep3"
    str_split arr6 "$str3" "$sep1"
    str_split arr7 "$str3" "$sep2"
    str_split arr8 "$str3" "$sep3"
    str_split arr9 "$str4" "$sep4"
    str_split arr10 "$str5" "$sep5"

    # declare -p arr1 arr2 arr3 arr4 arr5 arr6 arr7 arr8
    
    local -a arr1_s=()
    local -a arr2_s=()
    local -a arr3_s=([0]="x" [1]="x" [2]="y" [3]="y" [4]="k" [5]="k" [6]="y" [7]="y" [8]="2" [9]="3")
    local -a arr4_s=([0]="xxyykkyy23")
    local -a arr5_s=([0]="xx" [1]="kk" [2]="23")
    local -a arr6_s=([0]="x" [1]="x" [2]="y" [3]="y")
    local -a arr7_s=([0]="xxyy")
    local -a arr8_s=([0]="xx")
    local -a arr9_s=([0]="" [1]="1" [2]="2" [3]="" [4]="")
    local -a arr10_s=(
        [0]=$'\034\035\036\037' [1]="1" [2]="2" [3]="" [4]=""
    )

    if  assert_array a arr1 arr1_s &&
        assert_array a arr2 arr2_s &&
        assert_array a arr3 arr3_s &&
        assert_array a arr4 arr4_s &&
        assert_array a arr5 arr5_s &&
        assert_array a arr6 arr6_s &&
        assert_array a arr7 arr7_s &&
        assert_array a arr8 arr8_s &&
        assert_array a arr9 arr9_s &&
        assert_array a arr10 arr10_s ; then
        log_test 1 4
    else
        log_test 0 4 ; return 1
    fi

    return 0
}

test_case3 ()
{
    local str1=$'a:;b:;c ggg \n \tge :;:;e'
    str_cut "$str1" ':;' 0;   local get_str1=${REPLY}
    str_cut "$str1" ':;' 1;   local get_str2=${REPLY}
    str_cut "$str1" ':;' 2;   local get_str3=${REPLY}
    str_cut "$str1" ':;' 3;   local get_str4=${REPLY}
    str_cut "$str1" ':;' 4;   local get_str5=${REPLY}
    str_cut "$str1" ':;' 5;   local get_str6=${REPLY}
    str_cut "$str1" ':x' 0;   local get_str7=${REPLY}
    str_cut "$str1" ':x' 1;   local get_str8=${REPLY}
    str_cut "$str1" '' 3;     local get_str9=${REPLY}

    str_cut "$str1" ':;' -1;   local get_str10=${REPLY}
    str_cut "$str1" ':;' -2;   local get_str11=${REPLY}
    str_cut "$str1" ':;' -3;   local get_str12=${REPLY}
    str_cut "$str1" ':;' -4;   local get_str13=${REPLY}
    str_cut "$str1" ':;' -5;   local get_str14=${REPLY}
    str_cut "$str1" ':;' -6;   local get_str15=${REPLY}
    str_cut "$str1" ':x' -1;   local get_str16=${REPLY}
    str_cut "$str1" ':x' -2;   local get_str17=${REPLY}
    str_cut "$str1" ''   -4;   local get_str18=${REPLY}

    if  [[ "$get_str1" == 'a' ]] &&
        [[ "$get_str2" == 'b' ]] &&
        [[ "$get_str3" == $'c ggg \n \tge ' ]] &&
        [[ "$get_str4" == '' ]] &&
        [[ "$get_str5" == 'e' ]] &&
        [[ "$get_str6" == '' ]] &&
        [[ "$get_str7" == "$str1" ]] &&
        [[ "$get_str8" == '' ]] &&
        [[ "$get_str9" == '' ]] &&
        [[ "$get_str10" == 'e' ]] &&
        [[ "$get_str11" == '' ]] &&
        [[ "$get_str12" == $'c ggg \n \tge ' ]] &&
        [[ "$get_str13" == 'b' ]] &&
        [[ "$get_str14" == 'a' ]] &&
        [[ "$get_str15" == '' ]] &&
        [[ "$get_str16" == "$str1" ]] &&
        [[ "$get_str17" == '' ]] &&
        [[ "$get_str18" == '' ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi
    
    # 1. 字符串以分隔符开头
    str_cut ":;a:;b" ":;" 0 ; local get_str19=${REPLY}   # => ''
    str_cut ":;a:;b" ":;" 1 ; local get_str20=${REPLY}   # => 'a'

    # 2. 字符串以分隔符结尾
    str_cut "a:;b:;" ":;" -1 ; local get_str21=${REPLY}  # => ''

    # 3. 多个连续分隔符
    str_cut "a:;:;:;b" ":;" 1 ; local get_str22=${REPLY} # => ''
    str_cut "a:;:;:;b" ":;" 2 ; local get_str23=${REPLY} # => ''
    str_cut "a:;:;:;b" ":;" 3 ; local get_str24=${REPLY} # => 'b'

    # 4. 特殊字符分隔符
    str_cut       "a.*b.*c" '.*' 1 ;   local get_str25=${REPLY}  # => 'b'
    awk_cut_regex "a.*b.*c" '.*' 1 ;   local get_str26=${REPLY}  # => ''

    # 5. 字段包含分隔符子串
    str_cut "abc:;def:;ghi:;jkl:;mno:;xyz" ":;" 5 ; local get_str27=${REPLY} # => 'xyz'

    # 6. 空字符串
    str_cut "" ":;" 0 ; local get_str28=${REPLY}         # => ''

    if [[ "$get_str19" == '' ]] &&
        [[ "$get_str20" == 'a' ]] &&
        [[ "$get_str21" == '' ]] &&
        [[ "$get_str22" == '' ]] &&
        [[ "$get_str23" == '' ]] &&
        [[ "$get_str24" == 'b' ]] &&
        [[ "$get_str25" == 'b' ]] &&
        [[ "$get_str26" == '' ]] &&
        [[ "$get_str27" == 'xyz' ]] &&
        [[ "$get_str28" == '' ]] ; then
        log_test 1 2
    else
        log_test 0 2 ; return 1
    fi

    return 0
}

test_case4 ()
{
    local str=$'ggeeg:gege\nge;g \tgeg te中文t不对 aew:geeg ge;geg:'
    str_cuts "$str" ':' 1 ';' -1 ; local get_str=${REPLY}
    if [[ "$get_str" == $'g \tgeg te中文t不对 aew' ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi

    str_cuts "$str" ':' 1 ';' -1 '中文' 1 ; local get_str1=${REPLY}
    if [[ "$get_str1" == $'t不对 aew' ]] ; then
        log_test 1 2
    else
        log_test 0 2 ; return 1
    fi

    return 0
}

test_case5 ()
{
    local i str
    for i in {0..70} ; do
        rand_str
        str+=${REPLY}
    done
    str_cut "$str" ':' 89 ; local get_str=${REPLY}
    # awk here is the fastest in transmitting data through pipes.
    # <<< On the contrary, it is slower
    get_str_awk=$( printf '%s' "$str" | awk -F ':' '{print $90}' )
    
    if [[ "$get_str" == "$get_str_awk" ]] ; then
        log_test 1 1
    else
        log_test 0 2 ; return 1
    fi
    return 0
}

test_case6 ()
{
    local str1= str2=

    str_repeat 'x*y' 1000000 ; str2=${REPLY}
    if  [[ "${#str2}" == '3000000' ]] && 
        [[ "${str2:0:6}" == 'x*yx*y' ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi
    return 0
}

test_case7 ()
{
    local my_str="ee中中😊😊"
    str_bytes "$my_str" ; local -i bytes_num=$REPLY
    if (( bytes_num == (2+3*2+4*2) )) ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi

    return 0
}

test_case8 ()
{
    local LC_ALL=en_US.UTF-8
    local LANG=en_US.UTF-8
    local my_str='xgeg中文2233svsg23中文2233'

    str_index_of "$my_str" '中文' 1 ; local -i index1=${REPLY}
    str_index_of "$my_str" '中文' 2 ; local -i index2=${REPLY}
    str_index_of "$my_str" '中文' 3 ; local -i index3=${REPLY}
    
    if [[ "$index1" == '4' && "$index2" == '16' && "$index3" == '-1' ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi

    return 0
}

test_case9 ()
{
    local str=$'gege\nge中文ge 12\t gege 2e\nge中文ge 12\t g中\n ge\t文e\nge中文ge 12\t g不对'
    local sep=$'e\nge中文ge 12\t g'
    str_cut "$str" "$sep"  0;      local get_str1=${REPLY}
    str_cut "$str" "$sep"  1;      local get_str2=${REPLY}
    str_cut "$str" "$sep"  2;      local get_str3=${REPLY}
    str_cut "$str" "$sep"  3;      local get_str4=${REPLY}
    str_cut "$str" "$sep"  4;      local get_str5=${REPLY}
    str_cut "$str" "$sep"  5;      local get_str6=${REPLY}
    str_cut "$str" "$sep" -1;      local get_str7=${REPLY}
    str_cut "$str" "$sep" -2;      local get_str8=${REPLY}
    str_cut "$str" "$sep" -3;      local get_str9=${REPLY}
    str_cut "$str" "$sep" -4;      local get_str10=${REPLY}
    str_cut "$str" "$sep" -5;      local get_str11=${REPLY}
    str_cut "$str" "$sep" -6;      local get_str12=${REPLY}

    declare -- get_str1_s="geg"
    declare -- get_str2_s="ege 2"
    declare -- get_str3_s=$'中\n ge\t文'
    declare -- get_str4_s="不对"
    declare -- get_str5_s=""
    declare -- get_str6_s=""
    declare -- get_str7_s="不对"
    declare -- get_str8_s=$'中\n ge\t文'
    declare -- get_str9_s="ege 2"
    declare -- get_str10_s="geg"
    declare -- get_str11_s=""
    declare -- get_str12_s=""
    
    if  [[ "$get_str1" == "$get_str1_s" ]] &&
        [[ "$get_str2" == "$get_str2_s" ]] &&
        [[ "$get_str3" == "$get_str3_s" ]] &&
        [[ "$get_str4" == "$get_str4_s" ]] &&
        [[ "$get_str5" == "$get_str5_s" ]] &&
        [[ "$get_str6" == "$get_str6_s" ]] &&
        [[ "$get_str7" == "$get_str7_s" ]] &&
        [[ "$get_str8" == "$get_str8_s" ]] &&
        [[ "$get_str9" == "$get_str9_s" ]] &&
        [[ "$get_str10" == "$get_str10_s" ]] &&
        [[ "$get_str11" == "$get_str11_s" ]] &&
        [[ "$get_str12" == "$get_str12_s" ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi
    return 0
}

test_case10 ()
{
    local test_str=$'中文\nxxx是对的的确是对的\n哥哥xxx'
    local part1 part2 part3

    awk_cut "$test_str" '对的' 0 ; part1=$REPLY
    awk_cut "$test_str" '对的' 1 ; part2=$REPLY
    awk_cut "$test_str" '对的' 2 ; part3=$REPLY

    if [[ "$part1" == $'中文\nxxx是' ]] &&
        [[ "$part2" == "的确是" ]] &&
        [[ "$part3" == $'\n哥哥xxx' ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi

    return 0
}

test_case11 ()
{
    if ((BASH_VERSINFO[0] < 5)) ; then
        log_test 1 1
        return 0
    fi

    local result
    local -i pass=0 fail=0
    local -a fail_msgs=()

    local bs='\'   # 用于安全构造字面反斜杠

    _t11_check ()
    {
        local _name=$1 _expected=$2
        if [[ "$result" == "$_expected" ]]; then
            ((pass++))
        else
            ((fail++))
            fail_msgs+=("$_name: got [$result], expected [$_expected]")
        fi
    }

    # ---- 1. 快速路径：纯 ASCII + 换行 ----
    local input1=$'hello\nworld'
    str_escape_keep_nl "$input1"
    result=$REPLY
    _t11_check "case1_ascii_nl" "$input1"

    # ---- 2. 快速路径：含中文 ----
    local input2=$'我是中文hahah中\n\n文文'
    str_escape_keep_nl "$input2"
    result=$REPLY
    _t11_check "case2_chinese" "$input2"

    # ---- 3. 快速路径：空字符串 ----
    str_escape_keep_nl ""
    result=$REPLY
    _t11_check "case3_empty" ""

    # ---- 4. 中速路径：反斜杠 ----
    local input4="a${bs}b${bs}c"
    local expected4="a${bs}${bs}b${bs}${bs}c"
    str_escape_keep_nl "$input4"
    result=$REPLY
    _t11_check "case4_backslash" "$expected4"

    # ---- 5. 中速路径：\b \f \r \t ----
    local input5=$'a\bb\fc\rd\te'
    local expected5="a${bs}bb${bs}fc${bs}rd${bs}te"
    str_escape_keep_nl "$input5"
    result=$REPLY
    _t11_check "case5_ctrl_shorthand" "$expected5"

    # ---- 6. 慢速路径：C0 控制字符 (\x01, \x02) ----
    local input6=$'a\x01b\x02c'
    local expected6="a${bs}u0001b${bs}u0002c"
    str_escape_keep_nl "$input6"
    result=$REPLY
    _t11_check "case6_c0" "$expected6"

    # ---- 7. 慢速路径：DEL (\x7f) ----
    local input7=$'a\x7fb'
    local expected7="a${bs}u007fb"
    str_escape_keep_nl "$input7"
    result=$REPLY
    _t11_check "case7_del" "$expected7"

    # ---- 8. 慢速路径：C1 (CSI \x9b) ----
    # 在 UTF-8 环境下 0x9b 是非法的，但函数应该能按码点正确处理
    local input8=$'a\x9bb'
    local expected8="a${bs}u009bb"
    str_escape_keep_nl "$input8"
    result=$REPLY
    _t11_check "case8_c1_csi" "$expected8"

    # ---- 9. 慢速路径：单引号不崩溃 ----
    local input9=$'a\'b\x01c'
    local expected9="a'b${bs}u0001c"
    str_escape_keep_nl "$input9"
    result=$REPLY
    _t11_check "case9_quote" "$expected9"

    # ---- 10. 混合场景：中文 + 反斜杠 + Tab + C0 + 单引号 + 双引号 + 换行符 ----
    local input10=$'中文\\n\t\x01单引\'引号\nxx\n"'
    local expected10=$'中文\\\\n\\t\\u0001单引\'引号\nxx\n"'
    str_escape_keep_nl "$input10"
    result=$REPLY
    _t11_check "case10_mixed" "$expected10"

   # ---- 11. 慢速路径：单引号 + C0（确保 printf 容错生效） ----
    local input11=$'\'\x01\''
    local expected11="'${bs}u0001'"
    str_escape_keep_nl "$input11"
    result=$REPLY
    _t11_check "case11_quote_c0" "$expected11" 

    # ---- 12. 终极混合大用例：包含所有控制字符（C0 / DEL / C1）----
    local input12=$'中文abc\\\n\t\r\b\f单\'双"\x01\x02\x03\x04\x05\x06\x07\x0B\x0E\x0F\x10\x11\x12\x13\x14\x15\x16\x17\x18\x19\x1A\x1B\x1C\x1D\x1E\x1F\x7F'
    local expected12=$'中文abc\\\\\n\\t\\r\\b\\f单\'双"\\u0001\\u0002\\u0003\\u0004\\u0005\\u0006\\u0007\\u000b\\u000e\\u000f\\u0010\\u0011\\u0012\\u0013\\u0014\\u0015\\u0016\\u0017\\u0018\\u0019\\u001a\\u001b\\u001c\\u001d\\u001e\\u001f\\u007f'

    # 动态追加合法的 UTF-8 C1 控制字符 (\xC2\x80 到 \xC2\x9F)
    local i hex
    for i in {128..159}; do
        printf -v hex '%02x' "$i"
        input12+=$(printf "\\xC2\\x$hex")
        printf -v hex '\\u%04x' "$i"
        expected12+="$hex"
    done

    str_escape_keep_nl "$input12"

    result=$REPLY
    _t11_check "case12_ultimate_all_ctrls" "$expected12"

    # ---- 汇总 ----
    if (( fail == 0 )); then
        log_test 1 11
    else
        local m
        for m in "${fail_msgs[@]}"; do
            echo "$m" >&2
        done
        log_test 0 11
        return 1
    fi

    return 0
}

test_case12 ()
{
    local str_normal='hello 中文 a => b'
    local TestCase12_str1
    str_escape_keep_nl "$str_normal"
    TestCase12_str1=$REPLY
    str_unescape "$TestCase12_str1" ; str_after1=$REPLY REPLY=

    if [[ "$str_normal" == "$str_after1" ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi

    local str_special=$'A\\B\n不对\t\r是对\b\f中\034中文\u0080gegeg\u009f\\x\\u12\\n\\u4e2d tail\\'
    local TestCase12_str
    str_escape_keep_nl "$str_special"
    TestCase12_str=$REPLY
    str_unescape "$TestCase12_str" ; str_after=$REPLY REPLY=

    if [[ "$str_special" == "$str_after" ]] ; then
        log_test 1 2
    else
        log_test 0 2 ; return 1
    fi
}

test_case_escape_keep_nl ()
{
    if ((BASH_VERSINFO[0] < 5)) ; then
        log_test 1 1
        return 0
    fi

    local s v

    # 1. 快速路径：纯可打印 + 中文 + 含 }，原样返回（值版不碰 }）
    s='hello 中文 {"a":1}'
    str_escape_keep_nl "$s"
    v=$REPLY
    if [[ "$v" == "$s" ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi

    # 2. 反斜杠 → \\（含字面 \} 也只转 \，不碰 }）
    s='a\}b'
    str_escape_keep_nl "$s"
    v=$REPLY
    if [[ "$v" == 'a\\}b' ]] ; then
        log_test 1 2
    else
        log_test 0 2 ; return 1
    fi

    # 3. 简写：\b \f \r \t
    s=$'x\by\fz\rw\t'
    str_escape_keep_nl "$s"
    v=$REPLY
    if [[ "$v" == 'x\by\fz\rw\t' ]] ; then
        log_test 1 3
    else
        log_test 0 3 ; return 1
    fi

    # 4. C0/C1 → \uXXXX；真换行保留
    s=$'\x01\n\x9c'
    str_escape_keep_nl "$s"
    v=$REPLY
    if [[ "$v" == $'\\u0001\n\\u009c' ]] ; then
        log_test 1 4
    else
        log_test 0 4 ; return 1
    fi
}

test_case_escape_key ()
{
    if ((BASH_VERSINFO[0] < 5)) ; then
        log_test 1 1
        return 0
    fi

    local s v

    # 1. 快速路径：无 \ 无 } 无控制符
    s='plain key 中文'
    str_escape_key "$s"
    v=$REPLY
    if [[ "$v" == "$s" ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi

    # 2. } → \}（值版不转，key 版转，这是分叉点）
    s='a}b'
    str_escape_key "$s"
    v=$REPLY
    if [[ "$v" == 'a\}b' ]] ; then
        log_test 1 2
    else
        log_test 0 2 ; return 1
    fi

    # 3. 顺序验证：字面 \} 必须变 \\\}（\ 先于 } 转）
    s='a\}b'
    str_escape_key "$s"
    v=$REPLY
    if [[ "$v" == 'a\\\}b' ]] ; then
        log_test 1 3
    else
        log_test 0 3 ; return 1
    fi

    # 4. 控制字符照常处理，} 也转
    s=$'x\ty}z'
    str_escape_key "$s"
    v=$REPLY
    if [[ "$v" == 'x\ty\}z' ]] ; then
        log_test 1 4
    else
        log_test 0 4 ; return 1
    fi
}

test_case_escape_slow_path ()
{
    if ((BASH_VERSINFO[0] < 5)) ; then
        log_test 1 1
        return 0
    fi

    local s v expected

    # 1. ASCII 段 + C0 + 换行 + C1
    s=$'abc\x01def\nghi\x9c'
    str_escape_keep_nl "$s"
    v=$REPLY
    expected='abc\u0001def'$'\n''ghi\u009c'
    if [[ "$v" != "$expected" ]] ; then
        log_test 0 1 ; return 1
    fi

    # 2. DEL 与 C1 边界，且控制字符之间仍有 ASCII 段
    s=$'A\x7fB\x80C\x9fD'
    str_escape_keep_nl "$s"
    v=$REPLY
    expected='A\u007fB\u0080C\u009fD'
    if [[ "$v" != "$expected" ]] ; then
        log_test 0 2 ; return 1
    fi

    # 3. key 版的 \ 和 } 与慢路径控制字符混排
    s=$'a\\}b\x01\n中}'
    str_escape_key "$s"
    v=$REPLY
    expected='a\\\}b\u0001'$'\n''中\}'
    if [[ "$v" != "$expected" ]] ; then
        log_test 0 3 ; return 1
    fi

    # 4. 中速路径已处理的简写不应在慢路径被再次编码
    s=$'x\ty\rz\bw\x01'
    str_escape_keep_nl "$s"
    v=$REPLY
    expected='x\ty\rz\bw\u0001'
    if [[ "$v" != "$expected" ]] ; then
        log_test 0 4 ; return 1
    fi

    # 5. 长 ASCII 段绕过慢路径，控制字符仍按码点编码
    local prefix
    prefix=$(printf 'a%.0s' {1..4096})
    s=${prefix}$'\x01tail'
    str_escape_keep_nl "$s"
    v=$REPLY
    expected=${prefix}'\u0001tail'
    if [[ "$v" != "$expected" ]] ; then
        log_test 0 5 ; return 1
    fi

    log_test 1 1
}

test_case_str_unescape ()
{
    if ((BASH_VERSINFO[0] < 5)) ; then
        log_test 1 1
        return 0
    fi

    local s='A\\B\}C\nD\bE\fF\rG\tH\u4e2d\u001c\q\u12 tail\'
    local expect=$'A\\B}C\nD\bE\fF\rG\tH中\034\\q\\u12 tail\\'
    str_unescape "$s"
    if [[ "$REPLY" == "$expect" ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi
}


test_case_decimal_validators ()
{
    local -a pos_ok=(0 1 10 12345) \
             pos_bad=('' 00 01 -1 +1 1a ' 1' '1 ' $'1\n' '１２３') \
             int_ok=(0 1 -1 -10 -999) \
             int_bad=('' -0 -00 --1 - +1 01 1.2 ' 1' '1 ' $'1\n' '１２３')
    local v

    for v in "${pos_ok[@]}" ; do
        str_is_decimal_positive_int "$v" || { log_test 0 1 ; return 1 ; }
    done
    for v in "${pos_bad[@]}" ; do
        str_is_decimal_positive_int "$v" && { log_test 0 2 ; return 1 ; }
    done
    for v in "${int_ok[@]}" ; do
        str_is_decimal_int "$v" || { log_test 0 3 ; return 1 ; }
    done
    for v in "${int_bad[@]}" ; do
        str_is_decimal_int "$v" && { log_test 0 4 ; return 1 ; }
    done

    log_test 1 1
}

test_case_str_cut_index_status ()
{
    local rc longstr
    longstr=$(printf 'a%.0s' {1..4000})

    str_cut 'abc' ':' 9
    rc=$?
    if (( rc != 0 )) || [[ -n "$REPLY" ]] ; then log_test 0 1 ; return 1 ; fi

    str_cut "${longstr}:b" ':' 9
    rc=$?
    if (( rc != 0 )) || [[ -n "$REPLY" ]] ; then log_test 0 2 ; return 1 ; fi

    str_index_of 'abc' 'zz'
    rc=$?
    if (( rc == 0 )) || [[ "$REPLY" != -1 ]] ; then log_test 0 3 ; return 1 ; fi

    str_index_of "${longstr}bc" 'zz'
    rc=$?
    if (( rc == 0 )) || [[ "$REPLY" != -1 ]] ; then log_test 0 4 ; return 1 ; fi

    str_index_of 'abc' 'b'
    rc=$?
    if (( rc != 0 )) || [[ "$REPLY" != 1 ]] ; then log_test 0 5 ; return 1 ; fi

    str_index_of "${longstr}bc" 'bc'
    rc=$?
    if (( rc != 0 )) || [[ "$REPLY" != 4000 ]] ; then log_test 0 6 ; return 1 ; fi

    str_index_of 'abc' ''
    rc=$?
    if (( rc == 0 )) || [[ "$REPLY" != -1 ]] ; then log_test 0 7 ; return 1 ; fi

    awk_cut 'a::b' ':' 1
    rc=$?
    if (( rc != 0 )) || [[ -n "$REPLY" ]] ; then log_test 0 8 ; return 1 ; fi

    awk_cut 'a::b' ':' 9
    rc=$?
    if (( rc != 0 )) || [[ -n "$REPLY" ]] ; then log_test 0 9 ; return 1 ; fi

    awk_cut_regex 'a1b22c' '[0-9]+' 1
    rc=$?
    if (( rc != 0 )) || [[ "$REPLY" != 'b' ]] ; then log_test 0 10 ; return 1 ; fi

    awk_cut_regex 'a1b22c' '[0-9]+' 9
    rc=$?
    if (( rc != 0 )) || [[ -n "$REPLY" ]] ; then log_test 0 11 ; return 1 ; fi

    awk_str_index_of 'abc' 'zz'
    rc=$?
    if (( rc == 0 )) || [[ "$REPLY" != -1 ]] ; then log_test 0 12 ; return 1 ; fi

    awk_str_index_of 'abc' ''
    rc=$?
    if (( rc == 0 )) || [[ "$REPLY" != -1 ]] ; then log_test 0 13 ; return 1 ; fi

    log_test 1 1
}

test_case_str_trim ()
{
    local v v2

    v=$' \t\r\nabc \t\r\n'
    str_trim v
    [[ "$v" == 'abc' ]] || { log_test 0 1 ; return 1 ; }

    v=$'\t abc \r\n'
    str_ltrim v
    [[ "$v" == $'abc \r\n' ]] || { log_test 0 2 ; return 1 ; }

    v=$'\t abc \r\n'
    str_rtrim v
    [[ "$v" == $'\t abc' ]] || { log_test 0 3 ; return 1 ; }

    v=$' \t\r\n'
    str_trim v
    [[ -z "$v" ]] || { log_test 0 4 ; return 1 ; }

    v='abc'
    str_trim v
    [[ "$v" == 'abc' ]] || { log_test 0 5 ; return 1 ; }

    v=$' \t left \r\n'
    v2=$'  right  '
    str_trim v v2
    [[ "$v" == 'left' && "$v2" == 'right' ]] || {
        log_test 0 6 ; return 1 ;
    }

    v=$' \t left \r\n'
    v2=$'  right  '
    str_ltrim v v2
    [[ "$v" == $'left \r\n' && "$v2" == 'right  ' ]] || {
        log_test 0 7 ; return 1 ;
    }

    v=$' \t left \r\n'
    v2=$'  right  '
    str_rtrim v v2
    [[ "$v" == $' \t left' && "$v2" == '  right' ]] || {
        log_test 0 8 ; return 1 ;
    }

    str_trim
    (( $? == 0 )) || { log_test 0 9 ; return 1 ; }

    log_test 1 1
}

# step_test 12
eval -- "$(AS_RUN_TEST_CASES)"

