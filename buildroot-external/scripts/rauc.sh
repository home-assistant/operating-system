#!/bin/bash
set -e

# Board meta can override the signing material, see
# https://contributors.home-assistant.io/os/operating-system/board-metadata/
RAUC_KEY_DEFAULT="/build/key.pem"
RAUC_CERT_DEFAULT="/build/cert.pem"
RAUC_KEY="${RAUC_KEY:-${RAUC_KEY_DEFAULT}}"
RAUC_CERT="${RAUC_CERT:-${RAUC_CERT_DEFAULT}}"
RAUC_KEYRING="${RAUC_KEYRING:-}"
# An empty RAUC_INTERMEDIATE in board meta signs bundles without an intermediate
RAUC_INTERMEDIATE="${RAUC_INTERMEDIATE-${BR2_EXTERNAL_HAOS_PATH}/ota/rel-ca-xsign-oldroot.cert.pem}"
RAUC_EXTRAARGS=""
if [ -n "${RAUC_INTERMEDIATE}" ]; then
    # shellcheck disable=SC2034
    RAUC_EXTRAARGS="--intermediate='${RAUC_INTERMEDIATE}'"
fi

function prepare_rauc_signing() {
    if [ -f "${RAUC_KEY}" ] && [ -f "${RAUC_CERT}" ]; then
        return
    fi

    # Generate a key pair only when both default files are missing, so an existing key or certificate is never overwritten
    if [ "${RAUC_KEY}" != "${RAUC_KEY_DEFAULT}" ] || [ "${RAUC_CERT}" != "${RAUC_CERT_DEFAULT}" ] \
        || [ -e "${RAUC_KEY}" ] || [ -e "${RAUC_CERT}" ]; then
        echo "ERROR: RAUC signing key '${RAUC_KEY}' or certificate '${RAUC_CERT}' not found." >&2
        exit 1
    fi
    echo "Generating a self-signed certificate for development"
    "${BR2_EXTERNAL_HAOS_PATH}"/scripts/generate-signing-key.sh "${RAUC_CERT}" "${RAUC_KEY}"
}


function write_rauc_config() {
    mkdir -p "${TARGET_DIR}/etc/rauc"

    local ota_compatible
    ota_compatible="$(haos_rauc_compatible)"

    export ota_compatible
    export BOOTLOADER PARTITION_TABLE_TYPE BOOT_SPL

    (
        "${HOST_DIR}/bin/tempio" \
            -template "${BR2_EXTERNAL_HAOS_PATH}/ota/system.conf.gtpl"
    ) > "${TARGET_DIR}/etc/rauc/system.conf"
}


function install_rauc_certs() {
    local keyring="${RAUC_KEYRING}"
    local verify_ca="${RAUC_KEYRING}"

    if [ -z "${keyring}" ]; then
        # dev-ca.pem contains both the development and the release CA
        verify_ca="${BR2_EXTERNAL_HAOS_PATH}/ota/dev-ca.pem"
        if [ "${DEPLOYMENT}" == "development" ]; then
            keyring="${BR2_EXTERNAL_HAOS_PATH}/ota/dev-ca.pem"
        else
            keyring="${BR2_EXTERNAL_HAOS_PATH}/ota/rel-ca.pem"
        fi
    fi
    cp "${keyring}" "${TARGET_DIR}/etc/rauc/keyring.pem"

    # Add the signing certificate when no CA in the keyring trusts it
    if ! openssl verify -CAfile "${verify_ca}" -no-CApath "${RAUC_CERT}"; then
        echo "Adding self-signed certificate to keyring."
        openssl x509 -in "${RAUC_CERT}" -text >> "${TARGET_DIR}/etc/rauc/keyring.pem"
    fi
}


function install_bootloader_config() {
    if [ "${BOOTLOADER}" == "uboot" ]; then
        # shellcheck disable=SC1117
        echo -e "/dev/disk/by-partlabel/hassos-bootstate\t0x0000\t${BOOT_ENV_SIZE}" > "${TARGET_DIR}/etc/fw_env.config"
    fi

    # Fix MBR
    if [ "${PARTITION_TABLE_TYPE}" == "mbr" ]; then
        mkdir -p "${TARGET_DIR}/usr/lib/udev/rules.d"
        cp -f "${BR2_EXTERNAL_HAOS_PATH}/bootloader/mbr-part.rules" "${TARGET_DIR}/usr/lib/udev/rules.d/"
    fi
}
