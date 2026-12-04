# Prints the Grafana admin password stored in Kubernetes.
$encoded = kubectl get secret grafana -o jsonpath="{.data.admin-password}"
[System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($encoded))
