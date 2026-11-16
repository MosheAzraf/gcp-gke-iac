variable "project_id" {
  description = "The ID of the existing Google Cloud project for the lab."
  type        = string
  nullable    = false
}

variable "region" {
  description = "The Google Cloud region for the lab resources."
  type        = string
  nullable    = false
}
