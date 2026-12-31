#!/usr/bin/env python3
"""Report direct shell-function call cycles in src/bashlib.

This is a lightweight static check for accidental mutual recursion between
library functions. It sources the library in a subprocess and examines the
function bodies printed by `declare -f`; it does not execute the functions
under test.

Direct calls are matched heuristically at shell command positions after
removing quoted strings and simple case labels. Dynamic dispatch such as
`xo_call`, function names passed as callbacks, and calls made through
`command`/`builtin` are intentionally outside this check.

Self-recursion is reported but is not a failure unless --strict is given.
"""

import argparse
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys

MARKER = "@@FUNC:"


def dump_functions(bash, lib_dir):
    script = r"""
set -e
shopt -s globstar nullglob
files=(**/*.sh)
source ./grammar.sh >/dev/null 2>/dev/null
for f in "${files[@]}" ; do
    source "./$f" >/dev/null 2>/dev/null
done
for f in $(compgen -A function) ; do
    printf '@@FUNC:%s\n' "$f"
    declare -f "$f"
done
"""
    env = os.environ.copy()
    resolved = shutil.which(bash)
    if resolved:
        bash_dir = str(pathlib.Path(resolved).parent)
        env["PATH"] = bash_dir + os.pathsep + env.get("PATH", "")
    proc = subprocess.run(
        [bash, "--noprofile", "--norc", "-c", script],
        cwd=lib_dir,
        capture_output=True,
        encoding="utf-8",
        errors="replace",
        env=env,
    )
    if proc.returncode:
        sys.stderr.write(proc.stderr)
        raise SystemExit(proc.returncode)

    functions = {}
    name = None
    for line in proc.stdout.splitlines(keepends=True):
        if line.startswith(MARKER) and line.endswith("\n"):
            name = line[len(MARKER):-1]
            functions[name] = []
        elif name is not None:
            if not functions[name] and line.strip().endswith("()"):
                continue
            functions[name].append(line)
    return {name: "".join(lines) for name, lines in functions.items()}


def strip_strings(text):
    """Blank quoted text so identifiers inside strings are not call edges."""
    out = []
    i = 0
    n = len(text)
    state = None
    while i < n:
        c = text[i]
        if state is None:
            if c in ("'", '"'):
                state = c
                out.append(" ")
            elif c == "\\":
                out.append(" ")
                if i + 1 < n:
                    out.append(" ")
                    i += 1
            else:
                out.append(c)
        elif state == "'":
            out.append("\n" if c == "\n" else " ")
            if c == "'":
                state = None
        else:
            if c == "\\":
                out.append(" ")
                if i + 1 < n:
                    out.append(" ")
                    i += 1
            elif c == '"':
                state = None
                out.append(" ")
            elif c == "\n":
                out.append("\n")
            else:
                out.append(" ")
        i += 1
    return "".join(out)


COMMAND_RE = re.compile(
    r"(?m)(?:^|[;&|(){}]|\b(?:then|do|else|elif|if|while|until|!)\b)"
    r"\s*([A-Za-z_][A-Za-z0-9_]*)\b"
)


def build_graph(functions):
    names = set(functions)
    graph = {name: set() for name in functions}
    for name, body in functions.items():
        clean = strip_strings(body)
        # Case labels are shell syntax, not function calls.
        clean = re.sub(r"(?m)^\s*[^#\n;]*\)\s*(?:;;)?\s*$", "", clean)
        for match in COMMAND_RE.finditer(clean):
            callee = match.group(1)
            if callee in names:
                graph[name].add(callee)
    return graph


def strongly_connected(graph):
    index = 0
    stack = []
    on_stack = set()
    indices = {}
    low = {}
    components = []

    def visit(node):
        nonlocal index
        indices[node] = low[node] = index
        index += 1
        stack.append(node)
        on_stack.add(node)
        for callee in sorted(graph.get(node, ())):
            if callee not in indices:
                visit(callee)
                low[node] = min(low[node], low[callee])
            elif callee in on_stack:
                low[node] = min(low[node], indices[callee])
        if low[node] == indices[node]:
            comp = []
            while True:
                item = stack.pop()
                on_stack.remove(item)
                comp.append(item)
                if item == node:
                    break
            components.append(comp)

    for node in sorted(graph):
        if node not in indices:
            visit(node)
    return components


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bash", default="bash", help="Bash interpreter to use")
    parser.add_argument(
        "--strict",
        action="store_true",
        help="treat self-recursion as a failure as well",
    )
    parser.add_argument(
        "--json",
        action="store_true",
        help="emit the result as JSON",
    )
    root = pathlib.Path(__file__).resolve().parents[1]
    parser.add_argument("--root", default=str(root), help="repository root")
    args = parser.parse_args()

    lib_dir = pathlib.Path(args.root) / "src" / "bashlib"
    functions = dump_functions(args.bash, lib_dir)
    graph = build_graph(functions)
    components = strongly_connected(graph)

    mutual = []
    self_recursive = []
    for comp in components:
        if len(comp) > 1:
            mutual.append(sorted(comp))
        elif comp[0] in graph.get(comp[0], ()):
            self_recursive.append(comp[0])
    mutual.sort()
    self_recursive.sort()

    if args.json:
        print(json.dumps({
            "functions": len(functions),
            "mutual_cycles": mutual,
            "self_recursion": self_recursive,
        }, ensure_ascii=False, indent=2))
    else:
        print(f"functions: {len(functions)}")
        if self_recursive:
            print("self-recursion:", ", ".join(self_recursive))
        if mutual:
            for comp in mutual:
                print("mutual cycle:", ", ".join(comp))
                for name in comp:
                    for callee in sorted(graph[name]):
                        if callee in comp:
                            print(f"  {name} -> {callee}")
            print(f"FAIL: {len(mutual)} mutual call cycle(s)")
        else:
            print("PASS: no mutual function call cycles")

    if mutual or (args.strict and self_recursive):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
