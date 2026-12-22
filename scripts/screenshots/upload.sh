#!/usr/bin/env bash
# Pushes the screenshots from the browser pod to the registry as the image "screenshots:review".
set -euo pipefail

registry="${1:?usage: upload.sh <registry-login-server>}"
CRANE_VERSION=v0.22.1
CRANE_SHA256=0ab7a1d6932a213aed964ce97666c3077fe691c8606413674a8b3e0b9ec4cda0

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
curl --fail --silent --location --output "$work/crane.tar.gz" \
  "https://github.com/google/go-containerregistry/releases/download/$CRANE_VERSION/go-containerregistry_Linux_x86_64.tar.gz"
echo "$CRANE_SHA256  $work/crane.tar.gz" | sha256sum --check --quiet
tar -xzf "$work/crane.tar.gz" -C "$work" crane

export DOCKER_CONFIG="$work/docker"
az acr login --name "${registry%%.*}" --expose-token --only-show-errors --query accessToken --output tsv |
  "$work/crane" auth login "$registry" --username 00000000-0000-0000-0000-000000000000 --password-stdin

kubectl exec --namespace tools browser -- tar -cf - -C /work shots > "$work/shots.tar"
"$work/crane" append --platform linux/amd64 --new_layer "$work/shots.tar" --new_tag "$registry/screenshots:review"
