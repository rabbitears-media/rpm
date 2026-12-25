#!/usr/bin/env bash
# Adds the published repository at REPO_URL the way the README says, installs
# rabbit-ears from it and runs it. Runs as root in a fresh distribution
# container.
set -euo pipefail
url=${REPO_URL:?REPO_URL must be the published repository}
if command -v dnf >/dev/null; then
    curl -fsSL -o /etc/yum.repos.d/rabbit-ears.repo "$url/rabbit-ears.repo"
    dnf -y install rabbit-ears
else
    zypper --non-interactive --gpg-auto-import-keys addrepo "$url/rabbit-ears.repo"
    zypper --non-interactive --gpg-auto-import-keys install rabbit-ears
fi
rpm -q rabbit-ears rabbit-ears-ffmpeg
rpm -qi rabbit-ears rabbit-ears-ffmpeg | grep "^Signature"
[ "$(rpm -qi rabbit-ears rabbit-ears-ffmpeg | grep -ci "key id f0dd401de264497a")" = 2 ] || { echo "FAIL: not signed by the repository key" >&2; exit 1; }
rabbit-ears --version
/usr/libexec/rabbit-ears/ffmpeg -hide_banner -encoders | grep -E 'libx26[45]'
