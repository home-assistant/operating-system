#!/bin/sh
set -e

supervisor_image=$1

# Make sure we can talk to the Docker daemon
echo "Waiting for Docker daemon..."
while ! docker version 2> /dev/null > /dev/null; do
	sleep 1
done

# Install Supervisor, plug-ins and landing page
echo "Loading container images..."

# Make sure to order images by size (largest first)
# It seems docker load requires space during operation
# shellcheck disable=SC2045
for image in $(ls -S /build/images/*.tar); do
	docker load --input "${image}"
done

# Tag the Supervisor with the image name from the version file
supervisor=$(docker images --filter "label=io.hass.type=supervisor" --quiet)
docker tag "${supervisor}" "${supervisor_image}:latest"
