# Testing

Run the suite from the repository root:

```bash
./test.sh
```

By default the suite prints live output and does not create a report file. Use
`-r` to save an automatically named `test_report_<timestamp>.txt`:

```bash
./test.sh -r
```

Useful options:

```text
-b, --bash PATH    run tests with a specific Bash interpreter
-v, --exclude DIR  exclude a directory under test/
-r, --report       save the report
-h, --help         show help
```

A performance test for Bash 5.3+ is skipped automatically on older Bash. JSON
tests need a matching `gobolt`; they cover the gjson, sjson, and pretty outputs,
including keys with quotes.

## What the suite covers

```text
library unit tests
x tree and deletion edge cases
xo classes, objects, mixins, method dispatch
lattice behavior
strafe_bash game rules and rendering helpers
Bash capability tests
```

A failing test prints its failed function names. You do not need to set any
environment variables for the suite. To investigate one script, run it from its
directory:

```bash
cd test/bashlib
bash test_x.sh
```

### Bash 4.4 compatibility

The suite and game support Bash 4.4.23 as a compatibility floor, but the current
performance target is Bash 5+. Performance-only probes may skip older shells.
The game detects the missing `EPOCHREALTIME` and uses a slower fallback on 4.4.

See [`HANDOFF.md`](https://github.com/qindapao/qq_bash/blob/main/HANDOFF.md) for
the current test baseline and environment-specific caveats.
