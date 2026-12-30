locals {
  secret_values = {
    google-api-key = var.google_api_key
  }

  # Secret Manager holds only real credentials (each active version beyond the
  # billing account's free six is billed). Public ingest keys such as the
  # Sentry DSN ride plain environment variables in function.tf instead.
  secret_ids = toset(["google-api-key"])
}

resource "google_secret_manager_secret" "this" {
  for_each  = local.secret_ids
  project   = google_project.this.project_id
  secret_id = each.value

  replication {
    auto {}
  }

  depends_on = [google_project_service.apis]
}

resource "google_secret_manager_secret_version" "this" {
  for_each    = local.secret_ids
  secret      = google_secret_manager_secret.this[each.value].id
  secret_data = local.secret_values[each.value]
}
