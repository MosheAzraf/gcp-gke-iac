# Learning Log

## 2026-11-16 — Local Terraform setup

- **Implemented** — Configured the Google provider with required project and region inputs and locked it to version 8.2.0. Verified formatting, initialization, validation, and Git ignore rules.
- **Decision** — Use local state and Application Default Credentials (ADC). Keep local variable values, state, and saved plans out of Git and track the provider lock file.
- **Learned** — Terraform can initialize the provider and validate the configuration locally before authenticating to Google Cloud or creating resources.
