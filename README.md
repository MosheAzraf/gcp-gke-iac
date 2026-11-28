# GKE Infrastructure and GitOps

A temporary Google Cloud environment for practicing infrastructure as code, Kubernetes, GitOps, and least-privilege access. It uses one project, one region, and one GKE Autopilot cluster, recreated for practice and destroyed afterward to limit costs.

See [Setup and Recovery](setup.md) for installation, recreation, and cleanup instructions.

## Architecture

- **Terraform** manages a dedicated VPC and subnet, Private Google Access, Cloud Router and NAT, GKE Autopilot, IAM permissions, and required APIs.
- **Argo CD** is installed with Helm through `scripts/deploy-argocd.sh` in a non-HA configuration. UI access uses port-forward; repository SSH setup remains manual.
- **Applications** use external Helm charts with values stored in Git: NGINX and a one-time Workload Identity access-check Job.

The owner creates the GCP project manually and runs Terraform apply and destroy. State stays local. Cloud NAT provides internet egress, including GitHub access.

Recovery was verified by restoring the Helm installation and GitOps applications, confirming NGINX HTTP 200 and the Workload Identity access checks.

## Design Decisions

### Argo CD Access

This single-user learning environment is created for each session and destroyed afterward. Argo CD is accessed locally through `kubectl port-forward` over HTTPS with its self-signed certificate for deployment and validation.

Ingress, public Load Balancers, custom DNS, and managed TLS certificates are intentionally omitted because persistent external access is unnecessary. This keeps infrastructure complexity, costs, and external exposure low.

## Project Lifecycle

```mermaid
flowchart TB
    subgraph prepare["Prepare once"]
        direction LR
        project["Create GCP project and link Billing"]
        config["Configure ADC and local Terraform inputs"]
        project --> config
    end

    subgraph session["Run a session"]
        checks["Validate Terraform<br/>Review plan and costs"]
        provision["Manual Terraform apply"]
        bootstrap["Run deployment script<br/>Configure repository SSH in UI"]
        root["Press Enter to deploy root Application"]
        sync["Argo CD GitOps sync<br/>NGINX and Workload Identity Job"]
        verify["Verify application health<br/>and least-privilege access"]
        checks --> provision --> bootstrap --> root --> sync --> verify
    end

    subgraph cleanup["End and repeat"]
        direction LR
        destroy["Manual Terraform destroy"]
        audit["Verify empty state<br/>and resource cleanup"]
        destroy --> audit
    end

    config --> checks
    verify --> destroy
    audit -->|"Next session"| checks

    pr["Pull request to main<br/>or manual workflow dispatch"]
    ci["GitHub Actions: fmt, init, validate<br/>No GCP access or deployment"]
    pr -.-> ci

    classDef preparation fill:#e0f2fe,stroke:#0369a1,color:#0c4a6e
    classDef execution fill:#dcfce7,stroke:#15803d,color:#14532d
    classDef teardown fill:#ffedd5,stroke:#c2410c,color:#7c2d12
    classDef validation fill:#ede9fe,stroke:#7c3aed,color:#4c1d95
    class project,config preparation
    class checks,provision,bootstrap,root,sync,verify execution
    class destroy,audit teardown
    class pr,ci validation
```

The GCP project, repository, and local configuration persist between sessions. Argo CD and its applications are restored after each infrastructure recreation. CI validates changes independently of the cloud lifecycle.

## Technologies

Google Cloud, GKE Autopilot, Terraform, Kubernetes, Helm, Argo CD, GitHub Actions, and hosted Renovate. Renovate configuration is limited to `k8s/`, with automatic merging disabled.

## Security

- Private GKE nodes and a DNS control-plane endpoint authenticated through IAM; IP endpoints are disabled.
- Local Terraform authentication through Application Default Credentials, without service account keys.
- A dedicated node service account with `roles/container.defaultNodeServiceAccount`.
- Workload Identity Federation grants `roles/container.clusterViewer` directly to a Kubernetes ServiceAccount, without an additional Google Service Account. The Job successfully read GKE cluster metadata and verified that Compute instance listing was denied.
- A read-only SSH deploy key provides Argo CD access to the private repository. Credentials, local variable files, Terraform state, and saved plans stay outside Git.
- NGINX runs as non-root with a read-only root filesystem, health probes, resource settings, and ClusterIP access.

### Why Workload Identity?

This exercise demonstrates how Kubernetes workloads access Google Cloud APIs using their own identity and short-lived credentials, without service account keys. A one-time Job receives permission to read GKE cluster metadata and verifies that Compute instance listing is denied. Testing both allowed and denied operations demonstrates least privilege beyond simply enabling authentication.

## GitOps

A root Argo CD Application discovers child Applications under `k8s/apps/`. Each child combines a pinned external Helm chart with Git-hosted values using multiple sources.

Automatic synchronization, Self-Heal, and Prune are configured. NGINX deployment, replica changes from Git, recovery from manual scaling, and rollback through Git revert were verified. Argo CD itself remains managed through the Helm bootstrap script, outside GitOps.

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
scripts/             Argo CD bootstrap and recovery
k8s/
├── argocd/          Argo CD installation values and root Application
└── apps/            Child Applications and Helm values
docs/                Learning log
renovate.json        Kubernetes dependency update configuration
```

## License

Licensed under the [MIT License](LICENSE).
