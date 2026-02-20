PROJECT_ID ?= $(shell gcloud config get-value project)
REGION ?= us-central1
VERTEX_REGION ?= us-central1
VERTEX_ENDPOINT_ID_HF ?= $(shell terraform -chdir=terraform output -raw hf_endpoint_id 2>nul)
TAG ?= latest
IMAGE_NAME ?= biqueryml-embeddings

HF_REGION ?= us-central1
HF_MODEL_ID ?= sentence-transformers/all-MiniLM-L6-v2
HF_CONTAINER_URI ?= us-docker.pkg.dev/deeplearning-platform-release/gcr.io/huggingface-text-embeddings-inference-cu122.1-6.ubuntu2204:latest
HF_DISPLAY_NAME ?= tei-embeddings
HF_MACHINE_TYPE ?= g2-standard-4
HF_ACCELERATOR_TYPE ?= nvidia-l4
HF_ACCELERATOR_COUNT ?= 1

# Determine the current directory and gcloud config path
ifeq ($(OS),Windows_NT)
    CURRENT_DIR := $(subst \,/,$(CURDIR))
    GCLOUD_CONFIG_DIR ?= $(subst \,/,$(APPDATA))/gcloud
    ADC_FILE ?= $(subst \,/,$(APPDATA))/gcloud/application_default_credentials.json
else
    CURRENT_DIR := $(CURDIR)
    GCLOUD_CONFIG_DIR ?= $(HOME)/.config/gcloud
    ADC_FILE ?= $(HOME)/.config/gcloud/application_default_credentials.json
endif

.PHONY: tf-init tf-plan tf-apply tf-apply-all tf-destroy \
        docker-build docker-run docker-run-hf \
        hf-deploy hf-destroy \
        deploy-all destroy-all compose-up compose-down

# =============================================================================
# Terraform - Infrastructure (Base + optional HuggingFace via deploy_hf flag)
# =============================================================================

tf-init:
	terraform -chdir=terraform init

tf-plan:
	terraform -chdir=terraform plan \
		-var="project_id=$(PROJECT_ID)" \
		-var="region=$(REGION)"

tf-plan-all:
	terraform -chdir=terraform plan \
		-var="project_id=$(PROJECT_ID)" \
		-var="region=$(REGION)" \
		-var="deploy_hf=true"

tf-apply:
	terraform -chdir=terraform apply \
		-var="project_id=$(PROJECT_ID)" \
		-var="region=$(REGION)" \
		-auto-approve

tf-apply-all:
	terraform -chdir=terraform apply \
		-var="project_id=$(PROJECT_ID)" \
		-var="region=$(REGION)" \
		-var="hf_region=$(HF_REGION)" \
		-var="hf_model_id=$(HF_MODEL_ID)" \
		-var="hf_container_uri=$(HF_CONTAINER_URI)" \
		-var="hf_display_name=$(HF_DISPLAY_NAME)" \
		-var="hf_machine_type=$(HF_MACHINE_TYPE)" \
		-var="hf_accelerator_type=$(HF_ACCELERATOR_TYPE)" \
		-var="hf_accelerator_count=$(HF_ACCELERATOR_COUNT)" \
		-var="deploy_hf=true" \
		-auto-approve

tf-destroy:
	terraform -chdir=terraform destroy \
		-var="project_id=$(PROJECT_ID)" \
		-var="region=$(REGION)" \
		-var="hf_region=$(HF_REGION)" \
		-var="hf_model_id=$(HF_MODEL_ID)" \
		-var="hf_container_uri=$(HF_CONTAINER_URI)" \
		-var="hf_display_name=$(HF_DISPLAY_NAME)" \
		-var="hf_machine_type=$(HF_MACHINE_TYPE)" \
		-var="hf_accelerator_type=$(HF_ACCELERATOR_TYPE)" \
		-var="hf_accelerator_count=$(HF_ACCELERATOR_COUNT)" \
		-var="deploy_hf=true" \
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
		-e GOOGLE_APPLICATION_CREDENTIALS=/root/.config/gcloud/application_default_credentials.json \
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
		-e GOOGLE_APPLICATION_CREDENTIALS=/root/.config/gcloud/application_default_credentials.json \
		$(if $(VERTEX_ENDPOINT_ID_HF),-e VERTEX_ENDPOINT_ID=$(VERTEX_ENDPOINT_ID_HF)) \
		$(IMAGE_NAME) model_type=huggingface $(ARGS)

# =============================================================================
# HuggingFace Model Deployment (via Docker + Python SDK) — legacy alternative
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

# Deploy everything: base infra + HF model (Terraform)
deploy-all: tf-apply-all

# Destroy everything (Terraform)
destroy-all: tf-destroy

# =============================================================================
# Web Interface (Docker Compose)
# =============================================================================

compose-up:
	docker-compose up --build

compose-down:
	docker-compose down
