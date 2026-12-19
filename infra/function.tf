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

resource "google_secret_manager_secret_iam_member" "function" {
  for_each  = google_secret_manager_secret.this
  project   = google_project.this.project_id
  secret_id = each.value.secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.function.email}"
}

# The API was a Cloud Functions gen 2 function, which ran on this very Cloud Run
# service. The deploy workflow detaches the function once; Terraform then forgets
# it without destroying anything and adopts the service as it is: same name, same
# URL, no downtime. Both blocks go once that deploy has run.
removed {
  from = google_cloudfunctions2_function.server
  lifecycle {
    destroy = false
  }
}

import {
  to = google_cloud_run_v2_service.server
  id = "projects/${var.project_id}/locations/${var.region}/services/vinarium-server"
}

locals {
  server_env = {
    NITRO_FIREBASE_PROJECT_ID = google_project.this.project_id
    # Public, not credentials: the app's App Store id is printed on its store
    # page, and a Firebase uid names an account without opening it. Plain
    # environment variables, so Secret Manager holds only real secrets.
    NITRO_PREMIUM_USER_IDS = var.premium_user_ids
    # Admin metrics identifiers — the only real secret of the set, the .p8
    # key, rides the secret env vars below.
    NITRO_ASC_ISSUER_ID     = var.asc_issuer_id
    NITRO_ASC_KEY_ID        = var.asc_key_id
    NITRO_ASC_VENDOR_NUMBER = var.asc_vendor_number
    NITRO_GCP_BILLING_TABLE = var.gcp_billing_table
    NITRO_GA4_PROPERTY_ID   = var.ga4_property_id
    # The private bucket holding wine attachments (see storage.tf).
    NITRO_ATTACHMENTS_BUCKET = google_storage_bucket.attachments.name
  }
}

# The API: the container the Deploy workflow builds (Dockerfile), the Nitro bundle
# served by Bun. A routine deploy rolls a new image out with `gcloud run services
# update`; Terraform owns everything else and receives the running image as
# `server_image` whenever it applies.
resource "google_cloud_run_v2_service" "server" {
  project             = google_project.this.project_id
  name                = "vinarium-server"
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_ALL"
  deletion_protection = false

  template {
    service_account = google_service_account.function.email
    # Several requests per instance: until 2026-11-15 the wine sheet's two
    # requests, sent together, landed on two instances in 27 openings out of
    # 38, the second one often cold. The requests mostly wait on Firestore and
    # the models, so one instance serves them together. The globals are
    # per-instance on purpose and the request cache lives on the event, so
    # nothing leaks between requests.
    #
    # Sixteen at once, bounded by memory, not by the CPU: an idle instance holds
    # about 170 MB (the built bundle), the heaviest request, a scan, about 40 MB
    # while its photo is decoded. Raise it only with the memory.
    max_instance_request_concurrency = 16
    timeout                          = "60s"

    scaling {
      # Scale to zero on purpose: cold starts are accepted, never a warm instance.
      min_instance_count = 0
      max_instance_count = 100
    }

    containers {
      image = var.server_image

      ports {
        container_port = 8080
      }

      resources {
        limits = {
          cpu    = "1"
          memory = "1Gi"
        }
        # The CPU is billed only while a request runs.
        cpu_idle          = true
        startup_cpu_boost = true
      }

      dynamic "env" {
        for_each = local.server_env
        content {
          name  = env.key
          value = env.value
        }
      }

      dynamic "env" {
        for_each = google_secret_manager_secret.this
        content {
          name = "NITRO_${replace(upper(env.key), "-", "_")}"
          value_source {
            secret_key_ref {
              secret  = env.value.secret_id
              version = "latest"
            }
          }
        }
      }
    }
  }

  lifecycle {
    # What gcloud writes on a fast deploy (client, labels, annotations) and what
    # the function left behind are left alone, so an image-only rollout and a
    # Terraform apply never fight.
    ignore_changes = [
      client,
      client_version,
      labels,
      annotations,
      template[0].labels,
      template[0].annotations,
    ]
  }

  depends_on = [
    google_project_service.apis,
    google_project_iam_member.function_firestore,
    google_storage_bucket_iam_member.function_attachments,
    google_service_account_iam_member.function_token_creator,
    google_secret_manager_secret_iam_member.function,
    google_firestore_index.composite,
  ]
}

# Auth is enforced inside the service (server/middleware/auth.ts verifies the
# Firebase ID token), so the Cloud Run service is publicly invokable.
resource "google_cloud_run_service_iam_member" "invoker" {
  project  = google_project.this.project_id
  location = var.region
  service  = google_cloud_run_v2_service.server.name
  role     = "roles/run.invoker"
  member   = "allUsers"

  depends_on = [google_org_policy_policy.allow_public_iam]
}

# Every deploy pushes an image into this repository, which Cloud Functions made on
# its first deploy and never pruned. Any image is rebuilt from its commit, so only
# the running one and the one before are kept.
import {
  to = google_artifact_registry_repository.functions
  id = "projects/${var.project_id}/locations/${var.region}/repositories/gcf-artifacts"
}

resource "google_artifact_registry_repository" "functions" {
  project       = google_project.this.project_id
  location      = var.region
  repository_id = "gcf-artifacts"
  format        = "DOCKER"
  description   = "Container images of the Vinarium Cloud Run server."

  cleanup_policy_dry_run = false

  cleanup_policies {
    id     = "delete-every-version"
    action = "DELETE"
    condition {
      tag_state = "ANY"
    }
  }

  cleanup_policies {
    id     = "keep-the-two-latest"
    action = "KEEP"
    most_recent_versions {
      keep_count = 2
    }
  }

  lifecycle {
    ignore_changes = [labels]
  }
}
