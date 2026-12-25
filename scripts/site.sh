#!/usr/bin/env bash
# Builds the repository site in SITE from the signed rpms in POOL: the newest
# KEEP versions of each package, their metadata with repomd.xml signed by the
# private key in KEY_FILE, the public key, the .repo file for BASE_URL, and
# manifest.txt, the checksums of all but the metadata. Runs in the builder
# image.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=scripts/gpg.sh
. "$root/scripts/gpg.sh"
pool=${POOL:?POOL must name the folder of signed rpms}
site=${SITE:?SITE must name the output folder}
base=${BASE_URL:?BASE_URL must be the address the site is served at}
base=${base%/}
keep=${KEEP:-3}
gpg_import "${KEY_FILE:?KEY_FILE must name the private key file}"

rm -rf "$site"
mkdir -p "$site/packages"
for rpm in "$pool"/*.rpm; do
    rpm -qp --nosignature --qf '%{NAME} %{VERSION}-%{RELEASE}\n' "$rpm"
done | sort -u | sort -k1,1 -k2,2Vr | awk -v keep="$keep" '++n[$1] <= keep' |
    while read -r name evr; do
        cp -p "$pool/$name-$evr".*.rpm "$site/packages/"
    done

gpg --batch --armor --export "$FINGERPRINT" > "$site/RPM-GPG-KEY-rabbit-ears"
sed "s|@BASE_URL@|$base|g" "$root/packaging/rabbit-ears.repo" > "$site/rabbit-ears.repo"
sed "s|@BASE_URL@|$base|g" "$root/packaging/index.html" > "$site/index.html"
(cd "$site" && find . -type f ! -name manifest.txt -printf '%P\n' | LC_ALL=C sort | xargs sha256sum) > "$site/manifest.txt"

createrepo_c --quiet --general-compress-type=gz "$site"
gpg --batch --yes --local-user "$FINGERPRINT" --detach-sign --armor "$site/repodata/repomd.xml"
cp "$site/RPM-GPG-KEY-rabbit-ears" "$site/repodata/repomd.xml.key"
