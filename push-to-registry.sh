#!/bin/bash

set -e

REGISTRY_PORT="${REGISTRY_PORT:-5001}"

if [ -z "$1" ]; then
    echo "Usage: $0 <image-name>[:<tag>] [<new-name>]"
    echo ""
    echo "Examples:"
    echo "  $0 nginx:latest"
    echo "  $0 myapp:v1.0"
    echo "  $0 nginx:latest my-nginx"
    echo "  $0 myapp:v1.0 myapp:latest"
    echo ""
    echo "This will tag and push the image to localhost:${REGISTRY_PORT}"
    exit 1
fi

SOURCE_IMAGE="$1"
TARGET_NAME="${2:-$1}"

# Remove localhost:5001 prefix if it exists in source
SOURCE_IMAGE="${SOURCE_IMAGE#localhost:${REGISTRY_PORT}/}"

# Ensure target has the registry prefix
if [[ ! "$TARGET_NAME" =~ ^localhost:${REGISTRY_PORT}/ ]]; then
    TARGET_IMAGE="localhost:${REGISTRY_PORT}/${TARGET_NAME}"
else
    TARGET_IMAGE="$TARGET_NAME"
fi

echo "📦 Pushing image to local registry..."
echo "  Source: ${SOURCE_IMAGE}"
echo "  Target: ${TARGET_IMAGE}"
echo ""

# Tag the image
echo "🏷️  Tagging image..."
docker tag "${SOURCE_IMAGE}" "${TARGET_IMAGE}"

# Push to registry
echo "⬆️  Pushing to registry..."
docker push "${TARGET_IMAGE}"

echo ""
echo "✅ Image pushed successfully!"
echo ""
echo "To use this image in Kubernetes:"
echo "  image: ${TARGET_IMAGE}"
echo ""
echo "To list all images in registry:"
echo "  curl -X GET http://localhost:${REGISTRY_PORT}/v2/_catalog"
