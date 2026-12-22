# Screenshots

Argo CD and Grafana have no public address, so a browser pod inside the cluster takes their screenshots.

1. `kubectl create namespace tools` and create the secret `ui-logins` in it with the keys `ARGOCD_PASSWORD` and `GRAFANA_PASSWORD`.
2. `kubectl apply -f scripts/screenshots/pod.yaml`, then copy `capture.mjs` to `/work` in the pod.
3. In the pod, run `npm install playwright@1.66.1` once, then `node capture.mjs 10-grafana-dashboard`.
4. Push `/work/shots` to the registry as the image `screenshots:review` and run the "Collect screenshots" workflow.
