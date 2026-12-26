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
