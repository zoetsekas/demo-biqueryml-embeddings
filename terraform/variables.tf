
variable "project_id" {
  description = "The ID of the Google Cloud project"
  type        = string
}

variable "region" {
  description = "The region for BigQuery and Vertex AI resources"
  type        = string
  default     = "us-central1"
}


variable "hf_region" {
  description = "The region for HuggingFace Vertex AI resources (sometimes different for GPU availability)"
  type        = string
  default     = "us-east1"
}

# ---------- OOTB Embedding Model ----------

variable "embedding_model_endpoint" {
  description = "Vertex AI OOTB embedding model endpoint (e.g. text-embedding-004)"
  type        = string
  default     = "text-embedding-004"
}

# ---------- HuggingFace TEI Configuration ----------

variable "deploy_hf" {
  description = "Set to true to deploy the HuggingFace TEI embedding stack"
  type        = bool
  default     = false
}

variable "hf_model_id" {
  description = "Hugging Face model ID to deploy (e.g. sentence-transformers/all-MiniLM-L6-v2)"
  type        = string
  default     = "sentence-transformers/all-MiniLM-L6-v2"
}

variable "hf_container_uri" {
  description = "TEI serving container image URI"
  type        = string
  default     = "us-docker.pkg.dev/deeplearning-platform-release/gcr.io/huggingface-text-embeddings-inference-cu122.1-6.ubuntu2204:latest"
}

variable "hf_display_name" {
  description = "Display name for the Vertex AI endpoint and model"
  type        = string
  default     = "tei-embeddings"
}

variable "hf_machine_type" {
  description = "Machine type for the serving endpoint"
  type        = string
  default     = "g2-standard-4"
}

variable "hf_accelerator_type" {
  description = "GPU accelerator type (e.g. nvidia-l4, nvidia-tesla-t4)"
  type        = string
  default     = "nvidia-l4"
}

variable "hf_accelerator_count" {
  description = "Number of GPUs to attach"
  type        = number
  default     = 1
}
