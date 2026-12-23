#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/build-site.sh preview
python3 scripts/verify-site.py
npx --yes wrangler@4.147.0 deploy --env staging
python3 scripts/verify-site.py --origin https://bbcoi-website-staging.bugbountycoi.workers.dev --preview
bash scripts/build-site.sh production
python3 scripts/verify-site.py
npx --yes wrangler@4.147.0 deploy --env=''
python3 scripts/verify-site.py --origin https://bbcoi-website.bugbountycoi.workers.dev
python3 scripts/verify-site.py --origin https://bugbountycoi.org
