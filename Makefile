# CI runs these same targets. Everything but `help` needs Docker.

BUILD ?= build
BUILDER := rabbit-ears-rpm-builder
# The server versions the install test upgrades between.
OLD ?= 0.62.0
NEW ?= 0.63.0
# Every distribution the install test covers.
DISTROS := fedora:44 fedora:45 almalinux:9 almalinux:10 rockylinux/rockylinux:9 rockylinux/rockylinux:10 \
	opensuse/leap:16.0 opensuse/tumbleweed
REPO_URL ?= https://rabbitears-media.github.io/rpm

BUILD_DIR = $(abspath $(BUILD))
IN_BUILDER = mkdir -p $(BUILD_DIR) && docker run --rm --user "$$(id -u):$$(id -g)" -e HOME=/tmp -v "$(CURDIR)":/src:ro -v "$(BUILD_DIR)":/build \
	-e CACHE=/build/cache

.DEFAULT_GOAL := help
.PHONY: help deps build lint test test-install test-e2e sign site clean

help: ## Print this target list
	@grep -hE '^[a-z0-9-]+:.*##' $(MAKEFILE_LIST) \
		| sort -t: -k1,1 \
		| awk 'BEGIN {FS = ":.*## "}; {printf "  %-14s %s\n", $$1, $$2}'

deps: ## Build the builder image
	docker build -q -t $(BUILDER) -f docker/builder.Dockerfile docker

build: ## Unsigned rpms of WHAT (server versions and "ffmpeg"; default NEW ffmpeg) into BUILD/rpms
	$(IN_BUILDER) $(BUILDER) env OUT=/build/rpms /src/scripts/build.sh $(or $(WHAT),$(NEW) ffmpeg)

lint: ## shellcheck the scripts, test pick.sh and rpmlint the rpms make build left
	docker run --rm -v "$(CURDIR)":/src:ro -w /src koalaman/shellcheck:stable -x scripts/*.sh test/*.sh
	$(IN_BUILDER) $(BUILDER) /src/test/pick.sh
	$(IN_BUILDER) $(BUILDER) bash -O failglob -c 'rpmlint -f /src/.rpmlintrc /build/rpms/*.rpm'

test: build lint ## build and lint, then the install test on every distribution
	@for d in $(DISTROS); do $(MAKE) --no-print-directory test-install DISTRO=$$d || exit $$?; done

test-install: ## Install OLD, upgrade to NEW and erase, in DISTRO
	@test -n "$(DISTRO)" || { echo "usage: make test-install DISTRO=<image>" >&2; exit 1; }
	DISTRO=$(DISTRO) OLD=$(OLD) NEW=$(NEW) BUILD=$(BUILD_DIR) BUILDER=$(BUILDER) scripts/test.sh

test-e2e: ## Install from the published repository at REPO_URL in each of DISTROS
	@for d in $(DISTROS); do \
		echo "== $$d"; \
		docker run --rm -e REPO_URL=$(REPO_URL) -v "$(CURDIR)/test/e2e.sh":/e2e.sh:ro $$d bash /e2e.sh || exit $$?; \
	done

sign: ## Sign the rpms in BUILD/rpms with the private key in KEY_FILE
	@test -n "$(KEY_FILE)" || { echo "usage: make sign KEY_FILE=<private key>" >&2; exit 1; }
	$(IN_BUILDER) -e KEY_FILE=/key.asc -v "$(abspath $(KEY_FILE))":/key.asc:ro \
		$(BUILDER) bash -c '/src/scripts/sign.sh /build/rpms/*.rpm'

site: ## Repository site in BUILD/site from the signed rpms in BUILD/pool, signed with KEY_FILE
	@test -n "$(KEY_FILE)" || { echo "usage: make site KEY_FILE=<private key>" >&2; exit 1; }
	$(IN_BUILDER) -e KEY_FILE=/key.asc -v "$(abspath $(KEY_FILE))":/key.asc:ro \
		$(BUILDER) env POOL=/build/pool SITE=/build/site BASE_URL=$(REPO_URL) /src/scripts/site.sh

clean: ## Remove build products
	rm -rf $(BUILD)
