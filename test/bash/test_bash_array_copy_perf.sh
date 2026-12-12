#!/usr/bin/env bash
#
# Bash 5.4 release probe: array compound-assignment performance.
#
# Historical context: ble.sh observed a slowdown for
#     dst=("${src[@]}")
# in some Bash 5.1/5.2 builds and used an eval-based workaround.
# Bash 5.3 has been tested here as a baseline; re-run this on 5.4.
#
# This script reports timings and validates lengths. It deliberately does not
# fail on an absolute time threshold: the baseline is machine-dependent.
# Requires Bash >= 5.3; older shells are skipped.

N=${1:-50000}
REPS=${2:-5}

if (( BASH_VERSINFO[0] * 1000 + BASH_VERSINFO[1] < 5003 )) ; then
    printf 'SKIP: requires bash >= 5.3 (current %s)\n' "$BASH_VERSION"
    exit 0
fi

LC_ALL=C

declare -a SRC=()
declare -A ASSOC=()
declare -a DST=()
declare -i i t0 t1

for ((i=0;i<N;i++)); do
    SRC[i]=$i
    ASSOC["k$i"]=$i
done

# Warm the destination allocation before measuring. Without this, the first
# benchmark pays for page allocation and looks artificially slower than the
# ones that reuse the already-sized array.
DST=("${SRC[@]}")

now_us ()
{
    REPLY=$(( ${EPOCHREALTIME/./} ))
}

bench () {
    local label=$1 fn=$2
    local -i r t0 t1
    local -a times=()

    # warmup
    "$fn"

    for ((r=0;r<REPS;r++)); do
        now_us ; t0=$REPLY
        "$fn"
        now_us ; t1=$REPLY
        times+=($(( (t1-t0)/1000 )))
    done

    local sorted
    mapfile -t sorted < <(printf '%s\n' "${times[@]}" | sort -n)
    printf '%-28s med=%sms min=%sms max=%sms\n' \
        "$label" "${sorted[REPS/2]}" "${sorted[0]}" "${sorted[REPS-1]}"
}

copy_indexed () { DST=("${SRC[@]}") ; }
copy_indexed_indices () { DST=("${!SRC[@]}") ; }
copy_assoc_keys () { DST=("${!ASSOC[@]}") ; }
copy_assoc_values () { DST=("${ASSOC[@]}") ; }

eval_indexed () { eval 'DST=("${SRC[@]}")' ; }
eval_indexed_indices () { eval 'DST=("${!SRC[@]}")' ; }
eval_assoc_keys () { eval 'DST=("${!ASSOC[@]}")' ; }
eval_assoc_values () { eval 'DST=("${ASSOC[@]}")' ; }

print_times () {
    local label=$1
    local -n arr=$2
    local sorted
    mapfile -t sorted < <(printf '%s\n' "${arr[@]}" | sort -n)
    printf '%-28s med=%sms min=%sms max=%sms\n' \
        "$label" "${sorted[REPS/2]}" "${sorted[0]}" "${sorted[REPS-1]}"
}

check_len () {
    local label=$1 want=$2
    if ((${#DST[@]} != want)); then
        printf 'FAIL %s: got %d want %d\n' "$label" "${#DST[@]}" "$want" >&2
        return 1
    fi
    return 0
}

printf 'bash=%s N=%d reps=%d\n' "$BASH_VERSION" "$N" "$REPS"

bench 'indexed values' copy_indexed
check_len 'indexed values' "$N" || exit 1

bench 'indexed indices' copy_indexed_indices
check_len 'indexed indices' "$N" || exit 1

bench 'assoc keys' copy_assoc_keys
check_len 'assoc keys' "$N" || exit 1

bench 'assoc values' copy_assoc_values
check_len 'assoc values' "$N" || exit 1

bench 'eval indexed values' eval_indexed
check_len 'eval indexed values' "$N" || exit 1

bench 'eval indexed indices' eval_indexed_indices
check_len 'eval indexed indices' "$N" || exit 1

bench 'eval assoc keys' eval_assoc_keys
check_len 'eval assoc keys' "$N" || exit 1

bench 'eval assoc values' eval_assoc_values
check_len 'eval assoc values' "$N" || exit 1

# Positional parameters: "$@" is also a compound-assignment source.
# These loops must stay at top level: inside a function, "$@" would refer to
# that function's own arguments, not the positional parameters under test.
set -- "${SRC[@]}"
declare -a POS_TIMES=()

POS_TIMES=()
for ((i=0;i<REPS;i++)); do
    now_us ; t0=$REPLY
    DST=("$@")
    now_us ; t1=$REPLY
    POS_TIMES+=($(( (t1-t0)/1000 )))
done
print_times 'positional values' POS_TIMES
check_len 'positional values' "$N" || exit 1

POS_TIMES=()
for ((i=0;i<REPS;i++)); do
    now_us ; t0=$REPLY
    DST=("${@:2}")
    now_us ; t1=$REPLY
    POS_TIMES+=($(( (t1-t0)/1000 )))
done
print_times 'positional slice 2:' POS_TIMES
check_len 'positional slice 2:' "$((N-1))" || exit 1

POS_TIMES=()
for ((i=0;i<REPS;i++)); do
    now_us ; t0=$REPLY
    eval 'DST=("$@")'
    now_us ; t1=$REPLY
    POS_TIMES+=($(( (t1-t0)/1000 )))
done
print_times 'eval positional values' POS_TIMES
check_len 'eval positional values' "$N" || exit 1

POS_TIMES=()
for ((i=0;i<REPS;i++)); do
    now_us ; t0=$REPLY
    eval 'DST=("${@:2}")'
    now_us ; t1=$REPLY
    POS_TIMES+=($(( (t1-t0)/1000 )))
done
print_times 'eval positional slice 2:' POS_TIMES
check_len 'eval positional slice 2:' "$((N-1))" || exit 1

exit 0
