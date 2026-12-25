# Builds, signs and indexes the packages. EL9's rpm is the oldest of the
# supported distributions, so what it writes every one of them reads.
FROM almalinux:9
RUN dnf -y install epel-release \
 && dnf -y install rpm-build rpm-sign systemd-rpm-macros createrepo_c gnupg2 rpmlint \
 && dnf clean all
