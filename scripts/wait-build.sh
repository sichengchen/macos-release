#!/bin/bash
set -euo pipefail

# shellcheck source=scripts/app-profile.sh
source "$(dirname -- "$0")/app-profile.sh"
load_app_profile
: "${SOURCE_RUN_ID:?}" "${GITHUB_OUTPUT:?}"
[[ "$SOURCE_RUN_ID" =~ ^[0-9]+$ ]]
wait_seconds=${1:?}
[[ "$wait_seconds" =~ ^[1-9][0-9]*$ ]]
deadline=$((SECONDS + wait_seconds))

echo "Waiting for preparation run $SOURCE_RUN_ID."
while true; do
  result=$(gh api "repos/$SOURCE_REPO/actions/runs/$SOURCE_RUN_ID" \
    --jq 'if .status == "completed" then .conclusion else "" end')
  case "$result" in
    success) exit 0 ;;
    '') ;;
    *)
      echo "::error::Preparation run $SOURCE_RUN_ID finished with $result. See the source repository for details."
      exit 1
      ;;
  esac

  remaining=$((deadline - SECONDS))
  if ((remaining <= 0)); then
    break
  fi
  sleep "$((remaining < 15 ? remaining : 15))"
done

if [[ "${ALLOW_PENDING:-}" == 1 ]]; then
  printf 'pending=true\n' >> "$GITHUB_OUTPUT"
  exit 0
fi
echo "::error::Preparation run $SOURCE_RUN_ID is still active after the build wait. Its run ID can be used once it succeeds."
exit 1
