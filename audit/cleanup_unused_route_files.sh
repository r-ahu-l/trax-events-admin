#!/usr/bin/env bash
set -euo pipefail

LIST_FILE="audit/route_reachability_unused_files.txt"
MODE="${1:---dry-run}"

if [[ ! -f "$LIST_FILE" ]]; then
  echo "Missing $LIST_FILE"
  exit 1
fi

if [[ "$MODE" != "--dry-run" && "$MODE" != "--apply" ]]; then
  echo "Usage: $0 [--dry-run|--apply]"
  exit 1
fi

echo "Mode: $MODE"
count=0

while IFS= read -r file; do
  [[ -z "$file" ]] && continue
  if [[ -e "$file" ]]; then
    ((count+=1))
    if [[ "$MODE" == "--dry-run" ]]; then
      echo "Would remove: $file"
    else
      if git ls-files --error-unmatch "$file" >/dev/null 2>&1; then
        git rm -f -- "$file" >/dev/null
        echo "Removed (git): $file"
      else
        rm -f -- "$file"
        echo "Removed (fs): $file"
      fi
    fi
  fi
done < "$LIST_FILE"

echo "Processed $count file(s)."

echo "Next steps:"
echo "  1) flutter analyze"
echo "  2) smoke test: welcome, email verification, super-admin dashboard/events/details, sales dashboard/events/details"
