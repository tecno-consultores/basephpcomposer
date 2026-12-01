#!/usr/bin/env bash
# Made by Sinfallas <sinfallas@yahoo.com>
# Licence: GPL-2

set -euo pipefail

if [[ "${EUID}" -eq 0 ]]; then
	echo -e "\e[00;31mERROR: NO debe ser root.\e[00m"
	exit 1
fi

CURRENT_DATE="$(date -u +'%Y-%m-%dT%H:%M:%SZ')"
export BUILD_DATE="${CURRENT_DATE}"

docker run --privileged --rm tonistiigi/binfmt --install arm64

if [[ -n "${BUILDER_NAME:-}" ]]; then
	if ! docker buildx inspect "${BUILDER_NAME}" >/dev/null 2>&1; then
		docker buildx create --name "${BUILDER_NAME}" --driver docker-container --use
	fi
	docker buildx use "${BUILDER_NAME}"
	docker buildx inspect --bootstrap "${BUILDER_NAME}" >/dev/null
elif docker info --format '{{json .DriverStatus}}' 2>/dev/null | grep -q 'io.containerd.snapshotter.v1' \
	&& docker buildx inspect default 2>/dev/null | grep -q 'linux/arm64'; then
	BUILDER_NAME="default"
else
	BUILDER_NAME="container-builder"
	if ! docker buildx inspect "${BUILDER_NAME}" >/dev/null 2>&1; then
		docker buildx create --name "${BUILDER_NAME}" --driver docker-container --use
	fi
	docker buildx use "${BUILDER_NAME}"
	docker buildx inspect --bootstrap "${BUILDER_NAME}" >/dev/null
fi

docker buildx bake --builder="${BUILDER_NAME}" --push "$@"

echo "finalizado..."
exit 0
