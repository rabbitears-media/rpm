#!/usr/bin/env bash
# Builds unsigned rpms of rabbit-ears for each server version given, and of
# rabbit-ears-ffmpeg when given "ffmpeg", for every architecture, into OUT.
# Downloads go to CACHE and are checked against their SHA-256 sums first.
# Runs in the builder image.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
out=${OUT:?OUT must name the output folder}
cache=${CACHE:?CACHE must name the download folder}
arches=(x86_64 aarch64)
mkdir -p "$out" "$cache"
src=$(mktemp -d)
trap 'rm -rf "$src"' EXIT
cp -p "$root"/packaging/* "$src"/

fetch() { # url sha256
    local file=$cache/${1##*/}
    if [ ! -f "$file" ] || ! echo "$2  $file" | sha256sum -c --quiet - 2>/dev/null; then
        curl -fsSL --retry 3 --max-time 600 -o "$file.part" "$1"
        echo "$2  $file.part" | sha256sum -c --quiet -
        mv "$file.part" "$file"
    fi
}

rpmbuild_in() { # spec arch defines...
    local spec=$1 arch=$2
    shift 2
    rpmbuild -bb --quiet --target "$arch" \
        --define "_sourcedir $src" \
        --define "_topdir $cache/rpmbuild" \
        --define "_rpmdir $out" \
        --define "_build_name_fmt %%{NAME}-%%{VERSION}-%%{RELEASE}.%%{ARCH}.rpm" \
        "$@" "$spec"
}

server() { # version
    local version=$1 base=https://github.com/rabbitears-media/server/releases/download/v$1
    local sums
    sums=$(curl -fsSL --retry 3 --max-time 60 "$base/SHA256SUMS")
    for arch in "${arches[@]}"; do
        local goarch=amd64
        [ "$arch" = aarch64 ] && goarch=arm64
        local name=rabbit-ears-server-v$version-linux-$goarch.tar.gz
        local sum
        sum=$(awk -v n="$name" '$2 == n { print $1 }' <<<"$sums")
        [ -n "$sum" ] || { echo "SHA256SUMS of v$version lists no $name" >&2; exit 1; }
        fetch "$base/$name" "$sum"
        ln -sf "$cache/$name" "$src/$name"
        rpmbuild_in "$src/rabbit-ears.spec" "$arch" \
            --define "server_version $version"
    done
}

ffmpeg() {
    # shellcheck source=packaging/jellyfin-ffmpeg.env
    . "$root/packaging/jellyfin-ffmpeg.env"
    local tag=v$FFMPEG_VERSION-$FFMPEG_BUILD
    for arch in "${arches[@]}"; do
        local jfarch=linux64 sum=$FFMPEG_SHA256_X86_64
        [ "$arch" = aarch64 ] && jfarch=linuxarm64 sum=$FFMPEG_SHA256_AARCH64
        local name=jellyfin-ffmpeg_${FFMPEG_VERSION}-${FFMPEG_BUILD}_portable_${jfarch}-gpl.tar.xz
        fetch "https://github.com/jellyfin/jellyfin-ffmpeg/releases/download/$tag/$name" "$sum"
        ln -sf "$cache/$name" "$src/$name"
        rpmbuild_in "$src/rabbit-ears-ffmpeg.spec" "$arch" \
            --define "ffmpeg_version $FFMPEG_VERSION" --define "ffmpeg_build $FFMPEG_BUILD"
    done
}

[ $# -gt 0 ] || { echo "usage: build.sh <server version>... | ffmpeg" >&2; exit 2; }
for what in "$@"; do
    case $what in
        ffmpeg) ffmpeg ;;
        *) server "$what" ;;
    esac
done
