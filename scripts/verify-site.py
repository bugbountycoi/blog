#!/usr/bin/env python3
"""Verify published Hugo output and the exact revision served by a Worker."""
import argparse
import hashlib
import json
import pathlib
import time
import urllib.error
import urllib.request

parser = argparse.ArgumentParser()
parser.add_argument("--origin", help="Deployed site origin to verify")
parser.add_argument("--revision", help="Expected Git commit SHA")
parser.add_argument("--preview", action="store_true")
args = parser.parse_args()
public = pathlib.Path(__file__).resolve().parents[1] / "public"
required = {
    "index.html": "Bug Bounty Community of Interest",
    "join/index.html": "Join the Bug Bounty COI",
    "cfp/index.html": "Call for Presentations",
    "about/charter/index.html": "Charter",
    "framework/chapter-1/index.html": "Framework",
    "framework/index.html": "Framework",
    "posts/index.html": "Posts",
    "tools/signal-calc/index.html": "Signal",
    "404.html": "404",
    "sitemap.xml": "urlset",
}
for path, marker in required.items():
    content = (public / path).read_text()
    assert marker.lower() in content.lower(), f"Missing {marker!r} in {path}"

join_form = "https://docs.google.com/forms/d/e/1FAIpQLSc9kXhgmPldYA63Ia3wWUQRBPfzgBFRnsLnO6GkdyWYlTXhLg/viewform"
assert join_form in (public / "join/index.html").read_text(), "Existing Join registration form is missing"

if not args.origin:
    print(f"Hugo output verified ({len(required)} required files).")
    raise SystemExit(0)

origin = args.origin.rstrip("/")
revision = args.revision or json.loads((public / "build-revision.json").read_text())["revision"]


def fetch(path, expected_status=200):
    for attempt in range(12):
        try:
            request = urllib.request.Request(
                origin + path + "?__bbcoi_verify=" + revision,
                headers={"User-Agent": "BBCOI deployment verification", "Cache-Control": "no-cache"},
            )
            with urllib.request.urlopen(request, timeout=20) as response:
                assert response.status == expected_status, f"{path}: HTTP {response.status}"
                assert response.url.startswith(origin + "/"), f"{path}: redirected outside candidate"
                body = response.read()
                if path == "/build-revision.json":
                    try:
                        actual = json.loads(body).get("revision")
                    except (ValueError, AttributeError):
                        actual = None
                    if actual != revision:
                        if attempt == 11:
                            raise AssertionError(f"{origin}: expected revision {revision}, received {actual}")
                        time.sleep(3)
                        continue
                return body, response.headers
        except urllib.error.HTTPError as error:
            if error.code == expected_status:
                return error.read(), error.headers
            if attempt == 11:
                raise
        except urllib.error.URLError:
            if attempt == 11:
                raise
        time.sleep(3)
    raise AssertionError(f"{path}: no successful response")


body, _ = fetch("/build-revision.json")
assert json.loads(body)["revision"] == revision, "Deployed revision differs from candidate"
for file, marker in required.items():
    if file == "404.html":
        continue
    path = "/" + file.removesuffix("index.html")
    body, headers = fetch(path)
    assert marker.lower().encode() in body.lower(), f"{path}: missing expected content"
    if file == "join/index.html":
        assert join_form.encode() in body, "Existing Join registration form is missing"
    if args.preview:
        assert "noindex" in headers.get("X-Robots-Tag", ""), f"{path}: missing preview noindex"
for file in ("css/custom.css", "js/join-form.js"):
    body, _ = fetch("/" + file)
    assert hashlib.sha256(body).digest() == hashlib.sha256((public / file).read_bytes()).digest(), f"/{file}: content differs"
fetch("/__bbcoi_missing_page__", 404)
print(f"Verified {origin} at revision {revision}: pages, assets, and 404.")
