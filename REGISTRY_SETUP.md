# Local Docker Registry for Kind Kubernetes Cluster

This setup provides a local Docker registry that integrates with your Kind Kubernetes cluster, allowing you to push images from Docker Desktop and pull them in your cluster.

## Overview

- **Registry URL**: `localhost:5001`
- **Registry Container**: `kind-registry`
- **Kind Cluster**: Configured to use the local registry
- **Network**: Registry connected to Kind's Docker network

## Prerequisites

- Docker Desktop installed and running
- Kind (Kubernetes in Docker) installed
- kubectl installed

## Quick Start

### 1. Setup Registry and Cluster

Run the setup script to create the registry and Kind cluster:

```bash
./setup-registry.sh
```

This script will:
- Start a local Docker registry on port 5001
- Create a Kind cluster with 1 control-plane and 2 worker nodes
- Configure the cluster to use the local registry
- Connect the registry to the Kind network

### 2. Push Images to Registry

Use the helper script to push any image:

```bash
# Push an existing local image
./push-to-registry.sh nginx:latest

# Push with a custom name
./push-to-registry.sh nginx:latest my-nginx:v1

# Push your own built image
./push-to-registry.sh myapp:latest
```

Or manually:

```bash
# Tag your image
docker tag myapp:latest localhost:5001/myapp:latest

# Push to registry
docker push localhost:5001/myapp:latest
```

### 3. Use Images in Kubernetes

In your Kubernetes manifests, reference images using the registry URL:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: myapp
spec:
  replicas: 3
  selector:
    matchLabels:
      app: myapp
  template:
    metadata:
      labels:
        app: myapp
    spec:
      containers:
      - name: myapp
        image: localhost:5001/myapp:latest
        ports:
        - containerPort: 80
```

Deploy to your cluster:

```bash
kubectl apply -f deployment.yaml
```

## Helper Scripts

### setup-registry.sh

Sets up the complete environment (registry + Kind cluster).

```bash
./setup-registry.sh

# Use custom cluster name
CLUSTER_NAME=dev ./setup-registry.sh
```

### push-to-registry.sh

Simplifies tagging and pushing images to the registry.

```bash
# Basic usage
./push-to-registry.sh <image-name>

# Examples
./push-to-registry.sh nginx:latest
./push-to-registry.sh myapp:v1.0
./push-to-registry.sh nginx:latest my-custom-nginx
```

### list-registry-images.sh

Lists all images stored in the registry.

```bash
./list-registry-images.sh
```

## Manual Operations

### Start/Stop Registry

```bash
# Start registry
docker-compose -f docker-compose.registry.yml up -d

# Stop registry
docker-compose -f docker-compose.registry.yml down

# Stop and remove data
docker-compose -f docker-compose.registry.yml down -v
```

### Manage Kind Cluster

```bash
# Delete cluster
kind delete cluster --name kind

# Recreate cluster with registry
kind create cluster --config kind-with-registry.yaml
docker network connect kind kind-registry
```

### Registry API

```bash
# List all repositories
curl http://localhost:5001/v2/_catalog

# List tags for a repository
curl http://localhost:5001/v2/<repository>/tags/list

# Example
curl http://localhost:5001/v2/nginx/tags/list
```

## Workflow Examples

### Example 1: Build and Deploy Local Application

```bash
# 1. Build your Docker image
docker build -t myapp:v1.0 .

# 2. Push to local registry
./push-to-registry.sh myapp:v1.0

# 3. Create deployment
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: myapp
spec:
  replicas: 2
  selector:
    matchLabels:
      app: myapp
  template:
    metadata:
      labels:
        app: myapp
    spec:
      containers:
      - name: myapp
        image: localhost:5001/myapp:v1.0
        ports:
        - containerPort: 8080
EOF

# 4. Verify deployment
kubectl get pods
```

### Example 2: Use Public Image in Cluster

```bash
# 1. Pull a public image
docker pull nginx:alpine

# 2. Push to local registry
./push-to-registry.sh nginx:alpine

# 3. Deploy to cluster
kubectl create deployment nginx --image=localhost:5001/nginx:alpine

# 4. Expose the deployment
kubectl expose deployment nginx --port=80 --type=NodePort
```

### Example 3: Update Existing Deployment

```bash
# 1. Build new version
docker build -t myapp:v2.0 .

# 2. Push to registry
./push-to-registry.sh myapp:v2.0

# 3. Update deployment
kubectl set image deployment/myapp myapp=localhost:5001/myapp:v2.0

# 4. Watch rollout
kubectl rollout status deployment/myapp
```

## Troubleshooting

### Registry not accessible from cluster

```bash
# Ensure registry is connected to kind network
docker network connect kind kind-registry

# Verify connection
docker network inspect kind | grep kind-registry
```

### Images not pulling

```bash
# Check cluster registry configuration
kubectl get cm -n kube-public local-registry-hosting -o yaml

# Check node configuration
docker exec -it kind-control-plane crictl info | grep -A 10 registry
```

### Registry container stopped

```bash
# Restart registry
docker-compose -f docker-compose.registry.yml up -d

# Check logs
docker logs kind-registry
```

## Configuration Files

### kind-with-registry.yaml

Kind cluster configuration with registry mirror settings and extra port mappings for NodePort services.

### docker-compose.registry.yml

Docker Compose configuration for the registry container with persistent storage.

## Clean Up

```bash
# Remove everything
kind delete cluster --name kind
docker-compose -f docker-compose.registry.yml down -v

# Remove registry images only (keep cluster)
docker-compose -f docker-compose.registry.yml down -v
docker-compose -f docker-compose.registry.yml up -d
```

## Additional Resources

- [Kind Documentation - Local Registry](https://kind.sigs.k8s.io/docs/user/local-registry/)
- [Docker Registry Documentation](https://docs.docker.com/registry/)
- [Kubernetes Image Pull Policy](https://kubernetes.io/docs/concepts/containers/images/#image-pull-policy)
