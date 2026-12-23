#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/build-site.sh preview
python3 scripts/verify-site.py
# Cloudflare uses the branch name for the stable preview URL. Test the
# immutable deployment URL so a concurrent push cannot change the candidate.
receipt=$(mktemp)
trap 'rm -f "$receipt"' EXIT
npx --yes wrangler@4.147.0 preview --env='' --json "$@" --message "${WORKERS_CI_COMMIT_SHA:-$(git rev-parse HEAD)}" | tee "$receipt"
origin=$(python3 -c 'import json,sys; output = open(sys.argv[1]).read(); result, _ = json.JSONDecoder().raw_decode(output[output.index("{\n"):]); print(result["deployment"]["urls"][0])' "$receipt")
python3 scripts/verify-site.py --origin "$origin" --preview
