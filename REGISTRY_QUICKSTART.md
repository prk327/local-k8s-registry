# Local Docker Registry for Docker Desktop Kubernetes

Quick setup guide for using a local Docker registry with your existing Docker Desktop Kubernetes cluster.

## Your Current Setup

- **Cluster**: Docker Desktop Kubernetes (3 nodes)
- **Kubeconfig**: `/mnt/c/Users/prabhakar.srivastav/.kube/config`
- **Registry**: Will run on `localhost:5001`

## Quick Start

### 1. Setup Registry

```bash
./setup-registry-existing-cluster.sh
```

This will:
- Start a local Docker registry on port 5001
- Create a ConfigMap in your cluster documenting the registry

### 2. Push Images

```bash
# Push any image to the registry
./push-to-registry.sh nginx:latest

# Or manually
docker tag myapp:latest localhost:5001/myapp:latest
docker push localhost:5001/myapp:latest
```

### 3. Use in Kubernetes

Since your cluster runs on Docker Desktop, use `localhost:5001` in your manifests:

```yaml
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
        image: localhost:5001/myapp:latest
        imagePullPolicy: IfNotPresent  # Important!
        ports:
        - containerPort: 8080
```

**Important**: Always use `imagePullPolicy: IfNotPresent` or `Never` for local registry images.

## Complete Example

```bash
# 1. Build your app
docker build -t myapp:v1 .

# 2. Push to local registry
./push-to-registry.sh myapp:v1

# 3. Deploy
cat <<EOF | kubectl apply -f -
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
        image: localhost:5001/myapp:v1
        imagePullPolicy: IfNotPresent
        ports:
        - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: myapp
spec:
  selector:
    app: myapp
  ports:
  - port: 80
    targetPort: 8080
  type: LoadBalancer
EOF

# 4. Check deployment
kubectl get pods
kubectl get svc myapp
```

## Helper Scripts

### List images in registry
```bash
./list-registry-images.sh
```

### Push image to registry
```bash
./push-to-registry.sh <image-name>[:tag]
```

### Check registry API
```bash
# List all images
curl http://localhost:5001/v2/_catalog

# List tags for an image
curl http://localhost:5001/v2/myapp/tags/list
```

## Registry Management

### Start/Stop Registry
```bash
# Start
docker-compose -f docker-compose.registry.yml up -d

# Stop
docker-compose -f docker-compose.registry.yml down

# Stop and remove all images
docker-compose -f docker-compose.registry.yml down -v
```

### View Registry Logs
```bash
docker logs kind-registry
docker logs -f kind-registry  # Follow logs
```

## Troubleshooting

### Image pull errors in pods

If you see `ImagePullBackOff` errors:

1. **Verify registry is accessible from your machine**:
   ```bash
   curl http://localhost:5001/v2/_catalog
   ```

2. **Ensure image exists in registry**:
   ```bash
   ./list-registry-images.sh
   ```

3. **Check imagePullPolicy**:
   - Must be `IfNotPresent` or `Never` for local images
   - Default `Always` will fail for local registry

4. **Verify image name matches exactly**:
   ```bash
   # Push
   docker push localhost:5001/myapp:v1
   
   # Use exact same name in pod spec
   image: localhost:5001/myapp:v1
   ```

### Registry not accessible

```bash
# Check if registry is running
docker ps | grep kind-registry

# Restart registry
docker-compose -f docker-compose.registry.yml restart

# Check registry logs
docker logs kind-registry
```

### Update existing deployment

```bash
# Build new version
docker build -t myapp:v2 .

# Push to registry
./push-to-registry.sh myapp:v2

# Update deployment
kubectl set image deployment/myapp myapp=localhost:5001/myapp:v2

# Or force restart with same tag
kubectl rollout restart deployment/myapp
```

## Working with Your Cluster

Your cluster is accessible at:
```bash
kubectl --kubeconfig /mnt/c/Users/prabhakar.srivastav/.kube/config get nodes
```

Or set the environment variable:
```bash
export KUBECONFIG=/mnt/c/Users/prabhakar.srivastav/.kube/config
kubectl get nodes
```

## Notes for Docker Desktop Kubernetes

- The cluster can access `localhost:5001` directly (Docker Desktop feature)
- No need for special network configuration
- Registry survives cluster restarts
- Images persist in the registry volume

## Clean Up

```bash
# Remove registry and all images
docker-compose -f docker-compose.registry.yml down -v

# Or keep registry data
docker-compose -f docker-compose.registry.yml down
```
