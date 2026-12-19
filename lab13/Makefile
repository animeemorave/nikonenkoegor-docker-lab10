SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
export OBJC_DISABLE_INITIALIZE_FORK_SAFETY := YES
export PACKER_CACHE_DIR := $(CURDIR)/.build/cache
export PACKER_PLUGIN_PATH := $(CURDIR)/.build/plugins
PACKER = $(if $(wildcard $(CURDIR)/.build/bin/packer),$(CURDIR)/.build/bin/packer,packer)

.PHONY: help tools prepare init validate build deploy verify stop

help:
	@echo "make tools | init | validate | build | deploy | verify | stop"

tools:
	bash scripts/install-packer.sh

prepare:
	@mkdir -p .build evidence
	@if [ -d .build/image ] && [ -z "$$(ls -A .build/image)" ]; then rmdir .build/image; fi
	@test -f .build/packer-ssh || ssh-keygen -q -t ed25519 -N '' -f .build/packer-ssh

init: prepare
	$(PACKER) init .

validate: init
	$(PACKER) fmt .
	PKR_VAR_qemu_prefix="$$(brew --prefix qemu)" $(PACKER) validate .
	ansible-playbook -i ansible/inventory.ini ansible/provision.yml --syntax-check
	ansible-playbook -i ansible/inventory.ini ansible/deploy.yml --syntax-check

build: validate
	PKR_VAR_qemu_prefix="$$(brew --prefix qemu)" $(PACKER) build . 2>&1 | tee evidence/packer-build.log

deploy:
	@mkdir -p evidence
	ansible-playbook -i ansible/inventory.ini ansible/deploy.yml $(EXTRA_ARGS) 2>&1 | tee evidence/deploy.log

verify:
	@mkdir -p evidence
	ansible-playbook -i ansible/inventory.ini ansible/deploy.yml $(EXTRA_ARGS) -e verify_reboot=true 2>&1 | tee evidence/reboot.log
	ansible-playbook -i ansible/inventory.ini ansible/deploy.yml $(EXTRA_ARGS) 2>&1 | tee evidence/repeat.log

stop:
	limactl stop lab13-app
