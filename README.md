# GKE infrastructure and GitOps

A temporary GKE Autopilot environment for practicing Terraform, Kubernetes, Helm, and Argo CD. Terraform manages private nodes, a dedicated network, Cloud NAT, node IAM, and required APIs. Argo CD is installed manually with Helm. A root Application manages child Applications that deploy external Helm charts using values from this repository.

## Kubernetes configuration

```text
k8s/
├── argocd/
│   ├── app.yaml
│   └── values.yaml
└── apps/
    ├── nginx/
    │   ├── app.yaml
    │   └── values.yaml
    └── workload-identity/
        ├── app.yaml
        └── values.yaml
```

The root Application scans `k8s/apps/` recursively and includes only `*/app.yaml`. Each child Application combines a pinned external chart with its values from Git. NGINX uses CloudPirates chart `0.16.18` and the pinned unprivileged NGINX image. Its values preserve resource requests, probes, a read-only root filesystem, and ClusterIP access. The chart supplies writable temporary volumes, bounded by a `64Mi` ephemeral-storage limit, and a ServiceAccount with token automount disabled.

Root and child Applications use automatic synchronization, Self-Heal, Prune, and cascading deletion finalizers. Removing a child Application from Git deletes its managed resources. Deleting the root cascades through its children. The root permits an empty application list so removing the last child also takes effect. Restrict repository write access to trusted administrators.

## Prerequisites

- A manually created Google Cloud project with billing configured. Service Usage and Cloud Resource Manager APIs must already be enabled.
- Terraform matching `terraform/versions.tf`, Google Cloud CLI, Helm, kubectl, and `gke-gcloud-auth-plugin` available on PATH.
- Local Application Default Credentials configured with `gcloud auth application-default login` and an accessible quota project.
- An ignored `terraform/terraform.tfvars` containing `project_id` and `region`. Keep credentials, state, variable values, and saved plans outside Git.
- A read-only SSH deploy key registered with the private GitHub repository. Store its private key securely outside the repository.

Run the following commands from the repository root. Replace `<PROJECT_ID>` and `<REGION>` with the values from your local configuration.

## Restore the environment

### Provision infrastructure

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -input=false
terraform -chdir=terraform apply
```

Review the plan and estimated costs before confirming apply. A complete recreation with the Workload Identity exercise manages 14 Terraform resources. Cloud NAT and GKE workloads incur charges while the environment exists.

### Connect to GKE

```bash
export PATH="$(gcloud info --format='value(installation.sdk_root)')/bin:$PATH"
gke-gcloud-auth-plugin --version
gcloud container clusters get-credentials gke-cluster \
  --project=<PROJECT_ID> \
  --region=<REGION> \
  --dns-endpoint
kubectl config current-context
kubectl get namespaces
```

Verify that the context identifies the intended project, region, and `gke-cluster` before installing workloads. The PATH change applies to the current shell session.

### Install Argo CD

```bash
helm upgrade --install argocd argo-cd \
  --repo https://argoproj.github.io/argo-helm \
  --version 10.18.2 \
  --namespace argocd \
  --create-namespace \
  --values k8s/argocd/values.yaml \
  --wait \
  --timeout 15m
kubectl -n argocd get pods
kubectl -n argocd port-forward svc/argocd-server 8080:443
```

Keep port-forward running and open `https://localhost:8080`. The installation uses a self-signed certificate. In another terminal, retrieve the initial password locally and sign in as `admin`.

```bash
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d
```

Keep the password private. Change it through Argo CD, then remove the initial password Secret.

```bash
kubectl -n argocd delete secret argocd-initial-admin-secret
```

### Restore repository access and NGINX

In Argo CD, open Settings, Repositories, and Connect Repo. Select SSH, use the repository SSH URL from `k8s/argocd/app.yaml`, and select project `default`. Paste the existing deploy key's private key directly into the private key field. Keep server verification enabled and confirm Successful connection status. Reuse the key only while its public key remains authorized in GitHub. Repository credentials must be entered again after cluster recreation.

```bash
kubectl apply -f k8s/argocd/app.yaml
kubectl -n argocd get applications root,nginx -w
```

The root creates the NGINX Application, which then deploys its Helm chart. If the first watch reports that NGINX is not found, wait for the root to synchronize and rerun it. Confirm the root is Synced and NGINX is Synced and Healthy, then stop the watch with Ctrl+C.

```bash
kubectl -n nginx get pods,svc
kubectl -n nginx port-forward svc/nginx 8081:80
```

Open `http://localhost:8081` and confirm the NGINX page loads. Argo CD creates the `nginx` namespace during synchronization. For manual server-side dry-run checks, render the pinned chart with `k8s/apps/nginx/values.yaml` and ensure the target namespace exists.

### Transition from the previous NGINX manifests

Use this layout on the recreated cluster before restoring the previous NGINX Application. The Helm chart uses a different Deployment selector, which Kubernetes treats as immutable. If the previous Deployment has already been restored, review and replace that Deployment before syncing the new chart. Keep the Application name `nginx` when the root takes over its management.

## End the session

Stop local port-forward processes with Ctrl+C. Review and confirm the Terraform destroy plan manually.

```bash
terraform -chdir=terraform destroy
terraform -chdir=terraform state list
```

The state list should be empty. Destroying the cluster also removes its Argo CD installation, repository Secret, and NGINX workloads. The five managed APIs remain enabled because `disable_on_destroy = false`. Keep local state until cleanup has been verified.

### Verify cleanup

Run these read-only checks after destroy.

```bash
gcloud container clusters list --project=<PROJECT_ID>
gcloud compute instances list --project=<PROJECT_ID>
gcloud compute disks list --project=<PROJECT_ID>
gcloud compute snapshots list --project=<PROJECT_ID>
gcloud compute addresses list --project=<PROJECT_ID>
gcloud compute forwarding-rules list --project=<PROJECT_ID>
gcloud compute routers list --project=<PROJECT_ID>
gcloud compute networks list --project=<PROJECT_ID>
gcloud compute networks subnets list --project=<PROJECT_ID>
gcloud compute firewall-rules list --project=<PROJECT_ID>
gcloud iam service-accounts list --project=<PROJECT_ID> \
  --filter='email:gke-nodes@'
```

Confirm that the cluster, its compute resources, `gke-router`, `gke-vpc`, `gke-subnet`, and `gke-nodes` are gone. Cloud NAT is removed with its router. If `gke-router` remains, inspect it with `gcloud compute routers nats list --router=gke-router --region=<REGION> --project=<PROJECT_ID>`. Default networks, service agents, and unrelated resources may exist; investigate any leftovers before deleting them.

Review Billing reports filtered to the project after reporting has caught up. These resource checks cover the infrastructure used here; other manually created services require their own checks.

## Workload Identity access checks

Terraform grants `roles/container.clusterViewer` directly to the Workload Identity Federation principal for `workload-identity/gke-access-check`. The node service account remains separate. Terraform also manages the IAM Service Account Credentials API. Apply these changes before publishing the new Application files to the branch watched by Argo CD.

The root automatically discovers `k8s/apps/workload-identity/app.yaml`. This child uses app-template chart `5.3.0` and its values from Git to create the Kubernetes ServiceAccount and a regular Job named `gke-access-check`. The Python image is pinned by digest. The Job gets its project and short-lived credentials from the GKE metadata server, discovers exactly one cluster, reads its metadata, and verifies that Compute rejects `compute.instances.list` with an IAM permission error. Zero or multiple clusters, incomplete discovery, authentication failures, network failures, and unrelated API errors fail the check. Credentials and API response bodies are kept out of logs.

The Job explicitly enables service account token automount, runs as a non-root user with a read-only root filesystem, and has a five-minute deadline and two retries. Its ephemeral storage request and limit are both `64Mi` to match Autopilot requirements.

After separately approving and applying Terraform changes, publish the Application and values, then inspect the result with read-only commands.

```bash
kubectl -n workload-identity get job gke-access-check
kubectl -n workload-identity logs job/gke-access-check
kubectl -n argocd get application workload-identity
```

Successful checks end with `PASS: Workload Identity access checks completed.` The Job remains Complete and Argo CD reports it Healthy. There are no Argo CD hooks or TTL cleanup, so ordinary synchronization leaves the completed Job in place. Recreating the cluster creates a new Job and runs the checks again.

Job Pod templates are immutable. Changing the image, script, or Pod settings after the Job exists requires a separately approved Job replacement. If a run fails, diagnose its logs and IAM configuration before replacing it. Terraform apply/destroy and any cloud deployment remain manual, approved steps.
