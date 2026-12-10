<!-- markdownlint-disable -->

# Hardening Report: actions-hub--gcloud/595.0.0

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **actions-hub--gcloud/595.0.0** was hardened automatically. 1 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### script-injection (severity: high)

Rule (a)/(b): the Docker entrypoint script passes its arguments to eval: `eval "$command $*"`. The positional arguments are joined into one string and the shell parses it again, so any metacharacters in the workflow-supplied args (;, |, &, $(...), backticks) run as shell commands. Fix: drop eval and run the command directly with the arguments kept separate, e.g. `"$command" "$@"`.

Locations:

- `entrypoint.sh:87`

## Iteration Notes

### Iteration 1

**Fixes applied:** script-injection

**Notes:**

I removed the `eval "$command $*"` line from entrypoint.sh, which ran the workflow-supplied args as shell code.

I didn't use the suggested `"$command" "$@"`. The `args` input usually arrives as one string (e.g. "compute instances list --format json"), and upstream relied on eval to split it into separate arguments. Passing it straight through would hand gcloud a single argument and break the action.

The new code splits the string with xargs, which respects quotes the way upstream's split did. A check runs first so an unmatched quote fails the step instead of silently dropping arguments. Each token is then wrapped in single quotes, with any quotes inside it escaped, and loaded with `eval "set -- ..."`. Because every token is fully quoted, that eval only rebuilds the argument list: `;`, `|`, `&`, `$(...)`, backticks and `$VAR` in the input stay as literal text and never run. The command then runs as `"$command" "$@"`.

The script is still POSIX sh, so it works in the Alpine image. One side effect: `$VAR` and globs in args are no longer expanded, which upstream's eval did do. Not tested; there are no tests here for this script.

