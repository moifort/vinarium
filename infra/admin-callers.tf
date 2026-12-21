# Who may call the function's /admin/* routes: callers that present a Google ID
# token minted for one of the accounts below, for the function's own URL. The
# middleware checks the token's signature, audience and email
# (server/system/auth/google-id-token.ts), so no admin secret sits in a
# scheduler job, a task queue or a workflow: Cloud Scheduler, Cloud Tasks and the
# Deploy workflow each mint a short-lived token per call.
resource "google_service_account" "admin_invoker" {
  project      = google_project.this.project_id
  account_id   = "vinarium-scheduler"
  display_name = "Vinarium scheduled jobs (calls /admin/*)"
}

locals {
  # The function's deterministic Cloud Run URL: the audience every admin token is
  # minted for. Built rather than read from the function, whose own environment
  # names it, so the reference would loop.
  self_url = "https://vinarium-server-${google_project.this.number}.${var.region}.run.app"

  admin_callers = [
    google_service_account.admin_invoker.email,
    google_service_account.deploy.email,
  ]
}

# Cloud Scheduler mints the invoker's ID tokens through its service agent. Its
# default role already covers it in a project made after 2019; granted here on
# this account alone so a fresh project does not depend on it. A project that
# adds a Cloud Tasks queue calling /admin/* enables cloudtasks.googleapis.com and
# adds its agent, service-<number>@gcp-sa-cloudtasks.iam.gserviceaccount.com.
resource "google_service_account_iam_member" "admin_invoker_token_minters" {
  for_each = toset([
    "service-${google_project.this.number}@gcp-sa-cloudscheduler.iam.gserviceaccount.com",
  ])

  service_account_id = google_service_account.admin_invoker.name
  role               = "roles/iam.serviceAccountOpenIdTokenCreator"
  member             = "serviceAccount:${each.value}"

  depends_on = [google_project_service.apis]
}

# A Cloud Tasks queue that signs its tasks as the invoker asks whoever creates
# such a task to be allowed to act as that account: the function's runtime, on
# this account alone, not the project.
resource "google_service_account_iam_member" "function_acts_as_admin_invoker" {
  service_account_id = google_service_account.admin_invoker.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${google_service_account.function.email}"
}

# The Deploy workflow runs the migrations as the deploy account: it mints its own
# ID token for the function (iamcredentials generateIdToken on itself), which
# even an owner may not do without this role.
resource "google_service_account_iam_member" "deploy_mints_own_id_token" {
  service_account_id = google_service_account.deploy.name
  role               = "roles/iam.serviceAccountOpenIdTokenCreator"
  member             = "serviceAccount:${google_service_account.deploy.email}"
}
