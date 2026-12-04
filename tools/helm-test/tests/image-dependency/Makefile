SHELL = /bin/bash
IMAGE ?= helm-test-local-image:test
DELETE_CLUSTER := $(abspath ../../delete-cluster)

.PHONY: all
all: build

.PHONY: build
build:
	docker build --tag $(IMAGE) .

# Deletes the test cluster and the locally built image.
.PHONY: clean
clean:
	$(DELETE_CLUSTER) .
	-docker rmi $(IMAGE)
