#!/usr/bin/env bash
# Bash @a attribute expansion behavior for empty arrays and namerefs.
#
# This test intentionally pins the current Bash behavior:
#   - direct and scalar-name-indirect @a on empty uninitialized arrays
#   - nameref direct @a and nameref indirect (!) @a
#   - multi-level nameref chains and nested local -n scopes
#   - assigned-empty and nonempty arrays
#   - scalar attributes
#
# If a new Bash release changes one of these results, this test must fail so
# the @a workarounds in the library can be reviewed.

FAILS=0

check () {
    local label=$1 want=$2 got=$3
    if [[ "$want" == "$got" ]] ; then
        printf '  ok   %s\n' "$label"
    else
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: want=<%q> got=<%q>\n' "$label" "$want" "$got"
    fi
}

declare -a idx_uninit
declare -A assoc_uninit
declare -a idx_empty=()
declare -A assoc_empty=()
declare -a idx_full=(x)
declare -A assoc_full=([k]=v)
declare -r scalar_ro=1

k_idx_uninit=idx_uninit
k_assoc_uninit=assoc_uninit
k_idx_empty=idx_empty
k_assoc_empty=assoc_empty
k_idx_full=idx_full
k_assoc_full=assoc_full
k_scalar_ro=scalar_ro

check_uninitialized_arrays ()
{
    local -n ref_idx=idx_uninit
    local -n ref_assoc=assoc_uninit
    local direct_idx direct_assoc

    if ((BASH_VERSINFO[0] >= 5)) ; then
        direct_idx=a
        direct_assoc=A
    else
        direct_idx=''
        direct_assoc=''
    fi

    check 'uninit indexed direct' "$direct_idx" "${idx_uninit@a}"
    check 'uninit indexed scalar-name indirect' '' "${!k_idx_uninit@a}"
    check 'uninit indexed nameref direct' "$direct_idx" "${ref_idx@a}"
    check 'uninit indexed nameref indirect' a "${!ref_idx@a}"

    check 'uninit assoc direct' "$direct_assoc" "${assoc_uninit@a}"
    check 'uninit assoc scalar-name indirect' '' "${!k_assoc_uninit@a}"
    check 'uninit assoc nameref direct' "$direct_assoc" "${ref_assoc@a}"
    check 'uninit assoc nameref indirect' A "${!ref_assoc@a}"
}

check_multilevel_nameref_chains ()
{
    local -n chain_idx_1=idx_uninit
    local -n chain_idx_2=chain_idx_1
    local -n chain_idx_3=chain_idx_2
    local -n chain_idx_4=chain_idx_3
    local -n chain_idx_5=chain_idx_4

    check 'indexed 4-level nameref chain' a "${!chain_idx_4@a}"
    check 'indexed 5-level nameref chain' a "${!chain_idx_5@a}"

    local -n chain_assoc_1=assoc_uninit
    local -n chain_assoc_2=chain_assoc_1
    local -n chain_assoc_3=chain_assoc_2
    local -n chain_assoc_4=chain_assoc_3
    local -n chain_assoc_5=chain_assoc_4

    check 'assoc 4-level nameref chain' A "${!chain_assoc_4@a}"
    check 'assoc 5-level nameref chain' A "${!chain_assoc_5@a}"
}

check_nested_nameref_scopes ()
{
    local target=$1 expected=$2 depth=$3 start_depth=${4:-$3}
    local -n ref=$target

    if ((depth == 0)) ; then
        check "nested local -n depth $start_depth $target" "$expected" "${!ref@a}"
        return 0
    fi

    check_nested_nameref_scopes "$target" "$expected" $((depth - 1)) "$start_depth"
}

check_assigned_empty_arrays ()
{
    local -n ref_idx=idx_empty
    local -n ref_assoc=assoc_empty

    check 'assigned indexed direct' a "${idx_empty@a}"
    check 'assigned indexed scalar-name indirect' a "${!k_idx_empty@a}"
    check 'assigned indexed nameref direct' a "${ref_idx@a}"
    check 'assigned indexed nameref indirect' a "${!ref_idx@a}"

    check 'assigned assoc direct' A "${assoc_empty@a}"
    check 'assigned assoc scalar-name indirect' A "${!k_assoc_empty@a}"
    check 'assigned assoc nameref direct' A "${ref_assoc@a}"
    check 'assigned assoc nameref indirect' A "${!ref_assoc@a}"
}

check_full_arrays ()
{
    local -n ref_idx=idx_full
    local -n ref_assoc=assoc_full

    check 'full indexed direct' a "${idx_full@a}"
    check 'full indexed scalar-name indirect' a "${!k_idx_full@a}"
    check 'full indexed nameref direct' a "${ref_idx@a}"
    check 'full indexed nameref indirect' a "${!ref_idx@a}"

    check 'full assoc direct' A "${assoc_full@a}"
    check 'full assoc scalar-name indirect' A "${!k_assoc_full@a}"
    check 'full assoc nameref direct' A "${ref_assoc@a}"
    check 'full assoc nameref indirect' A "${!ref_assoc@a}"
}

check_scalar_attrs ()
{
    local -n ref_scalar=scalar_ro

    check 'scalar direct' r "${scalar_ro@a}"
    check 'scalar scalar-name indirect' r "${!k_scalar_ro@a}"
    check 'scalar nameref direct' r "${ref_scalar@a}"
    check 'scalar nameref indirect' r "${!ref_scalar@a}"
}

check_uninitialized_arrays
check_multilevel_nameref_chains
check_nested_nameref_scopes idx_uninit a 4
check_nested_nameref_scopes idx_uninit a 5
check_nested_nameref_scopes assoc_uninit A 4
check_nested_nameref_scopes assoc_uninit A 5
check_assigned_empty_arrays
check_full_arrays
check_scalar_attrs

if ((FAILS)) ; then
    printf '%d assertion(s) failed\n' "$FAILS" >&2
    exit 1
fi
echo 'PASS: Bash @a attribute behavior tests'
