#!/usr/bin/env bash
set -e

build_dir=$1
dst_dir=$2
channel=$3
docker_version=$4

data_img="${dst_dir}/data.ext4"
data_dir="${build_dir}/data"

# shellcheck disable=SC1091,SC2153
supervisor_image=$(. "${build_dir}/os-release.supervisor" && echo "${SUPERVISOR_IMAGE}")
# shellcheck disable=SC1091,SC2153
version_url=$(. "${build_dir}/os-release.supervisor" && echo "${SUPERVISOR_VERSION_URL}")

APPARMOR_URL="https://version.home-assistant.io/apparmor_${channel}.txt"

# Make image
rm -f "${data_img}"
truncate --size="1280M" "${data_img}"
mkfs.ext4 -L "hassos-data" -E lazy_itable_init=0,lazy_journal_init=0 "${data_img}"

# Mount / init file structs
mkdir -p "${data_dir}"
# losetup -f may return a loop device the kernel has just created.
# Docker doesn't add new devices to the container's /dev, so create the node.
loopdev=$(sudo losetup -f)
# Strip the " (lost)" suffix that losetup adds when the node is missing
loopdev=${loopdev%% *}
if [ ! -b "${loopdev}" ]; then
    devnum=$(cat "/sys/block/${loopdev#/dev/}/dev")
    sudo mknod "${loopdev}" b "${devnum%%:*}" "${devnum#*:}"
fi
sudo mount -o loop,discard "${data_img}" "${data_dir}"

trap 'docker rm -f ${container} > /dev/null; sudo umount ${data_dir} || true' ERR EXIT

# Use official Docker in Docker images
# We use the same version as Buildroot is using to ensure best compatibility
container=$(docker run --privileged -e DOCKER_TLS_CERTDIR="" \
    -v "${data_dir}":/mnt/data \
    -v "${build_dir}":/build \
    -d "docker:${docker_version}-dind" --feature containerd-snapshotter --data-root /mnt/data/docker)

docker exec "${container}" sh /build/dind-import-containers.sh "${supervisor_image}"

# Seed the image names of a custom version file, so the Supervisor finds the
# preloaded images before it fetches the version file
if [ -n "${version_url}" ]; then
    jq --arg channel "${channel}" '{
        channel: $channel,
        image: .images | {homeassistant: .core, supervisor, cli, dns, audio, observer, multicast}
            | with_entries(select(.value != null))
    }' "${build_dir}/version.json" > "${build_dir}/updater.json"
else
    jq -n --arg channel "${channel}" '{channel: $channel}' > "${build_dir}/updater.json"
fi

sudo bash -ex <<EOF
# Indicator for docker-prepare.service to use the containerd snapshotter
touch "${data_dir}/.docker-use-containerd-snapshotter"

# Setup AppArmor
mkdir -p "${data_dir}/supervisor/apparmor"
curl -fsL -o "${data_dir}/supervisor/apparmor/hassio-supervisor" "${APPARMOR_URL}"

# Persist build-time updater data
cp "${build_dir}/updater.json" "${data_dir}/supervisor/updater.json"
EOF

# Tear down docker and unmount the data partition before shrinking
docker rm -f "${container}" > /dev/null
sudo umount "${data_dir}"
trap - ERR EXIT

# Shrink the filesystem to its minimum size
e2fsck -f -y "${data_img}"
resize2fs -M "${data_img}"

# Truncate image file to match the filesystem size
block_count=$(dumpe2fs -h "${data_img}" 2>/dev/null | awk '/^Block count:/{print $3}')
block_size=$(dumpe2fs -h "${data_img}" 2>/dev/null | awk '/^Block size:/{print $3}')
truncate --size="$((block_count * block_size))" "${data_img}"
