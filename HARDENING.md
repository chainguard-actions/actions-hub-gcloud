<!-- markdownlint-disable -->

# Hardening Report: actions-hub--gcloud/594.0.0

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **actions-hub--gcloud/594.0.0** was hardened automatically. 3 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### script-injection (severity: high)

Rule (b): the Docker entrypoint runs its arguments through eval: `eval "$command $*"`. action.yml has no runs.args. The Dockerfile uses an exec-form ENTRYPOINT ["/entrypoint.sh"], so whatever the caller passes as the step's `with: args` reaches this script as positional parameters. eval then parses them again as shell code, so any ';', '|', '&', backticks or $(...) in workflow-controlled args (for example values built from PR titles, branch names or inputs) run as commands inside the container. Fix: run the command directly with "$@" (for example `"$command" "$@"`) instead of eval.

Locations:

- `entrypoint.sh:87`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed Dockerfile without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/Dockerfile b/Dockerfile
index bf976ed..3c6d866 100644
--- a/Dockerfile
+++ b/Dockerfile
@@ -2,6 +2,8 @@ FROM google/cloud-sdk:593.0.0-alpine
 
 COPY LICENSE README.md /
 
+RUN command -v bash >/dev/null 2>&1 || apk add --no-cache bash
+
 COPY entrypoint.sh /entrypoint.sh
 RUN chmod +x /entrypoint.sh
 

```

Locations:

- `Dockerfile`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed entrypoint.sh without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/entrypoint.sh b/entrypoint.sh
index 379d8f7..1686581 100644
--- a/entrypoint.sh
+++ b/entrypoint.sh
@@ -1,4 +1,4 @@
-#!/bin/sh
+#!/bin/bash
 
 set -e
 
@@ -79,10 +79,22 @@ if [ "$CLI" = "kubectl" ] || [ "$INPUT_CLI" = "kubectl" ]; then
     command="kubectl"
 fi
 
-if [ "$command" = "gcloud" ] && [ "$1" = "beta" ]; then
+# Tokenize the arguments quote-aware (as upstream's eval did) but without
+# evaluating them as shell code: ';', '|', '&', backticks and $(...) stay literal.
+cli_args=()
+if [ ! $# -eq 0 ]; then
+    joined_args="$*"
+    if [ -n "$joined_args" ]; then
+        printf '%s' "$joined_args" | xargs -r true >/dev/null   # fails on an unmatched quote
+        while IFS= read -r -d '' t; do cli_args+=("$t"); done \
+            < <(printf '%s' "$joined_args" | xargs -r sh -c 'printf "%s\0" "$@"' sh)
+    fi
+fi
+
+if [ "$command" = "gcloud" ] && [ "${cli_args[0]-}" = "beta" ]; then
     gcloud components install beta
 fi
 
 if [ ! $# -eq 0 ]; then
-    eval "$command $*"
+    "$command" "${cli_args[@]}"
 fi

```

Locations:

- `entrypoint.sh`

## Iteration Notes

### Iteration 1

**Fixes applied:** script-injection, prior-fix

**Notes:**

I removed the `eval "$command $*"` line from entrypoint.sh, so the action's args are no longer run as shell code. The script now splits the args into an array the way upstream's eval did, honouring quotes, but nothing in them is executed: ';', '|', '&', backticks and $(...) reach the CLI as plain text. It then runs the CLI directly with that array. An unmatched quote in the args makes the step fail instead of silently dropping the arguments after it. The check for `gcloud beta` now reads the first item of that array. These are the same changes the previous harden made, applied again. The script's first line now names bash instead of sh, because the new code needs bash. The Dockerfile now installs bash with `apk add --no-cache bash` if the image doesn't already have it, since the base image is Alpine (google/cloud-sdk:593.0.0-alpine), which may ship only sh. I haven't built the image or run the action to test these changes.

