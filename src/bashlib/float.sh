declare -gA _BASHLIB_IMPORTED
((_BASHLIB_IMPORTED[float]++)) && return 0

. "${BASH_SOURCE[0]%/*}/grammar.sh"

#-------------------------------------------------------------------------------

# Return value
# 0: $1>$2
# 1: $1=$2
# 2: $1<$2
# BEGIN here is required, it is executed before any input line, otherwise it
# will wait for input
# The exit code of the awk command here is the exit code of the function.
# LC_ALL=C keeps the decimal point and numeric parsing independent of locale.
float_compare ()
{
    LC_ALL=C awk -v a="$1" -v b="$2" 'BEGIN {exit (a>b?0:(a==b?1:2))}'
}

#-------------------------------------------------------------------------------


return 0

