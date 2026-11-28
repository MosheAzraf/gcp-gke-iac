# Project instructions

## Goals and architecture

- Build a temporary Google Cloud lab to practice Terraform, GKE, Kubernetes, and GitOps. Use one GCP project, one region, and one GKE Autopilot cluster.
- Keep cloud infrastructure in `terraform/`. Use App of Apps with the root Application in `k8s/argocd/app.yaml` and Argo CD installation values in `k8s/argocd/values.yaml`. Each application belongs in `k8s/apps/<name>/` with an `app.yaml` referencing a pinned external Helm chart and a `values.yaml` loaded from Git through multiple sources. Store application configuration as Argo CD Applications and Helm values. Create directories and files incrementally as needed. Use `scripts/deploy-argocd.sh` for repeatable Argo CD bootstrap. Configure private repository SSH access manually in the UI, then let the script apply the root Application and verify workloads. GitHub Actions validates Terraform; Argo CD deploys pinned external Helm charts and existing container images from Git-managed configuration.
- Use private GKE nodes and Workload Identity Federation for GKE. Verify that the access-check Job can discover and read GKE cluster metadata and that Compute instance listing is denied, using a direct Kubernetes ServiceAccount principal without an additional Google Service Account.
- Keep the lab small and estimate costs before provisioning, including Autopilot workloads and Cloud NAT. The project owner creates the GCP project manually and runs Terraform apply and destroy. Verify cleanup at the end of each lab run.

## Working agreement

- Plan one step at a time. Explain the technical decisions, tradeoffs, and acceptance checks before implementation. Keep recovery simple, consolidate checks, and avoid repeated diagnostics unless a failure requires them.
- Get explicit approval before creating, editing, or deleting files or resources. This includes updates to this file and the learning log. Carry out approved work within the agreed scope.
- Write all repository content in English.
- When a feature requires an additional Google Cloud API, add it to `terraform/services.tf` and define the required resource dependencies. Keep APIs enabled on destroy with `disable_on_destroy = false`. Document any API that must be enabled manually before Terraform can run as a bootstrap prerequisite.
- Use Application Default Credentials for local Terraform authentication and keep Terraform state local. Avoid service account keys. Supply real project and region values through the ignored local `terraform/terraform.tfvars`. Keep secrets and credentials out of Terraform files and Git. Verify that local variable files, state, and saved plans are ignored, and track the provider lock file.
- After a practical milestone is completed and verified, propose a short entry in `docs/learning-log.md` covering what was implemented, the key decision, and what was learned. Keep planning discussions in the chat.
