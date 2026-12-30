#!/usr/bin/env bash
# PreToolUse guardrail. Exit 2 blocks the tool call and shows the message to Claude.
# This is text matching: a safety net, not a replacement for in-cluster policy.
set -euo pipefail

block() {
  echo "BLOCKED BY POLICY: $1" >&2
  exit 2
}

# Fail closed: any other non-zero exit code would let the tool call through.
command -v jq >/dev/null 2>&1 || block "jq is not installed, so the policy check cannot run."
INPUT=$(cat)
TOOL_NAME=$(jq -er '.tool_name' <<< "$INPUT" 2>/dev/null) || block "Could not read the tool call."
COMMAND=$(jq -r '.tool_input.command // empty' <<< "$INPUT") || block "Could not read the command."
CONTENT=$(jq -r '.tool_input | .content, .new_string, .new_source, (.edits[]?.new_string) | strings' <<< "$INPUT") \
  || block "Could not read the file content."

matches() { grep -Eq -- "$2" <<< "$1"; }

END='([[:space:]=]|$)'
KUBECTL='kubectl[[:space:]]+(.*[[:space:]])?'
ASK=""
FORBIDDEN_CONTENT='(0\.0\.0\.0/0([^0-9]|$)|::/0([^0-9]|$)|(privileged|allowPrivilegeEscalation)["'\'']?[[:space:]]*:[[:space:]]*["'\'']?[Tt]rue)'

# Blocks recursive rm on absolute paths (except inside temp folders), home, ., .. and *.
check_rm() {
  local word seen_rm=0 recursive=0 dangerous=0
  set -f
  for word in $1; do
    if [[ $seen_rm == 0 ]]; then
      [[ "$word" == rm || "$word" == */rm ]] && seen_rm=1
      continue
    fi
    case "$word" in
      --recursive) recursive=1 ;;
      --*) ;;
      -*[rR]*) recursive=1 ;;
      -*) ;;
      ..|../*|*/..|*/../*) dangerous=1 ;;
      /tmp/?*|/private/tmp/?*|/var/folders/?*|/private/var/folders/?*) ;;
      /*|'~'*|'$HOME'*|'${HOME}'*|.|./|'*'|'./*') dangerous=1 ;;
    esac
  done
  set +f
  [[ $recursive == 1 && $dangerous == 1 ]] && block "Recursive delete of a protected path."
  return 0
}

if [[ "$TOOL_NAME" == "Bash" ]]; then
  # Join continued lines, drop quotes, then check each chained command on its own line.
  JOINED=${COMMAND//\\$'\n'/ }
  SEGMENTS=$(tr -d "\"'" <<< "$JOINED" | tr ';&|()`' '\n')

  while IFS= read -r segment; do
    if matches "$segment" "$KUBECTL"'delete([[:space:]]|$)'; then
      block "Deleting Kubernetes resources. Ask the user to run this themselves."
    fi
    if matches "$segment" "$KUBECTL"'get[[:space:]]+(.*[[:space:]/,])?secrets?([[:space:]/,.]|$)'; then
      ASK="This reads Kubernetes secrets."
    fi
    # kubectl uses the last --dry-run value, so a later "none" would override "server".
    if matches "$segment" "$KUBECTL"'apply[[:space:]]' && matches "$segment" '--dry-run[=[:space:]]+(none|false)'; then
      ASK="This applies changes to a real cluster."
    fi
    if matches "$segment" "(terraform|tofu)[[:space:]]+(.*[[:space:]])?-{0,2}destroy$END"; then
      block "Terraform destroy."
    fi
    if matches "$segment" "[[:space:]]--force$END" \
      || matches "$segment" 'git[[:space:]]+(.*[[:space:]])?push[[:space:]]+(.*[[:space:]])?(-[a-zA-Z]*f[a-zA-Z]*([[:space:]]|$)|\+[^[:space:]])'; then
      block "Force flag. For git, use --force-with-lease."
    fi
    check_rm "$segment"
  done <<< "$SEGMENTS"

  # Check content only when the command writes a file or changes a cluster, so searching for it still works.
  WRITES=$(sed -E 's#[0-9]*>+[[:space:]]*(&[0-9]|/dev/null)##g' <<< "$COMMAND")
  if matches "$WRITES" '(>|(^|[^[:alnum:]_])tee[[:space:]]|sed[[:space:]]+(.*[[:space:]])?-i|kubectl[[:space:]]+(.*[[:space:]])?(apply|create|patch|replace|run)[[:space:]])' \
    && matches "$COMMAND" "$FORBIDDEN_CONTENT"; then
    block "Open CIDR (0.0.0.0/0 or ::/0) or privileged container violates fintech compliance."
  fi
elif [[ -n "$CONTENT" ]] && matches "$CONTENT" "$FORBIDDEN_CONTENT"; then
  block "Open CIDR (0.0.0.0/0 or ::/0) or privileged container violates fintech compliance."
fi

# Nothing was blocked, but this call needs the user's approval even if a permission rule allows it.
if [[ -n "$ASK" ]]; then
  jq -n --arg reason "$ASK" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $reason}}'
fi
exit 0
