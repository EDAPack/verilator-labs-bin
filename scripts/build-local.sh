#!/bin/bash
# Build locally using the same manylinux Docker image as CI.
# Usage: ./scripts/build-local.sh [image] [vlt_tag]
#   image   - manylinux image name (default: manylinux_2_28_x86_64)
#   vlt_tag - Verilator git tag or "master" (default: master)
# The bundled Z3 is the build-inputs.yaml pin.

set -e

IMAGE="${1:-manylinux_2_28_x86_64}"
VLT_TAG="${2:-master}"

echo "Image:     ${IMAGE}"
echo "Verilator: ${VLT_TAG}"

docker run --rm \
    --volume "$(pwd):/io" \
    --env vlt_latest_rls="${VLT_TAG}" \
    --env image="${IMAGE}" \
    --workdir /io \
    "quay.io/pypa/${IMAGE}" \
    /io/scripts/build.sh
