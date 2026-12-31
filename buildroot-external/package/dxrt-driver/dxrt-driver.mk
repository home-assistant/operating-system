################################################################################
#
# dxrt-driver
#
################################################################################

DXRT_DRIVER_VERSION = 2.7.1
DXRT_DRIVER_SITE = $(call github,DEEPX-AI,dx_rt_npu_linux_driver,v$(DXRT_DRIVER_VERSION))
DXRT_DRIVER_LICENSE = GPL-2.0
DXRT_DRIVER_LICENSE_FILES = COPYING
DXRT_DRIVER_MODULE_SUBDIRS = modules

# The vendor top-level Makefile (used by DKMS) sets these up before calling
# kbuild; the kernel-module infrastructure calls kbuild directly, so repeat
# the same settings here: DEVICE=m1 PCIE=deepx (see modules/device.mk).
# The version macros are mandatory, dxrt_version.h has no fallback.
dxrt_ver_field = $(word $(1),$(subst ., ,$(firstword $(subst -, ,$(patsubst v%,%,$(2))))))
DXRT_DRIVER_RT_VER = $(strip $(shell cat $(@D)/release.ver))
DXRT_DRIVER_PCIE_VER = $(strip $(shell cat $(@D)/modules/pci_deepx/release.ver))
DXRT_DRIVER_BUILD_SUFFIX = $(strip $(shell cat $(@D)/build.ver 2>/dev/null))

DXRT_DRIVER_VERSION_FLAGS = \
	-DRT_VERSION_MAJOR=$(call dxrt_ver_field,1,$(DXRT_DRIVER_RT_VER)) \
	-DRT_VERSION_MINOR=$(call dxrt_ver_field,2,$(DXRT_DRIVER_RT_VER)) \
	-DRT_VERSION_PATCH=$(call dxrt_ver_field,3,$(DXRT_DRIVER_RT_VER)) \
	$(if $(DXRT_DRIVER_BUILD_SUFFIX),-DRT_VERSION_SUFFIX=$(DXRT_DRIVER_BUILD_SUFFIX)) \
	-DPCIE_VERSION_MAJOR=$(call dxrt_ver_field,1,$(DXRT_DRIVER_PCIE_VER)) \
	-DPCIE_VERSION_MINOR=$(call dxrt_ver_field,2,$(DXRT_DRIVER_PCIE_VER)) \
	-DPCIE_VERSION_PATCH=$(call dxrt_ver_field,3,$(DXRT_DRIVER_PCIE_VER))

DXRT_DRIVER_MODULE_MAKE_OPTS = \
	CONFIG_DX_AI_ACCEL_RT=m \
	CONFIG_DX_AI_ACCEL_M1=y \
	CONFIG_DX_AI_ACCEL_PCIE_DEEPX=m \
	CCFLAGS="$(DXRT_DRIVER_VERSION_FLAGS)"

ifeq ($(BR2_PACKAGE_DXRT_DRIVER_RPI),y)
DXRT_DRIVER_MODULE_MAKE_OPTS += CONFIG_RPI_BUILD=1
endif

# dx_dma is a PCI driver built on the DMA engine framework and MSI.
define DXRT_DRIVER_LINUX_CONFIG_FIXUPS
	$(call KCONFIG_ENABLE_OPT,CONFIG_PCI)
	$(call KCONFIG_ENABLE_OPT,CONFIG_PCI_MSI)
	$(call KCONFIG_ENABLE_OPT,CONFIG_DMA_ENGINE)
endef

# dx_dma binds by PCI ID (modalias autoload) but dxrt_driver has no device
# ID of its own and is pulled in by the softdep in dx_dma.conf.
define DXRT_DRIVER_INSTALL_CONFIG
	$(INSTALL) -D -m 0644 $(@D)/modules/dx_dma.conf \
		$(TARGET_DIR)/usr/lib/modprobe.d/dx_dma.conf
	$(INSTALL) -D -m 0644 $(DXRT_DRIVER_PKGDIR)/51-deepx-udev.rules \
		$(TARGET_DIR)/usr/lib/udev/rules.d/51-deepx-udev.rules
endef
DXRT_DRIVER_POST_INSTALL_TARGET_HOOKS += DXRT_DRIVER_INSTALL_CONFIG

$(eval $(kernel-module))
$(eval $(generic-package))
