#!/usr/bin/env bash
set -Eeuo pipefail

single_tag=${SINGLE_TAG:-rikkei-ss08-bai02-user-service:single-stage}
multi_tag=${MULTI_TAG:-rikkei-ss08-bai02-user-service:multi-stage}

single_bytes=$(docker image inspect "$single_tag" --format '{{.Size}}')
multi_bytes=$(docker image inspect "$multi_tag" --format '{{.Size}}')
single_arch=$(docker image inspect "$single_tag" --format '{{.Os}}/{{.Architecture}}')
multi_arch=$(docker image inspect "$multi_tag" --format '{{.Os}}/{{.Architecture}}')
[[ "$single_arch" == "$multi_arch" ]] || { echo 'Architecture mismatch' >&2; exit 1; }
reduction=$((single_bytes - multi_bytes))
percentage=$(awk -v reduction="$reduction" -v single="$single_bytes" 'BEGIN { printf "%.2f", (reduction / single) * 100 }')

printf 'Image size comparison\n'
printf '%-18s %15s %12s %12s\n' 'Image' 'Bytes' 'MB' 'MiB'
printf '%-18s %15d %12.2f %12.2f\n' 'single-stage' "$single_bytes" "$(awk -v n="$single_bytes" 'BEGIN {print n/1000000}')" "$(awk -v n="$single_bytes" 'BEGIN {print n/1048576}')"
printf '%-18s %15d %12.2f %12.2f\n' 'multi-stage' "$multi_bytes" "$(awk -v n="$multi_bytes" 'BEGIN {print n/1000000}')" "$(awk -v n="$multi_bytes" 'BEGIN {print n/1048576}')"
printf '%-18s %15d\n' 'absolute reduction' "$reduction"
printf '%-18s %14s%%\n' 'percentage reduction' "$percentage"
printf 'Architecture: %s (both images)\n' "$single_arch"
if (( multi_bytes < 150000000 )); then echo 'Below 150 MB: yes'; else echo 'Below 150 MB: no'; fi
