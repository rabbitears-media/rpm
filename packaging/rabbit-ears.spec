# Repackages the server's static release binary; nothing is compiled, so
# one host builds every architecture with --target. The host's strip and
# debuginfo tools cannot read a foreign binary: skip them.
%global debug_package %{nil}
%global __os_install_post %{nil}
%global _build_id_links none

%ifarch x86_64
%global goarch amd64
%endif
%ifarch aarch64
%global goarch arm64
%endif

Name:           rabbit-ears
Version:        %{server_version}
Release:        1
Summary:        Self-hosted media server
License:        MIT
Vendor:         Rabbit Ears
Packager:       Rabbit Ears Packages <dev@legitimate.enterprises>
URL:            https://github.com/rabbitears-media/server
Source0:        rabbit-ears-server-v%{version}-linux-%{goarch}.tar.gz
Source1:        rabbit-ears.service
Source2:        rabbit-ears.sysusers
Source3:        rabbit-ears.env
Source4:        rabbit-ears.firewalld.xml
ExclusiveArch:  x86_64 aarch64

# File dependencies, not package names, so one package installs on Fedora,
# RHEL and openSUSE alike.
Requires:       rabbit-ears-ffmpeg >= 7
Requires:       /usr/bin/pkill
Requires:       /usr/bin/nice
Requires(pre):  /usr/bin/getent
Requires(pre):  /usr/sbin/useradd
Requires(pre):  /usr/sbin/groupadd
Recommends:     /usr/bin/avahi-publish-service

%description
Rabbit Ears is a self-hosted media server with native clients. This package
runs it as the rabbit-ears systemd service, with its data in
/var/lib/rabbit-ears.

%prep
%setup -q -n rabbit-ears-server-v%{version}-linux-%{goarch}

%install
install -Dpm 0755 rabbit-ears %{buildroot}%{_bindir}/rabbit-ears
install -Dpm 0644 %{SOURCE1} %{buildroot}%{_unitdir}/rabbit-ears.service
install -Dpm 0644 %{SOURCE2} %{buildroot}%{_sysusersdir}/rabbit-ears.conf
install -Dpm 0640 %{SOURCE3} %{buildroot}%{_sysconfdir}/rabbit-ears/rabbit-ears.env
install -Dpm 0644 %{SOURCE4} %{buildroot}%{_prefix}/lib/firewalld/services/rabbit-ears.xml
install -dm 0750 %{buildroot}%{_sharedstatedir}/rabbit-ears

# The scriptlets call systemctl themselves instead of the systemd macros:
# those expand to the build host's helpers, which openSUSE does not ship.
%pre
%sysusers_create_compat %{SOURCE2}

%post
if [ -d /run/systemd/system ]; then
    systemctl daemon-reload >/dev/null 2>&1 || :
fi
if [ $1 -eq 1 ]; then
    systemctl --no-reload preset rabbit-ears.service >/dev/null 2>&1 || :
fi

%preun
if [ $1 -eq 0 ]; then
    systemctl --no-reload disable --now rabbit-ears.service >/dev/null 2>&1 || :
fi

%postun
if [ -d /run/systemd/system ]; then
    systemctl daemon-reload >/dev/null 2>&1 || :
    if [ $1 -ge 1 ]; then
        systemctl try-restart rabbit-ears.service >/dev/null 2>&1 || :
    fi
fi

%files
%license LICENSE
%{_bindir}/rabbit-ears
%{_unitdir}/rabbit-ears.service
%{_sysusersdir}/rabbit-ears.conf
%dir %{_prefix}/lib/firewalld
%dir %{_prefix}/lib/firewalld/services
%{_prefix}/lib/firewalld/services/rabbit-ears.xml
%dir %attr(0750,root,rabbit-ears) %{_sysconfdir}/rabbit-ears
%config(noreplace) %attr(0640,root,rabbit-ears) %{_sysconfdir}/rabbit-ears/rabbit-ears.env
%dir %attr(0750,rabbit-ears,rabbit-ears) %{_sharedstatedir}/rabbit-ears
