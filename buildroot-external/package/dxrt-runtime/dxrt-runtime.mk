################################################################################
#
# dxrt-runtime
#
################################################################################

DXRT_RUNTIME_VERSION = 3.5.1
DXRT_RUNTIME_SITE = https://raw.githubusercontent.com/DEEPX-AI/dx_rt/v$(DXRT_RUNTIME_VERSION)/release/$(DXRT_RUNTIME_VERSION)
DXRT_RUNTIME_SOURCE = libdxrt-bin_$(DXRT_RUNTIME_VERSION)_arm64.deb
# Prebuilt, closed-source binaries. DEEPX's LICENSE restricts them to DEEPX NPU
# customers and prohibits unauthorized sharing. The third-party components
# (see NOTICE.md) require their notices to ship with the binaries.
DXRT_RUNTIME_LICENSE = Proprietary (DEEPX), MIT (ONNX Runtime, RapidJSON, cxxopts), BSD-3-Clause (XNNPACK, pybind11)
DXRT_RUNTIME_LICENSE_FILES = \
	usr/share/doc/libdxrt-bin/LICENSE \
	usr/share/doc/libdxrt-bin/NOTICE.md \
	usr/share/doc/libdxrt-bin/onnxruntime/LICENSE \
	usr/share/doc/libdxrt-bin/onnxruntime/ThirdPartyNotices.txt
DXRT_RUNTIME_DEPENDENCIES = host-zstd ncurses

# A .deb is an ar archive; the payload is data.tar.zst
define DXRT_RUNTIME_EXTRACT_CMDS
	cd $(@D) && ar p $(DXRT_RUNTIME_DL_DIR)/$(DXRT_RUNTIME_SOURCE) data.tar.zst \
		| $(HOST_DIR)/bin/zstd -d -c | tar -xf -
endef

define DXRT_RUNTIME_INSTALL_TARGET_CMDS
	mkdir -p $(TARGET_DIR)/usr/share/licenses/dxrt-runtime/onnxruntime
	$(foreach f,$(DXRT_RUNTIME_LICENSE_FILES),\
		$(INSTALL) -m 0644 $(@D)/$(f) \
			$(TARGET_DIR)/usr/share/licenses/dxrt-runtime/$(patsubst usr/share/doc/libdxrt-bin/%,%,$(f))$(sep))
	$(INSTALL) -D -m 0755 $(@D)/usr/local/bin/dxrtd $(TARGET_DIR)/usr/bin/dxrtd
	$(INSTALL) -D -m 0755 $(@D)/usr/local/bin/dxcli $(TARGET_DIR)/usr/bin/dxcli
	$(INSTALL) -D -m 0755 $(@D)/usr/local/bin/dxtop $(TARGET_DIR)/usr/bin/dxtop
	cp -a $(@D)/usr/local/lib/libdxrt.so* $(@D)/usr/local/lib/libonnxruntime.so* $(TARGET_DIR)/usr/lib/
	$(INSTALL) -D -m 0644 $(DXRT_RUNTIME_PKGDIR)/dxrt.service \
		$(TARGET_DIR)/usr/lib/systemd/system/dxrt.service
	$(INSTALL) -D -m 0644 $(DXRT_RUNTIME_PKGDIR)/52-dxrt-service.rules \
		$(TARGET_DIR)/usr/lib/udev/rules.d/52-dxrt-service.rules
endef

$(eval $(generic-package))
