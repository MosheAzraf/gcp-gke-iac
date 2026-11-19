resource "google_container_cluster" "gke" {
  name                = "gke-cluster"
  location            = var.region
  enable_autopilot    = true
  deletion_protection = false

  network    = google_compute_network.gke.id
  subnetwork = google_compute_subnetwork.gke.id

  release_channel {
    channel = "REGULAR"
  }

  ip_allocation_policy {
    cluster_secondary_range_name = "gke-pods"
  }

  private_cluster_config {
    enable_private_nodes = true
  }

  control_plane_endpoints_config {
    dns_endpoint_config {
      allow_external_traffic    = true
      enable_k8s_tokens_via_dns = false
      enable_k8s_certs_via_dns  = false
    }

    ip_endpoints_config {
      enabled = false
    }
  }

  cluster_autoscaling {
    auto_provisioning_defaults {
      service_account = google_service_account.gke_nodes.email
    }
  }

  depends_on = [
    google_project_service.required,
    google_project_iam_member.gke_nodes,
  ]
}
