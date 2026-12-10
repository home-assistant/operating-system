include $(sort $(wildcard $(BR2_EXTERNAL_HAOS_PATH)/package/*/*.mk))

# GCC writes its pkgversion into every object file. Buildroot leaves it out of
# the ccache hash, so cached objects can carry the pkgversion of an older build.
# Use a pkgversion that does not change with the Buildroot version.
# HOST_GCC_COMMON_CONF_OPTS must stay recursive because per-package
# directories set HOST_DIR for each package.
HOST_GCC_PKGVERSION_OPT := --with-pkgversion="Buildroot $$(BR2_VERSION_FULL)"
ifeq ($(findstring $(HOST_GCC_PKGVERSION_OPT),$(value HOST_GCC_COMMON_CONF_OPTS)),)
$(error HOST_GCC_COMMON_CONF_OPTS has no $(HOST_GCC_PKGVERSION_OPT), update the override in external.mk)
endif
$(eval HOST_GCC_COMMON_CONF_OPTS = $(subst $(HOST_GCC_PKGVERSION_OPT),--with-pkgversion="Buildroot",$(value HOST_GCC_COMMON_CONF_OPTS)))

.PHONY: linux-check-dotconfig
linux-check-dotconfig: linux-check-configuration-done
	CC=$(TARGET_CC) LD=$(TARGET_LD) srctree=$(LINUX_SRCDIR) \
	ARCH=$(if $(BR2_x86_64),x86,$(if $(BR2_aarch64),arm64,$(ARCH))) \
	SRCARCH=$(if $(BR2_x86_64),x86,$(if $(BR2_aarch64),arm64,$(ARCH))) \
	 $(BR2_EXTERNAL_HAOS_PATH)/scripts/check-dotconfig.py \
		$(BR2_CHECK_DOTCONFIG_OPTS) \
		--src-kconfig $(LINUX_SRCDIR)Kconfig \
		--actual-config $(LINUX_SRCDIR).config \
		$(shell echo $(BR2_LINUX_KERNEL_CUSTOM_CONFIG_FILE) $(BR2_LINUX_KERNEL_CONFIG_FRAGMENT_FILES))
