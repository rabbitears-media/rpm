# Repackages Jellyfin's portable GPL build of FFmpeg, which links only the C
# library; nothing is compiled, so one host builds every architecture with
# --target. The host's strip and debuginfo tools cannot read a foreign
# binary: skip them.
%global debug_package %{nil}
%global __os_install_post %{nil}
%global _build_id_links none

%ifarch x86_64
%global jfarch linux64
%endif
%ifarch aarch64
%global jfarch linuxarm64
%endif

Name:           rabbit-ears-ffmpeg
Version:        %{ffmpeg_version}
Release:        %{ffmpeg_build}
Summary:        FFmpeg with libx264 and libx265 for the Rabbit Ears server
License:        GPL-3.0-or-later
Vendor:         Rabbit Ears
Packager:       Rabbit Ears Packages <dev@legitimate.enterprises>
URL:            https://github.com/jellyfin/jellyfin-ffmpeg
Source0:        jellyfin-ffmpeg_%{version}-%{release}_portable_%{jfarch}-gpl.tar.xz
Source1:        COPYING.GPLv3
Source2:        README.source
ExclusiveArch:  x86_64 aarch64

%description
ffmpeg and ffprobe from Jellyfin's portable GPL build, in
%{_libexecdir}/rabbit-ears, where only the rabbit-ears service looks for
them; they do not replace the system's ffmpeg.

%prep
%setup -q -c
cp -p %{SOURCE1} .
sed "s/@VERSION@/%{version}-%{release}/g" %{SOURCE2} > README.source

%install
install -Dpm 0755 ffmpeg %{buildroot}%{_libexecdir}/rabbit-ears/ffmpeg
install -Dpm 0755 ffprobe %{buildroot}%{_libexecdir}/rabbit-ears/ffprobe

%files
%license COPYING.GPLv3
%doc README.source
%dir %{_libexecdir}/rabbit-ears
%{_libexecdir}/rabbit-ears/ffmpeg
%{_libexecdir}/rabbit-ears/ffprobe
