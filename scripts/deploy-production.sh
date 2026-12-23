#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Workers Builds pins deployment to the connected Worker. Use its separate
# staging Preview and verify the immutable deployment before production.
# Preserve the build's production deployment receipt for the real deployment.
env -u WRANGLER_OUTPUT_FILE_PATH -u WRANGLER_OUTPUT_FILE_DIRECTORY \
  bash scripts/deploy-preview.sh --name staging-main
bash scripts/build-site.sh production
python3 scripts/verify-site.py
npx --yes wrangler@4.147.0 deploy --env=''
python3 scripts/verify-site.py --origin https://bbcoi-website.bugbountycoi.workers.dev
python3 scripts/verify-site.py --origin https://bugbountycoi.org
