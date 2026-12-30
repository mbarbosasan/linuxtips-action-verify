#!/usr/bin/env bash

set -euo pipefail

REPO="${GITHUB_REPOSITORY}"
API_ROOT="https://api.github.com/repos/${REPO}"
AUTH="Authorization: Bearer ${GITHUB_TOKEN}"

# Validar se a label já existe
ensure_label() {
  local label="$1" color="$2"
  curl -s -H "$AUTH" "${API_ROOT}/labels" | jq -e --arg l "$label" '.[] | select(.name == $l)' > /dev/null || \
  curl -s -X "POST" -H "$AUTH" -H "Content-Type: application/json" \
      -d "{\"name\":\"${label}\",\"color\":\"${color}\"}" \
      "${API_ROOT}/labels" > /dev/null

}

# Validar se a issue já existe
issue_exists() {
  local title="$1" page=1
  while :; do
    local page_json result count
    page_json=$(curl -s -H "$AUTH" \
      "${API_ROOT}/issues?state=all&per_page=100&page=${page}")
    result=$(jq -e --arg t "$title" '.[] | select(.title == $t)' <<< "$page_json" || true)
    [[ -n "$result" ]] && return 0
    count=$(jq -r 'length' <<< "$page_json" 2>/dev/null || true)
    [[ -z "$count" || "$count" = "0" ]] && break # página vazia
    ((page++))
  done
  return 1
}

# Marca problema existente para isso já aberta
mark_problem() {
  touch "$GITHUB_WORKSPACE/problems_found.tag"
}

# Cria as issues
create_issue() {
  local title="$1" body="$2" label="$3"
  ensure_label "$label" "f14aad"
  jq -n --arg t "$title" --arg b "$body" --argjson lbls "[\"$label\"]" \
    '{title: $t, body: $b, labels: $lbls}' \
    | curl -s -X POST -H "$AUTH" -H "Content-Type: application/json" \
  -d @- "${API_ROOT}/issues" >/dev/null
  touch "$GITHUB_WORKSPACE/issues_found.flag"
}

# Se o problema ainda existe, reabre a issue
reopen_issue() {
  local number="$1"
  curl -s -X PATCH -H "$AUTH" -H "Content-Type: application/json" \
       -d'{"state":"open"}' \
       "${API_ROOT}/issues/${number}" >/dev/null
}

# Responsável por procurar issue em todas as páginas
find_issue() {
  local title="$1" page=1
  while :; do
    local page_json match count
    page_json=$(curl -s -H "$AUTH" \
      "${API_ROOT}/issues?state=all&per_page=100&page=${page}")
    match=$(jq -r --arg t "$title" '.[] | select(.title == $t) | "\(.number):\(.state)"' <<< "$page_json" | head -n 1)
    [[ -n "$match" ]] && { echo "$match"; return 0; }
    count=$(jq -r 'length' <<< "$page_json" 2>/dev/null || true)
    [[ -z "$count" || "$count" = "0" ]] && break # página vazia
    ((page++))
  done
  return 1
}
