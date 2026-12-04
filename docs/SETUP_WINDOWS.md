# Setting up your Windows laptop (start here if you're new)

You need seven programs. This guide installs them, checks each one, and opens the project in VS Code. It takes about 30–45 minutes, most of it downloads, and one restart.

| Program | What it's for |
| --- | --- |
| VS Code | Editor where you open the project and run commands |
| Python 3.11+ | Runs the app and the tests on your laptop |
| Git | Sends your code to GitHub |
| Docker Desktop (with WSL 2) | Builds and runs containers; Minikube runs inside it |
| kubectl | The command you use to talk to Kubernetes |
| Minikube | A small Kubernetes cluster on your laptop |
| Helm | Installs Prometheus and Grafana into Kubernetes |

## 1. Unzip and open the project

1. Right-click `cloudpulse.zip` → **Extract All…** → choose a short path such as `C:\Projects`. You should end up with `C:\Projects\cloudpulse\app`, `...\k8s`, and so on. (If you see `cloudpulse\cloudpulse\`, use the inner folder.)
2. Install VS Code first if you don't have it (step 3 below, or download from code.visualstudio.com).
3. In VS Code: **File → Open Folder…** → pick `C:\Projects\cloudpulse`. Click **Yes, I trust the authors**.
4. Open a terminal inside VS Code: **Terminal → New Terminal** (or press ``Ctrl+` ``). It's PowerShell, and it already sits in the project folder. Every command in these guides is typed there unless it says *admin PowerShell*.

## 2. See what you already have

```powershell
powershell -ExecutionPolicy Bypass -File scripts\check-tools.ps1
```

Green `[OK]` lines are installed. Yellow `[MISSING]` lines show the exact command to install that tool.

## 3. Install what's missing

Open **PowerShell as administrator**: Start menu → type *PowerShell* → right-click → **Run as administrator**. Then go to the project folder and run the installer:

```powershell
cd C:\Projects\cloudpulse
powershell -ExecutionPolicy Bypass -File scripts\install-tools.ps1
```

It skips anything already installed. If you'd rather do it by hand, these are the same commands:

```powershell
wsl --install --no-distribution          # WSL 2, needed by Docker Desktop
winget install -e --id Microsoft.VisualStudioCode
winget install -e --id Python.Python.3.12
winget install -e --id Git.Git
winget install -e --id Docker.DockerDesktop
winget install -e --id Kubernetes.kubectl
winget install -e --id Kubernetes.minikube
winget install -e --id Helm.Helm
```

**Restart the laptop** when it finishes.

After the restart, open **Docker Desktop** from the Start menu, accept the terms, skip sign-in if you like, and wait until the bottom-left says **Engine running**. Docker Desktop has to be open whenever you use Docker or Minikube.

## 4. Check everything

Open a **new** VS Code terminal (old terminals don't see newly installed programs) and run:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\check-tools.ps1
```

Or check one at a time:

```powershell
code --version
python --version          # 3.11 or newer
git --version
docker --version
docker run --rm hello-world   # proves Docker really works
kubectl version --client
minikube version
helm version
```

## 5. One-time Git setup

```powershell
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
```

## 6. Useful VS Code extensions (optional)

Click the Extensions icon on the left and install **Python** (Microsoft), **Docker** (Microsoft) and **Kubernetes** (Microsoft). They add syntax colouring and a sidebar view of containers and pods.

## If something goes wrong

| Problem | Fix |
| --- | --- |
| `'python' is not recognized` or it opens the Microsoft Store | Close and reopen the terminal. If it still fails: Settings → Apps → Advanced app settings → App execution aliases → turn **off** the two *python* entries. |
| `running scripts is disabled on this system` | Run scripts with `powershell -ExecutionPolicy Bypass -File ...` as shown, or once: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` |
| Docker says *cannot connect to the Docker daemon* / *pipe not found* | Docker Desktop isn't running. Open it and wait for **Engine running**. |
| Docker Desktop says WSL needs updating | admin PowerShell: `wsl --update`, then restart Docker Desktop |
| Docker Desktop complains about virtualization | Turn on virtualization (Intel VT-x / AMD-V / SVM) in the BIOS. |
| `minikube start` fails on memory | Use `minikube start --driver=docker --cpus=2 --memory=2500`, and close Chrome tabs you don't need. |
| `winget` not found | Install **App Installer** from the Microsoft Store. |

Next: go back to [README.md](../README.md) and start Phase 1.
