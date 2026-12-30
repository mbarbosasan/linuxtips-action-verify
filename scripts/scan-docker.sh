#!/usr/bin/env bash

set -euo pipefail

source "${GITHUB_ACTION_PATH}/scripts/functions.sh"

WORKDIR="$GITHUB_WORKSPACE"
CTX="${BUILD_CONTEXT:-.}"
IMAGE="imagem-verificada"
DOCKERFILE_PATH="$WORKDIR/$CTX/Dockerfile"

if [[ -f "$DOCKERFILE_PATH" ]]; then
  docker build -t "$IMAGE" "$CTX"

  #################### SCAN HADOLINT ####################
  set +e
  hadolint -f json "$DOCKERFILE_PATH" > /tmp/hadolint.json
  HL_EXIT=$?
  cat /tmp/hadolint.json 2>/dev/null || echo "(empty or missing)"

  if [[ "$HL_EXIT" -ne 0 ]] &&
    jq -e '.[0]?' /tmp/hadolint.json >/dev/null 2>&1; then
    while IFS= read -r finding; do
      code=$(jq -r '.code' <<< "$finding")
      msg=$(jq -r '.message' <<< "$finding")
      title="Hadolint [$code] $msg"
      body=$(printf '```json\n%s\n```' "$finding")

      mark_problem
      issue_info=$(find_issue "$title" || true)

      if [[ -z "$issue_info" ]]; then
        create_issue "$title" "$body" "lint"
      else
        num="${issue_info%%:*}"
        state="${issue_info##*:}"

        if [[ "$state" == "closed" ]]; then
          reopen_issue "$num"
        fi
      fi
    done < <(jq -c '.[]' /tmp/hadolint.json)
  fi

  #################### SCAN TRIVY #######################

  set +e
  trivy image "$IMAGE" \
    --severity HIGH,CRITICAL \
    --format json \
    --output /tmp/trivy_image.json || true
  set -e

  if [[ -s /tmp/trivy_image.json ]] &&
    jq -e '[.Results[].Vulnerabilities[]?] | length > 0' /tmp/trivy_image.json >/dev/null 2>&1; then
    while IFS= read -r vuln; do
      id=$(jq -r '.VulnerabilityID' <<< "$vuln")
      pkg=$(jq -r '.PkgName' <<< "$vuln")
      sev=$(jq -r '.Severity' <<< "$vuln")
      id=$(jq -r .VulnerabilityID <<< "$vuln")
      pkg=$(jq -r .PkgName <<< "$vuln")
      version=$(jq -r .InstalledVersion <<< "$vuln")
      severity=$(jq -r .Severity <<< "$vuln")
      title_text=$(jq -r .Title <<< "$vuln")
      description=$(jq -r .Description <<< "$vuln")
      url=$(jq -r .PrimaryURL <<< "$vuln")
      title="Trivy Docker: $id in $pkg ($sev)"

      body=$(cat << EOF
            ** Pacote :** $pkg
            ** Versão instalada :** $version
            ** Gravidade :** $severity
            ** Título :** $title_text
            ** Descrição :**
            > $description

            [Mais informações]($url)
EOF
      )

      mark_problem
      issue_info=$(find_issue "$title" || true)

      if [[ -z "$issue_info" ]]; then
        create_issue "$title" "$body" "docker-security"
      else
        num="${issue_info%%:*}"
        state="${issue_info##*:}"

        if [[ "$state" == "closed" ]]; then
          reopen_issue "$num"
        fi
      fi
    done < <(jq -c '.Results[].Vulnerabilities[]?' /tmp/trivy_image.json)
  fi

  # Lint e vulnerabilidades geram issues, mas não falham o pipeline
  rm -f "$GITHUB_WORKSPACE/issues_found.flag"
else
  echo "Nenhum Dockerfile encontrado - pulando verificações Docker"
fi