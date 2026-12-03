#!/bin/sh

set -e

PREVIOUS_PROJECT_ID=$(gcloud config list --format 'value(core.project)' 2>/dev/null)

set_up_a_credentials() {
    if [ -n "${CLOUDSDK_AUTH_ACCESS_TOKEN}" ]; then
        echo "CLOUDSDK_AUTH_ACCESS_TOKEN is set; using it for auth"
        export CLOUDSDK_AUTH_ACCESS_TOKEN
        return
    else
        if [ "$(echo "$APPLICATION_CREDENTIALS" | tr -d \\n)" = "$(echo "$APPLICATION_CREDENTIALS" | base64 -d | base64  | tr -d \\n)" ]; then
            echo "APPLICATION_CREDENTIALS is Base64 Encoded"
            echo "$APPLICATION_CREDENTIALS" | base64 -d > /tmp/account.json
        else
            echo "APPLICATION_CREDENTIALS is not Base64 Encoded"
            echo "$APPLICATION_CREDENTIALS" > /tmp/account.json
        fi
    fi

    gcloud auth activate-service-account --key-file=/tmp/account.json
}

if [ ! -d "$HOME/.config/gcloud" ]; then
    echo "Previous configuration not detected"

    if [ -z "${APPLICATION_CREDENTIALS-}" -a -z "${CLOUDSDK_AUTH_ACCESS_TOKEN}" ]; then
        echo "APPLICATION_CREDENTIALS not found and CLOUDSDK_AUTH_ACCESS_TOKEN unset. Exiting...."
        exit 1
    else
        set_up_a_credentials
    fi
else
    echo "Detect credentials from previous session..."

    if [ -n "${CLOUDSDK_AUTH_ACCESS_TOKEN}" ]; then
        echo "CLOUDSDK_AUTH_ACCESS_TOKEN is set; using it for auth"
        export CLOUDSDK_AUTH_ACCESS_TOKEN
    elif [ -n "${APPLICATION_CREDENTIALS-}" ]; then
        echo "APPLICATION_CREDENTIALS found. Setting up a credentials...."
        set_up_a_credentials
    else
        echo "Using credentials from previous session..."
    fi
fi

if [ -z "${PREVIOUS_PROJECT_ID-}" ]; then
    echo "Previous project id not detected"

    if [ -z "${PROJECT_ID-}" ]; then
        echo "PROJECT_ID not found. Exiting...."
        exit 1
    else
        gcloud config set project "$PROJECT_ID"
    fi
else
    echo "Previous project id detected"

    if [ -n "${PROJECT_ID-}" ] && [ "$PREVIOUS_PROJECT_ID" != "$PROJECT_ID" ]; then
        echo "Project id from the previous session is not the same as in actual. Setting up new project id..."
        gcloud config set project "$PROJECT_ID"
    else
        echo "Using project id from previous session...."
    fi
fi

echo "/google-cloud-sdk/bin/gcloud" >> $GITHUB_PATH
echo "/google-cloud-sdk/bin/gsutil" >> $GITHUB_PATH

command="gcloud"
if [ "$CLI" = "gsutil" ] || [ "$INPUT_CLI" = "gsutil" ]; then
    command="gsutil"
fi

if [ "$CLI" = "kubectl" ] || [ "$INPUT_CLI" = "kubectl" ]; then
    gcloud components install kubectl
    echo "/google-cloud-sdk/bin/kubectl" >> $GITHUB_PATH
    command="kubectl"
fi

if [ "$command" = "gcloud" ] && [ "$1" = "beta" ]; then
    gcloud components install beta
fi

if [ ! $# -eq 0 ]; then
    # Split the arguments quote-aware (as upstream's eval did) but without
    # evaluating them: ';', '|', '&', backticks and $(...) stay literal text.
    # The args input may arrive as a single string, so re-tokenize "$*".
    printf '%s' "$*" | xargs -r true >/dev/null   # fails on an unmatched quote
    # xargs only tokenizes; each token is re-emitted single-quoted (with
    # embedded quotes escaped) so the eval below only rebuilds "$@" and never
    # evaluates the token contents. The command keeps the script's own stdin.
    quote_script=$(cat <<'EOF'
q="'"
for a do
  out=
  while :; do
    case $a in
      *"$q"*) pre=${a%%"$q"*}; out=$out$pre$q\\$q$q; a=${a#*"$q"} ;;
      *) out=$out$a; break ;;
    esac
  done
  printf "'%s' " "$out"
done
EOF
)
    quoted=$(printf '%s' "$*" | xargs -r sh -c "$quote_script" sh)
    eval "set -- $quoted"
    exec "$command" "$@"
fi
