# Evaluation demo script (about 15 minutes)

Do a full dry run the day before. On the day, start Docker Desktop and `minikube start` about 10 minutes early, and run `scripts\deploy-local.ps1` so everything is already up.

Keep three VS Code terminals open:

- **T1** `kubectl port-forward svc/cloudpulse-service 8000:8000`
- **T2** `kubectl port-forward svc/grafana 3000:80`
- **T3** for typing commands

Browser tabs: GitHub repo (Actions tab), Docker Hub repo, `http://localhost:8000/dashboard`, `http://localhost:3000` (Grafana, logged in, *CloudPulse Overview* dashboard open).

| # | Show | Do this | What to say |
| --- | --- | --- | --- |
| 1 | The app | Open `localhost:8000/dashboard`, then `/docs` | "A FastAPI service with health, status and Prometheus metrics endpoints." |
| 2 | Tests | T3: `python -m pytest -v` | "Seven automated tests. The pipeline runs the same tests on every push." |
| 3 | Push triggers CI | Edit `APP_VERSION` default in `app/__init__.py` to `1.1.0`, then `git commit -am "Release 1.1.0"; git push` | Switch to the Actions tab and show the run starting. |
| 4 | Pipeline steps | Click into the run: checkout → install → tests → build → push | "If a test fails, no image is published." |
| 5 | Image in registry | Docker Hub tab: show `latest` and the commit-SHA tag | "Each image is tagged with its Git commit, so every version is traceable." |
| 6 | Kubernetes | T3: `kubectl get deployments,pods,services` | "Desired replicas vs ready, a NodePort service, probes on /health." |
| 7 | Self-healing | T3: `kubectl scale deployment cloudpulse --replicas=2`, then `kubectl get pods`, `kubectl delete pod <one-pod-name>`, `kubectl get pods -w` (Ctrl+C to stop) | "Kubernetes notices a pod is missing and creates a replacement to match the desired count." Grafana's *Pods up* dips and recovers. |
| 8 | Metrics | T3: `powershell -ExecutionPolicy Bypass -File scripts\generate-traffic.ps1 -Seconds 90 -WithErrors` | Grafana: request rate rises, the 5xx error rate shows up, latency p95 moves because of `/api/slow`. |
| 9 | Prometheus | `kubectl port-forward svc/prometheus-server 9090:80`, open `localhost:9090/targets` | "Prometheus discovered the CloudPulse pod through the Kubernetes API, job `cloudpulse`, state UP." |
| 10 | Roll out new version | Locally: `kubectl set image deployment/cloudpulse cloudpulse=<user>/cloudpulse:<sha>` then `kubectl rollout status deployment/cloudpulse`. On the cloud setup the pipeline's deploy job does this by itself. | Show the version change on `/dashboard`. Bonus: `kubectl rollout undo deployment/cloudpulse` |
| 11 | Clean up | `powershell -ExecutionPolicy Bypass -File scripts\cleanup-local.ps1` | "Everything the project created is removed; `kubectl get pods` is empty." |

## Questions you may be asked

- **Why Kubernetes and not just Docker?** Docker runs one container. Kubernetes keeps a desired number of them running, restarts failed ones, rolls out new versions with no downtime and lets you roll back.
- **Readiness vs liveness probe?** Readiness decides whether a pod gets traffic. Liveness decides whether the container is restarted.
- **How does Prometheus find the app?** Kubernetes service discovery: it asks the API for the endpoints of `cloudpulse-service` and scrapes `/metrics` on each pod every 15 seconds.
- **Why tag images with the commit SHA?** `latest` changes all the time. The SHA tag points to exactly one build, so you know what's running and can roll back.
- **Why the app CPU graph and the cAdvisor graph differ?** `psutil` inside the container sees the whole node's CPU; cAdvisor measures only that container.
- **Why K3s on EC2 instead of EKS?** One small VM is enough to show real Kubernetes, costs less, and is deleted in one step.
