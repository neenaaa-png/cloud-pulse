# Cloud deployment: AWS EC2 + K3s (optional)

Do this only after the local setup works. You will create one Ubuntu VM, run K3s (lightweight Kubernetes) on it, deploy CloudPulse and the monitoring stack, connect GitHub Actions so every push to `main` deploys automatically, and finally delete everything.

> **Cost:** EC2 is billed per hour while the instance runs, plus its disk and public IPv4 address. Check the current price for your region on the AWS pricing page before you start, set a billing alarm, and **stop or delete the instance when you're not using it.** Prometheus + Grafana + K3s need about 2–3 GB RAM, so a `t3.medium` (4 GB) is the comfortable choice; a `t3.small` (2 GB) works only if you skip Grafana.

## 1. Create the VM (AWS console)

1. EC2 → **Launch instance**.
2. Name `cloudpulse`. Image: **Ubuntu Server 24.04 LTS**. Type: `t3.medium`.
3. Key pair: **Create new** → `cloudpulse-key`, type ED25519, format `.pem`. Save it in `C:\Users\<you>\.ssh\`.
4. Network settings → **Create security group** `cloudpulse-sg` with these inbound rules:

   | Port | Source | Why |
   | --- | --- | --- |
   | 22 (SSH) | My IP | You, for SSH and tunnels |
   | 80 (HTTP) | Anywhere | The CloudPulse app |
   | 6443 (K8s API) | Anywhere *(only if you want automatic deploys from GitHub)* | GitHub Actions runners have changing IPs, so this can't be narrowed easily. The credential it uses can only update the cloudpulse Deployment. Leave this rule out if you deploy by hand. |

   Do **not** open 3000 or 9090. You reach Grafana and Prometheus through an SSH tunnel.
5. Storage: 20 GB gp3. **Launch**.
6. Copy the instance's **Public IPv4 address**.

## 2. Connect and install K3s

From PowerShell on your laptop:

```powershell
ssh -i $HOME\.ssh\cloudpulse-key.pem ubuntu@<PUBLIC_IP>
```

(If SSH complains the key is "too open": `icacls $HOME\.ssh\cloudpulse-key.pem /inheritance:r /grant:r "$($env:USERNAME):R"`)

On the VM:

```bash
git clone https://github.com/<your-github-user>/cloudpulse.git
cd cloudpulse
bash cloud/ec2-setup.sh            # installs K3s, kubectl config and Helm
bash cloud/deploy-cloud.sh <your-dockerhub-username>
```

K3s uses its own container runtime, so Docker isn't needed on the VM.

Open `http://<PUBLIC_IP>/dashboard` in your browser.

## 3. Grafana and Prometheus through an SSH tunnel

On the VM, start the port-forwards:

```bash
kubectl port-forward svc/grafana 3000:80 &
kubectl port-forward svc/prometheus-server 9090:80 &
kubectl get secret grafana -o jsonpath="{.data.admin-password}" | base64 -d; echo
```

On your laptop, in a new PowerShell:

```powershell
ssh -i $HOME\.ssh\cloudpulse-key.pem -L 3000:localhost:3000 -L 9090:localhost:9090 ubuntu@<PUBLIC_IP>
```

Now `http://localhost:3000` on your laptop is the cloud Grafana (user `admin`).

## 4. Automatic deployment from GitHub Actions

On the VM:

```bash
bash cloud/make-ci-kubeconfig.sh
```

It tests the limited `cloudpulse-deployer` identity and prints one long line. In GitHub → your repo → **Settings → Secrets and variables → Actions**:

1. **Secrets** tab → New repository secret → name `KUBECONFIG_B64`, value = that line.
2. **Variables** tab → New repository variable → name `DEPLOY_ENABLED`, value `true`.

Push any change to `main`. The workflow now runs `test-and-build` and then `deploy`, which runs `kubectl set image` with the image tagged with that commit and waits for the rollout. Check on the VM with `kubectl get pods -w`.

The deployer identity (`cloud/deploy-rbac.yaml`) can only read and update the `cloudpulse` Deployment and read pods and ReplicaSets in the `default` namespace. To revoke it: `kubectl delete secret cloudpulse-deployer-token`.

## 5. Removing everything

### Option A: remove CloudPulse but keep the VM

```bash
bash cloud/cleanup-cloud.sh
```

### Option B: delete the entire cloud environment

1. On the VM: `bash cloud/cleanup-cloud.sh --all` (removes the app, monitoring and K3s).
2. AWS console → EC2 → Instances → select `cloudpulse` → **Instance state → Terminate**. The root disk is deleted with it by default.
3. EC2 → **Volumes**: make sure no `available` volume is left from this instance. Delete any.
4. EC2 → **Elastic IPs**: if you allocated one, **Release** it (an unattached Elastic IP is still billed).
5. EC2 → **Snapshots** and **AMIs**: delete any you made for this project.
6. EC2 → **Security Groups**: delete `cloudpulse-sg`. **Key Pairs**: delete `cloudpulse-key` and the `.pem` on your laptop.
7. GitHub → Settings → Secrets and variables → Actions: delete `KUBECONFIG_B64` and set `DEPLOY_ENABLED` to `false` (or delete it), otherwise later pushes try to deploy to a server that no longer exists.
8. Docker Hub → repository `cloudpulse` → Settings → **Delete repository**, if you don't need the images.
9. A day later, check **Billing → Bills** to confirm no EC2 charges are still accruing.
