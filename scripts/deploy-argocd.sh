#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

project_id=$(echo 'var.project_id' | terraform -chdir="$repo_root/terraform" console | tr -d '"')
region=$(echo 'var.region' | terraform -chdir="$repo_root/terraform" console | tr -d '"')
if [[ -z "$project_id" || -z "$region" ]]; then
  echo 'Terraform project_id and region must not be empty.' >&2
  exit 1
fi

cluster_name='gke-cluster'
context="gke_${project_id}_${region}_${cluster_name}"
kube=(kubectl --context="$context")

gcloud container clusters get-credentials "$cluster_name" \
  --project="$project_id" \
  --region="$region" \
  --dns-endpoint

helm upgrade --install argocd argo-cd \
  --repo https://argoproj.github.io/argo-helm \
  --version 10.18.2 \
  --kube-context="$context" \
  --namespace argocd \
  --create-namespace \
  --values "$repo_root/k8s/argocd/values.yaml" \
  --wait \
  --timeout 15m

forward_log=$(mktemp)
forward_pid=''
cleanup() {
  if [[ -n "$forward_pid" ]]; then
    kill "$forward_pid" 2>/dev/null || true
    wait "$forward_pid" 2>/dev/null || true
  fi
  rm -f "$forward_log"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

ui_port="${ARGOCD_LOCAL_PORT:-8082}"
"${kube[@]}" -n argocd port-forward svc/argocd-server "$ui_port:443" >"$forward_log" 2>&1 &
forward_pid=$!
forward_ready=false
for ((attempt=0; attempt<30; attempt++)); do
  if ! kill -0 "$forward_pid" 2>/dev/null; then
    cat "$forward_log" >&2
    exit 1
  fi
  if grep -q 'Forwarding from' "$forward_log"; then
    forward_ready=true
    break
  fi
  sleep 1
done
if [[ "$forward_ready" != true ]]; then
  echo 'Port-forward did not become ready within 30 seconds.' >&2
  exit 1
fi

printf '\nOpen https://localhost:%s and sign in as admin.\n' "$ui_port"
printf 'If needed, retrieve the initial password yourself in another terminal:\n'
printf 'kubectl --context=%s -n argocd get secret argocd-initial-admin-secret -o jsonpath=\x27{.data.password}\x27 | base64 -d\n' "$context"
printf '\nConnect the repository via SSH in Settings > Repositories.\n'
printf 'Use the SSH URL from k8s/argocd/app.yaml and your existing read-only deploy key.\n'
printf 'Keep server verification enabled. If already connected, reuse that connection.\n'
printf 'Next: apply the root Application and automatically deploy its children from remote main.\n'
read -r -p 'When the repository shows Successful, press Enter to continue (Ctrl+C to cancel): ' _

"${kube[@]}" apply -f "$repo_root/k8s/argocd/app.yaml"
echo 'Waiting up to 10 minutes for GitOps applications and the access-check Job...'
deadline=$((SECONDS + 600))
ready=false
while ((SECONDS < deadline)); do
  ready=true
  for app in root nginx workload-identity; do
    state=$("${kube[@]}" -n argocd get application "$app" \
      -o jsonpath='{.status.sync.status}/{.status.health.status}' 2>/dev/null) || state=''
    if [[ "$state" != 'Synced/Healthy' ]]; then
      ready=false
      break
    fi
  done
  if [[ "$ready" == true ]]; then
    complete=$("${kube[@]}" -n workload-identity get job gke-access-check \
      -o jsonpath='{.status.conditions[?(@.type=="Complete")].status}' 2>/dev/null) || complete=''
    if [[ "$complete" == 'True' ]]; then
      break
    fi
    ready=false
  fi
  sleep 10
done
if [[ "$ready" != true ]]; then
  echo 'GitOps readiness timed out. Inspect Application status and Job logs; no automatic repair was attempted.' >&2
  exit 1
fi

job_logs=$("${kube[@]}" -n workload-identity logs job/gke-access-check)
for message in \
  'PASS: discovered one GKE cluster and read its metadata.' \
  'PASS: Compute denied compute.instances.list as expected.' \
  'PASS: Workload Identity access checks completed.'; do
  if ! grep -Fxq "$message" <<< "$job_logs"; then
    echo "Missing expected Job result: $message" >&2
    exit 1
  fi
done
if grep -q 'FAIL:' <<< "$job_logs"; then
  echo 'The access-check Job reported a failure.' >&2
  exit 1
fi
"${kube[@]}" -n nginx rollout status deployment/nginx --timeout=60s
"${kube[@]}" -n argocd get applications
printf 'Workload Identity: Complete; all three PASS messages verified.\n'
printf 'Argo CD is available at https://localhost:%s. Press Ctrl+C to close the local connection.\n' "$ui_port"
wait "$forward_pid"
