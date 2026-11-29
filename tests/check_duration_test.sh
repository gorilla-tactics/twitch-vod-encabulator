#!/bin/bash
# Tests for util/check_duration.sh. A stub ffprobe returns a fixed length, so no video is needed.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
cat > "$tmp/bin/ffprobe" <<'EOF'
#!/bin/bash
cat "${@: -1}"
EOF
chmod +x "$tmp/bin/ffprobe"
export PATH="$tmp/bin:$PATH"

fails=0
# vod NAME TWITCH_SECONDS FILE_SECONDS: the stub "video" file holds its own length.
vod() { echo "{\"duration\": $2}" > "$tmp/$1.info.json"; [[ -z "$3" ]] || echo "$3" > "$tmp/$1.mp4"; }
expect() {  # expect EXIT_CODE DESCRIPTION ARGS...
  local want="$1" what="$2"; shift 2
  local got=0; "$root/util/check_duration.sh" "$@" >/dev/null 2>&1 || got=$?
  if [[ "$got" == "$want" ]]; then echo "ok   $what"; else echo "FAIL $what (exit $got, want $want)"; fails=1; fi
}

vod full 15004 15022.817
vod short 15560 15512.610667
vod edge 1000 970
vod missing 1000 ""

expect 0 "longer than Twitch (remux padding) passes"  "$tmp/full.info.json"
expect 1 "47 s short fails"                          "$tmp/short.info.json"
expect 0 "exactly at tolerance passes"               "$tmp/edge.info.json"
expect 1 "30 s short fails with -t 20"               -t 20 "$tmp/edge.info.json"
expect 0 "47 s short passes with -t 60"              -t 60 "$tmp/short.info.json"
expect 1 "missing video fails"                       "$tmp/missing.info.json"
expect 1 "one bad file in a batch fails the batch"   "$tmp/full.info.json" "$tmp/short.info.json"
expect 2 "no arguments is a usage error"
exit "$fails"
