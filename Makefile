PROJECT_ID ?= $(shell gcloud config get-value project)
REGION ?= us-central1
VERTEX_REGION ?= us-central1
TAG ?= latest
IMAGE_NAME ?= biqueryml-embeddings

# HuggingFace Model Configuration
HF_MODEL_ID ?= sentence-transformers/all-MiniLM-L6-v2
HF_CONTAINER_URI ?= us-docker.pkg.dev/deeplearning-platform-release/gcr.io/huggingface-text-embeddings-inference-cu122.1-6.ubuntu2204:latest
HF_DISPLAY_NAME ?= tei-embeddings
HF_MACHINE_TYPE ?= n1-standard-4
HF_ACCELERATOR_TYPE ?= NVIDIA_TESLA_T4
HF_ACCELERATOR_COUNT ?= 1

# Determine the current directory and gcloud config path
ifeq ($(OS),Windows_NT)
    CURRENT_DIR := $(subst \,/,$(CURDIR))
    GCLOUD_CONFIG_DIR ?= $(subst \,/,$(APPDATA))/gcloud
else
    CURRENT_DIR := $(CURDIR)
    GCLOUD_CONFIG_DIR ?= $(HOME)/.config/gcloud
endif

.PHONY: tf-init tf-plan tf-apply tf-destroy \
        docker-build docker-run docker-run-hf \
        hf-deploy hf-destroy \
        deploy-all destroy-all compose-up compose-down

# =============================================================================
# Terraform - Base Infrastructure (BigQuery Dataset, Connection, IAM)
# =============================================================================

tf-init:
	terraform -chdir=terraform init

tf-plan:
	terraform -chdir=terraform plan \
		-var="project_id=$(PROJECT_ID)" \
		-var="region=$(REGION)"

tf-apply:
	terraform -chdir=terraform apply \
		-var="project_id=$(PROJECT_ID)" \
		-var="region=$(REGION)" \
		-auto-approve

tf-destroy:
	terraform -chdir=terraform destroy \
		-var="project_id=$(PROJECT_ID)" \
		-var="region=$(REGION)" \
		-auto-approve

# =============================================================================
# Docker Build
# =============================================================================

docker-build:
	docker build -t $(IMAGE_NAME) -f docker/.Dockerfile .

# =============================================================================
# Pipeline - Standard (Gemini)
# =============================================================================

# Run the embedding pipeline with Gemini (default)
# Usage: make docker-run ARGS="search.top_k=10"
docker-run:
	docker run --rm \
		-v "$(GCLOUD_CONFIG_DIR):/root/.config/gcloud" \
		-v "$(CURRENT_DIR):/app" \
		-e PROJECT_ID=$(PROJECT_ID) \
		-e REGION=$(REGION) \
		$(if $(VERTEX_ENDPOINT_ID),-e VERTEX_ENDPOINT_ID=$(VERTEX_ENDPOINT_ID)) \
		$(IMAGE_NAME) $(ARGS)

# =============================================================================
# Pipeline - HuggingFace
# =============================================================================

# Run the embedding pipeline with HuggingFace model
docker-run-hf:
	docker run --rm \
		-v "$(GCLOUD_CONFIG_DIR):/root/.config/gcloud" \
		-v "$(CURRENT_DIR):/app" \
		-e PROJECT_ID=$(PROJECT_ID) \
		-e REGION=$(REGION) \
		$(if $(VERTEX_ENDPOINT_ID),-e VERTEX_ENDPOINT_ID=$(VERTEX_ENDPOINT_ID)) \
		$(IMAGE_NAME) model_type=huggingface $(ARGS)

# =============================================================================
# HuggingFace Model Deployment (via Docker + Python SDK)
# =============================================================================

# Deploy HF model: creates endpoint, uploads model, deploys to endpoint
hf-deploy:
	docker run --rm \
		-v "$(GCLOUD_CONFIG_DIR):/root/.config/gcloud" \
		-v "$(CURRENT_DIR):/app" \
		-e PROJECT_ID=$(PROJECT_ID) \
		--entrypoint python \
		$(IMAGE_NAME) scripts/manage_deployment.py \
			--operation deploy-all \
			--project_id $(PROJECT_ID) \
			--region $(VERTEX_REGION) \
			--hf_model_id "$(HF_MODEL_ID)" \
			--container_uri "$(HF_CONTAINER_URI)" \
			--display_name "$(HF_DISPLAY_NAME)" \
			--machine_type $(HF_MACHINE_TYPE) \
			--accelerator_type $(HF_ACCELERATOR_TYPE) \
			--accelerator_count $(HF_ACCELERATOR_COUNT)

# Destroy HF model: undeploys, deletes model and endpoint
hf-destroy:
	docker run --rm \
		-v "$(GCLOUD_CONFIG_DIR):/root/.config/gcloud" \
		-v "$(CURRENT_DIR):/app" \
		-e PROJECT_ID=$(PROJECT_ID) \
		--entrypoint python \
		$(IMAGE_NAME) scripts/manage_deployment.py \
			--operation destroy-all \
			--project_id $(PROJECT_ID) \
			--region $(VERTEX_REGION) \
			--display_name "$(HF_DISPLAY_NAME)"

# =============================================================================
# Full Lifecycle
# =============================================================================

# Deploy everything: base infra + HF model
deploy-all: tf-apply hf-deploy

# Destroy everything: HF model + base infra
destroy-all: hf-destroy tf-destroy

# =============================================================================
# Web Interface (Docker Compose)
# =============================================================================

compose-up:
	docker-compose up --build

compose-down:
	docker-compose down
