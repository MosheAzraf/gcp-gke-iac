resource "google_service_account" "gke_nodes" {
  account_id   = "gke-nodes"
  display_name = "GKE node service account"

  depends_on = [google_project_service.required["iam.googleapis.com"]]
}

resource "google_project_iam_member" "gke_nodes" {
  project = var.project_id
  role    = "roles/container.defaultNodeServiceAccount"
  member  = "serviceAccount:${google_service_account.gke_nodes.email}"

  depends_on = [google_project_service.required["container.googleapis.com"]]
}

data "google_project" "current" {
  project_id = var.project_id
}

resource "google_project_iam_member" "gke_access_check" {
  project = var.project_id
  role    = "roles/container.clusterViewer"
  member  = "principal://iam.googleapis.com/projects/${data.google_project.current.number}/locations/global/workloadIdentityPools/${var.project_id}.svc.id.goog/subject/ns/workload-identity/sa/gke-access-check"

  depends_on = [google_container_cluster.gke]
}
