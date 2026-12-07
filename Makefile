BUILDDIR:=$(shell pwd)

BUILDROOT=$(BUILDDIR)/buildroot
BUILDROOT_EXTERNAL=$(BUILDDIR)/buildroot-external
DEFCONFIG_DIR = $(BUILDROOT_EXTERNAL)/configs

TARGETS := $(notdir $(patsubst %_defconfig,%,$(wildcard $(DEFCONFIG_DIR)/*_defconfig)))
TARGETS_CONFIG := $(notdir $(patsubst %_defconfig,%-config,$(wildcard $(DEFCONFIG_DIR)/*_defconfig)))

# Set O variable if not already done on the command line
ifneq ("$(origin O)", "command line")
O := $(BUILDDIR)/output
else
override O := $(BUILDDIR)/$(O)
endif

# Use the date of the last commit that changed the image inputs.
# Use the newest file mtime when Git is unavailable, e.g. in a worktree.
ifeq ($(origin SOURCE_DATE_EPOCH),undefined)
SOURCE_DATE_EPOCH := $(shell git -C $(BUILDDIR) log -1 --format=%ct -- buildroot buildroot-external Dockerfile Makefile 2>/dev/null)
ifeq ($(SOURCE_DATE_EPOCH),)
SOURCE_DATE_EPOCH := $(shell find $(BUILDROOT_EXTERNAL) $(BUILDDIR)/Dockerfile $(BUILDDIR)/Makefile -printf '%T@\n' 2>/dev/null | sort -n | tail -1 | cut -d. -f1)
endif
endif
ifneq ($(SOURCE_DATE_EPOCH),)
export SOURCE_DATE_EPOCH
endif

# Build paths end up in the image, so only builds in this directory are reproducible
REPRODUCIBLE_O := /build/output

################################################################################

SILENT := $(findstring s,$(word 1, $(MAKEFLAGS)))

define print
	$(if $(SILENT),,$(info $1))
endef

COLOR_STEP := $(shell tput smso 2>/dev/null)
COLOR_WARN := $(shell (tput setab 3; tput setaf 0) 2>/dev/null)
TERM_RESET := $(shell tput sgr0 2>/dev/null)

################################################################################

.NOTPARALLEL: $(TARGETS) $(TARGETS_CONFIG) default

.PHONY: $(TARGETS) $(TARGETS_CONFIG) default buildroot-help help

# fallback target when target undefined here is given
.DEFAULT:
	$(call print,$(COLOR_STEP)=== Falling back to Buildroot target '$@' ===$(TERM_RESET))
	$(MAKE) -C $(BUILDROOT) O=$(O) BR2_EXTERNAL=$(BUILDROOT_EXTERNAL) "$@"

# default target when no target is given - must be first in Makefile
default:
	$(MAKE) -C $(BUILDROOT) O=$(O) BR2_EXTERNAL=$(BUILDROOT_EXTERNAL)

$(TARGETS_CONFIG): %-config:
	@if [ -f $(O)/.config ] && ! grep -q 'BR2_DEFCONFIG="$(DEFCONFIG_DIR)/$*_defconfig"' $(O)/.config; then \
		echo "$(COLOR_WARN)WARNING: Output directory '$(O)' already contains files for another target!$(TERM_RESET)"; \
		echo "         Before running build for a different target, run 'make distclean' first."; \
		echo ""; \
		bash -c 'read -t 10 -p "Waiting 10s, press enter to continue or Ctrl-C to abort..."' || true; \
	fi
	$(call print,$(COLOR_STEP)=== Using $*_defconfig ===$(TERM_RESET))
	$(MAKE) -C $(BUILDROOT) O=$(O) BR2_EXTERNAL=$(BUILDROOT_EXTERNAL) "$*_defconfig"

$(TARGETS): %: %-config
	@if [ "$$(realpath -m $(O))" != "$(REPRODUCIBLE_O)" ]; then \
		echo "$(COLOR_WARN)WARNING: Output directory '$$(realpath -m $(O))' is not '$(REPRODUCIBLE_O)'.$(TERM_RESET)"; \
		echo "         The build will not be reproducible."; \
		echo ""; \
	fi
	$(call print,$(COLOR_STEP)=== Building $@ ===$(TERM_RESET))
	$(MAKE) -C $(BUILDROOT) O=$(O) BR2_EXTERNAL=$(BUILDROOT_EXTERNAL)

buildroot-help:
	$(MAKE) -C $(BUILDROOT) O=$(O) BR2_EXTERNAL=$(BUILDROOT_EXTERNAL) help

help:
	@echo "Run 'make <target>' to build a target image."
	@echo "Run 'make <target>-config' to configure buildroot for a target."
	@echo ""
	@echo "Supported targets: $(TARGETS)"
	@echo ""
	@echo "Unknown Makefile targets fall back to Buildroot make - for details run 'make buildroot-help'"
