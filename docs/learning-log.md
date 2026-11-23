# Learning Log

## 2026-11-16 — Local Terraform setup

- **Implemented** — Configured the Google provider with required project and region inputs and locked it to version 8.2.0. Verified formatting, initialization, validation, and Git ignore rules.
- **Decision** — Use local state and Application Default Credentials (ADC). Keep local variable values, state, and saved plans out of Git and track the provider lock file.
- **Learned** — Terraform can initialize the provider and validate the configuration locally before authenticating to Google Cloud or creating resources.

## 2026-11-19 — Network and node identity

- **Implemented** — Applied nine Terraform resources for the VPC, subnet, node service account, IAM grant, and five APIs. Confirmed a subsequent plan reported no changes and verified subnet settings and the IAM grant with gcloud.
- **Decision** — Use a dedicated network with Private Google Access and a Pod secondary range. Grant the node identity only `roles/container.defaultNodeServiceAccount` and keep managed APIs enabled on destroy.
- **Learned** — A repeat plan checks convergence after apply, while targeted gcloud queries verify the deployed network settings and assigned role.

## 2026-11-19 — GKE Autopilot cluster

- **Implemented** — Created the Autopilot cluster using the existing network and node identity. Verified private nodes, the Workload Identity pool, DNS access with IP endpoints disabled, kubectl connectivity, and a subsequent plan with no changes.
- **Decision** — Use the Regular release channel and disable deletion protection for temporary deployments. Defer internet egress configuration until it is required.
- **Learned** — kubectl requires gke-gcloud-auth-plugin to be available on PATH. Adding the Google Cloud SDK bin directory resolved authentication in the current terminal session.

## 2026-11-23 — Argo CD installation

- **Implemented** — Installed non-HA Argo CD with Helm chart 10.18.2 and verified four Ready Pods without restarts, UI access through port-forward, and private repository access using a read-only SSH deploy key.
- **Decision** — Keep installation settings in `k8s/argocd/values.yaml` and manage Argo CD manually with Helm. Use ClusterIP access and keep repository credentials outside Git and Terraform.
- **Learned** — Helm deploys to the active Kubernetes context. Autopilot preserved the active containers' requests of 0.7 vCPU and 768Mi memory in total; idle usage was lower, with synchronization load still to be measured.

## 2026-11-23 — NGINX GitOps validation

- **Implemented** — Recreated the infrastructure with Cloud NAT, verified network settings and a no-change Terraform plan, and deployed NGINX through Argo CD after server-side dry-run checks. Confirmed Synced and Healthy status and HTTP access through port-forward.
- **Verified** — Self-Heal restored one replica after manual scaling. Commit `6b7e9a8` synchronized two Ready replicas from Git, and revert `97adb71` restored one Ready replica. Both revisions reached Synced and Healthy status.
- **Learned** — Git is the desired-state source for both deployments and rollback. Added recovery and cleanup instructions to the README. Workload Identity permission testing remains for the next session; infrastructure cleanup is pending.
