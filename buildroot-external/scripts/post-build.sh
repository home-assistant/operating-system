#!/bin/bash
# shellcheck disable=SC1090,SC1091
set -e

SCRIPT_DIR=${BR2_EXTERNAL_HAOS_PATH}/scripts
BOARD_DIR=${2}

. "${BR2_EXTERNAL_HAOS_PATH}/meta"
. "${BOARD_DIR}/meta"

. "${SCRIPT_DIR}/rootfs-layer.sh"
. "${SCRIPT_DIR}/name.sh"
. "${SCRIPT_DIR}/rauc.sh"


# HAOS tasks
fix_rootfs
prune_unused_firmware
install_tini_docker
setup_localtime
setup_vconsole

# The hassio configure step writes this file, and an existing output directory skips it
supervisor_release=$(echo "${BUILD_DIR}"/hassio-*/os-release.supervisor)
if [ ! -f "${supervisor_release}" ]; then
    echo "ERROR: ${supervisor_release} is missing. Run 'make hassio-dirclean' and build again." >&2
    exit 1
fi

# Write os-release
# shellcheck disable=SC2153
(
    echo "NAME=\"${HAOS_NAME}\""
    echo "VERSION=\"$(haos_version) (${BOARD_NAME})\""
    echo "ID=${HAOS_ID}"
    echo "VERSION_ID=$(haos_version)"
    echo "PRETTY_NAME=\"${HAOS_NAME} $(haos_version)\""
    echo "CPE_NAME=cpe:2.3:o:home-assistant:${HAOS_ID}:$(haos_version):*:${DEPLOYMENT}:*:*:*:${BOARD_ID}:*"
    echo "HOME_URL=https://www.home-assistant.io/"
    echo "VARIANT=\"${HAOS_NAME} ${BOARD_NAME}\""
    echo "VARIANT_ID=${BOARD_ID}"
    echo "SUPERVISOR_MACHINE=${SUPERVISOR_MACHINE}"
    echo "SUPERVISOR_ARCH=${SUPERVISOR_ARCH}"
    # Supervisor image name and update source overrides from the hassio package
    cat "${supervisor_release}"
) > "${TARGET_DIR}/usr/lib/os-release"

# Write machine-info
(
    echo "CHASSIS=${CHASSIS}"
    echo "DEPLOYMENT=${DEPLOYMENT}"
) > "${TARGET_DIR}/etc/machine-info"


# Setup RAUC
prepare_rauc_signing
write_rauc_config
install_rauc_certs
install_bootloader_config

# Fix overlay presets
"${HOST_DIR}/bin/systemctl" --root="${TARGET_DIR}" preset-all
