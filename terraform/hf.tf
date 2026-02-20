
# =============================================================================
# HuggingFace TEI Embedding Stack (conditional on var.deploy_hf)
#
# Resources in this file are only created when deploy_hf = true.
# This deploys a custom HF model on Vertex AI and registers it in BigQuery ML.
# =============================================================================

# 5. Vertex AI Endpoint
resource "google_vertex_ai_endpoint" "hf_endpoint" {
  count = var.deploy_hf ? 1 : 0

  name         = "tei-embeddings-ep"
  display_name = var.hf_display_name
  location     = var.hf_region
  description  = "Hugging Face TEI embedding endpoint managed by Terraform"
}

# 6. Upload Model to Vertex AI Model Registry
#    (No native Terraform resource — use gcloud CLI via null_resource)
resource "null_resource" "upload_model" {
  count = var.deploy_hf ? 1 : 0

  triggers = {
    hf_model_id   = var.hf_model_id
    container_uri = var.hf_container_uri
    display_name  = var.hf_display_name
  }

  provisioner "local-exec" {
    command = "C:\\Users\\ai_rl\\AppData\\Local\\Programs\\Python\\Python312\\python.exe -c \"import subprocess; import json; display_name='${var.hf_display_name}'; project='${var.project_id}'; region='${var.hf_region}'; existing = subprocess.run(['gcloud', 'ai', 'models', 'list', '--project', project, '--region', region, '--filter', f'displayName={display_name}', '--format', 'json'], capture_output=True, text=True, shell=True); models = json.loads(existing.stdout or '[]'); \nif not models: print(f'Uploading {display_name}...'); subprocess.run(['gcloud', 'ai', 'models', 'upload', '--project', project, '--region', region, '--display-name', display_name, '--container-image-uri', '${var.hf_container_uri}', '--container-env-vars', 'MODEL_ID=${var.hf_model_id}', '--container-ports', '8080'], shell=True, check=True); \nelse: print(f'Model {display_name} already exists.')\""
  }

  depends_on = [google_vertex_ai_endpoint.hf_endpoint]
}

# 7. Deploy Model to Endpoint (GPU-backed)
#    (No native Terraform resource — use gcloud CLI via null_resource)
resource "null_resource" "deploy_model" {
  count = var.deploy_hf ? 1 : 0

  triggers = {
    endpoint_id  = google_vertex_ai_endpoint.hf_endpoint[0].name
    display_name = var.hf_display_name
    machine_type = var.hf_machine_type
    accelerator  = var.hf_accelerator_type
  }

  provisioner "local-exec" {
    command = "C:\\Users\\ai_rl\\AppData\\Local\\Programs\\Python\\Python312\\python.exe -c \"import subprocess; cmd=['gcloud', 'ai', 'endpoints', 'deploy-model', '${google_vertex_ai_endpoint.hf_endpoint[0].name}', '--project=${var.project_id}', '--region=${var.hf_region}', '--display-name=${var.hf_display_name}', '--model=${var.hf_display_name}', '--machine-type=${var.hf_machine_type}', '--accelerator=type=${var.hf_accelerator_type},count=${var.hf_accelerator_count}', '--min-replica-count=1', '--max-replica-count=1', '--traffic-split=0=100']; print('Running:', ' '.join(cmd)); subprocess.run(cmd, shell=True, check=True)\""
  }

  depends_on = [null_resource.upload_model]
}

# 8. Register BigQuery ML Remote Model pointing to the HF Endpoint
resource "google_bigquery_job" "create_hf_bqml_model" {
  count = var.deploy_hf ? 1 : 0

  job_id   = "tf_create_hf_model_${formatdate("YYYYMMDDhhmmss", timestamp())}"
  location = var.region

  query {
    query              = <<-SQL
      CREATE OR REPLACE MODEL `${google_bigquery_dataset.analytics.dataset_id}.hf_tei_model`
      REMOTE WITH CONNECTION `${var.project_id}.${var.region}.${google_bigquery_connection.vertex_conn.connection_id}`
      OPTIONS (
        ENDPOINT = 'https://${var.hf_region}-aiplatform.googleapis.com/v1/${google_vertex_ai_endpoint.hf_endpoint[0].name}'
      );
    SQL
    create_disposition = ""
    write_disposition  = ""
  }

  depends_on = [
    google_project_iam_member.bq_vertex_user,
    null_resource.deploy_model,
  ]

  lifecycle {
    ignore_changes = [job_id]
  }
}
