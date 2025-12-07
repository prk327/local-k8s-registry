#!/bin/bash

REGISTRY_PORT="${REGISTRY_PORT:-5001}"

echo "📋 Listing images in local registry..."
echo ""

# Get catalog
CATALOG=$(curl -s http://localhost:${REGISTRY_PORT}/v2/_catalog)

if [ $? -ne 0 ]; then
    echo "❌ Failed to connect to registry at localhost:${REGISTRY_PORT}"
    echo "Make sure the registry is running: docker-compose -f docker-compose.registry.yml up -d"
    exit 1
fi

# Parse and display repositories
REPOS=$(echo $CATALOG | grep -o '"repositories":\[.*\]' | sed 's/"repositories":\[\(.*\)\]/\1/' | tr -d '"' | tr ',' '\n')

if [ -z "$REPOS" ]; then
    echo "No images found in registry"
    exit 0
fi

echo "Images in registry (localhost:${REGISTRY_PORT}):"
echo "================================================"

for REPO in $REPOS; do
    echo ""
    echo "📦 $REPO"
    
    # Get tags for this repository
    TAGS=$(curl -s http://localhost:${REGISTRY_PORT}/v2/${REPO}/tags/list | grep -o '"tags":\[.*\]' | sed 's/"tags":\[\(.*\)\]/\1/' | tr -d '"' | tr ',' '\n')
    
    for TAG in $TAGS; do
        echo "   └─ ${TAG}"
        echo "      Image: localhost:${REGISTRY_PORT}/${REPO}:${TAG}"
    done
done

echo ""
echo "================================================"
echo "Total repositories: $(echo "$REPOS" | wc -l)"
