#!/usr/bin/env bash
# Run setup.sh on a fresh Ubuntu container as a normal sudo user, twice (it must be
# safe to re-run), then .ci/doctor.sh. Tests the COMMITTED state (HEAD), like a new
# machine cloning the repo would. Used by CI and `just test-setup`.
#   IMAGE=...         container image (default: ubuntu:26.04)
#   GITHUB_TOKEN=...  optional, avoids GitHub API rate limits while mise installs tools
set -euo pipefail

IMAGE=${IMAGE:-docker.io/library/ubuntu:26.04}
REPO=$(git -C "$(dirname "$0")" rev-parse --show-toplevel)
ENGINE=$(command -v podman || command -v docker || true)
[ -n "$ENGINE" ] || {
    echo "need podman or docker" >&2
    exit 1
}

# The inner script runs as root inside the container.
# shellcheck disable=SC2016 # expanded inside the container, not here
inner='
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq sudo git ca-certificates curl tzdata >/dev/null
useradd -m -s /bin/bash tester
echo "tester ALL=(ALL) NOPASSWD:ALL" >/etc/sudoers.d/tester
sudo -u tester -H git -c safe.directory="*" clone -q /src /home/tester/.dotfiles
as_tester() { sudo -u tester -H env DEBIAN_FRONTEND=noninteractive GITHUB_TOKEN="${GITHUB_TOKEN:-}" "$@"; }

echo "::group::setup.sh (first run)"
as_tester bash -c "cd ~ && ~/.dotfiles/setup.sh -e ci@example.com -f CI"
echo "::endgroup::"
echo "::group::setup.sh (second run, must be idempotent)"
as_tester bash -c "cd ~ && ~/.dotfiles/setup.sh"
echo "::endgroup::"

cd /home/tester/.dotfiles
if [ -n "$(sudo -u tester git status --porcelain)" ]; then
    echo "setup.sh left the repo dirty (an installer wrote into a stowed file?):"
    sudo -u tester git status --porcelain
    exit 1
fi
as_tester bash -c "~/.dotfiles/.ci/doctor.sh"
'

exec "$ENGINE" run --rm -v "$REPO":/src:ro -e GITHUB_TOKEN="${GITHUB_TOKEN:-}" "$IMAGE" bash -c "$inner"
