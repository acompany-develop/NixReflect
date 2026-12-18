#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Convert the example templates to the JSON accepted by nixreflect.
set -euo pipefail

if (( $# > 1 )) || [[ $# == 1 && $1 != --check ]]; then
  echo "Usage: $0 [--check]" >&2
  exit 2
fi

cd "$(dirname "$0")"
status=0
for dir in */; do
  source_file="${dir}template.nix"
  json="${dir}template.json"
  [[ -f "$source_file" || -f "$json" ]] || continue

  # Finish evaluation before opening the output file.
  result=$(nix-instantiate --eval --strict --json "$source_file" | jq -S .)
  if [[ ${1:-} == --check ]]; then
    diff -u "$json" - <<< "$result" || status=1
  else
    printf '%s\n' "$result" > "$json"
    echo "Wrote $json"
  fi
done
exit "$status"
