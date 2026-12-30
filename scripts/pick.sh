#!/usr/bin/env bash
# Reads file names, one a line, and prints the rpms among them that the
# repository serves: every architecture of the newest KEEP (default 3)
# versions of each package. Names are NAME-VERSION-RELEASE.ARCH.rpm, as
# scripts/build.sh writes them.
set -euo pipefail
sed -nE 's/^(.+)-([^-]+-[^-]+)\.[^.]+\.rpm$/\1 \2 &/p' |
    sort -k1,1 -k2,2Vr |
    awk -v keep="${KEEP:-3}" '$1 != name { name = $1; n = 0; evr = "" } $2 != evr { n++; evr = $2 } n <= keep { print $3 }'
