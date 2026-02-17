


provider "google" {
  project = var.project_id
  region  = var.region
}

provider "google-beta" {
  project = var.project_id
  region  = var.region
}

# 1. Dataset for results
resource "google_bigquery_dataset" "analytics" {
  dataset_id                 = "bbc_news_analytics"
  location                   = var.region
  delete_contents_on_destroy = true
}

# 2. Connection to Vertex AI
resource "google_bigquery_connection" "vertex_conn" {
  connection_id = "vertex-ai-link"
  location      = var.region
  friendly_name = "Link to Vertex AI Model Garden"
  cloud_resource {}
}

# 3. IAM Permissions: Allow BQ to use Vertex AI
resource "google_project_iam_member" "bq_vertex_user" {
  project = var.project_id
  role    = "roles/aiplatform.user"
  member  = "serviceAccount:${google_bigquery_connection.vertex_conn.cloud_resource[0].service_account_id}"
}
