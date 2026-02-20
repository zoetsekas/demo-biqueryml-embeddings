
# ---------- Base Outputs ----------

output "connection_id" {
  value = google_bigquery_connection.vertex_conn.name
}

output "service_account_id" {
  value = google_bigquery_connection.vertex_conn.cloud_resource[0].service_account_id
}

output "embedding_model_id" {
  description = "Fully qualified BigQuery ML model ID (OOTB)"
  value       = "${google_bigquery_dataset.analytics.dataset_id}.gemini_embedding"
}

# ---------- HuggingFace Outputs (conditional) ----------

output "hf_endpoint_id" {
  description = "The Vertex AI endpoint resource name (HF)"
  value       = var.deploy_hf ? google_vertex_ai_endpoint.hf_endpoint[0].name : null
}

output "hf_endpoint_url" {
  description = "Full Vertex AI endpoint URL for BigQuery ML (HF)"
  value       = var.deploy_hf ? "https://${var.region}-aiplatform.googleapis.com/v1/${google_vertex_ai_endpoint.hf_endpoint[0].name}" : null
}

output "hf_bq_model_id" {
  description = "Fully qualified BigQuery ML model ID (HF)"
  value       = var.deploy_hf ? "${google_bigquery_dataset.analytics.dataset_id}.hf_tei_model" : null
}
