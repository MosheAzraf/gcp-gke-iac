# Setup

## One-time preparation

Create a GCP project manually and link Billing. Install [Homebrew](https://brew.sh/), then:

```bash
brew tap hashicorp/tap
brew install hashicorp/tap/terraform git kubectl helm gh
brew install --cask gcloud-cli
gcloud components install gke-gcloud-auth-plugin
```

Use Terraform `>= 1.15.1, < 2.0.0`. If the authentication plugin is not found, link it once:

```bash
ln -s "$(gcloud info --format='value(installation.sdk_root)')/bin/gke-gcloud-auth-plugin" \
  "$(brew --prefix)/bin/gke-gcloud-auth-plugin"
```

Authenticate and enable the two bootstrap APIs; Terraform manages the remaining required APIs:

```bash
GKE_PROJECT='YOUR_PROJECT_ID'
gcloud auth login
gcloud config set project "$GKE_PROJECT"
gcloud services enable serviceusage.googleapis.com cloudresourcemanager.googleapis.com --project="$GKE_PROJECT"
gcloud auth application-default login
gcloud auth application-default set-quota-project "$GKE_PROJECT"
gh auth login
gh repo clone MosheAzraf/gcp-gke-iac
cd gcp-gke-iac
```

Create the ignored local `terraform/terraform.tfvars`:

```hcl
project_id = "YOUR_PROJECT_ID"
region     = "YOUR_REGION"
```

Keep credentials and Terraform state outside Git. Reuse the existing SSH deploy key. If you do not have one, create it with an empty passphrase and add its public key to GitHub → Settings → Deploy keys, without write access:

```bash
ssh-keygen -t ed25519 -C 'argocd-gcp-gke-iac' -f ~/.ssh/gcp-gke-iac-argocd
pbcopy < ~/.ssh/gcp-gke-iac-argocd.pub
```

**Renovate:** Install the [hosted Renovate GitHub App](https://github.com/apps/renovate) for this repository. Updates are limited to `k8s/` and require approval in the Dependency Dashboard before new PRs are created. Automerge is disabled. This setup survives Terraform destroy.

## Start a session

From the repository root, review the plan and costs before confirming apply:

```bash
terraform -chdir=terraform init -backend=false -input=false -lockfile=readonly
terraform -chdir=terraform plan -input=false
terraform -chdir=terraform apply
./scripts/deploy-argocd.sh
```

### Configure Argo CD

The script connects to GKE, installs Argo CD, and opens **https://localhost:8082**. Leave it waiting at the prompt. In another terminal, retrieve the password and copy the existing private key:

```bash
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
printf '\n'
pbcopy < ~/.ssh/gcp-gke-iac-argocd
```

Sign in as **admin**. In Settings → Repositories → Connect Repo, choose **SSH**, project **default**, URL **`git@github.com:MosheAzraf/gcp-gke-iac.git`**, and paste the private key. Leave other options unchanged, with Skip server verification disabled. Reuse the connection if already Successful.

Change the initial admin password in the UI, then remove its Secret and clear the clipboard:

```bash
kubectl -n argocd delete secret argocd-initial-admin-secret
pbcopy < /dev/null
```

### Deploy the root Application

Once the repository shows **Successful**, return to the script terminal and press **Enter**. This applies `k8s/argocd/app.yaml` and verifies the applications, NGINX readiness, and the three Workload Identity PASS results. Do not run a separate apply command. The UI remains open until Ctrl+C.

## End a session

Stop port-forwards with Ctrl+C, then:

```bash
terraform -chdir=terraform destroy
terraform -chdir=terraform state list
```

State must be empty. Check for remaining resources:

```bash
GKE_PROJECT=$(echo 'var.project_id' | terraform -chdir=terraform console | tr -d '"')
if [[ -n "$GKE_PROJECT" ]]; then
  gcloud container clusters list --project="$GKE_PROJECT"
  for resource in instances disks snapshots addresses forwarding-rules routers; do
    gcloud compute "$resource" list --project="$GKE_PROJECT"
  done
fi
```

Confirm the session's resources are gone. The GCP project and APIs stay enabled. Keep local state and variable files for the next session; prior usage can appear later in Billing reports.
