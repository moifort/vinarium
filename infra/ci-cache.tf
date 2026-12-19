# The CI build caches (Swift packages, the Xcode compilation cache, Gradle). GitHub
# Actions caps a repository's caches at 10 GiB, evicts the iOS ones first, and
# keeps a pull request from reading another's; a bucket has neither limit, for
# pennies a month. scripts/ci-cache.sh reads and writes it, and falls back to no
# cache when the bucket is not reachable (a fork, a project not applied yet).
resource "google_storage_bucket" "ci_cache" {
  project                     = google_project.this.project_id
  name                        = "${google_project.this.project_id}-ci-cache"
  location                    = local.bucket_location
  force_destroy               = true
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  # A cache is rebuilt from scratch: nothing is worth keeping once deleted.
  soft_delete_policy {
    retention_duration_seconds = 0
  }

  lifecycle_rule {
    condition {
      age = 14
    }
    action {
      type = "Delete"
    }
  }

  depends_on = [google_project_service.apis]
}

# The workflows reach the bucket through this account alone, impersonated over the
# GitHub Workload Identity pool: a pull request's build never holds the deploy
# account.
resource "google_service_account" "ci_cache" {
  project      = google_project.this.project_id
  account_id   = "vinarium-ci-cache"
  display_name = "Vinarium CI cache"
}

resource "google_storage_bucket_iam_member" "ci_cache_rw" {
  bucket = google_storage_bucket.ci_cache.name
  role   = "roles/storage.objectUser"
  member = "serviceAccount:${google_service_account.ci_cache.email}"
}

resource "google_service_account_iam_member" "ci_cache_wif_user" {
  service_account_id = google_service_account.ci_cache.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/${var.github_repo}"
}
