################################################################################
#
# HAOS
#
################################################################################

HASSIO_VERSION = 1.0.0
HASSIO_LICENSE = Apache License 2.0
# HASSIO_LICENSE_FILES = $(BR2_EXTERNAL_HAOS_PATH)/../LICENSE
HASSIO_SITE = $(BR2_EXTERNAL_HAOS_PATH)/package/hassio
HASSIO_SITE_METHOD = local
HASSIO_VERSION_URL_DEFAULT = https://version.home-assistant.io/{channel}.json
ifeq ($(BR2_PACKAGE_HASSIO_CHANNEL_STABLE),y)
HASSIO_VERSION_CHANNEL = stable
else ifeq ($(BR2_PACKAGE_HASSIO_CHANNEL_BETA),y)
HASSIO_VERSION_CHANNEL = beta
else ifeq ($(BR2_PACKAGE_HASSIO_CHANNEL_DEV),y)
HASSIO_VERSION_CHANNEL = dev
endif

HASSIO_VERSION_URL_TEMPLATE = $(call qstrip,$(BR2_PACKAGE_HASSIO_VERSION_URL))
HASSIO_VERSION_JSON_URL = $(subst {channel},$(HASSIO_VERSION_CHANNEL),$(HASSIO_VERSION_URL_TEMPLATE))
HASSIO_OS_UPDATE_REPO = $(call qstrip,$(BR2_PACKAGE_HASSIO_OS_UPDATE_REPO))

# Pass only a non-default http(s) URL on to the Supervisor
ifneq ($(HASSIO_VERSION_URL_TEMPLATE),$(HASSIO_VERSION_URL_DEFAULT))
ifneq ($(filter http://% https://%,$(HASSIO_VERSION_URL_TEMPLATE)),)
HASSIO_SUPERVISOR_VERSION_URL = $(HASSIO_VERSION_URL_TEMPLATE)
endif
endif

# The Supervisor accepts only one of the two update source overrides
ifeq ($(BR2_PACKAGE_HASSIO),y)
ifneq ($(HASSIO_SUPERVISOR_VERSION_URL),)
ifneq ($(HASSIO_OS_UPDATE_REPO),)
$(error BR2_PACKAGE_HASSIO_OS_UPDATE_REPO can't be combined with an http(s) BR2_PACKAGE_HASSIO_VERSION_URL)
endif
endif
endif

HASSIO_CONTAINER_IMAGES_ARCH = supervisor dns audio observer core \
	$(call qstrip,$(BR2_PACKAGE_HASSIO_EXTRA_IMAGES))

define HASSIO_CONFIGURE_CMDS
	curl -fsSL -o $(@D)/version-source.json '$(HASSIO_VERSION_JSON_URL)'
	# Deploy only landing page for "core" by setting version to "landingpage"
	jq '.core = "landingpage"' $(@D)/version-source.json > $(@D)/version.json
	# os-release fields read by post-build.sh and create-data-partition.sh
	jq -e -r --arg arch '$(call qstrip,$(BR2_PACKAGE_HASSIO_ARCH))' \
		--arg version_url '$(HASSIO_SUPERVISOR_VERSION_URL)' \
		--arg os_update_repo '$(HASSIO_OS_UPDATE_REPO)' \
		-f $(BR2_EXTERNAL_HAOS_PATH)/package/hassio/os-release.jq \
		$(@D)/version.json > $(@D)/os-release.supervisor
endef

define HASSIO_BUILD_CMDS
	$(Q)mkdir -p $(@D)/images
	$(Q)mkdir -p $(HASSIO_DL_DIR)
	$(foreach image,$(HASSIO_CONTAINER_IMAGES_ARCH),\
		$(BR2_EXTERNAL_HAOS_PATH)/package/hassio/fetch-container-image.sh \
			$(BR2_PACKAGE_HASSIO_ARCH) $(BR2_PACKAGE_HASSIO_MACHINE) $(@D)/version.json $(image) "$(HASSIO_DL_DIR)" "$(@D)/images"
	)
endef

HASSIO_INSTALL_IMAGES = YES

define HASSIO_INSTALL_IMAGES_CMDS
	$(BR2_EXTERNAL_HAOS_PATH)/package/hassio/create-data-partition.sh "$(@D)" "$(BINARIES_DIR)" "$(HASSIO_VERSION_CHANNEL)" "$(DOCKER_ENGINE_VERSION)"
endef

$(eval $(generic-package))
