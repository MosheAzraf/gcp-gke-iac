# Setup and Recovery

Commands target macOS with Homebrew and a Bash or Zsh terminal. Run repository commands from the repository root. Replace placeholders locally; never commit credentials or real Terraform variable values.

## First setup or recreation?

- **First setup:** complete all sections. Create the GCP project and configure GitHub integrations once.
- **After Terraform destroy:** reuse the project, Billing association, local variable file, state, SSH deploy key, and GitHub integrations. Start at section 4, refresh authentication in section 3 if needed, then repeat sections 5–9. CI and Renovate do not need reinstalling.
- Keep local state files until cleanup is verified. Do not start a new state to manage infrastructure that still exists.

## 1. Install tools — local, first setup

Install [Homebrew](https://brew.sh/) if needed, then:

```bash
brew tap hashicorp/tap
brew install hashicorp/tap/terraform
brew install git kubectl helm gh
brew install --cask gcloud-cli
gcloud components install gke-gcloud-auth-plugin
export PATH="$(gcloud info --format='value(installation.sdk_root)')/bin:$PATH"

terraform version
gcloud version
gke-gcloud-auth-plugin --version
kubectl version --client
helm version
gh --version
git --version
```

Terraform must satisfy `>= 1.15.1, < 2.0.0`; CI uses 1.15.1. Homebrew installs the currently available version. If it is outside that range, use a compatible binary from [HashiCorp](https://developer.hashicorp.com/terraform/install). Other platforms: [Google Cloud CLI](https://docs.cloud.google.com/sdk/docs/install), [kubectl](https://kubernetes.io/docs/tasks/tools/), [Helm](https://helm.sh/docs/intro/install/), and [GitHub CLI](https://cli.github.com/).

The PATH export applies to the current terminal. Add the equivalent SDK bin path to your shell configuration if necessary.

## 2. Create the project — manual, first setup

In Google Cloud Console, create a project and link a Billing account. Choose one GKE-supported region. Use an account authorized to enable services, manage project IAM, create service accounts, and provision Compute networking and GKE. Ask the project administrator for the required permissions if these actions are denied.

Set these values in your terminal, using the project ID rather than its display name:

```bash
export GKE_PROJECT='YOUR_PROJECT_ID'
export GKE_REGION='YOUR_REGION'
```

Review estimated GKE Autopilot, workload, Cloud NAT, IP, and network costs before provisioning. Destroy the environment when finished; a budget alert does not stop spending.

## 3. Configure authentication and bootstrap APIs — manual

The CLI login and Terraform ADC login are separate. Bootstrap APIs must be enabled before Terraform manages the remaining APIs.

```bash
gcloud auth login
gcloud config set project "$GKE_PROJECT"
gcloud services enable \
  serviceusage.googleapis.com \
  cloudresourcemanager.googleapis.com \
  --project="$GKE_PROJECT"

gcloud auth application-default login
gcloud auth application-default set-quota-project "$GKE_PROJECT"
gcloud projects describe "$GKE_PROJECT" --format='value(projectId)'
```

The last command verifies CLI access, not ADC. Terraform operations below use ADC. Setting the ADC quota project requires `serviceusage.services.use` on that project. Do not create service account keys or print access tokens.

Terraform manages Compute, GKE, IAM, IAM Service Account Credentials, Logging, and Monitoring APIs through `terraform/services.tf`. Do not disable these manually during a session.

## 4. Clone and configure — local

For the existing private repository, authenticate GitHub CLI with repository access. On recreation, enter your existing checkout instead of cloning again.

```bash
gh auth login
gh repo clone MosheAzraf/gcp-gke-iac
cd gcp-gke-iac
```

**First setup only:** create `terraform/terraform.tfvars` with your editor:

```hcl
project_id = "YOUR_PROJECT_ID"
region     = "YOUR_REGION"
```

Keep existing values when recreating. Verify exclusions without displaying the file:

```bash
git check-ignore terraform/terraform.tfvars terraform/terraform.tfstate terraform/session.tfplan
git ls-files -- terraform/terraform.tfvars
```

The first command should list all three ignored paths; the second must produce no output. Never commit variable files, state, plans, or credentials. Keep `.terraform.lock.hcl` tracked.

Read the configured values into each new terminal session from the repository root:

```bash
GKE_PROJECT=$(echo 'var.project_id' | terraform -chdir=terraform console | tr -d '"')
GKE_REGION=$(echo 'var.region' | terraform -chdir=terraform console | tr -d '"')
export GKE_PROJECT GKE_REGION
test -n "$GKE_PROJECT" && test -n "$GKE_REGION"
```

If the command fails, stop and check your working directory and local configuration. Run `init` in section 5 first if Terraform requests initialization, then retry.

## 5. Provision infrastructure — Terraform, manual approval

```bash
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform init -backend=false -input=false -lockfile=readonly
terraform -chdir=terraform validate -no-color
terraform -chdir=terraform plan -input=false
```

Review the plan and estimated costs. Terraform creates the network, router/NAT, node identity, APIs, Autopilot cluster, and direct Workload Identity IAM grant. It does not install Argo CD or create the GCP project.

```bash
terraform -chdir=terraform apply
terraform -chdir=terraform plan -input=false
```

Review and confirm the apply prompt manually. Cluster creation takes several minutes. The subsequent plan should report no changes. Local state is the default backend; no remote backend is configured.

## 6. Connect to GKE — manual

Ensure the variables from section 4 are set in this terminal:

```bash
export PATH="$(gcloud info --format='value(installation.sdk_root)')/bin:$PATH"
gke-gcloud-auth-plugin --version
gcloud container clusters get-credentials gke-cluster \
  --project="$GKE_PROJECT" \
  --region="$GKE_REGION" \
  --dns-endpoint
kubectl config current-context
kubectl get namespaces
```

The context must be `gke_<PROJECT_ID>_<REGION>_gke-cluster`. Verify it before every Helm or kubectl change. Nodes are private; the DNS endpoint permits IAM-authenticated external access, while IP endpoints are disabled.

## 7. Install Argo CD — manual Helm bootstrap, every recreation

```bash
helm upgrade --install argocd argo-cd \
  --repo https://argoproj.github.io/argo-helm \
  --version 10.18.2 \
  --namespace argocd \
  --create-namespace \
  --values k8s/argocd/values.yaml \
  --wait \
  --timeout 15m
helm list -n argocd
kubectl -n argocd get pods
kubectl -n argocd port-forward svc/argocd-server 8082:443
```

Keep this terminal running and open `https://localhost:8082`. Accept the installation's self-signed certificate for this local connection. If the port is occupied, choose another local port.

In a second terminal, retrieve the initial password locally and sign in as `admin`. Do not share or save the output in Git:

```bash
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d
printf '\n'
```

Change the admin password in Argo CD, then delete the initial Secret:

```bash
kubectl -n argocd delete secret argocd-initial-admin-secret
```

## 8. Connect the private repository — manual, every recreation

**First setup only:** generate a dedicated SSH key if it does not already exist. Never overwrite an existing key:

```bash
test -f "$HOME/.ssh/gcp-gke-iac-argocd" || \
  ssh-keygen -t ed25519 -C 'argocd-gcp-gke-iac' -f "$HOME/.ssh/gcp-gke-iac-argocd"
pbcopy < "$HOME/.ssh/gcp-gke-iac-argocd.pub"
```

For this unattended repository connection, use an empty passphrase and protect the private file locally. In GitHub repository Settings → Deploy keys, add the copied **public** key with a descriptive title. Leave write access disabled. Reuse the existing authorized key after recreation.

In Argo CD Settings → Repositories → Connect Repo, select SSH and enter:

- Repository URL: `git@github.com:MosheAzraf/gcp-gke-iac.git`
- Project: `default`; optional name: `gcp-gke-iac`.
- SSH private key: paste the **private** key, copied locally with:

```bash
pbcopy < "$HOME/.ssh/gcp-gke-iac-argocd"
```

Keep Skip server verification and LFS disabled; leave proxy, NoProxy, and depth unset. Confirm Successful connection status. Clear the clipboard afterward:

```bash
pbcopy < /dev/null
```

Argo CD stores this credential in the cluster; it must be entered again after destruction. Do not commit it or manage its value through Terraform. For a fork, update repository URLs in the Applications through a reviewed Git change before deployment.

## 9. Deploy and verify — Argo CD

The root tracks the remote `main` branch. Unpushed local changes are not deployed. Apply only the root Application:

```bash
kubectl apply -f k8s/argocd/app.yaml
kubectl -n argocd get applications -w
```

Wait for `root`, `nginx`, and `workload-identity` to become Synced and Healthy, then stop the watch with Ctrl+C. Argo CD creates the child Applications and namespaces, renders the external charts with Git-hosted values, and manages the workloads.

```bash
kubectl -n nginx rollout status deployment/nginx --timeout=5m
kubectl -n nginx get pods,svc
kubectl -n workload-identity wait --for=condition=complete job/gke-access-check --timeout=10m
kubectl -n workload-identity logs job/gke-access-check
```

If the Job is not found yet, wait for its Application to synchronize and retry. Expected logs:

```text
PASS: discovered one GKE cluster and read its metadata.
PASS: Compute denied compute.instances.list as expected.
PASS: Workload Identity access checks completed.
```

The Job expects exactly one cluster. It uses direct Kubernetes identity permissions, without another Google Service Account or key. A completed Job remains Healthy and does not rerun on ordinary sync. A new cluster runs it again; changing an existing Job's Pod template requires a separately reviewed replacement.

Verify NGINX in another terminal:

```bash
kubectl -n nginx port-forward svc/nginx 8081:80
```

Open `http://localhost:8081`. For a Self-Heal check, watch in one terminal:

```bash
kubectl -n nginx get deployment nginx -w
```

In another, introduce temporary drift:

```bash
kubectl -n nginx scale deployment nginx --replicas=2
```

Argo CD should restore the one replica defined in Git. Optionally practice desired-state changes through a reviewed Git change to `replicaCount` and revert that commit afterward. Do not change Terraform to manage these workloads.

## 10. Verify Terraform CI — GitHub, no cloud required

Enable GitHub Actions for the repository if organization policy requires it. The workflow must exist on the default branch for manual dispatch. From the repository root:

```bash
gh workflow run terraform-ci.yml --ref main
gh run list --workflow terraform-ci.yml --branch main --event workflow_dispatch --limit 5
```

Copy the newly created run ID, then:

```bash
gh run watch RUN_ID --exit-status
gh run view RUN_ID
```

Formatting, initialization with `-lockfile=readonly`, and validation must all pass. Every pull request targeting `main` triggers the same checks, including documentation-only changes. CI uses `contents: read`, no cloud credentials, and no plan or apply. The lock file includes macOS ARM64 and Linux AMD64 checksums.

Branch Protection is not enabled. If your GitHub plan supports protection for this private repository, require the `Terraform CI` check before merging. The current account requires an upgrade to GitHub Pro or a public repository to enable this feature; this guide does not change repository visibility or account settings.

## 11. Configure Renovate — GitHub, first setup only

Install the [hosted Mend Renovate GitHub App](https://github.com/apps/renovate), grant access to this repository, and complete any required onboarding. Where the Mend interface offers a mode, choose Scan and Alert to permit update PRs rather than silent scanning.

Keep the existing `renovate.json`: only `k8s/**` is included, Argo CD Application files are discovered, and automerge is disabled. Do not add a self-hosted workflow. Check the hosted dashboard for successful repository processing and review updates manually. No update PR is expected when dependencies are current; scanning and PR creation must be verified in the hosted service rather than inferred from the config alone.

CI and Renovate can be configured before provisioning to reduce time spent running cloud resources.

## 12. Destroy and verify — Terraform, manual approval

Stop local port-forwards with Ctrl+C. From the repository root, with project variables from section 4 set:

```bash
terraform -chdir=terraform destroy
terraform -chdir=terraform state list
```

Review the proposed deletions and type `yes` only when the target project is correct. The state list must be empty. Destroy removes the cluster, its workloads and credentials, network/NAT, node identity, and managed IAM grant. The GCP project, Billing association, bootstrap APIs, and six Terraform-managed APIs remain; `disable_on_destroy = false` is intentional.

Run these read-only checks:

```bash
gcloud container clusters list --project="$GKE_PROJECT"
gcloud compute instances list --project="$GKE_PROJECT"
gcloud compute disks list --project="$GKE_PROJECT"
gcloud compute snapshots list --project="$GKE_PROJECT"
gcloud compute addresses list --project="$GKE_PROJECT"
gcloud compute forwarding-rules list --project="$GKE_PROJECT"
gcloud compute routers list --project="$GKE_PROJECT"
gcloud compute networks list --project="$GKE_PROJECT" --filter='name=gke-vpc'
gcloud compute networks subnets list --project="$GKE_PROJECT" --filter='name=gke-subnet'
gcloud iam service-accounts list --project="$GKE_PROJECT" --filter='email:gke-nodes@'
```

Confirm the project resources above are gone. Removing `gke-router` also removes its NAT configuration. Default networks, service agents, and unrelated resources can remain; investigate unexpected resources before deleting anything. These checks cover this project's infrastructure, not every possible GCP service. Review Billing reports after usage reporting catches up; prior usage may appear after destroy.

## Quick troubleshooting

- **`-chdir` fails or variables are undeclared:** return to the repository root. Do not use `-chdir=terraform` from inside `terraform/`.
- **Project variable is empty:** repeat the section 4 variable commands in the current terminal; stop if they fail.
- **Auth plugin missing:** install it and export the SDK bin PATH from section 1.
- **Repository connection fails:** use the SSH URL, the matching private key in Argo CD, and an authorized read-only public deploy key in GitHub. Keep server verification enabled.
- **Workload check fails:** inspect its logs, IAM apply result, and Application status before considering a Job replacement. Do not broaden IAM permissions to bypass the negative test.
