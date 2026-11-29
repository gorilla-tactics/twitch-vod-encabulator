#!/bin/bash
# Compare each downloaded VOD's length with the duration Twitch reported (.info.json).
# Twitch publishes no checksum, so length is the check that needs no re-download.
# Usage: util/check_duration.sh [-t SECONDS] FILE.info.json...
#        util/check_duration.sh vods/*/*/*.info.json
# Exit 1 if any file is short by more than the tolerance (default 30 s) or unreadable.
set -euo pipefail

tolerance=30
if [[ "${1:-}" == "-t" ]]; then tolerance="$2"; shift 2; fi
[[ $# -gt 0 ]] || { echo "Usage: $0 [-t SECONDS] FILE.info.json..." >&2; exit 2; }

status=0
for info in "$@"; do
  media="${info%.info.json}.mp4"
  expected=$(jq -r '.duration // empty' "$info" 2>/dev/null || true)
  actual=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$media" 2>/dev/null || true)
  if [[ -z "$expected" || -z "$actual" ]]; then
    echo "❌ Can't read duration: $media" >&2; status=1; continue
  fi
  short=$(awk -v e="$expected" -v a="$actual" 'BEGIN { printf "%.0f", e - a }')
  if (( short > tolerance )); then
    echo "❌ ${short}s short (Twitch ${expected}s, file ${actual%.*}s): $media" >&2; status=1
  else
    echo "✅ OK (Twitch ${expected}s, file ${actual%.*}s): $media"
  fi
done
exit "$status"
