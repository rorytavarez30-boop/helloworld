#!/usr/bin/env bash
# Task 10: Start Minikube, deploy everything, and check all ConfigMaps,
# Deployments and Services.
# Usage:  chmod +x deploy.sh && ./deploy.sh
set -euo pipefail

cd "$(dirname "$0")"
K8S_DIR="k8s"
IMAGE="helloworld-webapp:1.0"

CONFIGMAPS=(mysql-config)
DEPLOYMENTS=(mysql jenkins nexus webapp)
SERVICES=(mysql-service jenkins-service nexus-service webapp-service)

step() { echo; echo "==================== $* ===================="; }

check_resources() {
  local missing=0
  for cm in "${CONFIGMAPS[@]}"; do
    if kubectl get configmap "$cm" >/dev/null 2>&1; then echo "  [OK]      configmap/$cm"
    else echo "  [MISSING] configmap/$cm"; missing=$((missing+1)); fi
  done
  for d in "${DEPLOYMENTS[@]}"; do
    if kubectl get deployment "$d" >/dev/null 2>&1; then
      ready=$(kubectl get deployment "$d" -o jsonpath='{.status.readyReplicas}')
      echo "  [OK]      deployment/$d (ready: ${ready:-0}/1)"
    else echo "  [MISSING] deployment/$d"; missing=$((missing+1)); fi
  done
  for s in "${SERVICES[@]}"; do
    if kubectl get service "$s" >/dev/null 2>&1; then echo "  [OK]      service/$s"
    else echo "  [MISSING] service/$s"; missing=$((missing+1)); fi
  done
  return $missing
}

step "1. Checking required tools"
for tool in minikube kubectl; do
  command -v "$tool" >/dev/null 2>&1 || { echo "ERROR: $tool is not installed"; exit 1; }
  echo "  found $tool"
done

step "2. Starting Minikube"
if minikube status >/dev/null 2>&1; then
  echo "  Minikube is already running"
else
  minikube start --cpus=4 --memory=6144
fi
kubectl get nodes

step "3. Current state (before deploy)"
check_resources || echo "  -> some resources are missing; deploying them now"

step "4. Building webapp image inside Minikube"
minikube image build -t "$IMAGE" .

step "5. Applying manifests"
kubectl apply -f "$K8S_DIR/mysql-configmap.yaml"
kubectl apply -f "$K8S_DIR/pv.yaml"
kubectl apply -f "$K8S_DIR/pvc.yaml"
kubectl apply -f "$K8S_DIR/service.yaml"
kubectl apply -f "$K8S_DIR/mysql-deployment.yaml"
kubectl apply -f "$K8S_DIR/jenkins-deployment.yaml"
kubectl apply -f "$K8S_DIR/nexus-deployment.yaml"

echo "  waiting for MySQL before starting the webapp..."
kubectl rollout status deployment/mysql --timeout=300s
kubectl apply -f "$K8S_DIR/webapp-deployment.yaml"
kubectl rollout restart deployment/webapp >/dev/null   # picks up a freshly built image

step "6. Waiting for all deployments to be ready"
for d in "${DEPLOYMENTS[@]}"; do
  kubectl rollout status deployment/"$d" --timeout=600s || echo "  WARNING: $d not ready yet (Nexus/Jenkins can take a few minutes)"
done

step "7. Verifying ConfigMaps, Deployments and Services"
if check_resources; then echo "  All resources present."; else echo "  Some resources are missing!"; fi
echo
kubectl get configmaps
echo
kubectl get deployments
echo
kubectl get services
echo
kubectl get pv,pvc
echo
kubectl get pods -o wide

step "8. Access URLs"
IP=$(minikube ip)
echo "  Webapp : http://$IP:30090/   and   http://$IP:30090/db"
echo "  Jenkins: http://$IP:30080/"
echo "  Nexus  : http://$IP:30081/"
echo
echo "  On Mac/Windows with the Docker driver, those IPs may not open directly. Instead run:"
echo "    minikube service webapp-service --url     (likewise jenkins-service, nexus-service)"
echo
echo "  Webapp test:"
kubectl run curl-test --rm -i --restart=Never --image=curlimages/curl -- \
  -s http://webapp-service:8080/db || echo "  (webapp test failed - check: kubectl logs deployment/webapp)"
echo
echo "Done."
