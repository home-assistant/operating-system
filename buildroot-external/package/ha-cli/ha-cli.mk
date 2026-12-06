################################################################################
#
# Home Assistant CLI
#
################################################################################

HA_CLI_VERSION = 6.1.1
HA_CLI_SITE = $(call github,home-assistant,cli,$(HA_CLI_VERSION))
HA_CLI_LICENSE = Apache-2.0
HA_CLI_LICENSE_FILES = LICENSE
HA_CLI_GOMOD = github.com/home-assistant/cli
HA_CLI_BIN_NAME = ha
HA_CLI_LDFLAGS = -X github.com/home-assistant/cli/client.Version=$(HA_CLI_VERSION)

define HA_CLI_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/bin/ha $(TARGET_DIR)/usr/libexec/ha
	$(INSTALL) -D -m 0755 $(HA_CLI_PKGDIR)/ha $(TARGET_DIR)/usr/bin/ha
	$(INSTALL) -D -m 0755 $(HA_CLI_PKGDIR)/haos-cli $(TARGET_DIR)/usr/sbin/haos-cli
endef

define HA_CLI_INSTALL_INIT_SYSTEMD
	$(INSTALL) -D -m 0644 $(HA_CLI_PKGDIR)/ha-cli@.service \
		$(TARGET_DIR)/usr/lib/systemd/system/ha-cli@.service
endef

$(eval $(golang-package))
