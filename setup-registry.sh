#!/bin/bash

set -e

# Use kind from ~/bin if not in PATH
KIND_CMD="${KIND_CMD:-kind}"
if ! command -v kind &> /dev/null && [ -f ~/bin/kind ]; then
    KIND_CMD=~/bin/kind
fi

CLUSTER_NAME="${CLUSTER_NAME:-kind}"
REGISTRY_NAME="kind-registry"
REGISTRY_PORT="5001"

echo "🚀 Setting up local Docker registry for Kind cluster..."

# Start the registry using docker-compose
echo "📦 Starting Docker registry on port ${REGISTRY_PORT}..."
docker-compose -f docker-compose.registry.yml up -d

# Wait for registry to be ready
echo "⏳ Waiting for registry to be ready..."
sleep 3

# Check if registry is running
if ! docker ps | grep -q ${REGISTRY_NAME}; then
    echo "❌ Registry failed to start"
    exit 1
fi

echo "✅ Registry is running at localhost:${REGISTRY_PORT}"

# Connect registry to kind network if not already connected
if ! docker network ls | grep -q "kind"; then
    echo "⚠️  Kind network doesn't exist yet. It will be created with the cluster."
else
    # Try to connect registry to kind network (ignore if already connected)
    docker network connect kind ${REGISTRY_NAME} 2>/dev/null || true
    echo "🔗 Registry connected to kind network"
fi

# Check if kind cluster exists
if $KIND_CMD get clusters 2>/dev/null | grep -q "^${CLUSTER_NAME}$"; then
    echo "⚠️  Kind cluster '${CLUSTER_NAME}' already exists."
    read -p "Do you want to delete and recreate it? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo "🗑️  Deleting existing cluster..."
        $KIND_CMD delete cluster --name ${CLUSTER_NAME}
    else
        echo "ℹ️  Keeping existing cluster. Connecting registry to kind network..."
        docker network connect kind ${REGISTRY_NAME} 2>/dev/null || true
        echo "✅ Setup complete!"
        exit 0
    fi
fi

# Create kind cluster with registry config
echo "🏗️  Creating Kind cluster with registry configuration..."
$KIND_CMD create cluster --name ${CLUSTER_NAME} --config kind-with-registry.yaml

# Connect registry to kind network
echo "🔗 Connecting registry to kind network..."
docker network connect kind ${REGISTRY_NAME} 2>/dev/null || true

# Document the local registry in the cluster
echo "📝 Documenting local registry in cluster..."
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: local-registry-hosting
  namespace: kube-public
data:
  localRegistryHosting.v1: |
    host: "localhost:${REGISTRY_PORT}"
    help: "https://kind.sigs.k8s.io/docs/user/local-registry/"
EOF

echo ""
echo "✅ Setup complete!"
echo ""
echo "Registry Information:"
echo "  - Registry URL: localhost:${REGISTRY_PORT}"
echo "  - Registry Name: ${REGISTRY_NAME}"
echo "  - Network: kind"
echo ""
echo "Next steps:"
echo "  1. Tag your image: docker tag <image> localhost:${REGISTRY_PORT}/<image>"
echo "  2. Push to registry: docker push localhost:${REGISTRY_PORT}/<image>"
echo "  3. Use in K8s: image: localhost:${REGISTRY_PORT}/<image>"
echo ""
echo "Or use the helper script: ./push-to-registry.sh <image-name>"
