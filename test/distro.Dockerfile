# A distribution booted by systemd, for the install tests.
ARG BASE
FROM ${BASE}
RUN if command -v dnf >/dev/null; then dnf -y install systemd util-linux /usr/bin/curl && dnf clean all; \
    else zypper --non-interactive install systemd util-linux curl && zypper clean --all; fi
ENV container=docker
STOPSIGNAL SIGRTMIN+3
CMD ["/usr/lib/systemd/systemd"]
