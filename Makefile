VERSION := $(shell cat ./version)
RELEASE := $(shell cat ./release)
FF_BETA_SUFFIX ?=

FF_BASE_URL ?= https://archive.mozilla.org/pub/firefox/releases
FF_CHANNEL ?= releases
FF_BUILD ?= build1

FF_SOURCE_TARBALL := firefox-$(VERSION)$(FF_BETA_SUFFIX).source.tar.xz
FF_SOURCE_DIR := firefox-$(VERSION)
LW_SOURCE_DIR := librewolf-$(VERSION)-$(RELEASE)
LW_SOURCE_TARBALL := librewolf-$(VERSION)-$(RELEASE).source.tar.gz

DEBS := python3 python3-dev python3-pip
RPMS := python3 python3-devel

DOCKER_IMAGE := librewolf-build-image
DOCKER_TARGETS := docker-build-image docker-run-build-job docker-remove-image
WOODPECKER_TARGETS := fetch-upstream-woodpecker check-patchfail-woodpecker
TESTING_TARGETS := full-test test test-linux test-macos test-windows

ifeq ($(FF_CHANNEL),candidates)
FF_SOURCE_URL := https://archive.mozilla.org/pub/firefox/candidates/$(VERSION)-candidates/$(FF_BUILD)/source/$(FF_SOURCE_TARBALL)
else ifeq ($(FF_CHANNEL),beta)
FF_SOURCE_URL := https://archive.mozilla.org/pub/firefox/candidates/$(VERSION)$(FF_BETA_SUFFIX)-candidates/$(FF_BUILD)/source/$(FF_SOURCE_TARBALL)
else
FF_SOURCE_URL := $(FF_BASE_URL)/$(VERSION)/source/$(FF_SOURCE_TARBALL)
endif

.PHONY: all help clean veryclean distclean
.PHONY: bootstrap setup-wasi fetch dir build package run
.PHONY: check update patches moztree
.PHONY: check-patchfail check-fuzz fixfuzz
.PHONY: setup-debian setup-fedora
.PHONY: $(DOCKER_TARGETS) $(WOODPECKER_TARGETS) $(TESTING_TARGETS)

all: $(LW_SOURCE_TARBALL)

help:
		@echo "Usage: make [target]"
		@echo ""
		@echo "Main:"
		@echo "  all              - Build LibreWolf source archive"
		@echo "  fetch            - Download Firefox source"
		@echo "  dir              - Extract and apply patches"
		@echo "  build            - Compile LibreWolf"
		@echo "  package          - Create distributable packages"
		@echo "  run              - Run LibreWolf"
		@echo ""
		@echo "Maintenance:"
		@echo "  check            - Check for new Firefox version"
		@echo "  update           - Update settings submodule"
		@echo "  clean            - Remove build artifacts"
		@echo "  veryclean        - Also remove source directory"
		@echo "  distclean        - Also remove downloaded tarballs"
		@echo ""
		@echo "Patching:"
		@echo "  patches          - Clean everything and re-apply patches"
		@echo "  moztree          - Show LW source tree"
		@echo "  check-patchfail  - Check patches for errors"
		@echo "  check-fuzz       - Check patches for fuzz"
		@echo "  fixfuzz          - Fix the fuzz"
		@echo ""
		@echo "Environment:"
		@echo "  bootstrap        - Bootstrap the build environment"
		@echo "  setup-wasi       - Setup WASM sandbox libraries"
		@echo "  setup-debian     - Install dependencies on Debian/Ubuntu"
		@echo "  setup-fedora     - Install dependencies on Fedora"
		@echo ""
		@echo "Docker: $(DOCKER_TARGETS)"
		@echo "Tests:  $(TESTING_TARGETS)"

check:
		-bash -c ./scripts/update-settings-module.sh
		python3 scripts/update-version.py
		cut -f1 version > version.tmp
		mv -vf version.tmp version
		@echo ""
		@echo "Firefox version   : $$(cat version)"
		@echo "LibreWolf release : $$(cat release)"
		@echo ""

update:
		-bash -c ./scripts/update-settings-module.sh

clean:
		rm -rf *~ public_key.asc $(FF_SOURCE_DIR) $(LW_SOURCE_TARBALL) $(LW_SOURCE_TARBALL).sha256sum $(LW_SOURCE_TARBALL).sha512sum firefox-$(VERSION) patchfail.out patchfail-fuzz.out

veryclean: clean
		rm -rf $(LW_SOURCE_DIR)

distclean: veryclean
		rm -f $(FF_SOURCE_TARBALL) $(FF_SOURCE_TARBALL).asc

fetch: $(FF_SOURCE_TARBALL)

 $(FF_SOURCE_TARBALL):
		wget -qO public_key.asc "https://keys.openpgp.org/vks/v1/by-fingerprint/14F26682D0916CDD81E37B6D61B7B526D98F0353"
		gpg --import public_key.asc
		rm -f public_key.asc
		wget -qO $(FF_SOURCE_TARBALL).asc "$(FF_SOURCE_URL).asc"
		wget -qO $(FF_SOURCE_TARBALL) "$(FF_SOURCE_URL)"
		gpg --verify $(FF_SOURCE_TARBALL).asc $(FF_SOURCE_TARBALL)

dir: $(LW_SOURCE_DIR)

 $(LW_SOURCE_DIR): $(FF_SOURCE_TARBALL) ./version ./release scripts/librewolf-patches.py assets/mozconfig assets/patches.txt
		rm -rf $(FF_SOURCE_DIR) $(LW_SOURCE_DIR)
		tar xf $(FF_SOURCE_TARBALL)
		mv $(FF_SOURCE_DIR) $(LW_SOURCE_DIR)
		python3 scripts/librewolf-patches.py $(VERSION) $(RELEASE)

patches:
		$(MAKE) veryclean
		$(MAKE) dir

moztree:
		(cd $(LW_SOURCE_DIR) && ../scripts/moztree)

bootstrap: $(LW_SOURCE_DIR)
		(sudo apt-get -y install $(DEBS); true)
		(sudo rpm -y install $(RPMS); true)
		(cd $(LW_SOURCE_DIR) && MOZBUILD_STATE_PATH=$$HOME/.mozbuild ./mach --no-interactive bootstrap --application-choice=browser)

setup-wasi:
		./scripts/setup-wasi-linux.sh

build: $(LW_SOURCE_DIR)
		(cd $(LW_SOURCE_DIR) && ./mach build)

package:
		(cd $(LW_SOURCE_DIR) && cat browser/locales/shipped-locales | xargs ./mach package-multi-locale --locales)
		cp -v $(LW_SOURCE_DIR)/obj-*/dist/librewolf-$(VERSION)-$(RELEASE).en-US.*.tar.xz .

run:
		(cd $(LW_SOURCE_DIR) && ./mach run)

 $(LW_SOURCE_TARBALL): $(LW_SOURCE_DIR)
		rm -f $(LW_SOURCE_TARBALL)
		tar cf librewolf-$(VERSION)-$(RELEASE).source.tar $(LW_SOURCE_DIR)
		pigz -6 librewolf-$(VERSION)-$(RELEASE).source.tar
		touch $(LW_SOURCE_DIR)
		sha256sum $(LW_SOURCE_TARBALL) > $(LW_SOURCE_TARBALL).sha256sum
		cat $(LW_SOURCE_TARBALL).sha256sum
		sha256sum -c $(LW_SOURCE_TARBALL).sha256sum
		sha512sum $(LW_SOURCE_TARBALL) > $(LW_SOURCE_TARBALL).sha512sum
		cat $(LW_SOURCE_TARBALL).sha512sum
		sha512sum -c $(LW_SOURCE_TARBALL).sha512sum
		if [ -n "$${SIGNING_KEY}" ]; then printf '%s\n' "$${SIGNING_KEY}" | gpg --import && gpg --detach-sign $(LW_SOURCE_TARBALL) && ls -lh $(LW_SOURCE_TARBALL).sig; fi
		ls -lh $(LW_SOURCE_TARBALL)*

check-patchfail:
		sh -c "./scripts/check-patchfail.sh" > patchfail.out

check-fuzz:
		-sh -c "./scripts/check-patchfail.sh --fuzz=0" > patchfail-fuzz.out

fixfuzz:
		sh -c "./scripts/fuzzfail.sh"

docker-build-image:
		docker build --no-cache -t $(DOCKER_IMAGE) - < assets/Dockerfile

docker-run-build-job:
		docker run -v $$(pwd):/output --rm $(DOCKER_IMAGE) sh -c "git pull && make fetch && make build package && cp -v ./*.xz /output"

docker-remove-image:
		docker rmi $(DOCKER_IMAGE)

setup-debian:
		apt-get -y install mercurial python3 python3-dev python3-pip curl wget dpkg-sig libssl-dev zstd libxml2-dev

setup-fedora:
		dnf -y install python3 curl wget zstd python3-devel python3-pip mercurial openssl-devel libxml2-devel

check-patchfail-woodpecker:
		( sh -c "./scripts/check-patchfail.sh" > patchfail.out ; exit_code=$$? ; \
		cat patchfail.out ; rm -f patchfail.out ; exit $$exit_code )

fetch-upstream-woodpecker: fetch

test: full-test

full-test: $(LW_SOURCE_TARBALL)
		${MAKE} -f assets/testing.mk bsys6_x86_64_linux_xz_artifact

test-linux: full-test

test-candidate:
		$(MAKE) FF_CHANNEL=candidates FF_BUILD=$(FF_BUILD) test-linux

test-beta:
		$(MAKE) FF_CHANNEL=beta FF_BUILD=$(FF_BUILD) FF_BETA_SUFFIX=$(FF_BETA_SUFFIX) test-linux

test-macos: $(LW_SOURCE_TARBALL)
		${MAKE} -f assets/testing.mk bsys6_x86_64_macos_dmg_artifact

test-windows: $(LW_SOURCE_TARBALL)
		${MAKE} -f assets/testing.mk bsys6_x86_64_windows_zip_artifact
