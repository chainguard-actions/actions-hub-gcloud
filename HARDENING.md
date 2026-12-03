<!-- markdownlint-disable -->

# Hardening Report: actions-hub--gcloud/593.0.0

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **actions-hub--gcloud/593.0.0** was hardened automatically. 2 finding(s) were identified and resolved across 2 iteration(s).

## Findings Fixed

### script-injection (severity: high)

The Docker action's entrypoint script runs its arguments through eval at entrypoint.sh line 87: `eval "$command $*"`. The arguments come from workflow-controlled input (inputs.args / the container args). Because eval re-parses the joined string, shell metacharacters such as `;`, `|`, `&`, backticks and `$(...)` in the arguments run as extra commands in the container, which holds the GCP credentials. Fix: drop eval and run the command directly with its arguments kept separate, e.g. `"$command" "$@"`.

Locations:

- `entrypoint.sh:87`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed entrypoint.sh without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/entrypoint.sh b/entrypoint.sh
index 379d8f7..9bf02d6 100644
--- a/entrypoint.sh
+++ b/entrypoint.sh
@@ -84,5 +84,5 @@ if [ "$command" = "gcloud" ] && [ "$1" = "beta" ]; then
 fi
 
 if [ ! $# -eq 0 ]; then
-    eval "$command $*"
+    "$command" "$@"
 fi

```

Locations:

- `entrypoint.sh`

## Iteration Notes

### Iteration 1

**Fixes applied:** script-injection, prior-fix

**Notes:**

Removed `eval "$command $*"` from entrypoint.sh. I didn't reuse the previous fix (`"$command" "$@"`) because the args input (e.g. 'app deploy app.yaml') can arrive as one string, and "$@" would pass it to the tool as a single argument, which breaks normal use. The new code splits the arguments with xargs, which respects quotes the way eval did but never runs anything in them, so ;, |, &, backticks and $(...) are passed through as plain text. A first `xargs -r true` check makes the step fail if a quote is unmatched instead of quietly dropping arguments. The tool's stdin is kept by passing it through file descriptor 3. The script still uses #!/bin/sh with only POSIX syntax, so it works with the busybox shell in the Alpine image. One side effect: if the tool fails, xargs reports exit code 123 instead of the tool's own code. The step still fails as it should. Nothing was run to test this change.

### Iteration 1

**Fixes applied:** publish-gate

**Notes:**

entrypoint.sh: removed the 'xargs sh -c "exec ... <&3"' construct the publish gate flagged. xargs now only splits the args, keeping quotes as upstream's eval did. A POSIX helper wraps each piece in single quotes and escapes any quote inside it. The script then runs 'eval "set -- $quoted"' to rebuild the argument list and calls 'exec "$command" "$@"' directly, so the command keeps the script's own stdin. Characters like ';', '|', backticks and $(...) inside the args reach the command as plain text and are never run. The check that fails on an unmatched quote is kept. I haven't run the new code or the publish checks. A later pass could still flag the 'eval' line, even though everything it gets is single-quoted.

