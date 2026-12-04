#!/bin/bash
set -e

BUILDER_UID="$(id -u)"
BUILDER_GID="$(id -g)"
CACHE_DIR="${CACHE_DIR:-$HOME/hassos-cache}"

if [ "$BUILDER_UID" -eq "0" ] || [ "$BUILDER_GID" == "0" ]; then
  echo "ERROR: Please run this script as a regular (non-root) user."
  exit 1
fi

mkdir -p "${CACHE_DIR}"
docker build -t hassos:local .

if [ ! -f buildroot/Makefile ]; then
  # Initialize git submodule
  git submodule update --init
fi

TTY_OPTS=""
EXTRA_OPTS=()

for tree in ${BR2_EXTERNAL_EXTRA}; do
  if [[ "${tree}" != /* ]] || [ ! -f "${tree}/external.desc" ]; then
    echo "ERROR: BR2_EXTERNAL_EXTRA entry '${tree}' is not an absolute path to a Buildroot external tree."
    exit 1
  fi
  EXTRA_OPTS+=(-v "${tree}:${tree}")
done

if [ -n "${BR2_EXTERNAL_EXTRA}" ]; then
  EXTRA_OPTS+=(-e BR2_EXTERNAL_EXTRA="${BR2_EXTERNAL_EXTRA}")
fi

if [ -t 0 ]; then
  TTY_OPTS="-it"
fi

docker run --rm --privileged \
  ${TTY_OPTS} \
  -v "$(pwd):/build" -v "${CACHE_DIR}:/cache" \
  -e BUILDER_UID="${BUILDER_UID}" -e BUILDER_GID="${BUILDER_GID}" \
  "${EXTRA_OPTS[@]}" \
  hassos:local "${@:-bash}"
