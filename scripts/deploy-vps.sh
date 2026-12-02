#!/usr/bin/env bash
# Run from the production checkout with: bash scripts/deploy-vps.sh
set -euo pipefail

root=$(git rev-parse --show-toplevel)
cd "$root"
state=$(git rev-parse --absolute-git-dir)/hub-deploy
mkdir -p "$state"
exec 9>"$state/lock"
flock -n 9 || { echo "Another deploy is running; skipping."; exit 0; }

head=$(git rev-parse HEAD)
if [[ -n $(git status --porcelain --untracked-files=normal) ]]; then
  echo "Deployment checkout is not clean; refusing to deploy." >&2
  exit 1
fi

git fetch --no-tags https://github.com/Cluyverth/Cluyverth-Hub.git refs/heads/main
target=$(git rev-parse --verify 'FETCH_HEAD^{commit}')
if ! git merge-base --is-ancestor "$head" "$target"; then
  echo "Remote main is not a fast-forward from this checkout; inspect it manually." >&2
  exit 1
fi
if [[ "$head" == "$target" && -f "$state/verified" && $(<"$state/verified") == "$target" ]]; then
  echo "Already deployed and verified: $target"
  exit 0
fi

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
docker compose exec -T hub cat /usr/share/nginx/html/index.html > "$tmp/current.html"
git switch --detach "$target"
docker compose build hub
docker run --rm --entrypoint cat cluyverth-hub:1.0.0 /usr/share/nginx/html/index.html > "$tmp/candidate.html"

# The VPS reverse proxy's CSP hash is managed separately. Never let cron
# replace the live container when the inline bootstrap needs a new hash.
python3 - "$tmp/current.html" "$tmp/candidate.html" <<'PY'
import re
import sys
from pathlib import Path

pattern = rb'<script data-theme-bootstrap(?:="")?>([\s\S]*?)</script>'
def bootstrap(path):
    matches = re.findall(pattern, Path(path).read_bytes().replace(b"\r\n", b"\n"))
    if len(matches) != 1:
        sys.exit("Cannot identify the inline theme bootstrap; deploy manually.")
    return matches[0]

if bootstrap(sys.argv[1]) != bootstrap(sys.argv[2]):
    sys.exit("Inline theme bootstrap changed. Update the VPS CSP and deploy manually.")
PY

docker compose up -d --no-build hub
docker compose exec -T hub cat /usr/share/nginx/html/rss.xml > "$tmp/expected.xml"

python3 - "$tmp/expected.xml" <<'PY'
import sys
import time
from pathlib import Path
from urllib.request import Request, urlopen
from xml.etree import ElementTree

expected = Path(sys.argv[1]).read_bytes()
feed = ElementTree.fromstring(expected)
if feed.tag != "rss" or not feed.findtext("./channel/item/guid"):
    sys.exit("The deployed image did not produce an RSS feed with a post.")

for attempt in range(6):
    try:
        headers = {"Cache-Control": "no-cache", "User-Agent": "Cluyverth-Hub-Deploy/1.0"}
        for path in ("/", "/rss.xml"):
            url = "https://cluyverth.com" + path
            with urlopen(Request(url, headers=headers), timeout=10) as response:
                if response.status != 200:
                    raise ValueError(f"{url} returned HTTP {response.status}")
                if path == "/rss.xml" and response.read(len(expected) + 1) != expected:
                    raise ValueError("Public RSS does not match the deployed feed.")
        break
    except (OSError, ValueError) as error:
        if attempt == 5:
            sys.exit(f"Post-deploy verification failed: {error}")
        time.sleep(5)
PY

printf '%s\n' "$target" > "$state/verified"
echo "Deployed and verified: $target"
