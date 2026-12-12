#!/usr/bin/env bash

. ./src/bashlib/grammar.sh

date_log () { printf '%(%Y_%m_%d_%H_%M_%S)T' -1 ; }

date_print () { printf '%(%Y-%m-%d %H:%M:%S)T' -1 ; }

dir_is_not_exclude ()
{
    local path_str=$1 dir_i
    for dir_i in "${EXCLUDE_DIRS[@]}" ; do
        [[ "$path_str" == "${dir_i}/"* ]] && return 1
    done
    return 0
}

exec_all_test_case ()
{
    local start_time=$(date_print)
    local test_report=''

    if (( SAVE_REPORT )) ; then
        test_report="${PWD}/test_report_$(date_log).txt"
        : > "$test_report" || {
            printf 'cannot create report: %s\n' "$test_report" >&2
            return 1
        }
        FAILED_FN_FILE="${test_report}.fns"
    else
        FAILED_FN_FILE=$(mktemp "${TMPDIR:-/tmp}/qq_test_failed.XXXXXX") || {
            printf 'cannot create temporary failed-function file\n' >&2
            return 1
        }
    fi
    trap 'rm -f "$FAILED_FN_FILE"' EXIT

    say ()
    {
        if (( SAVE_REPORT )) ; then
            printf '%s\n' "$1" | tee -a "$test_report"
        else
            printf '%s\n' "$1"
        fi
    }

    local -a test_case_files=() 

    local is_globstar_set=0 is_nullglob_set=0 is_dotglob_unset=0

    shopt -q globstar || { shopt -s globstar ; is_globstar_set=1 ; }
    shopt -q nullglob || { shopt -s nullglob ; is_nullglob_set=1 ; }
    shopt -q dotglob  && { shopt -u dotglob  ; is_dotglob_unset=1 ; }

    cd "test/"
    local -a all_files=()
    local file_name
    for file_name in ** ; do
        [[ "$file_name" == *'/'test_*'.sh' ]] &&
        [[ "$file_name" != *'libs/'*'.sh' ]] &&
        [[ "$file_name" == *'.sh' ]] &&
        dir_is_not_exclude "$file_name" && {
            all_files+=("${file_name}")
        }
    done

    ((is_globstar_set)) && shopt -u globstar
    ((is_nullglob_set)) && shopt -u nullglob
    ((is_dotglob_unset)) && shopt -s dotglob

    local cur_dir=$PWD
    local is_test_fail=0 state
    local -a failed_files=()
    local -A failed_fns_by_file=()
    for file_name in "${all_files[@]}" ; do
        local failed_fn_file="$FAILED_FN_FILE"
        : > "$failed_fn_file"

        cd ${file_name%/*}
        local rc
        if (( SAVE_REPORT )) ; then
            AS_FAILED_FN_FILE="$failed_fn_file" \
                "$BASH_BIN" ${file_name##*/} 2>&1 |
                tee -a "$test_report"
            rc=${PIPESTATUS[0]}
        else
            AS_FAILED_FN_FILE="$failed_fn_file" \
                "$BASH_BIN" ${file_name##*/}
            rc=$?
        fi
        if (($rc)) ; then
            say "~~~~~~~~${file_name}~~~~~~~~ test fail!"
            failed_files+=("$file_name")
            is_test_fail=1
        else
            say "~~~~~~~~${file_name}~~~~~~~~ test pass!"
        fi

        local -a failed_fns=()
        mapfile -t failed_fns < "$failed_fn_file"
        rm -f "$failed_fn_file"
        ((${#failed_fns[@]})) &&
            failed_fns_by_file["$file_name"]="${failed_fns[*]}"

        cd "$cur_dir"
    done
    
    local end_time=$(date_print)
    local result=pass
    ((is_test_fail)) && result=fail
    say "test start in ${start_time},end_in ${end_time},result:${result}."
    if (( SAVE_REPORT )) ; then
        say "report: ${test_report}"
    fi

    # 失败清单：只列脚本和单跑命令，用户直接复制即可定位到具体用例。
    # 放在 result 之后，方便跑完一眼看到"哪些要重跑"。
    if ((is_test_fail)) ; then
        local f line
        say ''
        say '==================== failed test scripts ===================='
        for f in "${failed_files[@]}" ; do
            say "  test/${f}"
            if [[ -n "${failed_fns_by_file[$f]:-}" ]] ; then
                say "    failed: ${failed_fns_by_file[$f]}"
            fi
            printf -v line '    run: cd test/%s && %s %s; cd "$OLDPWD"' \
                "${f%/*}" "$BASH_BIN" "${f##*/}"
            say "$line"
        done
        say '============================================================='
    fi
    return $is_test_fail
}

print_help() {
    cat <<EOF
Usage: $0 [OPTIONS]

A lightweight Bash test runner that executes all test_*.sh files under ./test/,
with support for custom interpreters, directory exclusion, and more.

Options:
  -b, --bash <path>        Specify the Bash interpreter to run test cases.
                           Default: "bash"
                           Example: -b /home/admin/bash

  -v, --exclude <dir>      Exclude a directory (relative to ./test/) from testing.
                           Can be specified multiple times.
                           Example: -v libs/ -v old/

  -r, --report             Save the complete output to an automatically named
                           test_report_<timestamp>.txt in the current directory.
                           Without this flag, output is printed only.

  -h, --help               Show this help message and exit.

Examples:
  Run tests with system bash:
      $0

  Run tests with a specific bash version:
      $0 -b /home/admin/bash

  Run tests and save the report:
      $0 -r

  Exclude multiple directories:
      $0 -v libs/ -v bash/

  Combine options:
      $0 -b /home/admin/bash -v bash/ -v old/

EOF
}

PARSED=$(getopt \
    --options b:v:hr \
    --long bash:,exclude:,help,report \
    --name "$0" \
    -- "$@") || exit 1

eval set -- "$PARSED"

EXCLUDE_DIRS=()
SAVE_REPORT=0

for ((;;)) ; do
    case "$1" in
        -b|--bash)      BASH_BIN="$2" ; shift 2 ;;
        -v|--exclude)   EXCLUDE_DIRS+=("${2%"/"}") ; shift 2 ;;
        -r|--report)    SAVE_REPORT=1 ; shift ;;
        -h|--help)      print_help ; exit 0 ;;
        --) shift ; break ;;
        *)  echo "Unknown option: $1" ; exit 1 ;;
    esac
done
BASH_BIN=${BASH_BIN:-"bash"}

exec_all_test_case

