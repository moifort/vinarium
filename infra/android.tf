# The Android app: registered with Firebase so it signs in. Its config file is written next to the
# Gradle module, as the iOS plist is next to the Xcode project, and stays out of git.
resource "google_firebase_android_app" "android" {
  provider     = google-beta
  project      = google_project.this.project_id
  display_name = "Vinarium Android"
  package_name = var.android_package_name
  sha1_hashes  = var.android_cert_sha1

  depends_on = [google_firebase_project.this]
}

data "google_firebase_android_app_config" "android" {
  provider = google-beta
  project  = google_project.this.project_id
  app_id   = google_firebase_android_app.android.app_id
}

resource "local_file" "google_services_json" {
  filename        = "${path.root}/../android/app/google-services.json"
  content_base64  = data.google_firebase_android_app_config.android.config_file_contents
  file_permission = "0644"
}

# The end-to-end build (build type e2e, application id <package>.e2e): its own Firebase app so the
# short production smoke test (< 3 min, creation -> deletion) signs in beside the owner's real app.
resource "google_firebase_android_app" "android_e2e" {
  provider     = google-beta
  project      = google_project.this.project_id
  display_name = "Vinarium Android E2E"
  package_name = "${var.android_package_name}.e2e"
  sha1_hashes  = var.android_cert_sha1

  depends_on = [google_firebase_project.this]
}

data "google_firebase_android_app_config" "android_e2e" {
  provider = google-beta
  project  = google_project.this.project_id
  app_id   = google_firebase_android_app.android_e2e.app_id
}

resource "local_file" "google_services_json_e2e" {
  filename        = "${path.root}/../android/app/src/e2e/google-services.json"
  content_base64  = data.google_firebase_android_app_config.android_e2e.config_file_contents
  file_permission = "0644"
}

# Sign in with Google: the Android app's only way in. The web OAuth client is the one Credential
# Manager asks an ID token for. Without it nothing is created: Identity Platform refuses a
# half-configured provider.
resource "google_identity_platform_default_supported_idp_config" "google" {
  # Whether there is a secret is not itself one, and count refuses a sensitive value.
  count = var.google_oauth_client_id != "" && nonsensitive(var.google_oauth_client_secret != "") ? 1 : 0

  provider      = google-beta
  project       = google_project.this.project_id
  enabled       = true
  idp_id        = "google.com"
  client_id     = var.google_oauth_client_id
  client_secret = var.google_oauth_client_secret

  depends_on = [google_identity_platform_config.this]
}
