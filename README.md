# Rabbit Ears RPM Repository
A signed dnf, yum and zypper repository of the Rabbit Ears media server for
Fedora, RHEL and its rebuilds, and openSUSE, on x86_64 and aarch64, served at
<https://rabbitears-media.github.io/rpm/>.

------------------------------------------------------------------------
## Installing
On Fedora, RHEL, AlmaLinux and Rocky Linux:
```sh
sudo curl -fsSL -o /etc/yum.repos.d/rabbit-ears.repo https://rabbitears-media.github.io/rpm/rabbit-ears.repo
sudo dnf install rabbit-ears
sudo systemctl enable --now rabbit-ears
```

On openSUSE:
```sh
sudo zypper addrepo https://rabbitears-media.github.io/rpm/rabbit-ears.repo
sudo zypper install rabbit-ears
sudo systemctl enable --now rabbit-ears
```

The first install asks to trust the repository key, fingerprint
`B4F7 1CC5 66B2 6F68 E1F7 9CD3 F0DD 401D E264 497A`. Then open
`http://<host>:8477` and finish setup there. `dnf upgrade` or `zypper update`
installs new server releases, which restart the service.
- Logs: `journalctl -u rabbit-ears`.
- An admin locked out of every device gets a temporary password with
  `sudo -u rabbit-ears env RABBIT_EARS_DB=/var/lib/rabbit-ears/rabbit-ears.db
  rabbit-ears reset-password <email>`.

To reach the server from other machines through firewalld:
```sh
sudo firewall-cmd --reload
sudo firewall-cmd --permanent --add-service=rabbit-ears --add-service=mdns
sudo firewall-cmd --reload
```

------------------------------------------------------------------------
## What gets installed
- `rabbit-ears`: the server at `/usr/bin/rabbit-ears`, and
  `rabbit-ears.service`, which runs it as the `rabbit-ears` system user,
  sandboxed, with its database and caches in `/var/lib/rabbit-ears`, the one
  folder it may write. Its media folders must be readable by that user.
- `/etc/rabbit-ears/rabbit-ears.env`: the server's settings (port, public
  address, TMDB key); upgrades keep an edited copy.
- `rabbit-ears-ffmpeg`: FFmpeg with libx264 and libx265, which the server
  needs and Fedora, RHEL and openSUSE do not ship, in
  `/usr/libexec/rabbit-ears/`, where only the service looks. It is Jellyfin's
  portable GPL build; it does not replace the system's `ffmpeg`. Setting
  `PATH` in the environment file makes the service use another one instead.
- `rabbit-ears` firewalld service: TCP and UDP 8477. A changed port needs its
  own firewall rule.
- Bonjour discovery needs `avahi-publish-service`, which dnf and zypper
  install as a weak dependency where it is packaged; clients find the server
  without it too.

Removing the package stops the service and keeps `/var/lib/rabbit-ears`, the
user and an edited environment file (as `.rpmsave`).

The service runs `unconfined_service_t` under SELinux, as every service whose
program has the default `bin_t` label does, so it runs with SELinux enforcing
without a policy module or port label.

------------------------------------------------------------------------
## Building
- Docker; `make deps` builds the builder image (AlmaLinux 9, whose `rpm` the
  other supported distributions all read).
- `make build` repackages the server's GitHub release archives and
  rabbit-ears-ffmpeg, unsigned, into `build/rpms/`.
- `make test` builds and lints, then installs, upgrades and erases the
  packages in each supported distribution, booted by systemd in a privileged
  container.
- `make test-e2e` installs from the live repository the way this README says.
- The `release` workflow publishes; nothing is released by hand.

------------------------------------------------------------------------
## Repository layout
- `packaging/` the specs, the service, sysusers, firewalld and environment
  files, the `.repo` file and site page, the public key, and the pinned
  Jellyfin FFmpeg build (`jellyfin-ffmpeg.env`).
- `scripts/` building, signing and site generation, run in the builder image.
- `test/` the install test and the live repository test.
- `docker/` the builder image.


------------------------------------------------------------------------
*End of README*
