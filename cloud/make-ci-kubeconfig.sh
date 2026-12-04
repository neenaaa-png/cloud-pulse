#!/usr/bin/env bash
# Run ON the EC2 instance after deploy-cloud.sh. Prints the value for the
# GitHub secret KUBECONFIG_B64 (limited cloudpulse-deployer identity, not admin).
set -euo pipefail

IMDS_TOKEN=$(curl -s -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 300")
PUBLIC_IP=$(curl -s -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" http://169.254.169.254/latest/meta-data/public-ipv4)

TOKEN=$(kubectl get secret cloudpulse-deployer-token -o jsonpath='{.data.token}' | base64 -d)
CA=$(kubectl get secret cloudpulse-deployer-token -o jsonpath='{.data.ca\.crt}')

OUT=$(mktemp)
cat > "$OUT" <<KCFG
apiVersion: v1
kind: Config
clusters:
  - name: cloudpulse-k3s
    cluster:
      server: https://${PUBLIC_IP}:6443
      certificate-authority-data: ${CA}
users:
  - name: cloudpulse-deployer
    user:
      token: ${TOKEN}
contexts:
  - name: cloudpulse
    context:
      cluster: cloudpulse-k3s
      user: cloudpulse-deployer
      namespace: default
current-context: cloudpulse
KCFG

echo "Quick test of the limited identity:"
KUBECONFIG="$OUT" kubectl get deployment cloudpulse
echo
echo "Copy the line below into the GitHub secret KUBECONFIG_B64:"
echo
base64 -w0 "$OUT"; echo
rm -f "$OUT"
