@./README.md

- The `packages` GitHub release is the pool of every signed rpm ever
  published, and the source of truth; the Pages site is rebuilt from it on
  every publish and serves the newest three versions of each package. Never
  delete or replace a pool asset: a published rpm's checksum must not change.
- The `release` workflow skips a run without `force` (every scheduled run)
  when the live site already has the newest server release and the pinned
  FFmpeg; after changing anything the site serves (`.repo` file, page, key),
  run it by hand with `force`.
- A new FFmpeg build is a change to `packaging/jellyfin-ffmpeg.env` (version,
  build and both archives' SHA-256 sums, which Jellyfin does not publish).
- Package name, service, user, data folder and environment file match the
  Debian packages in `rabbitears-media/apt`; change them in both or neither.
- Scriptlets call `systemctl` directly rather than the systemd rpm macros,
  whose expansions need helpers openSUSE lacks; dependencies are file paths
  rather than package names for the same reason.
- The signing key's private half is the `RPM_SIGNING_KEY` Actions secret;
  `packaging/RPM-GPG-KEY-rabbit-ears` is its public half. The tests sign with
  a throwaway key.
