# CloudPulse

Automated application deployment and infrastructure health monitoring using FastAPI, Pytest, Docker, GitHub Actions, Kubernetes (Kustomize), Flux CD, Prometheus, and Grafana.

```
Developer ──push (master)──▶ GitHub ──▶ GitHub Actions (test + publish) ──▶ Docker Hub (:<sha>)
                                                │                                  │
                                                └── updates k8s/kustomization.yaml │
                                                                                   ▼
                                        Flux CD (GitRepository + Kustomization) ──▶ Kubernetes (namespace: demo)
                                                                                       ├── CloudPulse (2 replicas, :30080)
                                                                                       ├── Prometheus (:9090)
                                                                                       └── Grafana (:30300)
```

## What's in the folder

| Path | What it is |
| --- | --- |
| `app/main.py` | FastAPI application, request-metrics middleware, and background metrics collector |
| `app/metrics.py` | Prometheus counters, gauges, histograms, and `psutil` system stats |
| `app/templates/index.html` | Live status page at `/dashboard` |
| `tests/test_main.py` | Pytest suite covering `/`, `/health`, `/metrics`, `/api/*`, and `/dashboard` |
| `Dockerfile`, `.dockerignore` | Non-root `python:3.11-slim` container image on port `8000` |
| `.github/workflows/ci-cd.yml` | `test` (pytest + Docker `/health` smoke test) and `publish` (Docker Hub + `k8s/kustomization.yaml` update) |
| `k8s/namespace.yaml` | Creates the `demo` namespace |
| `k8s/app.yaml` | 2-replica CloudPulse Deployment, NodePort Service (`30080`), and headless metrics Service (`cloudpulse-metrics`) |
| `k8s/monitoring.yaml` | Prometheus Deployment/Service (`9090`), RBAC, and Grafana Deployment/NodePort Service (`30300`) |
| `k8s/prometheus/` | Prometheus scrape config (`prometheus.yml`) and alert rules (`alerts.yml`) |
| `k8s/grafana/` | Provisioned Prometheus datasource, dashboard provider, and `CloudPulse Overview` dashboard JSON |
| `k8s/kustomization.yaml` | Kustomize `configMapGenerator` and `images:` override updated by CI |
| `scripts/bootstrap.sh` | Installs Flux CLI + controllers and bootstraps GitOps for `./k8s` on branch `master` |
| `scripts/verify.sh` | Waits for rollouts, tests NodePort endpoints, and prints Flux + Kubernetes status |

## Endpoints

| Endpoint | Purpose |
| --- | --- |
| `GET /` | JSON status containing `message` and `version` (from `APP_VERSION` env var) |
| `GET /health` | Health check (`{"status": "healthy", "uptime": ...}`) used by Kubernetes probes |
| `GET /metrics` | Prometheus metrics (`cloudpulse_requests_total`, `cloudpulse_request_latency_seconds`, CPU/memory/uptime) |
| `GET /dashboard` | Live HTML status page |
| `GET /api/status` | CPU, memory, uptime, version, and pod |
| `GET /api/hello?name=X` | Sample JSON endpoint |
| `GET /api/slow?seconds=1` | Simulated latency for p95 latency graphs |
| `GET /api/error?rate=1` | Simulated HTTP 500 response for error-ratio panels |
| `GET /docs` | Interactive OpenAPI (Swagger) documentation |

## 1. Run and test locally

```powershell
python -m venv venv
venv\Scripts\activate
pip install -r requirements.txt

python -m pytest -v
uvicorn app.main:app --reload
```

## 2. Build and smoke-test with Docker

```powershell
docker build -t cloudpulse:1.0 .
docker run -d --name cloudpulse -p 8000:8000 -e APP_VERSION=1.0.0 cloudpulse:1.0
curl http://localhost:8000/health
curl http://localhost:8000/metrics
docker rm -f cloudpulse
```

## 3. GitHub Actions CI/CD setup

In your GitHub repository (**Settings → Secrets and variables → Actions**):

- **Variables**: add `DOCKERHUB_USERNAME` (your Docker Hub username)
- **Secrets**: add `DOCKERHUB_TOKEN` (a Docker Hub Personal Access Token with *Read & Write* permissions)

Push to `master`:
1. The `test` job installs dependencies, runs `python -m pytest -v`, builds the Docker image, starts a container, and smoke-tests `/health`.
2. The `publish` job pushes `<DOCKERHUB_USERNAME>/cloudpulse:<git-sha>` and `:latest` to Docker Hub, updates `newName`/`newTag` in `k8s/kustomization.yaml`, and commits the change back to `master` with `[skip ci]`.

## 4. Deploy to Kubernetes with Flux CD (e.g. Killercoda)

```bash
git clone https://github.com/<your-github-user>/<your-repo>.git
cd <your-repo>
export GITHUB_USER=<your-github-user>
export REPO=<your-repo>

bash scripts/bootstrap.sh
bash scripts/verify.sh
```

Access the deployed services:
- **CloudPulse app**: port `30080` (`/` shows JSON with `version`)
- **Grafana**: port `30300` (user `admin`; password via `kubectl -n demo get secret grafana-admin -o jsonpath='{.data.admin-password}' | base64 -d; echo`)
- **Prometheus**: internal service `prometheus.demo.svc.cluster.local:9090`
