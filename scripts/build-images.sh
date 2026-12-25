#!/usr/bin/env bash
set -Eeuo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo_root"

single_tag=${SINGLE_TAG:-rikkei-ss08-bai02-user-service:single-stage}
multi_tag=${MULTI_TAG:-rikkei-ss08-bai02-user-service:multi-stage}

docker build --progress=plain -f Dockerfile.single-stage -t "$single_tag" .
docker build --progress=plain -f Dockerfile -t "$multi_tag" .
