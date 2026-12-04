IMAGE_NAME            ?= metabinkit
VERSION               ?= 0.2.4
IMAGE_TAG             ?= $(VERSION)
DEV_BRANCH            ?= devel
DOCKER                ?= $(shell command -v docker 2>/dev/null || command -v podman 2>/dev/null || echo docker)
APPTAINER             ?= $(shell command -v apptainer 2>/dev/null || command -v singularity 2>/dev/null || echo apptainer)
DOCKERFILE            ?= Dockerfile
APPTAINER_DEF         ?= Apptainer.def
SIF                   ?= $(IMAGE_NAME).sif
APPTAINER_BUILD_FLAGS ?= --fakeroot
RUNTIME               ?= apptainer

.PHONY: help docker apptainer test test-apptainer test-docker clean release release2master

help:
	@echo "Targets:"
	@echo "  make docker          Build Docker/Podman image ($(IMAGE_NAME):$(IMAGE_TAG)) from $(DOCKERFILE)"
	@echo "  make apptainer       Build Apptainer image ($(SIF)) from $(APPTAINER_DEF)"
	@echo "  make test            Run test suite in container (default: RUNTIME=$(RUNTIME))"
	@echo "  make test-apptainer  Run test suite inside $(SIF) (builds $(SIF) if missing)"
	@echo "  make test-docker     Run test suite inside $(IMAGE_NAME):$(IMAGE_TAG)"
	@echo "  make release         Bump version, commit, tag, and push (e.g. make release VERSION=0.2.4)"
	@echo "  make release2master  Merge $(DEV_BRANCH) into master, push, and switch back"
	@echo "  make clean           Remove generated $(SIF) image"
	@echo ""
	@echo "Variables (override on command line):"
	@echo "  RUNTIME=apptainer|docker   Container runtime used by 'make test'"
	@echo "  IMAGE_NAME=$(IMAGE_NAME)   Image name"
	@echo "  VERSION=$(VERSION)         Release version (also default IMAGE_TAG)"
	@echo "  IMAGE_TAG=$(IMAGE_TAG)     Image tag"
	@echo "  DEV_BRANCH=$(DEV_BRANCH)   Source branch for release2master"
	@echo "  SIF=$(SIF)                 Output Apptainer .sif path"
	@echo "  APPTAINER_BUILD_FLAGS='$(APPTAINER_BUILD_FLAGS)'"

docker: $(DOCKERFILE)
	$(DOCKER) build -f $(DOCKERFILE) -t $(IMAGE_NAME):$(IMAGE_TAG) -t $(IMAGE_NAME):latest .

apptainer: $(SIF)

$(SIF): $(APPTAINER_DEF) install.sh $(wildcard exe/*) $(wildcard R/*)
	$(APPTAINER) build $(APPTAINER_BUILD_FLAGS) $@ $(APPTAINER_DEF)

test: test-$(RUNTIME)

test-apptainer: $(SIF)
	$(APPTAINER) exec --cleanenv --bind "$(CURDIR):/work" --pwd /work $(SIF) ./tests/run_all_tests.sh

test-docker:
	$(DOCKER) run --rm -v "$(CURDIR):/work" -w /work $(IMAGE_NAME):$(IMAGE_TAG) ./tests/run_all_tests.sh

clean:
	rm -f $(SIF)

release:
	@git diff --quiet && git diff --cached --quiet || { echo "ERROR: working tree is not clean. Commit or stash changes first." >&2; exit 1; }
	@if git rev-parse -q --verify "refs/tags/$(VERSION)" >/dev/null; then \
		echo "ERROR: tag $(VERSION) already exists. Pass a new version: make release VERSION=x.y.z" >&2; \
		exit 1; \
	fi
	git pull --ff-only
	sed -i 's/metabinkit\.version <-.*/metabinkit.version <- "$(VERSION)"/' R/metabinkit.R
	sed -i 's/metabinkit_version=.*/metabinkit_version="$(VERSION)"/' exe/metabinkit_shared.sh
	sed -i 's/^VERSION[[:space:]]*?=.*/VERSION               ?= $(VERSION)/' Makefile
	sed -i 's/version="[^"]*"/version="$(VERSION)"/' Dockerfile
	sed -i 's/^    Version .*/    Version $(VERSION)/' Apptainer.def
	git commit -m "New version $(VERSION)" R/metabinkit.R exe/metabinkit_shared.sh Makefile Dockerfile Apptainer.def
	git tag -a "$(VERSION)" -m "v$(VERSION)"
	git push --follow-tags

release2master:
	@git diff --quiet && git diff --cached --quiet || { echo "ERROR: working tree is not clean. Commit or stash changes first." >&2; exit 1; }
	@git rev-parse -q --verify "refs/heads/$(DEV_BRANCH)" >/dev/null || { echo "ERROR: branch '$(DEV_BRANCH)' does not exist." >&2; exit 1; }
	git checkout master && \
	git pull --ff-only && \
	git merge "$(DEV_BRANCH)" && \
	git push && \
	git checkout "$(DEV_BRANCH)"
