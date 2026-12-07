#!/usr/bin/env bash
set -euo pipefail

run_all() {
  printf '%s\n' build=true cypress=true jest=true knip=true empty_strings=true
}

if [[ ${EVENT_NAME} == pull_request ]]; then
  range="$BASE_SHA...$HEAD_SHA"
elif [[ ${EVENT_NAME} == push && ${REF_TYPE} == branch ]]; then
  range="$BASE_SHA..$HEAD_SHA"
else
  run_all >> "$GITHUB_OUTPUT"
  exit 0
fi

changed_paths=$(mktemp)
trap 'rm -f "$changed_paths"' EXIT

# Include both sides of renames, and fall back to full checks for an unavailable
# comparison (for example, the first push or a force-pushed-away old commit).
if ! git diff --no-renames --name-only -z "$range" -- > "$changed_paths"; then
  echo "::warning::Unable to compare commits. Running full verification."
  run_all >> "$GITHUB_OUTPUT"
  exit 0
fi

build=false cypress=false jest=false knip=false empty_strings=false
while IFS= read -r -d '' path; do
  case "$path" in
    README.md|AGENTS.md|ci-optimization-report.md|docs/*.md)
      ;;
    tests/*|jest.config.json)
      jest=true
      knip=true
      ;;
    cypress/*|cypress.config.ts)
      cypress=true
      knip=true
      ;;
    .github/empty-string-checker.ts|.github/knip.ts)
      knip=true
      ;;
    static/*|build/*)
      build=true
      cypress=true
      jest=true
      knip=true
      ;;
    *)
      # Workflow files, shared configuration, lockfiles, and unknown inputs.
      run_all >> "$GITHUB_OUTPUT"
      exit 0
      ;;
  esac
  if [[ $path == *.ts ]]; then
    empty_strings=true
  fi
done < "$changed_paths"

printf '%s\n' "build=$build" "cypress=$cypress" "jest=$jest" "knip=$knip" \
  "empty_strings=$empty_strings" >> "$GITHUB_OUTPUT"
