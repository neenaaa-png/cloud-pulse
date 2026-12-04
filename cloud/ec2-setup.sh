#!/usr/bin/env bash
# Run ON the EC2 instance (Ubuntu 24.04) after you SSH in:
#   git clone https://github.com/<you>/cloudpulse.git && cd cloudpulse
#   bash cloud/ec2-setup.sh
set -euo pipefail

# Public IP of this instance (IMDSv2)
IMDS_TOKEN=$(curl -s -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 300")
PUBLIC_IP=$(curl -s -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" http://169.254.169.254/latest/meta-data/public-ipv4)
echo "Public IP: $PUBLIC_IP"

# 1. K3s (single-node Kubernetes). --tls-san lets GitHub Actions reach the API
#    on the public IP with a valid certificate.
curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="--tls-san $PUBLIC_IP --write-kubeconfig-mode 644" sh -

# 2. kubectl config for the ubuntu user
mkdir -p ~/.kube
sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config
sudo chown "$(id -u):$(id -g)" ~/.kube/config
chmod 600 ~/.kube/config
grep -q KUBECONFIG ~/.bashrc || echo 'export KUBECONFIG=$HOME/.kube/config' >> ~/.bashrc
export KUBECONFIG=$HOME/.kube/config

# 3. Helm
curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

kubectl get nodes
echo
echo "K3s and Helm are ready. Next: bash cloud/deploy-cloud.sh <dockerhub-username>"
