#!/bin/bash

set -e

REGISTRY_NAME="kind-registry"
REGISTRY_PORT="5001"
KUBECONFIG="${KUBECONFIG:-/mnt/c/Users/prabhakar.srivastav/.kube/config}"

echo "🚀 Setting up local Docker registry for existing Kubernetes cluster..."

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

# Document the local registry in the cluster
echo "📝 Documenting local registry in cluster..."
cat <<EOF | kubectl --kubeconfig ${KUBECONFIG} apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: local-registry-hosting
  namespace: kube-public
data:
  localRegistryHosting.v1: |
    host: "localhost:${REGISTRY_PORT}"
    hostFromClusterNetwork: "host.docker.internal:${REGISTRY_PORT}"
    help: "https://kind.sigs.k8s.io/docs/user/local-registry/"
EOF

# Configure nodes to bypass registry mirror
echo "🔧 Configuring nodes to use local registry..."
NODES=$(kubectl --kubeconfig ${KUBECONFIG} get nodes -o jsonpath='{.items[*].metadata.name}')

for NODE in $NODES; do
    echo "  Configuring $NODE..."
    docker exec $NODE mkdir -p /etc/containerd/certs.d/localhost:${REGISTRY_PORT}
    docker exec $NODE bash -c "cat > /etc/containerd/certs.d/localhost:${REGISTRY_PORT}/hosts.toml <<'EOFHOSTS'
server = \"http://host.docker.internal:${REGISTRY_PORT}\"

[host.\"http://host.docker.internal:${REGISTRY_PORT}\"]
  capabilities = [\"pull\", \"resolve\", \"push\"]
  skip_verify = true
EOFHOSTS"
    docker exec $NODE killall -HUP containerd 2>/dev/null || true
done

echo ""
echo "✅ Setup complete!"
echo ""
echo "Registry Information:"
echo "  - Registry URL (from host): localhost:${REGISTRY_PORT}"
echo "  - Registry URL (from cluster): host.docker.internal:${REGISTRY_PORT}"
echo "  - Registry Name: ${REGISTRY_NAME}"
echo ""
echo "Next steps:"
echo "  1. Tag your image: docker tag <image> localhost:${REGISTRY_PORT}/<image>"
echo "  2. Push to registry: docker push localhost:${REGISTRY_PORT}/<image>"
echo "  3. Use in K8s with imagePullPolicy: IfNotPresent"
echo "     image: localhost:${REGISTRY_PORT}/<image>"
echo ""
echo "Or use the helper script: ./push-to-registry.sh <image-name>"
echo ""
echo "⚠️  Note: Since you're using Docker Desktop's Kubernetes, pods will access"
echo "   the registry via 'host.docker.internal:${REGISTRY_PORT}' or 'localhost:${REGISTRY_PORT}'"
