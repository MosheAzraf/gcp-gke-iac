# Learning Log

## 2026-11-16 — Local Terraform setup

- **Implemented** — Configured the Google provider with required project and region inputs and locked it to version 8.2.0. Verified formatting, initialization, validation, and Git ignore rules.
- **Decision** — Use local state and Application Default Credentials (ADC). Keep local variable values, state, and saved plans out of Git and track the provider lock file.
- **Learned** — Terraform can initialize the provider and validate the configuration locally before authenticating to Google Cloud or creating resources.

## 2026-11-19 — Network and node identity

- **Implemented** — Applied nine Terraform resources for the VPC, subnet, node service account, IAM grant, and five APIs. Confirmed a subsequent plan reported no changes and verified subnet settings and the IAM grant with gcloud.
- **Decision** — Use a dedicated network with Private Google Access and a Pod secondary range. Grant the node identity only `roles/container.defaultNodeServiceAccount` and keep managed APIs enabled on destroy.
- **Learned** — A repeat plan checks convergence after apply, while targeted gcloud queries verify the deployed network settings and assigned role.
