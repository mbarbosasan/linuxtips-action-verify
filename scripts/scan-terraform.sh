#!/usr/bin/env bash
set -euo pipefail

source "${GITHUB_ACTION_PATH}/scripts/functions.sh"

WORKDIR="$GITHUB_WORKSPACE"

if ! find "$WORKDIR" -name '*.tf' -print -quit | grep -q .; then
  echo "Nenhum arquivo .tf encontrado - pulando verificações Terraform"
  exit 0
fi

################### SCAN TERRASCAN ####################

set +e
terrascan scan \
  -i terraform \
  -t aws \
  --iac-dir "$WORKDIR" \
  -o json > /tmp/terrascan.json
ts_exit=$?
set -e

jq -c '.results.violations[]?' /tmp/terrascan.json | while read -r vio; do
  rule=$(jq -r .rule_name <<< "$vio")
  title="Terrascan: $rule"
  mark_problem || true
  issue_info=$(find_issue "$title" || true)
  if [[ -z "$issue_info" ]]; then
    create_issue "$title" "$(printf '```json\n%s\n```' "$vio")" \
      "terraform-security" || true
  else
    num=${issue_info%%:*}
    state=${issue_info##*:}
    if [[ "$state" == "closed" ]]; then
      reopen_issue "$num" || true
    fi
  fi
done
