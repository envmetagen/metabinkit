IMAGE_NAME            ?= metabinkit
IMAGE_TAG             ?= 0.2.3
DOCKER                ?= $(shell command -v docker 2>/dev/null || command -v podman 2>/dev/null || echo docker)
APPTAINER             ?= $(shell command -v apptainer 2>/dev/null || command -v singularity 2>/dev/null || echo apptainer)
DOCKERFILE            ?= Dockerfile
APPTAINER_DEF         ?= Apptainer.def
SIF                   ?= $(IMAGE_NAME).sif
APPTAINER_BUILD_FLAGS ?= --fakeroot
RUNTIME               ?= apptainer

.PHONY: help docker apptainer test test-apptainer test-docker clean

help:
	@echo "Targets:"
	@echo "  make docker          Build Docker/Podman image ($(IMAGE_NAME):$(IMAGE_TAG)) from $(DOCKERFILE)"
	@echo "  make apptainer       Build Apptainer image ($(SIF)) from $(APPTAINER_DEF)"
	@echo "  make test            Run test suite in container (default: RUNTIME=$(RUNTIME))"
	@echo "  make test-apptainer  Run test suite inside $(SIF) (builds $(SIF) if missing)"
	@echo "  make test-docker     Run test suite inside $(IMAGE_NAME):$(IMAGE_TAG)"
	@echo "  make clean           Remove generated $(SIF) image"
	@echo ""
	@echo "Variables (override on command line):"
	@echo "  RUNTIME=apptainer|docker   Container runtime used by 'make test'"
	@echo "  IMAGE_NAME=$(IMAGE_NAME)   Image name"
	@echo "  IMAGE_TAG=$(IMAGE_TAG)     Image tag"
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
