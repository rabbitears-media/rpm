#!/usr/bin/env bash
# Installs, upgrades and erases rabbit-ears from the repository at /srv/repo,
# a link this switches from /srv/old (one server version) to /srv/new (a
# newer one), and checks each step. Runs as root in a distribution booted by
# systemd.
set -euo pipefail

step() { printf '\n== %s\n' "$*"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

health_version() { # [port]: waits for the server, prints its version
    local body
    for _ in $(seq 60); do
        if body=$(curl -fsS "http://127.0.0.1:${1:-8477}/api/v2/health" 2>/dev/null); then
            sed -n 's/.*"version":"\([^"]*\)".*/\1/p' <<<"$body"
            return
        fi
        sleep 1
    done
    journalctl -u rabbit-ears --no-pager | tail -30 >&2
    fail "the server did not answer on ${1:-8477}"
}

if command -v dnf >/dev/null; then
    add_repo() { cp /srv/repo/rabbit-ears.repo /etc/yum.repos.d/; }
    install() { dnf -y install "$@"; }
    upgrade() { dnf -y --refresh upgrade "$@"; }
    erase() { dnf -y remove "$@"; }
else
    add_repo() { zypper --non-interactive addrepo /srv/repo/rabbit-ears.repo; zypper --non-interactive --gpg-auto-import-keys refresh; }
    install() { zypper --non-interactive install "$@"; }
    upgrade() { zypper --non-interactive --gpg-auto-import-keys refresh; zypper --non-interactive update "$@"; }
    erase() { zypper --non-interactive remove "$@"; }
fi

arch=$(uname -m)
old=$(sed -n "s/^\(rabbit-ears-[0-9].*\)\.$arch\.rpm\$/\1/p" <(ls /srv/old/packages))
new=$(sed -n "s/^\(rabbit-ears-[0-9].*\)\.$arch\.rpm\$/\1/p" <(ls /srv/new/packages) | sort -V | tail -1)
old_version=${old#rabbit-ears-} new_version=${new#rabbit-ears-}
old_version=${old_version%-*} new_version=${new_version%-*}
[ "$old_version" != "$new_version" ] || fail "old and new repositories hold the same version"

step "install $old"
ln -sfn /srv/old /srv/repo
add_repo
install rabbit-ears
[ "$(rpm -q rabbit-ears)" = "$old.$arch" ] || fail "installed $(rpm -q rabbit-ears), not $old"
rpm -q rabbit-ears-ffmpeg
grep -q ':/var/lib/rabbit-ears:' <<<"$(getent passwd rabbit-ears)" || fail "no rabbit-ears user with home /var/lib/rabbit-ears"
[ "$(stat -c %U:%G:%a /var/lib/rabbit-ears)" = rabbit-ears:rabbit-ears:750 ] || fail "/var/lib/rabbit-ears is $(stat -c %U:%G:%a /var/lib/rabbit-ears)"
[ "$(stat -c %U:%G:%a /etc/rabbit-ears/rabbit-ears.env)" = root:rabbit-ears:640 ] || fail "the environment file is $(stat -c %U:%G:%a /etc/rabbit-ears/rabbit-ears.env)"
[ "$(systemctl is-enabled rabbit-ears)" = disabled ] || fail "the service is $(systemctl is-enabled rabbit-ears) after install, not disabled"
encoders=$(runuser -u rabbit-ears -- /usr/libexec/rabbit-ears/ffmpeg -hide_banner -encoders)
grep -q libx264 <<<"$encoders" || fail "the bundled ffmpeg lacks libx264"
grep -q libx265 <<<"$encoders" || fail "the bundled ffmpeg lacks libx265"
/usr/libexec/rabbit-ears/ffprobe -version | head -1
[ -f /usr/lib/firewalld/services/rabbit-ears.xml ] || fail "no firewalld service file"
rpm -V rabbit-ears rabbit-ears-ffmpeg || fail "rpm -V reports changed files"

step "start"
systemctl enable --now rabbit-ears
[ "$(health_version)" = "$old_version" ] || fail "the server is not $old_version"
pid=$(systemctl show -P MainPID rabbit-ears)
grep -q '^PATH=/usr/libexec/rabbit-ears:' <<<"$(tr '\0' '\n' < "/proc/$pid/environ")" ||
    fail "the service's PATH does not start with the bundled ffmpeg"
echo '# kept across upgrades' >> /etc/rabbit-ears/rabbit-ears.env

step "upgrade to $new"
ln -sfn /srv/new /srv/repo
upgrade rabbit-ears
[ "$(rpm -q rabbit-ears)" = "$new.$arch" ] || fail "upgraded to $(rpm -q rabbit-ears), not $new"
[ "$(systemctl show -P MainPID rabbit-ears)" != "$pid" ] || fail "the upgrade did not restart the service"
[ "$(health_version)" = "$new_version" ] || fail "the server is not $new_version after the upgrade"
grep -q '^# kept across upgrades$' /etc/rabbit-ears/rabbit-ears.env || fail "the upgrade replaced the edited environment file"
[ "$(systemctl is-enabled rabbit-ears)" = enabled ] || fail "the upgrade disabled the service"

step "port 80"
echo RABBIT_EARS_PORT=80 >> /etc/rabbit-ears/rabbit-ears.env
systemctl restart rabbit-ears
[ "$(health_version 80)" = "$new_version" ] || fail "the server did not answer on port 80"

step "erase"
erase rabbit-ears
! rpm -q rabbit-ears >/dev/null || fail "rabbit-ears is still installed"
! systemctl is-active -q rabbit-ears || fail "the service still runs"
[ ! -e /usr/lib/systemd/system/rabbit-ears.service ] || fail "the unit file is left"
[ -f /var/lib/rabbit-ears/rabbit-ears.db ] || fail "erasing removed the database"
getent passwd rabbit-ears >/dev/null || fail "erasing removed the user"
[ -f /etc/rabbit-ears/rabbit-ears.env.rpmsave ] || fail "the edited environment file was not saved as .rpmsave"

step "all checks passed"
