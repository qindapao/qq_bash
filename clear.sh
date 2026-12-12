#!/usr/bin/env bash
# clear.sh — 清理构建产物 + 本地临时数据（不动源码、不动 .git、不动 .bench）
#
# 用法：
#   ./clear.sh             正常清理
#   ./clear.sh --fix-eol   只把 tracked 文件的 CRLF 转成 LF，然后退出
#
# 清理范围：
#   * build.sh 生成的所有 .sh（等价于 ./build.sh -d）
#   * 游戏存档 .strafe_save（测试/试玩产生）
#   * ./test.sh 的报告 test_report_*.txt
#   * 运行错误日志（默认 /tmp/strafe_bash.err，可用 $STRAFE_ERRLOG 覆盖）
#   * 编辑器临时文件 *.swp / *.temp
set -u

cd "$(dirname "$0")" || exit 1

fix_eol=0
case "${1:-}" in
    '') ;;
    --fix-eol|-e) fix_eol=1 ;;
    -h|--help)
        printf 'usage: %s [--fix-eol]\n' "$0"
        exit 0
        ;;
    *)
        printf 'unknown option: %s\n' "$1" >&2
        exit 2
        ;;
esac

echo '== 换行检查 =='
git_ok=0
if ! command -v git >/dev/null 2>&1 ; then
    echo 'skip: git not found in PATH'
    ((fix_eol)) && exit 1
elif ! git rev-parse --is-inside-work-tree >/dev/null 2>&1 ; then
    echo 'skip: not a git worktree'
    ((fix_eol)) && exit 1
else
    git_ok=1
fi

if ((git_ok)) ; then
    if ((fix_eol)) ; then
        _fixed=0
        while IFS= read -r -d '' _rec ; do
            _meta=${_rec%%$'\t'*}
            _path=${_rec#*$'\t'}
            [[ "$_meta" == *'w/crlf'* ]] || continue
            printf 'convert: %s\n' "$_path"
            sed -i 's/\r$//' -- "$_path" || exit 1
            _fixed=$((_fixed + 1))
        done < <(git ls-files --eol -z)

        while IFS= read -r -d '' _path ; do
            case "$_path" in
                *.sh|*.bash|*.txt|*.md|*.vim|*.conf|*.json|*.go|*.py|*.c|*.h) ;;
                *) continue ;;
            esac
            LC_ALL=C od -An -tx1 -- "$_path" | grep -q '0d 0a' || continue
            printf 'convert: %s (untracked)\n' "$_path"
            sed -i 's/\r$//' -- "$_path" || exit 1
            _fixed=$((_fixed + 1))
        done < <(git ls-files --others --exclude-standard -z)

        if ((_fixed)) ; then
            printf 'converted %d file(s) to LF\n' "$_fixed"
        else
            echo 'ok: tracked files use LF'
        fi
        exit 0
    fi

    _crlf_lines=$(git ls-files --eol | grep -F 'w/crlf')
    while IFS= read -r -d '' _path ; do
        case "$_path" in
            *.sh|*.bash|*.txt|*.md|*.vim|*.conf|*.json|*.go|*.py|*.c|*.h) ;;
            *) continue ;;
        esac
        LC_ALL=C od -An -tx1 -- "$_path" | grep -q '0d 0a' || continue
        _crlf_lines+=$'\n'"untracked: $_path"
    done < <(git ls-files --others --exclude-standard -z)
    if [[ -n "$_crlf_lines" ]] ; then
        printf 'WARN: CRLF detected:\n%s\n' "$_crlf_lines" >&2
        printf 'run: %s --fix-eol\n' "$0" >&2
    else
        echo 'ok: tracked/untracked files use LF'
    fi
fi

echo '== 构建产物 =='
./build.sh -d || exit 1

echo '== 运行/测试临时数据 =='
shopt -s nullglob

_save_files=(./.strafe_save)
for _f in "${_save_files[@]}" ; do
    [[ -e "$_f" ]] && { rm -f "$_f" ; echo "removed: $_f" ; }
done

_report_files=(./test_report_*.txt)
if (( ${#_report_files[@]} )) ; then
    rm -f "${_report_files[@]}"
    printf 'removed: %s\n' "${_report_files[@]}"
fi

_tmp_files=(./*.swp ./*.temp)
if (( ${#_tmp_files[@]} )) ; then
    rm -f "${_tmp_files[@]}"
    printf 'removed: %s\n' "${_tmp_files[@]}"
fi

_errlog=${STRAFE_ERRLOG:-/tmp/strafe_bash.err}
if [[ -e "$_errlog" ]] ; then
    rm -f "$_errlog"
    echo "removed: $_errlog"
fi

echo 'done'
