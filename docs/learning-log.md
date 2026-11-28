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

## 2026-11-25 — App of Apps and dependency management

- **Implemented** — Recreated the environment and replaced direct NGINX manifests with CloudPirates Helm chart 0.16.18 and Git-hosted values. A root Application discovers child Applications through `*/app.yaml`. Root and NGINX reached Synced and Healthy.
- **Learned** — Autopilot requires ephemeral storage requests and limits to match. Setting both to 64Mi resolved repeated NGINX OutOfSync reconciliation. Cascading deletion is configured through Application finalizers and awaits a separate deletion test.
- **Configured** — Added Renovate configuration restricted to `k8s/**`, with Argo CD file discovery and manual merging. Hosted scanning and update PR creation remain to be verified.

## 2026-11-25 — Workload Identity access validation

- **Implemented** — Terraform granted `roles/container.clusterViewer` directly to the `workload-identity/gke-access-check` Kubernetes ServiceAccount principal and managed the IAM Service Account Credentials API. Argo CD deployed the ServiceAccount and one-time Job through Helm.
- **Verified** — The Job discovered one GKE cluster and read its metadata, then confirmed Compute denied `compute.instances.list` because the permission was absent. The Job completed successfully and Argo CD reported Synced and Healthy.
- **Learned** — Workload Identity Federation provides short-lived credentials without service account keys or an additional Google Service Account. A completed regular Job remains Healthy and does not rerun during ordinary synchronization.

## 2026-11-26 — Terraform CI and project documentation

- **Implemented** — Added Terraform CI on Ubuntu for relevant pull requests and manual dispatch, using Terraform 1.15.1, read-only repository permissions, and formatting, initialization, and validation checks without cloud credentials. Merged PR #4 after successful checks and verified manual dispatch on main.
- **Fixed** — Added the Linux AMD64 provider checksum alongside macOS ARM64 after CI validation exposed a checksum mismatch. Kept Google provider 8.2.0 and enforced `-lockfile=readonly` during initialization.
- **Documented** — Simplified the README and added `setup.md` covering first setup, recreation, GitOps verification, and teardown. Checked shell syntax, local links, repository references, and whitespace; full recovery-guide execution remains for the next infrastructure run. No cloud resources were provisioned this session.

## 2026-11-26 — CI readiness for branch protection

- **Implemented** — Removed Terraform CI path filters and restricted its pull request target to `main`, so documentation-only changes also receive the check. Manual dispatch, validation commands, versions, and read-only permissions remain unchanged. Merged PR #6 after all three Terraform checks passed.
- **Learned** — A required workflow skipped by path filtering can leave a pull request blocked with a pending check. Running this short validation workflow for every pull request to `main` avoids that gap.
- **Limitation** — GitHub returned HTTP 403 stating that Branch Protection requires GitHub Pro or a public repository for this account. The repository remains private; no protection, account, or cloud settings were changed. This documentation-only pull request tests the updated CI trigger separately.


## 2026-11-28 — Environment recovery validation

- **Verified** — Recreated all 14 Terraform resources, installed Argo CD with Helm, restored private repository SSH access, and applied the root Application. Root, NGINX, and Workload Identity reached Synced and Healthy; NGINX returned HTTP 200.
- **Verified** — The access-check Job completed with all three PASS messages, confirming GKE metadata access and denial of Compute instance listing.
- **Learned** — A per-terminal PATH export did not persist across new terminals. A Homebrew bin symlink restored authentication-plugin discovery. Removed the experimental Argo CD skill because its repeated checks made recovery cumbersome; added `scripts/deploy-argocd.sh` to connect to GKE, install Argo CD, open the UI, and deploy the root after manual SSH setup. The deployment script successfully connected to GKE, installed Argo CD, and opened the UI. The installation-only test stopped at the SSH prompt as intended; App of Apps and workload validation were verified separately during recovery. Infrastructure teardown was verified: local state was empty, and checks listed no GKE clusters, instances, disks, snapshots, addresses, forwarding rules, or routers.

- **Closure** — Implementation is complete for the learning scope. Updated README and project instructions to match scripted bootstrap, Terraform-only CI, and the GKE/Compute permission exercise. Final teardown and resource cleanup verification are complete. The learning project implementation is closed.
