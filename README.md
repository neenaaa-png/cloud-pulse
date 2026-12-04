# CloudPulse

Automated application deployment and infrastructure health monitoring.

A small FastAPI service that is tested and packaged by GitHub Actions, published to Docker Hub, run on Kubernetes (Minikube locally, K3s on AWS EC2 in the cloud) and monitored with Prometheus and Grafana.

```
Developer ──push──▶ GitHub ──▶ GitHub Actions ──▶ Docker Hub
                                 tests, build        image :latest + :<commit-sha>
                                     │                       │
                                     └── deploy (cloud) ──▶ Kubernetes ◀── pulls image
                                                             CloudPulse pods
                                                                  │ /metrics
                                                   Prometheus ◀───┘ ──▶ Grafana dashboard
```

**New to all this?** Start with [docs/SETUP_WINDOWS.md](docs/SETUP_WINDOWS.md). It installs every tool and shows how to open this folder in VS Code.

## What's in the folder

| Path | What it is |
| --- | --- |
| `app/main.py` | FastAPI app and request-metrics middleware |
| `app/metrics.py` | Prometheus metrics (requests, latency, CPU, memory, uptime) |
| `app/templates/index.html` | Live status page at `/dashboard` |
| `tests/test_main.py` | Pytest tests |
| `Dockerfile`, `.dockerignore` | Container image |
| `.github/workflows/ci-cd.yml` | Test → build → push → (cloud) deploy |
| `k8s/` | Deployment, Service, ConfigMap |
| `monitoring/prometheus-values.yaml` | Helm values for Prometheus, including the `cloudpulse` scrape job |
| `monitoring/prometheus.yml` | The same scrape job on its own, for reference |
| `monitoring/grafana-values.yaml` | Helm values for Grafana (Prometheus data source pre-configured) |
| `monitoring/grafana/cloudpulse-dashboard.json` | Ready-made Grafana dashboard |
| `scripts/*.ps1` | Windows helpers: check/install tools, deploy, traffic, cleanup |
| `cloud/` | EC2 + K3s scripts, ingress, limited deploy identity |
| `docs/` | Setup guide, demo script, cloud guide |

## Endpoints

| Endpoint | Purpose |
| --- | --- |
| `/` | Application info (JSON) |
| `/dashboard` | Live status page |
| `/health` | Health check, used by Kubernetes probes |
| `/api/status` | CPU, memory, uptime |
| `/api/hello?name=X` | Sample API call |
| `/api/slow?seconds=1` | Demo: slow response, shows up in latency graphs |
| `/api/error?rate=1` | Demo: HTTP 500, shows up in the error-rate graph |
| `/metrics` | Prometheus metrics |
| `/docs` | Interactive API docs |

Metrics exposed: `cloudpulse_requests_total{method,endpoint,status}`, `cloudpulse_request_latency_seconds` (histogram), `cloudpulse_cpu_usage_percent`, `cloudpulse_memory_usage_percent`, `cloudpulse_process_memory_bytes`, `cloudpulse_uptime_seconds`. CPU and memory are refreshed every 5 seconds by a background task, not only when `/api/status` is called.

All commands below are for **PowerShell in the VS Code terminal**, run from the project folder.

## Phase 1: Run and test locally

```powershell
python -m venv venv
venv\Scripts\activate
pip install -r requirements.txt

python -m pytest -v                  # 7 tests should pass
uvicorn app.main:app --reload        # http://localhost:8000/dashboard  (Ctrl+C to stop)
```

If `activate` is blocked: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once, then try again.

## Phase 2: Docker

Docker Desktop must be running.

```powershell
docker build -t cloudpulse:1.0 .
docker run -d --name cloudpulse -p 8000:8000 cloudpulse:1.0
docker ps                            # STATUS shows (healthy) after ~15 s
docker logs cloudpulse
```

Open http://localhost:8000, `/health`, `/metrics`, `/docs`. Stop it with `docker rm -f cloudpulse`.

## Phase 3: GitHub and Docker Hub

1. Create a free account at hub.docker.com. Account settings → **Personal access tokens** → generate one with *Read & Write* access. Copy it.
2. On GitHub create a new repository named `cloudpulse` (no README, so it's empty).
3. In the repo: **Settings → Secrets and variables → Actions → New repository secret**:
   - `DOCKERHUB_USERNAME`: your Docker Hub username
   - `DOCKERHUB_TOKEN`: the token from step 1
4. Push the code:

```powershell
git init
git add .
git commit -m "Initial CloudPulse application"
git branch -M main
git remote add origin https://github.com/<your-github-user>/cloudpulse.git
git push -u origin main
```

Open the **Actions** tab: the *CloudPulse CI/CD* run tests, builds the image and pushes `<user>/cloudpulse:latest` and `<user>/cloudpulse:<commit-sha>` to Docker Hub. The `deploy` job shows as skipped until you set up the cloud (Phase 6). Pull requests run the tests and build the image, but nothing is pushed.

## Phase 4: Kubernetes on Minikube

One command does it all (starts Minikube with 2 CPUs / 3 GB, deploys the app, installs Prometheus and Grafana):

```powershell
# uses the image GitHub Actions pushed:
powershell -ExecutionPolicy Bypass -File scripts\deploy-local.ps1 -DockerHubUser <your-dockerhub-username>

# or, without Docker Hub, builds the image inside Minikube:
powershell -ExecutionPolicy Bypass -File scripts\deploy-local.ps1
```

<details><summary>The same steps by hand</summary>

```powershell
minikube start --driver=docker --cpus=2 --memory=3072
kubectl get nodes

# edit k8s/deployment.yaml: replace YOUR_DOCKERHUB_USERNAME with your username
kubectl apply -f k8s/configmap.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl get deployments,pods,services
```
</details>

Open the app (keep this terminal open):

```powershell
kubectl port-forward svc/cloudpulse-service 8000:8000
```

→ http://localhost:8000/dashboard. (`minikube service cloudpulse-service` also works and opens a browser tab.)

**Self-healing demo:**

```powershell
kubectl scale deployment cloudpulse --replicas=2   # optional, if RAM allows
kubectl get pods
kubectl delete pod <pod-name>
kubectl get pods -w                                # a replacement appears; Ctrl+C to stop
```

## Phase 5: Prometheus and Grafana

`deploy-local.ps1` already installed both. By hand it is:

```powershell
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana-community https://grafana-community.github.io/helm-charts
helm repo update

helm install prometheus prometheus-community/prometheus -f monitoring/prometheus-values.yaml
helm install grafana grafana-community/grafana -f monitoring/grafana-values.yaml `
  --set-file dashboards.default.cloudpulse.json=monitoring/grafana/cloudpulse-dashboard.json
```

Note: the Grafana chart moved from `grafana/helm-charts` to `grafana-community/helm-charts` in early 2026, which is why the repo name differs from older tutorials.

**Prometheus**: `kubectl port-forward svc/prometheus-server 9090:80` → http://localhost:9090/targets. The `cloudpulse` job should be **UP**. Try the query `cloudpulse_requests_total`.

**Grafana**: `kubectl port-forward svc/grafana 3000:80` → http://localhost:3000, user `admin`, password from:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\grafana-password.ps1
```

The Prometheus data source is already connected. Open **Dashboards → CloudPulse → CloudPulse Overview**. To fill the graphs, generate traffic in another terminal (needs the app port-forward from Phase 4):

```powershell
powershell -ExecutionPolicy Bypass -File scripts\generate-traffic.ps1 -Seconds 120 -WithErrors
```

Dashboard panels: pods up, total requests, request rate, 5xx error rate, uptime, request rate by endpoint, responses by status code, average and p95 latency, app-reported CPU/memory, container CPU/memory from cAdvisor, pod restarts, node CPU.

| Panel | PromQL |
| --- | --- |
| Total requests | `sum(cloudpulse_requests_total{job="cloudpulse"})` |
| Request rate | `sum(rate(cloudpulse_requests_total{job="cloudpulse"}[1m]))` |
| Average latency | `sum(rate(cloudpulse_request_latency_seconds_sum[5m])) / sum(rate(cloudpulse_request_latency_seconds_count[5m]))` |
| p95 latency | `histogram_quantile(0.95, sum by (le, endpoint) (rate(cloudpulse_request_latency_seconds_bucket[5m])))` |
| CPU / memory | `cloudpulse_cpu_usage_percent`, `cloudpulse_memory_usage_percent` |
| Container memory | `container_memory_working_set_bytes{container="cloudpulse"}` |

## Phase 6: Cloud (AWS EC2 + K3s), optional

Full guide: [docs/CLOUD_EC2_K3S.md](docs/CLOUD_EC2_K3S.md). In short: launch an Ubuntu `t3.medium`, run `cloud/ec2-setup.sh` and `cloud/deploy-cloud.sh`, then add the `KUBECONFIG_B64` secret and `DEPLOY_ENABLED=true` variable so every push to `main` is deployed automatically with the commit's image.

## Cleanup

**Local, remove the app and monitoring but keep Minikube:**

```powershell
powershell -ExecutionPolicy Bypass -File scripts\cleanup-local.ps1
```

**Local, remove everything (cluster and images too):**

```powershell
powershell -ExecutionPolicy Bypass -File scripts\cleanup-local.ps1 -DeleteCluster -RemoveImages
```

**Cloud:** see section 5 of [docs/CLOUD_EC2_K3S.md](docs/CLOUD_EC2_K3S.md). Option A removes only CloudPulse; Option B removes K3s, then you terminate the VM and delete its disks, Elastic IP, security group, key pair, GitHub secrets and Docker Hub repository.

## Demo for the evaluation

Step-by-step script with what to say: [docs/DEMO_SCRIPT.md](docs/DEMO_SCRIPT.md).

| # | Demonstration | Expected result |
| --- | --- | --- |
| 1 | Push code to GitHub | Workflow starts |
| 2 | Automated tests | 7 tests pass |
| 3 | Docker image build | Image pushed with `latest` and commit-SHA tags |
| 4 | Deploy to Kubernetes | Pods become Ready |
| 5 | Delete a pod | Kubernetes recreates it |
| 6 | Generate requests | Prometheus records metrics |
| 7 | Open Grafana | Dashboard shows traffic, latency, errors, CPU, memory |
| 8 | Push a new version | Updated app rolled out (automatically on the cloud setup) |
| 9 | Cleanup | Application and monitoring removed |
