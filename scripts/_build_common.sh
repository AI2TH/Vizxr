#!/bin/bash
set -e
export MSYS_NO_PATHCONV=1

BUILD_FORMAT="${1:-apk}"
BUILD_TYPE="${2:-release}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && (pwd -W 2>/dev/null || pwd))"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && (pwd -W 2>/dev/null || pwd))"
OUTPUT_DIR="${PROJECT_ROOT}/build"
IMAGE_NAME="${IMAGE_NAME:-localhost/linxr-builder:latest}"

if [ -d "/mnt/c/Users/kevin/.gradle" ]; then
    GRADLE_DIR="/mnt/c/Users/kevin/.gradle"
elif [ -n "${USERPROFILE}" ] && [ -d "${USERPROFILE}/.gradle" ]; then
    GRADLE_DIR="${USERPROFILE}/.gradle"
elif [ -d "${HOME}/.gradle" ]; then
    GRADLE_DIR="${HOME}/.gradle"
else
    mkdir -p "${HOME}/.gradle"
    GRADLE_DIR="${HOME}/.gradle"
fi
GRADLE_DIR="${GRADLE_DIR//\\//}"

EXTRA_FLAGS=()
if command -v podman &>/dev/null; then
    CONTAINER_CMD="podman"
    EXTRA_FLAGS+=(--cgroups=disabled)
elif command -v docker &>/dev/null; then
    CONTAINER_CMD="docker"
else
    echo "ERROR: Neither podman nor docker found in PATH."
    exit 1
fi

mkdir -p "${OUTPUT_DIR}"
EXT="apk"
[ "${BUILD_FORMAT}" = "appbundle" ] && EXT="aab"

echo "=== Building Vizxr ${EXT^^} (${BUILD_TYPE}) inside ${CONTAINER_CMD} ==="
echo "Project : ${PROJECT_ROOT}"
echo "Image   : ${IMAGE_NAME}"
echo "Output  : ${OUTPUT_DIR}/vizxr-${BUILD_TYPE}.${EXT}"

"${CONTAINER_CMD}" run --rm \
    "${EXTRA_FLAGS[@]}" \
    --platform linux/amd64 \
    -v "${PROJECT_ROOT}:/src:ro" \
    -v "${OUTPUT_DIR}:/out" \
    -v "${GRADLE_DIR}:/gradle-cache:ro" \
    -v "vizxr-gradle:/tmp/.gradle" \
    "${IMAGE_NAME}" \
    bash /src/scripts/container_build.sh "${BUILD_FORMAT}" "${BUILD_TYPE}"

echo "Vizxr ${EXT^^} build complete: ${OUTPUT_DIR}/vizxr-${BUILD_TYPE}.${EXT}"
