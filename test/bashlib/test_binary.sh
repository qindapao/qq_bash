#!/usr/bin/env bash

. ../../src/bashlib/binary.sh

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

tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT

# Every byte, including NUL, CR, LF, ESC and 0xFF.
in="$tmp/all.bin" out="$tmp/all.out"
: > "$in"
for ((i=0;i<256;i++)); do
    printf "\\x$(printf '%02x' "$i")" >> "$in"
done
binary_save "$in"
check 'all bytes save rc' 0 "$?"
binary_recover "$REPLY" "$out"
check 'all bytes recover rc' 0 "$?"
cmp -s "$in" "$out"
check 'all bytes roundtrip' 0 "$?"

# Empty file.
: > "$in"
binary_save "$in"
check 'empty file rc' 0 "$?"
binary_recover "$REPLY" "$out"
check 'empty file roundtrip' 0 "$(cmp -s "$in" "$out" && echo 0 || echo 1)"

# Trailing and repeated NUL bytes (read -d '' must not swallow them).
printf '\x00\xff\x00\x00' > "$in"
binary_save "$in"
binary_recover "$REPLY" "$out"
check 'nul edges roundtrip' 0 "$(cmp -s "$in" "$out" && echo 0 || echo 1)"

# Directory is not a readable binary file.
binary_save "$tmp"
check 'directory rejected' 1 "$?"

if ((FAILS)); then
    printf '%d assertion(s) failed\n' "$FAILS"
    exit 1
fi
echo 'PASS: binary save/recover'
