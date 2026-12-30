#!/usr/bin/env bash
set -euo pipefail

source "${GITHUB_ACTION_PATH}/scripts/functions.sh"

WORKDIR="$GITHUB_WORKSPACE"

if [[ -z "$(find "$WORKDIR" -name '*.tf' -print -quit)" ]]; then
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
TS_EXIT=$?
set -e

if [[ -s /tmp/terrascan.json ]] &&
  jq -e '.results.violations | length > 0' /tmp/terrascan.json >/dev/null 2>&1; then
  while IFS= read -r vio; do
    rule=$(jq -r '.rule_name' <<< "$vio")
    title="Terrascan: $rule"
    body=$(printf '```json\n%s\n```' "$vio")

    mark_problem
    issue_info=$(find_issue "$title" || true)

    if [[ -z "$issue_info" ]]; then
      create_issue "$title" "$body" "terraform-security"
    else
      num="${issue_info%%:*}"
      state="${issue_info##*:}"

      if [[ "$state" == "closed" ]]; then
        reopen_issue "$num"
      fi
    fi
  done < <(jq -c '.results.violations[]?' /tmp/terrascan.json)
elif [[ "$TS_EXIT" -ne 0 ]]; then
  echo "Aviso: terrascan retornou exit=$TS_EXIT sem violações no JSON"
fi
