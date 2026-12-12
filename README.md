# Final Project – Spring Boot + MySQL on Kubernetes (Minikube) with Jenkins and Nexus

GitHub repository: https://github.com/rorytavarez30-boop/helloworld

## What is in this project

| Task | File | What it does |
|---|---|---|
| 0 | `pom.xml`, `src/` | Spring Boot Hello World app that connects to MySQL |
| 1 | `k8s/jenkins-deployment.yaml` | Jenkins server |
| 2 | `k8s/nexus-deployment.yaml` | Nexus repository server |
| 3 | `k8s/mysql-deployment.yaml` | MySQL 8 database |
| 4 | `k8s/mysql-configmap.yaml` | MySQL database name, username and password |
| 5 | `Jenkinsfile` | Checkout → build JAR → push JAR to Nexus |
| 6 | `k8s/webapp-deployment.yaml` | Runs the Spring Boot app in a pod |
| 7 | `k8s/pv.yaml` | 1Gi PersistentVolume for MySQL |
| 8 | `k8s/pvc.yaml` | PersistentVolumeClaim bound to that PV |
| 9 | `k8s/service.yaml` | Services for webapp, MySQL, Jenkins and Nexus |
| 10 | `deploy.sh` | Starts Minikube, deploys everything, checks ConfigMaps/Deployments/Services |
| – | `Dockerfile` | Builds the webapp image (multi-stage: Maven build, then JRE) |

## Images, ports and URLs

| Component | Image | Service | Port | Access from your computer |
|---|---|---|---|---|
| Webapp | `helloworld-webapp:1.0` (built locally) | `webapp-service` (NodePort) | 8080 → 30090 | `http://<minikube ip>:30090/` and `/db` |
| Jenkins | `jenkins/jenkins:lts-jdk17` | `jenkins-service` (NodePort) | 8080 → 30080 | `http://<minikube ip>:30080/` |
| Nexus | `sonatype/nexus3:latest` | `nexus-service` (NodePort) | 8081 → 30081 | `http://<minikube ip>:30081/` |
| MySQL | `mysql:8.0` | `mysql-service` (ClusterIP) | 3306 | inside the cluster only |

On Mac/Windows with the Docker driver, use `minikube service <service-name> --url` instead of the Minikube IP.

## Prerequisites

- Docker Desktop (or another Minikube driver)
- Minikube and kubectl
- Git and a GitHub account
- At least 6 GB RAM free for Minikube (Nexus alone needs ~1.5–2 GB)
- Windows: run `deploy.sh` from Git Bash or WSL

## Quick start (everything at once)

```bash
chmod +x deploy.sh
./deploy.sh
```

## Step by step (with the exact apply and verify commands)

```bash
# Start the cluster
minikube start --cpus=4 --memory=6144
kubectl get nodes

# Build the webapp image inside Minikube
minikube image build -t helloworld-webapp:1.0 .
minikube image ls | grep helloworld
```

| Task | Apply | Verify |
|---|---|---|
| 4 ConfigMap | `kubectl apply -f k8s/mysql-configmap.yaml` | `kubectl get configmap mysql-config` · `kubectl describe configmap mysql-config` |
| 7 PV | `kubectl apply -f k8s/pv.yaml` | `kubectl get pv mysql-pv` |
| 8 PVC | `kubectl apply -f k8s/pvc.yaml` | `kubectl get pvc mysql-pvc` (STATUS = Bound) · `kubectl get pv` |
| 9 Services | `kubectl apply -f k8s/service.yaml` | `kubectl get svc` · `kubectl get endpoints` |
| 3 MySQL | `kubectl apply -f k8s/mysql-deployment.yaml` | `kubectl get deploy mysql` · `kubectl get pods -l app=mysql` · `kubectl logs deploy/mysql` |
| 1 Jenkins | `kubectl apply -f k8s/jenkins-deployment.yaml` | `kubectl get pods -l app=jenkins` · `kubectl logs deploy/jenkins` |
| 2 Nexus | `kubectl apply -f k8s/nexus-deployment.yaml` | `kubectl get pods -l app=nexus` · `kubectl logs deploy/nexus` |
| 6 Webapp | `kubectl apply -f k8s/webapp-deployment.yaml` | `kubectl get pods -l app=webapp` · `kubectl logs deploy/webapp` · `curl http://$(minikube ip):30090/db` |

Check MySQL from inside its pod:

```bash
kubectl exec -it deploy/mysql -- mysql -uhellouser -phellopass -e "SHOW DATABASES; SELECT * FROM hellodb.visits;"
```

## Jenkins setup (Task 5)

1. Get the admin password: `kubectl exec deploy/jenkins -- cat /var/jenkins_home/secrets/initialAdminPassword`
2. Open Jenkins (`minikube service jenkins-service --url`), paste the password, choose **Install suggested plugins**, create an admin user.
3. **Manage Jenkins → Tools → Maven installations → Add Maven**: Name `Maven3`, tick *Install automatically*. Save.
4. **Manage Jenkins → Credentials → System → Global credentials → Add Credentials**: *Username with password*, username `admin`, your Nexus password, **ID `nexus-credentials`**.
5. **New Item** → name `helloworld-pipeline` → **Pipeline** → Definition **Pipeline script from SCM** → SCM **Git** → your public repo URL → Branch `*/main` → Script Path `Jenkinsfile` → Save → **Build Now**.

## Nexus setup (Task 2 / Task 5)

1. Get the admin password: `kubectl exec deploy/nexus -- cat /nexus-data/admin.password`
2. Open Nexus (`minikube service nexus-service --url`), sign in as `admin`, finish the wizard (set a new password, enable anonymous access).
3. After a pipeline run, see the JAR at **Browse → maven-releases → com/example/helloworld/1.0.<build#>/**, or:
   `curl -u admin:<password> "http://$(minikube ip):30081/service/rest/v1/search?repository=maven-releases&name=helloworld"`

## Run the app locally (optional)

```bash
docker run -d --name mysql -e MYSQL_ROOT_PASSWORD=rootpass123 -e MYSQL_DATABASE=hellodb \
  -e MYSQL_USER=hellouser -e MYSQL_PASSWORD=hellopass -p 3306:3306 mysql:8.0
mvn spring-boot:run          # or ./mvnw spring-boot:run
curl http://localhost:8080/db
```

## Endpoints

- `GET /` → `Hello World from Spring Boot!`
- `GET /db` → JSON with database name, MySQL version and a visit counter (proves the DB connection)

## Clean up

```bash
kubectl delete -f k8s/
minikube stop
```
