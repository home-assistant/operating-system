BUILDDIR:=$(shell pwd)

BUILDROOT=$(BUILDDIR)/buildroot
BUILDROOT_EXTERNAL=$(BUILDDIR)/buildroot-external
# Additional Buildroot external trees (space separated absolute paths)
BR2_EXTERNAL_EXTRA ?=
BR2_EXTERNAL_ALL = $(strip $(BUILDROOT_EXTERNAL) $(BR2_EXTERNAL_EXTRA))

DEFCONFIGS := $(foreach tree,$(BR2_EXTERNAL_ALL),$(wildcard $(tree)/configs/*_defconfig))

TARGETS := $(notdir $(patsubst %_defconfig,%,$(DEFCONFIGS)))
TARGETS_CONFIG := $(notdir $(patsubst %_defconfig,%-config,$(DEFCONFIGS)))

# Board names must be unique across all external trees
DUPLICATE_TARGETS := $(sort $(foreach t,$(TARGETS),$(if $(filter-out 1,$(words $(filter $(t),$(TARGETS)))),$(t))))
ifneq ($(DUPLICATE_TARGETS),)
$(error Defconfigs found in more than one external tree: $(DUPLICATE_TARGETS))
endif

# Set O variable if not already done on the command line
ifneq ("$(origin O)", "command line")
O := $(BUILDDIR)/output
else
override O := $(if $(filter /%,$(O)),$(O),$(BUILDDIR)/$(O))
endif

# Use the date of the last commit that changed the image inputs.
# Use the newest file mtime when Git is unavailable, e.g. in a worktree.
ifeq ($(origin SOURCE_DATE_EPOCH),undefined)
SOURCE_DATE_EPOCH := $(shell git -C $(BUILDDIR) log -1 --format=%ct -- buildroot buildroot-external Dockerfile Makefile 2>/dev/null)
GIT_SHALLOW := $(shell git -C $(BUILDDIR) rev-parse --is-shallow-repository 2>/dev/null)
ifeq ($(SOURCE_DATE_EPOCH),)
SOURCE_DATE_EPOCH := $(shell find $(BUILDROOT_EXTERNAL) $(BUILDDIR)/Dockerfile $(BUILDDIR)/Makefile -printf '%T@\n' 2>/dev/null | sort -n | tail -1 | cut -d. -f1)
endif
endif
ifneq ($(SOURCE_DATE_EPOCH),)
export SOURCE_DATE_EPOCH
endif

# Name the Buildroot version after its release and commit. The string must not
# depend on the tags or the history depth of the clone.
ifeq ($(origin BR2_VERSION_FULL),undefined)
BR2_COMMIT := $(shell git -C $(BUILDROOT) rev-parse HEAD 2>/dev/null | cut -c1-10)
ifneq ($(BR2_COMMIT),)
BR2_VERSION_FULL := $(shell sed -n 's/^export BR2_VERSION := //p' $(BUILDROOT)/Makefile)-g$(BR2_COMMIT)
endif
endif

BUILDROOT_ARGS := O=$(O) BR2_EXTERNAL="$(BR2_EXTERNAL_ALL)"
ifneq ($(BR2_VERSION_FULL),)
BUILDROOT_ARGS += BR2_VERSION_FULL=$(BR2_VERSION_FULL)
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

define check_reproducible
	@if [ "$$(realpath -m $(O))" != "$(REPRODUCIBLE_O)" ]; then \
		echo "$(COLOR_WARN)WARNING: Output directory '$$(realpath -m $(O))' is not '$(REPRODUCIBLE_O)'.$(TERM_RESET)"; \
		echo "         The build will not be reproducible."; \
		echo ""; \
	fi
	@if [ -z "$(BR2_VERSION_FULL)" ]; then \
		echo "$(COLOR_WARN)WARNING: Cannot get the Buildroot commit from Git.$(TERM_RESET)"; \
		echo "         The build will not be reproducible."; \
		echo ""; \
	fi
	@if [ "$(GIT_SHALLOW)" = "true" ]; then \
		echo "$(COLOR_WARN)WARNING: The Git clone is shallow, SOURCE_DATE_EPOCH may be wrong.$(TERM_RESET)"; \
		echo "         The build will not be reproducible."; \
		echo ""; \
	fi
endef

################################################################################

.NOTPARALLEL: $(TARGETS) $(TARGETS_CONFIG) default

.PHONY: $(TARGETS) $(TARGETS_CONFIG) default buildroot-help help

# fallback target when target undefined here is given
.DEFAULT:
	$(call print,$(COLOR_STEP)=== Falling back to Buildroot target '$@' ===$(TERM_RESET))
	$(MAKE) -C $(BUILDROOT) $(BUILDROOT_ARGS) "$@"

# default target when no target is given - must be first in Makefile
default:
	$(check_reproducible)
	$(MAKE) -C $(BUILDROOT) $(BUILDROOT_ARGS)

$(TARGETS_CONFIG): %-config:
	@if [ -f $(O)/.config ] && ! grep -q 'BR2_DEFCONFIG=".*/$*_defconfig"' $(O)/.config; then \
		echo "$(COLOR_WARN)WARNING: Output directory '$(O)' already contains files for another target!$(TERM_RESET)"; \
		echo "         Before running build for a different target, run 'make distclean' first."; \
		echo ""; \
		bash -c 'read -t 10 -p "Waiting 10s, press enter to continue or Ctrl-C to abort..."' || true; \
	fi
	$(call print,$(COLOR_STEP)=== Using $*_defconfig ===$(TERM_RESET))
	$(MAKE) -C $(BUILDROOT) $(BUILDROOT_ARGS) "$*_defconfig"

$(TARGETS): %: %-config
	$(check_reproducible)
	$(call print,$(COLOR_STEP)=== Building $@ ===$(TERM_RESET))
	$(MAKE) -C $(BUILDROOT) $(BUILDROOT_ARGS)

buildroot-help:
	$(MAKE) -C $(BUILDROOT) $(BUILDROOT_ARGS) help

help:
	@echo "Run 'make <target>' to build a target image."
	@echo "Run 'make <target>-config' to configure buildroot for a target."
	@echo ""
	@echo "Supported targets: $(TARGETS)"
	@echo ""
	@echo "Unknown Makefile targets fall back to Buildroot make - for details run 'make buildroot-help'"
