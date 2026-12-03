<!-- markdownlint-disable -->

# Hardening Report: actions-hub--gcloud/594.0.1

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **actions-hub--gcloud/594.0.1** was hardened automatically. 3 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### script-injection (severity: high)

Docker action entrypoint script passes its arguments through eval: `eval "$command $*"` (entrypoint.sh line 87). The arguments come from the action's `args` input, which the calling workflow controls. eval re-parses them as shell code, so metacharacters in the value (;, |, &, $(...), backticks) run as commands inside the container, where the GCP credentials are available. Fix: run the command with its arguments directly, without eval. For example: `"$command" "$@"`.

Locations:

- `entrypoint.sh:87`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed Dockerfile without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/Dockerfile b/Dockerfile
index 95d574c..a3b5719 100644
--- a/Dockerfile
+++ b/Dockerfile
@@ -1,4 +1,4 @@
-FROM google/cloud-sdk:594.0.0-alpine
+FROM google/cloud-sdk:594.0.0-alpine@sha256:045a1cc1f530e36899ef7530d50aab46159d7602ba2b405a76e38ec9f9acda48
 
 COPY LICENSE README.md /
 

```

Locations:

- `Dockerfile`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed entrypoint.sh without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/entrypoint.sh b/entrypoint.sh
index 379d8f7..5deb90d 100644
--- a/entrypoint.sh
+++ b/entrypoint.sh
@@ -84,5 +84,21 @@ if [ "$command" = "gcloud" ] && [ "$1" = "beta" ]; then
 fi
 
 if [ ! $# -eq 0 ]; then
-    eval "$command $*"
+    # Re-tokenize the arguments honoring quotes (as upstream's eval did) but
+    # without evaluating them as shell code: ';', '|', '$(...)', backticks and
+    # variables reach the CLI as literal argument text.
+    printf '%s' "$*" | xargs -r true >/dev/null   # fails on an unmatched quote
+    # Turn each token into a single-quoted shell word; eval of that list only
+    # rebuilds the positional parameters and never evaluates token contents.
+    q_helper=$(cat <<'EOF'
+for a do
+  q=$(printf '%sx' "$a" | sed "s/'/'\\\\''/g")
+  q=${q%x}
+  printf "'%s' " "$q"
+done
+EOF
+)
+    quoted=$(printf '%s' "$*" | xargs -r sh -c "$q_helper" sh)
+    eval "set -- $quoted"
+    exec "$command" "$@"
 fi

```

Locations:

- `entrypoint.sh`

## Iteration Notes

### Iteration 1

**Fixes applied:** script-injection, prior-fix

**Notes:**

I fixed the script-injection finding and re-applied the earlier hardening. Nothing was run or tested.

- **entrypoint.sh (injection):** The script used to run `eval "$command $*"`, which would execute any shell code passed in `args`. It now splits the arguments with xargs, so quoted values still group together the way upstream's eval did, and runs the command with `exec "$command" "$@"`. Characters like `;`, `|`, `$(...)` and backticks now reach the tool as plain text instead of running as commands.
- **The remaining eval:** One eval is still in the script. It only rebuilds the argument list from tokens that have each been wrapped in single quotes, so it can't run anything. A scanner that just looks for the word `eval` may still flag it.
- **Unmatched quotes:** A value with an unmatched quote now makes the step fail instead of running.
- **POSIX sh:** The fix stays plain `/bin/sh` code because the Alpine base image doesn't include bash.
- **Dockerfile:** The base image `google/cloud-sdk:594.0.0-alpine` is pinned again to `sha256:045a1cc1f530e36899ef7530d50aab46159d7602ba2b405a76e38ec9f9acda48`. I looked the digest up and it matches the earlier patch.

