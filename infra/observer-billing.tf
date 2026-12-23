# What this project costs, readable by the observer and nothing more. The billing export
# (made in the console) holds every project of the billing account, so the observer is not
# given it: it reads an authorized view that keeps this project's rows only.
#
# Off while no export is configured, as the admin metrics are.
locals {
  billing_export = var.gcp_billing_table == "" ? {} : {
    this = zipmap(["project", "dataset", "table"], split(".", var.gcp_billing_table))
  }
}

data "google_bigquery_dataset" "billing_export" {
  for_each   = local.billing_export
  project    = each.value.project
  dataset_id = each.value.dataset
}

resource "google_bigquery_dataset" "observer_billing" {
  for_each    = local.billing_export
  project     = google_project.this.project_id
  dataset_id  = "observer_billing"
  description = "This project's rows of the billing export, for the read-only observer"
  # A view lives where the table it reads does.
  location = data.google_bigquery_dataset.billing_export[each.key].location
}

resource "google_bigquery_table" "observer_costs" {
  for_each   = local.billing_export
  project    = google_project.this.project_id
  dataset_id = google_bigquery_dataset.observer_billing[each.key].dataset_id
  table_id   = "costs"
  # Holds no data: replacing it loses nothing.
  deletion_protection = false

  view {
    use_legacy_sql = false
    query          = <<-SQL
      SELECT usage_start_time, usage_end_time, export_time, service, sku, usage, cost, currency, credits
      FROM `${var.gcp_billing_table}`
      WHERE project.id = '${google_project.this.project_id}'
    SQL
  }
}

# Lets the view read the export on behalf of whoever may read the view.
resource "google_bigquery_dataset_access" "observer_costs" {
  for_each   = local.billing_export
  project    = each.value.project
  dataset_id = each.value.dataset

  view {
    project_id = google_project.this.project_id
    dataset_id = google_bigquery_dataset.observer_billing[each.key].dataset_id
    table_id   = google_bigquery_table.observer_costs[each.key].table_id
  }
}

resource "google_bigquery_dataset_iam_member" "observer_billing" {
  for_each   = local.billing_export
  project    = google_project.this.project_id
  dataset_id = google_bigquery_dataset.observer_billing[each.key].dataset_id
  role       = "roles/bigquery.dataViewer"
  member     = "serviceAccount:${google_service_account.observer.email}"
}

# Running a query is a right on the project; it opens no data by itself.
resource "google_project_iam_member" "observer_bigquery_jobs" {
  for_each = local.billing_export
  project  = google_project.this.project_id
  role     = "roles/bigquery.jobUser"
  member   = "serviceAccount:${google_service_account.observer.email}"
}
