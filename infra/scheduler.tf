# Refreshes the admin metrics projection (user counts, subscribers, App Store
# revenue, GCP bill) once a day, before anyone in France is awake. The endpoint
# is idempotent and admits only a Google ID token of an allowed account: the job
# signs as the invoker account (admin-callers.tf), so no secret sits in its headers.
resource "google_cloud_scheduler_job" "refresh_admin_metrics" {
  project   = google_project.this.project_id
  region    = var.region
  name      = "refresh-admin-metrics"
  schedule  = "0 6 * * *"
  time_zone = "Europe/Paris"

  # The refresh calls App Store Connect (~30 daily reports) and BigQuery; give
  # it the function's full 60s rather than the scheduler's shorter default.
  attempt_deadline = "180s"

  retry_config {
    retry_count = 3
  }

  http_target {
    http_method = "POST"
    uri         = "${google_cloud_run_v2_service.server.uri}/admin/refresh-metrics"
    oidc_token {
      service_account_email = google_service_account.admin_invoker.email
      audience              = local.self_url
    }
  }

  depends_on = [
    google_project_service.apis,
    google_service_account_iam_member.admin_invoker_token_minters,
  ]
}

# Looks up the monthly market price of the wines standing in the subscribers'
# cellars, forty at most a night, before anyone in France is awake. A replay looks
# up only what is still due, so a retry never pays the same wine twice.
resource "google_cloud_scheduler_job" "refresh_prices" {
  project   = google_project.this.project_id
  region    = var.region
  name      = "refresh-prices"
  schedule  = "0 4 * * *"
  time_zone = "Europe/Paris"

  attempt_deadline = "180s"

  retry_config {
    retry_count = 1
  }

  http_target {
    http_method = "POST"
    uri         = "${google_cloud_run_v2_service.server.uri}/admin/refresh-prices"
    oidc_token {
      service_account_email = google_service_account.admin_invoker.email
      audience              = local.self_url
    }
  }

  depends_on = [
    google_project_service.apis,
    google_service_account_iam_member.admin_invoker_token_minters,
  ]
}
