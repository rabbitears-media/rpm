#!/usr/bin/env bash
# Signs each rpm given with the private key in KEY_FILE. Runs in the builder
# image.
set -euo pipefail
# shellcheck source=scripts/gpg.sh
. "$(dirname "$0")/gpg.sh"
[ $# -gt 0 ] || { echo "usage: KEY_FILE=<key> sign.sh <rpm>..." >&2; exit 2; }
gpg_import "${KEY_FILE:?KEY_FILE must name the private key file}"
rpmsign --addsign --define "_gpg_name $FINGERPRINT" "$@" >/dev/null
gpg --batch --armor --export "$FINGERPRINT" > "$GNUPGHOME/public.asc"
rpmkeys --dbpath "$GNUPGHOME/rpmdb" --initdb
rpmkeys --dbpath "$GNUPGHOME/rpmdb" --import "$GNUPGHOME/public.asc"
rpmkeys --dbpath "$GNUPGHOME/rpmdb" --checksig "$@"
