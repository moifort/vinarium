# The account that copies this project off Google every night (moifort/polyforms-ops,
# docs/recovery.md): without it, a project or an account lost for good takes the readers' data with
# it. It can export and read, never write, import or delete anything the application uses. Its key
# is created by hand and kept on the backup machine alone: one made here would sit in the state.
resource "google_service_account" "recovery" {
  project      = google_project.this.project_id
  account_id   = "vinarium-recovery"
  display_name = "Vinarium off-site copy"
}

# A role of its own: the ready-made one that exports a database can also import over it.
resource "google_project_iam_custom_role" "recovery" {
  project     = google_project.this.project_id
  role_id     = "recoveryCopy"
  title       = "Off-site copy"
  description = "Export Firestore and list the accounts, nothing else"
  permissions = [
    "datastore.databases.export",
    "datastore.databases.getMetadata",
    "datastore.operations.get",
    "firebaseauth.users.get",
  ]
}

resource "google_project_iam_member" "recovery" {
  project = google_project.this.project_id
  role    = google_project_iam_custom_role.recovery.name
  member  = "serviceAccount:${google_service_account.recovery.email}"
}

# Where an export waits for the few minutes it takes to fetch it. It holds readers' data: nothing
# stays more than a day, and a deleted object is gone at once.
resource "google_storage_bucket" "recovery" {
  project                     = google_project.this.project_id
  name                        = "${google_project.this.project_id}-recovery"
  location                    = local.bucket_location
  force_destroy               = false
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  soft_delete_policy {
    retention_duration_seconds = 0
  }

  lifecycle_rule {
    condition {
      age = 1
    }
    action {
      type = "Delete"
    }
  }

  depends_on = [google_project_service.apis]
}

resource "google_storage_bucket_iam_member" "recovery_reads" {
  for_each = {
    export = google_storage_bucket.recovery.name
    photos = google_storage_bucket.attachments.name
    # The state holds the generated keys that open the readers' own credentials.
    state = google_storage_bucket.tfstate.name
  }

  bucket = each.value
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.recovery.email}"
}

# Asking for an export needs to see the bucket it goes to and to write there, and only there.
resource "google_storage_bucket_iam_member" "recovery_bucket" {
  for_each = toset(["roles/storage.legacyBucketReader", "roles/storage.objectCreator"])

  bucket = google_storage_bucket.recovery.name
  role   = each.value
  member = "serviceAccount:${google_service_account.recovery.email}"
}
