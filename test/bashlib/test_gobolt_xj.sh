#!/usr/bin/env bash

. ../libs/test_utils.sh
. ../../src/bashlib/x.sh
. ../../src/bashlib/xe.sh
. ../../src/bashlib/xj.sh

if ! command -v gobolt >/dev/null 2>&1 ; then
    echo "SKIP: gobolt not found"
    exit 0
fi

WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/qq_gobolt_xj.XXXXXX") || {
    echo "SKIP: cannot create temporary directory"
    exit 0
}
trap 'rm -rf "$WORK_DIR"' EXIT

_test_fail ()
{
    printf 'FAIL at test line %s\n' "${BASH_LINENO[0]}" >&2
    log_test 0 1
    return 1
}

test_case_gobolt_version ()
{
    local ver
    ver=$(gobolt json -m v 2>/dev/null) || { _test_fail; return 1; }

    if [[ "$ver" == *"gjson version: "*"1.20.6"* &&
          "$ver" == *"sjson version: "*"1.2.11"* &&
          "$ver" == *"pretty version: "*"1.3.0"* ]] ; then
        log_test 1 1
    else
        _test_fail
    fi
}

test_case_gobolt_quote_delete ()
{
    # sjson #100: 删除以转义双引号开头的 key 不能产生非法 JSON，
    # 也不能静默删除前一个兄弟 key。
    local quote_key='"'
    local quote_prefix='"1'
    local file1="$WORK_DIR/q1.json"
    local file2="$WORK_DIR/q2.json"
    local file3="$WORK_DIR/q3.json"
    local out

    printf '%s' '{"\"":1}' > "$file1"
    gobolt json -m d -k file -i "$file1" -p "$quote_key" || { _test_fail; return 1; }
    out=$(gobolt json -m r -t txt -k file -i "$file1" 2>/dev/null)
    if [[ "$out" == '{}' ]] ; then
        log_test 1 1
    else
        _test_fail
    fi

    printf '%s' '{"before":0,"\"":1}' > "$file2"
    gobolt json -m d -k file -i "$file2" -p "$quote_key" || { _test_fail; return 1; }
    gobolt json -m r -t type -k file -i "$file2" -p before >/dev/null 2>&1
    if (( $? == 4 )) ; then
        log_test 1 2
    else
        _test_fail
    fi

    out=$(gobolt json -m r -t txt -k file -i "$file2" 2>/dev/null)
    if [[ "$out" != *'\"'* && "$out" == *before* ]] ; then
        log_test 1 3
    else
        _test_fail
    fi

    printf '%s' '{"\"1":2}' > "$file3"
    gobolt json -m d -k file -i "$file3" -p "$quote_prefix" || { _test_fail; return 1; }
    out=$(gobolt json -m r -t txt -k file -i "$file3" 2>/dev/null)
    if [[ "$out" == '{}' ]] ; then
        log_test 1 4
    else
        _test_fail
    fi
}

test_case_xj_quote_roundtrip ()
{
    local -A tree=()
    local -A tree2=()
    local json_out

    x_from_json tree '{"\"":1,"before":0}' || { _test_fail; return 1; }
    x_to_json tree || { _test_fail; return 1; }
    json_out=$REPLY

    x_from_json tree2 "$json_out" || { _test_fail; return 1; }
    if x_equals tree tree2 ; then
        log_test 1 1
    else
        _test_fail
    fi
}

test_case_xj_complex_roundtrip ()
{
    local json='
    {
      "before": 0,
      "\"": 1,
      "nested": {
        "arr": [null, true, false, 3.14, {}, []],
        "obj": {"x": 1, "deep": {"z": null}},
        "empty_obj": {},
        "empty_arr": []
      }
    }'
    local -A tree=()
    local -A tree2=()
    local json_out

    x_from_json tree "$json" || { _test_fail; return 1; }
    x_to_json tree || { _test_fail; return 1; }
    json_out=$REPLY
    x_from_json tree2 "$json_out" || { _test_fail; return 1; }

    if ! x_equals tree tree2 ; then
        _test_fail
        return 1
    fi
    log_test 1 1

    x_get_leaf tree "{nested}$X{arr}$X[0]$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "$X_VALUE_NULL" ]] || { _test_fail; return 1; }
    x_get_leaf tree "{nested}$X{arr}$X[1]$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "$X_VALUE_TRUE" ]] || { _test_fail; return 1; }
    x_get_leaf tree "{nested}$X{arr}$X[2]$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "$X_VALUE_FALSE" ]] || { _test_fail; return 1; }
    x_get_leaf tree "{nested}$X{arr}$X[3]$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "3.14$X" ]] || { _test_fail; return 1; }
    x_get_leaf tree "{nested}$X{obj}$X{deep}$X{z}$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "$X_VALUE_NULL" ]] || { _test_fail; return 1; }
    log_test 1 2

    x_get_node_type tree "{nested}$X{arr}$X[4]$X" path
    (( $? == X_NODE_KIND_OBJ_EMPTY )) || { _test_fail; return 1; }
    x_get_node_type tree "{nested}$X{arr}$X[5]$X" path
    (( $? == X_NODE_KIND_ARR_EMPTY )) || { _test_fail; return 1; }
    x_get_node_type tree "{nested}$X{empty_obj}$X" path
    (( $? == X_NODE_KIND_OBJ_EMPTY )) || { _test_fail; return 1; }
    x_get_node_type tree "{nested}$X{empty_arr}$X" path
    (( $? == X_NODE_KIND_ARR_EMPTY )) || { _test_fail; return 1; }
    log_test 1 3
}

test_case_xj_array_null_flat_holes ()
{
    local -A tree=()
    local -A rebuilt=()
    local -a flat=()
    local json_before json_after

    x_from_json tree '{"arr":[1,null,3]}' || { _test_fail; return 1; }
    x_to_flat_array tree "{arr}$X" flat || { _test_fail; return 1; }
    if (( ${#flat[@]} != 2 )) ||
       [[ -v 'flat[1]' ]] ||
       [[ "${flat[0]}" != "1$X" || "${flat[2]}" != "3$X" ]] ; then
        _test_fail
        return 1
    fi

    x_to_json tree || { _test_fail; return 1; }
    json_before=$REPLY

    x_init rebuilt "$X_TYPE_OBJ"
    x_flat_to_tree rebuilt "{arr}$X" flat || { _test_fail; return 1; }
    x_to_json rebuilt || { _test_fail; return 1; }
    json_after=$REPLY

    if [[ "$json_before" == "$json_after" ]] ; then
        log_test 1 1
    else
        _test_fail
        return 1
    fi
}

test_case_xj_number_text_roundtrip ()
{
    local -A tree=()
    local -A tree2=()
    local -A num_expected=()
    local -A str_expected=()
    local json_out fast_json slow_json json key

    json='
    {
      "zero": 0,
      "neg_zero": -0,
      "neg_zero_float": -0.0,
      "zero_exp": 0e0,
      "float": 1.0,
      "trailing_zero": 1.2300,
      "exp_lower": 1e3,
      "exp_upper": 1E+3,
      "exp_neg": 1e-3,
      "neg_exp": -1.5e-2,
      "big": 9007199254740993,
      "uint64": 18446744073709551615,
      "huge": 123456789012345678901234567890,
      "precise": 3.14159265358979323846264338327950288419716939937510,
      "tiny": 0.0000000000000000001,
      "exp_huge": 1e999,
      "nested": {
        "n": 1e3,
        "f": 1.0,
        "arr": [9007199254740993, 1.0, null, true, {}, []]
      },
      "null": null,
      "true": true,
      "false": false,
      "empty_obj": {},
      "empty_arr": [],
      "empty_str": "",
      "str_num": "9007199254740993",
      "str_float": "1.0",
      "str_exp": "1e3",
      "str_null": "null",
      "str_true": "true",
      "str_obj": "{}",
      "str_arr": "[]",
      "str_unicode": "中文",
      "str_esc": "a\"b\\c\n"
    }'

    num_expected=(
        [zero]="0$X"
        [neg_zero]="-0$X"
        [neg_zero_float]="-0.0$X"
        [zero_exp]="0e0$X"
        [float]="1.0$X"
        [trailing_zero]="1.2300$X"
        [exp_lower]="1e3$X"
        [exp_upper]="1E+3$X"
        [exp_neg]="1e-3$X"
        [neg_exp]="-1.5e-2$X"
        [big]="9007199254740993$X"
        [uint64]="18446744073709551615$X"
        [huge]="123456789012345678901234567890$X"
        [precise]="3.14159265358979323846264338327950288419716939937510$X"
        [tiny]="0.0000000000000000001$X"
        [exp_huge]="1e999$X"
    )
    str_expected=(
        [empty_str]=""
        [str_num]="9007199254740993"
        [str_float]="1.0"
        [str_exp]="1e3"
        [str_null]="null"
        [str_true]="true"
        [str_obj]="{}"
        [str_arr]="[]"
        [str_unicode]="中文"
        [str_esc]=$'a"b\\c\n'
    )

    x_from_json tree "$json" || { _test_fail; return 1; }

    for key in "${!num_expected[@]}" ; do
        x_get_leaf tree "{$key}$X" || { _test_fail; return 1; }
        [[ "$REPLY" == "${num_expected[$key]}" ]] || { _test_fail; return 1; }
    done
    for key in "${!str_expected[@]}" ; do
        x_get_leaf tree "{$key}$X" || { _test_fail; return 1; }
        [[ "$REPLY" == "${str_expected[$key]}" ]] || { _test_fail; return 1; }
    done

    x_get_leaf tree "{nested}$X{n}$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "1e3$X" ]] || { _test_fail; return 1; }
    x_get_leaf tree "{nested}$X{f}$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "1.0$X" ]] || { _test_fail; return 1; }
    x_get_leaf tree "{nested}$X{arr}$X[0]$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "9007199254740993$X" ]] || { _test_fail; return 1; }
    x_get_leaf tree "{nested}$X{arr}$X[1]$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "1.0$X" ]] || { _test_fail; return 1; }
    x_get_leaf tree "{nested}$X{arr}$X[2]$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "$X_VALUE_NULL" ]] || { _test_fail; return 1; }
    x_get_leaf tree "{nested}$X{arr}$X[3]$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "$X_VALUE_TRUE" ]] || { _test_fail; return 1; }
    x_get_node_type tree "{nested}$X{arr}$X[4]$X" path
    (( $? == X_NODE_KIND_OBJ_EMPTY )) || { _test_fail; return 1; }
    x_get_node_type tree "{nested}$X{arr}$X[5]$X" path
    (( $? == X_NODE_KIND_ARR_EMPTY )) || { _test_fail; return 1; }

    x_get_node_type tree "{null}$X" path
    (( $? == X_NODE_KIND_LEAF_NULL )) || { _test_fail; return 1; }
    x_get_node_type tree "{true}$X" path
    (( $? == X_NODE_KIND_LEAF )) || { _test_fail; return 1; }
    x_get_node_type tree "{false}$X" path
    (( $? == X_NODE_KIND_LEAF )) || { _test_fail; return 1; }
    x_get_node_type tree "{empty_obj}$X" path
    (( $? == X_NODE_KIND_OBJ_EMPTY )) || { _test_fail; return 1; }
    x_get_node_type tree "{empty_arr}$X" path
    (( $? == X_NODE_KIND_ARR_EMPTY )) || { _test_fail; return 1; }

    x_to_json tree || { _test_fail; return 1; }
    fast_json=$REPLY
    _x_to_json_slow tree || { _test_fail; return 1; }
    slow_json=$REPLY

    if [[ "$fast_json" != "$slow_json" ||
          "$fast_json" != *'"big": 9007199254740993'* ||
          "$fast_json" != *'"float": 1.0'* ||
          "$fast_json" != *'"exp_upper": 1E+3'* ||
          "$fast_json" != *'"neg_zero": -0'* ||
          "$fast_json" != *'"exp_huge": 1e999'* ||
          "$fast_json" != *'"str_num": "9007199254740993"'* ||
          "$fast_json" != *'"str_esc": "a\"b\\c\n"'* ]] ; then
        _test_fail
        return 1
    fi

    x_from_json tree2 "$fast_json" || { _test_fail; return 1; }
    if ! x_equals tree tree2 ; then
        _test_fail
        return 1
    fi
    log_test 1 1
}

test_case_xj_root_shapes ()
{
    local -A tree=()
    local -A tree2=()
    local json_out

    x_from_json tree '{}' || { _test_fail; return 1; }
    x_to_json tree || { _test_fail; return 1; }
    [[ "$REPLY" == '{}' ]] || { _test_fail; return 1; }

    x_from_json tree '[]' || { _test_fail; return 1; }
    x_to_json tree || { _test_fail; return 1; }
    [[ "$REPLY" == '[]' ]] || { _test_fail; return 1; }

    x_from_json tree '[1.0,1e3,9007199254740993,null,true,{},[]]' ||
        { _test_fail; return 1; }
    x_get_leaf tree "[0]$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "1.0$X" ]] || { _test_fail; return 1; }
    x_get_leaf tree "[1]$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "1e3$X" ]] || { _test_fail; return 1; }
    x_get_leaf tree "[2]$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "9007199254740993$X" ]] || { _test_fail; return 1; }

    x_to_json tree || { _test_fail; return 1; }
    json_out=$REPLY
    x_from_json tree2 "$json_out" || { _test_fail; return 1; }
    if ! x_equals tree tree2 ; then
        _test_fail
        return 1
    fi

    # 通过 bjson 路径选择空容器，根仍应是空容器。
    x_from_json tree '{"empty_obj":{},"empty_arr":[]}' empty_obj ||
        { _test_fail; return 1; }
    x_to_json tree || { _test_fail; return 1; }
    [[ "$REPLY" == '{}' ]] || { _test_fail; return 1; }

    x_from_json tree '{"empty_obj":{},"empty_arr":[]}' empty_arr ||
        { _test_fail; return 1; }
    x_to_json tree || { _test_fail; return 1; }
    [[ "$REPLY" == '[]' ]] || { _test_fail; return 1; }

    log_test 1 1
}

test_case_xj_number_flat_holes ()
{
    local -A tree=()
    local -A rebuilt=()
    local -a flat=()
    local json_before json_after

    x_from_json tree '{"arr":[1.0,null,1e3,9007199254740993]}' ||
        { _test_fail; return 1; }
    x_to_flat_array tree "{arr}$X" flat || { _test_fail; return 1; }

    if (( ${#flat[@]} != 3 )) ||
       [[ -v 'flat[1]' ]] ||
       [[ "${flat[0]}" != "1.0$X" ||
          "${flat[2]}" != "1e3$X" ||
          "${flat[3]}" != "9007199254740993$X" ]] ; then
        _test_fail
        return 1
    fi

    x_to_json tree || { _test_fail; return 1; }
    json_before=$REPLY
    x_init rebuilt "$X_TYPE_OBJ"
    x_flat_to_tree rebuilt "{arr}$X" flat || { _test_fail; return 1; }
    x_to_json rebuilt || { _test_fail; return 1; }
    json_after=$REPLY

    if [[ "$json_before" != "$json_after" ]] ; then
        _test_fail
        return 1
    fi
    log_test 1 1
}

test_case_gobolt_j_value_types ()
{
    local out

    out=$(printf '{}' | gobolt json -m w -k stdin -s '' -F one -M -- \
        :s 'j:"hello"' \
        :snum 'j:"123"' \
        :empty 'j:""' \
        :n 'j:123' \
        :f 'j:1.0' \
        :e 'j:1E+3' \
        :big 'j:9007199254740993' \
        :b 'j:true' \
        :z 'j:null' \
        :a 'j:[1,null,3]' \
        :o 'j:{"k":1}' \
        :eo 'j:{}' \
        :ea 'j:[]') || { _test_fail; return 1; }

    if [[ "$out" != *'"s":"hello"'* ||
          "$out" != *'"snum":"123"'* ||
          "$out" != *'"empty":""'* ||
          "$out" != *'"n":123'* ||
          "$out" != *'"f":1.0'* ||
          "$out" != *'"e":1E+3'* ||
          "$out" != *'"big":9007199254740993'* ||
          "$out" != *'"b":true'* ||
          "$out" != *'"z":null'* ||
          "$out" != *'"a":[1,null,3]'* ||
          "$out" != *'"o":{"k":1}'* ||
          "$out" != *'"eo":{}'* ||
          "$out" != *'"ea":[]'* ]] ; then
        _test_fail
        return 1
    fi

    out=$(printf '{}' | gobolt json -m w -k stdin -j '"hello"' -F one -P -- s) ||
        { _test_fail; return 1; }
    [[ "$out" == '{"s":"hello"}' ]] || { _test_fail; return 1; }

    out=$(printf '{}' | gobolt json -m w -k stdin -j '{"k":1}' -F one -P -- o) ||
        { _test_fail; return 1; }
    [[ "$out" == '{"o":{"k":1}}' ]] || { _test_fail; return 1; }

    out=$(printf '{}' | gobolt json -m w -k stdin -j '9007199254740993' -F one -P -- big) ||
        { _test_fail; return 1; }
    [[ "$out" == '{"big":9007199254740993}' ]] || { _test_fail; return 1; }

    log_test 1 1
}

test_case_gobolt_number_views ()
{
    local input='{"big":9007199254740993,"f":1.0,"e":1e3}'
    local raw one mul human sh trie scalar

    raw=$(printf '%s' "$input" | gobolt json -m r -t txt -k stdin -F raw 2>/dev/null)
    one=$(printf '%s' "$input" | gobolt json -m r -t txt -k stdin -F one 2>/dev/null)
    mul=$(printf '%s' "$input" | gobolt json -m r -t txt -k stdin -F mul 2>/dev/null)
    human=$(printf '%s' "$input" | gobolt json -m r -t txt -k stdin -F human 2>/dev/null)
    sh=$(printf '%s' "$input" | gobolt json -m r -t sh -k stdin 2>/dev/null)
    trie=$(printf '%s' "$input" | gobolt json -m r -t txt -k stdin -F trie -x "$X" 2>/dev/null)
    scalar=$(printf '1.0' | gobolt json -m r -t sh -k stdin 2>/dev/null)

    if [[ "$raw" != "$input" ||
          "$one" != *'"big":9007199254740993'* ||
          "$one" != *'"f":1.0'* ||
          "$one" != *'"e":1e3'* ||
          "$mul" != *'"big": 9007199254740993'* ||
          "$mul" != *'"f": 1.0'* ||
          "$mul" != *'"e": 1e3'* ||
          "$human" != *"i:9007199254740993"* ||
          "$human" != *"i:1.0"* ||
          "$human" != *"i:1e3"* ||
          "$sh" != *"i:9007199254740993"* ||
          "$sh" != *"i:1.0"* ||
          "$sh" != *"i:1e3"* ||
          "$trie" != *"9007199254740993"* ||
          "$trie" != *"1.0"* ||
          "$trie" != *"1e3"* ||
          "$scalar" != '1.0X' ]] ; then
        _test_fail
        return 1
    fi
    log_test 1 1
}

test_case_gobolt_complex_quote_delete ()
{
    local file="$WORK_DIR/complex.json"
    local out
    local -A tree=()

    printf '%s' '{
      "before": 0,
      "\"": 1,
      "nested": {
        "arr": [null, true, false, 3.14, {}, []],
        "obj": {"x": 1, "deep": {"z": null}},
        "empty_obj": {},
        "empty_arr": []
      }
    }' > "$file"

    gobolt json -m d -k file -i "$file" -p '"' || { _test_fail; return 1; }
    out=$(gobolt json -m r -t txt -k file -i "$file" 2>/dev/null)
    x_from_json tree "$out" || { _test_fail; return 1; }

    x_get_leaf tree "{before}$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "0$X" ]] || { _test_fail; return 1; }
    x_get_leaf tree "{nested}$X{arr}$X[1]$X" || { _test_fail; return 1; }
    [[ "$REPLY" == "$X_VALUE_TRUE" ]] || { _test_fail; return 1; }
    x_get_node_type tree "{nested}$X{arr}$X[4]$X" path
    (( $? == X_NODE_KIND_OBJ_EMPTY )) || { _test_fail; return 1; }
    x_get_node_type tree "{nested}$X{arr}$X[5]$X" path
    (( $? == X_NODE_KIND_ARR_EMPTY )) || { _test_fail; return 1; }
    x_get_leaf tree '{"}$X' >/dev/null 2>&1 && { _test_fail; return 1; }

    log_test 1 1
}

eval -- "$(AS_RUN_TEST_CASES)"
