# GKE Infrastructure and GitOps

A temporary Google Cloud environment for practicing infrastructure as code, Kubernetes, GitOps, and least-privilege access. It uses one project, one region, and one GKE Autopilot cluster, recreated for practice and destroyed afterward to limit costs.

See [Setup and Recovery](setup.md) for installation, recreation, and cleanup instructions.

## Architecture

- **Terraform** manages a dedicated VPC and subnet, Private Google Access, Cloud Router and NAT, GKE Autopilot, IAM permissions, and required APIs.
- **Argo CD** is installed manually with Helm in a non-HA configuration. UI access uses port-forward.
- **Applications** use external Helm charts with values stored in Git: NGINX and a one-time Workload Identity access-check Job.

The owner creates the GCP project manually and runs Terraform apply and destroy. State stays local. Cloud NAT provides internet egress, including GitHub access.

## Technologies

Google Cloud, GKE Autopilot, Terraform, Kubernetes, Helm, Argo CD, GitHub Actions, and hosted Renovate. Renovate configuration is limited to `k8s/`, with automatic merging disabled.

## Security

- Private GKE nodes and a DNS control-plane endpoint authenticated through IAM; IP endpoints are disabled.
- Local Terraform authentication through Application Default Credentials, without service account keys.
- A dedicated node service account with `roles/container.defaultNodeServiceAccount`.
- Workload Identity Federation grants `roles/container.clusterViewer` directly to a Kubernetes ServiceAccount, without an additional Google Service Account. The Job successfully read GKE cluster metadata and verified that Compute instance listing was denied.
- A read-only SSH deploy key provides Argo CD access to the private repository. Credentials, local variable files, Terraform state, and saved plans stay outside Git.
- NGINX runs as non-root with a read-only root filesystem, health probes, resource settings, and ClusterIP access.

## GitOps

A root Argo CD Application discovers child Applications under `k8s/apps/`. Each child combines a pinned external Helm chart with Git-hosted values using multiple sources.

Automatic synchronization, Self-Heal, and Prune are configured. NGINX deployment, replica changes from Git, recovery from manual scaling, and rollback through Git revert were verified. Argo CD itself remains manually managed through Helm.

## Terraform CI

GitHub Actions runs on every pull request targeting `main`, including documentation-only changes, and supports manual dispatch. An Ubuntu runner executes `terraform fmt -check -recursive`, `terraform init -backend=false -input=false -lockfile=readonly`, and `terraform validate -no-color` with read-only repository permissions.

Pull-request and manual runs passed. CI requires no GCP credentials and runs no plan or apply.

## Development Workflow

The repository includes a project-local [`git-review` skill](.agents/skills/git-review/SKILL.md) for reviewing Git changes before committing. It reports actionable findings without modifying files or Git state.

## Repository Structure

```text
.agents/skills/      Project-local Codex skills
.github/workflows/   Terraform CI
terraform/           Google Cloud infrastructure
k8s/
├── argocd/          Argo CD installation values and root Application
└── apps/            Child Applications and Helm values
docs/                Learning log
renovate.json        Kubernetes dependency update configuration
```
