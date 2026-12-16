resource "google_service_account" "function" {
  project      = google_project.this.project_id
  account_id   = "vinarium-runtime"
  display_name = "Vinarium runtime"
}

resource "google_project_iam_member" "function_firestore" {
  project = google_project.this.project_id
  role    = "roles/datastore.user"
  member  = "serviceAccount:${google_service_account.function.email}"
}

# The admin metrics read actual GCP spend from the billing export dataset in
# BigQuery: the function needs to run a query job and read that dataset. The
# export holds every project of the billing account, and the server filters it
# on this one. The project holds no other BigQuery data, so project-scoped
# viewer is as narrow as it is useful.
resource "google_project_iam_member" "function_bigquery_job_user" {
  project = google_project.this.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${google_service_account.function.email}"
}

resource "google_project_iam_member" "function_bigquery_data_viewer" {
  project = google_project.this.project_id
  role    = "roles/bigquery.dataViewer"
  member  = "serviceAccount:${google_service_account.function.email}"
}

# Cloud Functions Gen 2 builds run in Cloud Build under the default Compute
# service account. In a fresh project that role binding is not granted by
# default, so the first deploy fails with "missing permission on the build
# service account". We bind it explicitly to make bootstrap deterministic.
data "google_compute_default_service_account" "default" {
  project    = google_project.this.project_id
  depends_on = [google_project_service.apis]
}

resource "google_project_iam_member" "compute_default_builder" {
  project = google_project.this.project_id
  role    = "roles/cloudbuild.builds.builder"
  member  = "serviceAccount:${data.google_compute_default_service_account.default.email}"
}

resource "google_secret_manager_secret_iam_member" "function" {
  for_each  = google_secret_manager_secret.this
  project   = google_project.this.project_id
  secret_id = each.value.secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.function.email}"
}

resource "google_storage_bucket" "source" {
  project                     = google_project.this.project_id
  name                        = "${google_project.this.project_id}-fn-source"
  location                    = local.bucket_location
  force_destroy               = true
  uniform_bucket_level_access = true

  depends_on = [google_project_service.apis]
}

data "archive_file" "source" {
  type        = "zip"
  source_dir  = "${path.root}/../.output/server"
  output_path = "${path.root}/../.output/server-source.zip"
}

resource "google_storage_bucket_object" "source" {
  name   = "source-${data.archive_file.source.output_md5}.zip"
  bucket = google_storage_bucket.source.name
  source = data.archive_file.source.output_path
}

resource "google_cloudfunctions2_function" "server" {
  provider = google-beta
  project  = google_project.this.project_id
  name     = "vinarium-server"
  location = var.region

  build_config {
    runtime     = "nodejs22"
    entry_point = "server"

    source {
      storage_source {
        bucket = google_storage_bucket.source.name
        object = google_storage_bucket_object.source.name
      }
    }
  }

  service_config {
    # Cloud Functions defaults to one request per instance on a third of a CPU,
    # and Cloud Run refuses more on less than a whole one. Until 2026-11-15 the
    # wine sheet's two requests, sent together, landed on two instances in 27
    # openings out of 38, the second one often cold: 1.5 s at p50 for the
    # request, up to 4 s end to end, where a warm instance answers in 0.3 s.
    # The requests mostly wait on Firestore and the models, so one instance
    # serves them together. The globals are per-instance on purpose and the
    # request cache lives on the event, so nothing leaks between requests.
    #
    # Sixteen at once, as Shiori: bounded by memory, not by the CPU. An idle
    # instance holds about 170 MB (the built bundle), the heaviest request, a
    # scan, about 40 MB while its photo is decoded. Raise it only with the
    # memory, and mirror all three in nitro.config.ts.
    available_memory                 = "1Gi"
    available_cpu                    = "1"
    max_instance_request_concurrency = 16
    timeout_seconds                  = 60
    max_instance_count               = 100
    min_instance_count               = 0
    service_account_email            = google_service_account.function.email

    environment_variables = {
      NITRO_FIREBASE_PROJECT_ID = google_project.this.project_id
      # Public, not credentials: the app's App Store id is printed on its store
      # page, and a Firebase uid names an account without opening it. Plain
      # environment variables, so Secret Manager holds only real secrets.
      NITRO_PREMIUM_USER_IDS = var.premium_user_ids
      # Admin metrics identifiers — the only real secret of the set, the .p8
      # key, rides the secret_environment_variables block below.
      NITRO_ASC_ISSUER_ID     = var.asc_issuer_id
      NITRO_ASC_KEY_ID        = var.asc_key_id
      NITRO_ASC_VENDOR_NUMBER = var.asc_vendor_number
      NITRO_GCP_BILLING_TABLE = var.gcp_billing_table
      NITRO_GA4_PROPERTY_ID   = var.ga4_property_id
      # The private bucket holding wine attachments (see storage.tf).
      NITRO_ATTACHMENTS_BUCKET = google_storage_bucket.attachments.name
    }

    dynamic "secret_environment_variables" {
      for_each = google_secret_manager_secret.this
      content {
        key        = "NITRO_${replace(upper(secret_environment_variables.key), "-", "_")}"
        project_id = google_project.this.project_id
        secret     = secret_environment_variables.value.secret_id
        version    = "latest"
      }
    }
  }

  depends_on = [
    google_project_iam_member.function_firestore,
    google_storage_bucket_iam_member.function_attachments,
    google_service_account_iam_member.function_token_creator,
    google_project_iam_member.compute_default_builder,
    google_secret_manager_secret_iam_member.function,
    google_firestore_index.composite,
  ]
}

# Auth is enforced inside the function itself (server/middleware/auth.ts
# verifies the Firebase ID token), so the underlying Cloud Run service is
# left publicly invokable.
resource "google_cloud_run_service_iam_member" "invoker" {
  project  = google_project.this.project_id
  location = var.region
  service  = google_cloudfunctions2_function.server.name
  role     = "roles/run.invoker"
  member   = "allUsers"

  depends_on = [google_org_policy_policy.allow_public_iam]
}
