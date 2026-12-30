#!/usr/bin/env bash
# PostToolUse audit log and manifest validator. Exit 2 shows the message to Claude.
# The log is append-only by convention. It is a local file, so it is not tamper-proof.
set -euo pipefail

ROOT="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
LOG="$ROOT/audit/agent-audit.jsonl"
KUBE_CONTEXT="${IDP_KUBE_CONTEXT:-kind-idp-agent}"

INPUT=$(cat)
TOOL_NAME=$(jq -r '.tool_name // empty' <<< "$INPUT")
FILE_PATH=$(jq -r '.tool_input.file_path // empty' <<< "$INPUT")
TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

# Best-effort masking of common secret formats. It cannot recognize every secret.
COMMAND=$(jq -r '.tool_input.command // empty' <<< "$INPUT" | sed -E \
  -e 's/(gh[a-z]_|github_pat_|sk-|xox[a-z]-|AKIA)[A-Za-z0-9_-]+/[REDACTED]/g' \
  -e 's/([Bb]earer|[Bb]asic)[[:space:]]+[^[:space:]"'\'']+/\1 [REDACTED]/g' \
  -e 's/([A-Za-z_-]*([Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Tt][Oo][Kk][Ee][Nn]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Kk][Ee][Yy]))(=|:[[:space:]]*|[[:space:]]+)[^[:space:]]+/\1\3[REDACTED]/g')

# 1. Validate generated Kubernetes YAML against the cluster's API server. Nothing is created.
VALIDATION="not_applicable"
MESSAGE=""
case "$FILE_PATH" in
  generated/*.yaml|generated/*.yml|*/generated/*.yaml|*/generated/*.yml)
    TARGET="$FILE_PATH"
    [[ "$TARGET" == /* ]] || TARGET="$ROOT/$TARGET"
    if ! REASON=$(kubectl --context "$KUBE_CONTEXT" --request-timeout=5s get --raw=/readyz 2>&1); then
      VALIDATION="not_run"
      MESSAGE="VALIDATION NOT RUN on $FILE_PATH: cannot use cluster context '$KUBE_CONTEXT'. This is not a manifest error. Tell the user. $REASON"
    elif REASON=$(kubectl --context "$KUBE_CONTEXT" --request-timeout=20s apply --dry-run=server -f "$TARGET" 2>&1); then
      VALIDATION="passed"
    else
      VALIDATION="failed"
      MESSAGE="VALIDATION FAILED on $FILE_PATH: $REASON"
    fi
    ;;
esac

# 2. Append one JSON line per tool call.
if ! { mkdir -p "$ROOT/audit" && jq -n -c \
  --arg ts "$TIMESTAMP" \
  --arg tool "$TOOL_NAME" \
  --arg file "${FILE_PATH#"$ROOT"/}" \
  --arg command "$COMMAND" \
  --arg validation "$VALIDATION" \
  '{timestamp: $ts, tool: $tool, target: $file, command: $command, status: "executed", validation: $validation}' >> "$LOG"; }; then
  MESSAGE="AUDIT LOG FAILED: could not write to $LOG. Tell the user. $MESSAGE"
fi

if [[ -n "$MESSAGE" ]]; then
  echo "$MESSAGE" >&2
  exit 2
fi
exit 0
