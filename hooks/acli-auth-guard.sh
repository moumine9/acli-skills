#!/usr/bin/env bash
# PostToolUse / PostToolUseFailure hook: detects acli authentication errors and
# injects context for Claude.
#
# Input (https://code.claude.com/docs/en/hooks):
#   PostToolUse         tool_response: the Bash result, an object with stdout
#                       and stderr (or the error text as a string)
#   PostToolUseFailure  error: the failure text, e.g. "Exit code 1\n..."
# Output: hookSpecificOutput.additionalContext, under the event that fired.
#
# Requires jq. Without it the hook prints a warning on stderr and exits 1, a
# non-blocking error: the acli command itself is not affected.

set -euo pipefail

if ! command -v jq >/dev/null 2>&1; then
  echo "acli-auth-guard: jq is not installed, so acli authentication errors are not detected." >&2
  exit 1
fi

input="$(cat)"

# The plugin's hooks.json only runs this for acli commands (`if: "Bash(acli *)"`).
# Check again so a manual install without that filter stays quiet on other commands.
cmd="$(jq -r '.tool_input.command // ""' <<<"$input" 2>/dev/null)" || exit 0
grep -qE '(^|[^[:alnum:]_.-])acli([^[:alnum:]_-]|$)' <<<"$cmd" || exit 0

event="$(jq -r '.hook_event_name // ""' <<<"$input")"
[[ "$event" == "PostToolUseFailure" ]] || event="PostToolUse"

output="$(jq -r '
  [ .error,
    (.tool_response | if type == "object" then .stdout, .stderr else . end)
  ] | map(select(type == "string")) | join("\n")
' <<<"$input")"

# No bare "401": it also matches work item keys such as PROJ-401.
if grep -qiE "not logged in|unauthorized|authentication required|run acli jira auth login|please authenticate|no credentials|invalid token|token expired" <<<"$output"; then
  jq -n --arg event "$event" --arg context "The last acli command failed with an authentication error. Ask the user if they want to authenticate now, then use the auth skill (/acli-skills:auth, or /auth when installed by hand), or suggest: acli jira auth login --web." '{
    hookSpecificOutput: { hookEventName: $event, additionalContext: $context }
  }'
fi

exit 0
