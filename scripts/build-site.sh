#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Use the same Hugo release as the existing GitHub Pages pipeline.
HUGO_VERSION=0.147.6
if ! hugo version 2>/dev/null | grep -Eq "v${HUGO_VERSION}(-[[:xdigit:]]+)?\+extended"; then
  case "$(uname -s)-$(uname -m)" in
    Linux-x86_64) platform=linux-amd64 ;;
    Darwin-arm64) platform=darwin-universal ;;
    Darwin-x86_64) platform=darwin-universal ;;
    *) echo "Install Hugo extended ${HUGO_VERSION} for this platform." >&2; exit 1 ;;
  esac
  hugo_dir=$(mktemp -d)
  trap 'rm -rf "$hugo_dir"' EXIT
  curl --fail --silent --show-error --location \
    "https://github.com/gohugoio/hugo/releases/download/v${HUGO_VERSION}/hugo_extended_${HUGO_VERSION}_${platform}.tar.gz" \
    | tar -xz -C "$hugo_dir" hugo
  export PATH="$hugo_dir:$PATH"
fi

# Preview content uses relative navigation and asset URLs so it stays on the
# exact candidate's hostname. Production keeps the existing canonical URL.
if [[ "${1:-production}" == "preview" ]]; then
  export HUGO_RELATIVEURLS=true
fi

rm -rf public
hugo --gc --environment production

revision=${WORKERS_CI_COMMIT_SHA:-${GITHUB_SHA:-$(git rev-parse HEAD)}}
printf '{"revision":"%s"}\n' "$revision" > public/build-revision.json
# The revision marker is used to wait for edge deployment propagation.
printf '/build-revision.json\n  Cache-Control: no-store\n' > public/_headers
if [[ "${1:-production}" == "preview" ]]; then
  printf '/*\n  X-Robots-Tag: noindex, nofollow\n' >> public/_headers
fi
