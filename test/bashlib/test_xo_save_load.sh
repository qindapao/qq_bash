#!/usr/bin/env bash

. ../../src/bashlib/xoe.sh
. ../../src/bashlib/data.sh

FAILS=0
check () {
    local label=$1 want=$2 got=$3
    if [[ "$want" == "$got" ]] ; then
        printf '  ok   %-42s %s\n' "$label" "$got"
    else
        printf '  FAIL %-42s want=%q got=%q\n' "$label" "$want" "$got"
        FAILS=$((FAILS + 1))
    fi
}

# --- a minimal flat class hierarchy -------------------------------------
declare -gA SaveBaseObj=(
    ["{CLS}$X"]=SaveBase
    ["{SUP}$X"]=Base
    ["{FLT}$X"]=1
    ["{OBJMIX}$X"]=''
    [hp]=10
    [mixin_state]=''
)
declare -gA SaveObj=(
    ["{CLS}$X"]=Save
    ["{SUP}$X"]=SaveBase
    ["{FLT}$X"]=1
)
declare -gA XO_CLASS_FLAT_OBJ_VARS
XO_CLASS_FLAT_OBJ_VARS[SaveBaseObj]=1
XO_CLASS_FLAT_OBJ_VARS[SaveObj]=1
XO_CLASS_METHODS[SaveBase]='print born retire save_state load_state'
XO_CLASS_METHODS[Save]='print born retire'
SaveBase_born () { : ; }
SaveBase_retire () { : ; }
SaveBase_print () { : ; }
Save_born () { : ; }
Save_retire () { : ; }
Save_print () { : ; }

M_Save_ping () { REPLY='mixin-ok' ; }
M_Save__init () {
    local -n _s=$1
    _s[mixin_state]='init'
}
M_Save__cleanup () {
    local -n _s=$1
    _s[mixin_state]='clean'
}
XO_MIXIN_METHODS[M_Save]='ping'

# The child class has no hook; it must inherit the parent hook.
declare -g SAVE_HOOK_LOADED=0
SaveBase_save_state ()
{
    local -n _so=$1
    printf 'obj=%s\n' "$1" > "$2/hook_a"
    printf 'hp=%s\n' "${_so[hp]}" > "$2/hook_b"
}
SaveBase_load_state ()
{
    [[ -f "$2/hook_a" && -f "$2/hook_b" ]] || return 1
    SAVE_HOOK_LOADED=1
}

# User global hook: also writes multiple files and uses the helper.
declare -g -a GLOBAL_SOA=(1 2 3)
declare -g GLOBAL_COUNTER=7
declare -g GLOBAL_TEXT=$'line1\nline2'
my_save_hook ()
{
    local mode=$1 root=$2 hook_dir=$3
    case "$mode" in
    save)
        xo_save_declare "$hook_dir/vars.sh" \
            GLOBAL_SOA GLOBAL_COUNTER GLOBAL_TEXT
        printf 'side-a\n' > "$hook_dir/side_a"
        printf 'side-b\n' > "$hook_dir/side_b"
        ;;
    load)
        xo_load_declare "$hook_dir/vars.sh"
        [[ -f "$hook_dir/side_a" && -f "$hook_dir/side_b" ]] || return 1
        ;;
    esac
}

xo_init
xo_obj_born Save ; obj=$REPLY
declare -n live_ref=$obj
live_ref[hp]=42
xo_obj_mixin_add "$obj" M_Save || {
    echo 'FAIL: mixin add'
    exit 1
}

xo_data_born_arr ; data_handle=$REPLY
declare -n data_ref=$data_handle
data_ref[0]=alpha
data_ref[1]=beta

# A fired object lives in the resource market, not in XO_OBJ_POOL.
xo_obj_born Save ; market_obj=$REPLY
declare -n market_ref=$market_obj
xo_obj_fire "$market_obj"
market_ref[hp]=5

tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT

xo_save "$tmp/save" my_save_hook || {
    echo 'FAIL: xo_save'
    exit 1
}
exists=$([[ -f "$tmp/save/state.sh" ]] && echo 1 || echo 0)
check 'state file exists' 1 "$exists"
check 'state header version' '# qq_bash xo_save version:2' \
    "$(head -n 1 "$tmp/save/state.sh")"
exists=$(
    grep -q 'declare -g .*SaveObj' "$tmp/save/state.sh" &&
        echo 0 || echo 1
)
check 'class object not in state' 1 "$exists"
exists=$(grep -q '^object ' "$tmp/save/manifest.txt" && echo 0 || echo 1)
check 'manifest has no object rows' 1 "$exists"
exists=$([[ -f "$tmp/save/objects/$obj/hook_a" ]] && echo 1 || echo 0)
check 'object hook file a' 1 "$exists"
exists=$([[ -f "$tmp/save/objects/$obj/hook_b" ]] && echo 1 || echo 0)
check 'object hook file b' 1 "$exists"
exists=$([[ -f "$tmp/save/hooks/my_save_hook/side_a" ]] && echo 1 || echo 0)
check 'user hook file a' 1 "$exists"
exists=$([[ -f "$tmp/save/hooks/my_save_hook/side_b" ]] && echo 1 || echo 0)
check 'user hook file b' 1 "$exists"

# Mutate and destroy everything that should be restored.
SaveObj[hp]=99
live_ref[hp]=99
GLOBAL_SOA=(9 9)
GLOBAL_COUNTER=99
GLOBAL_TEXT=changed
xo_obj_bury "$obj"
xo_data_bury "$data_handle"

xo_load "$tmp/save" my_save_hook || {
    echo 'FAIL: xo_load'
    exit 1
}
declare -n obj_ref=$obj
check 'object restored' 42 "${obj_ref[hp]}"
check 'object in pool' Save "${XO_OBJ_POOL[$obj]}"
xo_obj_mixin_list "$obj"
check 'mixin list restored' M_Save "$REPLY"
xo_obj_call "$obj" ping
check 'mixin route restored' mixin-ok "$REPLY"
check 'mixin state restored' init "${obj_ref[mixin_state]}"
check 'class hook restored' 1 "$SAVE_HOOK_LOADED"
check 'user SOA restored' '1 2 3' "${GLOBAL_SOA[*]}"
check 'user counter restored' 7 "$GLOBAL_COUNTER"
GLOBAL_EXPECT=$'line1\nline2'
check 'user newline restored' "$GLOBAL_EXPECT" "$GLOBAL_TEXT"
exists=$([[ -v "${data_handle}[0]" ]] && echo 1 || echo 0)
check 'dataclass restored' 1 "$exists"
check 'dataclass value' alpha "${data_ref[0]}"
declare -n market_check=$market_obj
check 'market slot restored' "$market_obj" "${XO_RES_MARKET[Save|0]:-}"
check 'market value restored' 5 "${market_check[hp]}"

# Hook list must match the manifest.
xo_load "$tmp/save" 2>/dev/null
check 'hook list mismatch rejected' 1 "$(( $? != 0 ))"

# Version mismatch must fail before mutating.
cp -a "$tmp/save" "$tmp/bad"
sed -i '1s/version:2/version:3/' "$tmp/bad/state.sh"
xo_load "$tmp/bad" my_save_hook 2>/dev/null
check 'version mismatch rejected' 1 "$(( $? != 0 ))"

if ((FAILS)); then
    printf '%d assertion(s) failed\n' "$FAILS"
    exit 1
fi
echo 'PASS: xo_save/xo_load'
