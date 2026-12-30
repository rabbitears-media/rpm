#!/usr/bin/env bash
# Checks scripts/pick.sh: the newest KEEP versions of each package in
# version order, not text order, every architecture of each, and no file
# that is not an rpm.
set -euo pipefail
got=$(KEEP=2 "$(dirname "$0")/../scripts/pick.sh" <<'EOF' | LC_ALL=C sort
rabbit-ears-0.9.0-1.x86_64.rpm
rabbit-ears-0.10.0-1.aarch64.rpm
rabbit-ears-0.10.0-1.x86_64.rpm
rabbit-ears-0.10.0-2.aarch64.rpm
rabbit-ears-0.10.0-2.x86_64.rpm
rabbit-ears-ffmpeg-7.1.1-9.x86_64.rpm
rabbit-ears-ffmpeg-7.1.1-10.x86_64.rpm
rabbit-ears-ffmpeg-8.1.3-2.x86_64.rpm
jellyfin-ffmpeg-8.1.3-2.tar.gz
EOF
)
want='rabbit-ears-0.10.0-1.aarch64.rpm
rabbit-ears-0.10.0-1.x86_64.rpm
rabbit-ears-0.10.0-2.aarch64.rpm
rabbit-ears-0.10.0-2.x86_64.rpm
rabbit-ears-ffmpeg-7.1.1-10.x86_64.rpm
rabbit-ears-ffmpeg-8.1.3-2.x86_64.rpm'
[ "$got" = "$want" ] || { diff <(echo "$want") <(echo "$got") >&2; echo "FAIL: pick.sh" >&2; exit 1; }
echo "pick.sh: ok"
