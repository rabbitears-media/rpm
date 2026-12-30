#!/usr/bin/env bash
# Installs rabbit-ears OLD from a repository signed by a throwaway key,
# upgrades it to NEW and erases it, in a container of the distribution image
# DISTRO booted by systemd (test/install.sh). Builds what it needs in BUILD.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
distro=${DISTRO:?DISTRO must name a distribution image}
old=${OLD:?OLD must be a server version} new=${NEW:?NEW must be a newer server version}
build=$(mkdir -p "${BUILD:?}" && cd "$BUILD" && pwd)
builder=${BUILDER:?BUILDER must name the builder image}
work=$build/test
release=$(awk '$1 == "Release:" { print $2 }' "$root/packaging/rabbit-ears.spec")
mkdir -p "$work"

in_builder() {
    docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$root":/src:ro -v "$build":/build -e CACHE=/build/cache "$@"
}

if [ ! -f "$work/key.asc" ]; then
    in_builder "$builder" bash -c '
        export GNUPGHOME=$(mktemp -d)
        gpg --batch --quiet --passphrase "" --quick-gen-key "Rabbit Ears Test" rsa3072 sign never
        gpg --batch --armor --export-secret-keys > /build/test/key.asc'
fi
# Rebuilt every run, so the test sees the packaging as it is now; the
# downloads stay cached.
rm -rf "$work/rpms"
in_builder -e OUT=/build/test/rpms "$builder" /src/scripts/build.sh "$old" "$new" ffmpeg

in_builder -e KEY_FILE=/build/test/key.asc "$builder" bash -c "
    set -euo pipefail
    rm -rf /build/test/pool-old /build/test/pool-new
    mkdir -p /build/test/pool-old /build/test/pool-new
    cp /build/test/rpms/rabbit-ears-$old-$release.*.rpm /build/test/rpms/rabbit-ears-ffmpeg-*.rpm /build/test/pool-old/
    cp /build/test/rpms/rabbit-ears-$new-$release.*.rpm /build/test/pool-old/*.rpm /build/test/pool-new/
    /src/scripts/sign.sh /build/test/pool-new/*.rpm
    cp /build/test/pool-new/rabbit-ears-$old-$release.*.rpm /build/test/pool-new/rabbit-ears-ffmpeg-*.rpm /build/test/pool-old/
    for s in old new; do
        POOL=/build/test/pool-\$s SITE=/build/test/site-\$s BASE_URL=file:///srv/repo /src/scripts/site.sh
    done"

image=rabbit-ears-rpm-test-$(tr -c 'a-z0-9\n' - <<<"$distro")
docker build -q -t "$image" --build-arg BASE="$distro" -f "$root/test/distro.Dockerfile" "$root/test" >/dev/null
name=$image-$$
# Ports below 1024 privileged, as on a host, which Docker's default is not.
docker run -d --name "$name" --privileged --cgroupns=private --cpus 2 --memory 2g \
    --sysctl net.ipv4.ip_unprivileged_port_start=1024 \
    -v "$work/site-old":/srv/old:ro -v "$work/site-new":/srv/new:ro \
    -v "$root/test/install.sh":/usr/local/bin/install-test:ro "$image" >/dev/null
trap 'docker rm -f "$name" >/dev/null' EXIT
for _ in $(seq 30); do
    state=$(docker exec "$name" systemctl is-system-running 2>/dev/null || true)
    case $state in running | degraded) break ;; esac
    sleep 1
done
docker exec "$name" install-test
