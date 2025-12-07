#!/bin/bash

set -e

KUBECONFIG="${KUBECONFIG:-/mnt/c/Users/prabhakar.srivastav/.kube/config}"
REGISTRY_PORT="5001"

echo "🔧 Configuring Kubernetes nodes to use local registry..."

# Get all node names
NODES=$(kubectl --kubeconfig ${KUBECONFIG} get nodes -o jsonpath='{.items[*].metadata.name}')

for NODE in $NODES; do
    echo "📝 Configuring node: $NODE"
    
    # Create hosts.toml for localhost:5001
    docker exec $NODE mkdir -p /etc/containerd/certs.d/localhost:${REGISTRY_PORT}
    
    docker exec $NODE bash -c "cat > /etc/containerd/certs.d/localhost:${REGISTRY_PORT}/hosts.toml <<'EOF'
server = \"http://host.docker.internal:${REGISTRY_PORT}\"

[host.\"http://host.docker.internal:${REGISTRY_PORT}\"]
  capabilities = [\"pull\", \"resolve\", \"push\"]
  skip_verify = true
EOF"
    
    echo "✅ Configured $NODE"
done

echo ""
echo "✅ All nodes configured!"
echo ""
echo "Now restart containerd on each node:"
for NODE in $NODES; do
    echo "Restarting containerd on $NODE..."
    docker exec $NODE systemctl restart containerd || docker exec $NODE killall -HUP containerd
done

echo ""
echo "✅ Configuration complete!"
echo ""
echo "Registry is now accessible at: localhost:${REGISTRY_PORT}"
echo "Pods will pull images via: host.docker.internal:${REGISTRY_PORT}"
