# BigQuery ML Embeddings with Gemma

This project demonstrates how to build a scalable text embedding pipeline using BigQuery ML and the Gemma model hosted on Vertex AI Model Garden.

## Background

Traditional machine learning workflows often require moving data out of the data warehouse for processing. This project uses BigQuery ML's **Remote Models** to keep data within BigQuery while leveraging powerful external models like **Gemma**.

### Key Components

- **BigQuery ML**: Orchestrates the machine learning workflow using standard SQL.
- **Vertex AI Model Garden**: Hosts the Gemma 2 embedding model (`embedding-gemma-v1`).
- **Use Case**: Semantic search on the BBC News dataset.

## System Architecture

The following diagram shows the high-level architecture and how the local components interact with Google Cloud services:

```mermaid
graph TD
    subgraph Local_Environment ["Local Environment (Docker)"]
        A[Streamlit Web App]
        B[Python Scripts]
        C[Terraform]
        D[Makefile]
    end

    subgraph GCP_Project ["Google Cloud Project"]
        subgraph BigQuery_Layer ["BigQuery Layer"]
            E[(BBC News Source)]
            F[Remote Model Definition]
            G[(Embeddings Table)]
        end

        subgraph Vertex_AI_Layer ["Vertex AI Layer"]
            H[Gemini model-garden]
            I[Custom HF Endpoint - TEI]
        end

        J[Cloud IAM]
        K[BigQuery Connection]
    end

    D -- "Orchestrates" --> B
    C -- "Provisions" --> GCP_Project
    A -- "Search Queries" --> BigQuery_Layer
    B -- "ETL / Inference" --> BigQuery_Layer
    F -- "Uses" --> K
    K -- "Authenticates" --> Vertex_AI_Layer
    K -- "Managed by" --> J
    F -- "SQL Call" --> Vertex_AI_Layer
```

## Architecture & Workflow

### Standard Workflow (Gemini)

The following sequence diagram illustrates the interaction for serverless models:

```mermaid
sequenceDiagram
    participant User
    participant BQ as BigQuery
    participant Vertex as Vertex AI (Gemma)

    User->>BQ: 1. Deploy Infrastructure (Terraform)
    BQ-->>User: Dataset & Connection Ready

    User->>BQ: 2. Register Remote Model (SQL)
    BQ->>Vertex: Establish Connection

    User->>BQ: 3. Generate Embeddings (SQL)
    loop For each batch of text
        BQ->>Vertex: Send Text Content
        Vertex-->>BQ: Return Embeddings
    end
    BQ->>BQ: Store Embeddings in Table

    User->>BQ: 4. Vector Search (SQL)
    BQ->>BQ: Calculate Cosine Distance
    BQ-->>User: Return Top-K Similar Articles
```

### Custom Workflow (Hugging Face)

For custom models, an extra deployment step is required to host the model on Vertex AI:

```mermaid
sequenceDiagram
    participant User
    participant BQ as BigQuery
    participant Vertex as Vertex AI (Custom)
    participant HF as Hugging Face Hub

    User->>Vertex: 1. Deploy TEI Container (Python via Docker)
    Vertex->>HF: Download Model Weights
    Vertex-->>User: Endpoint Ready (URL provided)

    User->>BQ: 2. Register Remote Model (SQL)
    BQ->>Vertex: Link to Custom Endpoint

    User->>BQ: 3. Generate Embeddings (SQL)
    BQ->>Vertex: POST /predict (TEI API)
    Vertex-->>BQ: Return JSON Embeddings
    BQ->>BQ: Store in Separate Table
```

## Cloud Resources

The solution leverages the following Google Cloud services to create a Zero-ETL embedding pipeline:

- **BigQuery**: Acts as the central data engine. It stores the source BBC News dataset, the generated embeddings, and executes the vector similarity logic.
- **BigQuery ML (BQML)**: Enables "Remote Models," allowing SQL queries to trigger inference on Vertex AI without moving data across services.
- **BigQuery Connection API**: Provides the secure bridge (Cloud Resource Connection) that allows BigQuery to authenticate and communicate with Vertex AI.
- **Vertex AI Model Garden**: Provides pre-trained, serverless model endpoints (like `text-embedding-004`) for high-performance embedding generation.
- **Vertex AI Model Registry & Endpoints**: Used for the custom Hugging Face integration.
    - **Containerization**: We use the Hugging Face **Text Embeddings Inference (TEI)** container, which is optimized for high-throughput embedding generation.
        - **Image URI**: `us-docker.pkg.dev/deeplearning-platform-release/gcr.io/huggingface-text-embeddings-inference-cu122.1-6.ubuntu2204`
    - **Deployment**: The `scripts/manage_deployment.py` script handles the full lifecycle: creating the endpoint, uploading the model to the Model Registry, and deploying it. All Python commands run inside Docker.
    - **Provisioning**: Vertex AI provisions a dedicated endpoint (e.g., `n1-standard-4` with an `NVIDIA_TESLA_T4` GPU) where the TEI container is instantiated. Upon startup, the container automatically downloads the model weights from the Hugging Face Hub and serves them via an API compatible with BigQuery ML.
- **Cloud IAM**: Manages fine-grained permissions, specifically granting the BigQuery service account the `roles/aiplatform.user` role to interact with Vertex AI.

## User Guide

### Prerequisites

To run this project, you need a Google Cloud Project and the Google Cloud CLI (`gcloud`) installed.

#### 1. Google Cloud Project Setup
- Create a new project in the [Google Cloud Console](https://console.cloud.google.com/).
- Ensure **Billing** is enabled for your project.
- Enable the following APIs:
  - BigQuery API
  - Vertex AI API
  - BigQuery Connection API
  - Cloud Resource Manager API

#### 2. Install Google Cloud CLI (`gcloud`)
- Follow the official [installation guide](https://cloud.google.com/sdk/docs/install) for your operating system.
- Once installed, initialize the CLI:
  ```bash
  gcloud init
  ```
- Set your project ID:
  ```bash
  gcloud config set project YOUR_PROJECT_ID
  ```

#### 3. Other Tools
- **Terraform**: [Installation Guide](https://developer.hashicorp.com/terraform/downloads)
- **Docker**: [Installation Guide](https://docs.docker.com/get-docker/)
- **Make**: Standard on Linux/macOS. For Windows, use [Chocolatey](https://community.chocolatey.org/packages/make) or [Mingw-w64](https://www.mingw-w64.org/).

### Setup

1.  **Clone the Repository**:
    ```bash
    git clone https://github.com/zoetsekas/demo-biqueryml-embeddings.git
    cd demo-biqueryml-embeddings
    ```

2.  **Authenticate**:
    Generate Application Default Credentials (ADC) so Terraform and Python can authenticate:
    ```bash
    gcloud auth application-default login
    ```

3.  **Build the Docker Image**:
    ```bash
    make docker-build
    ```

### Usage

This project includes a `Makefile` to simplify all commands. All Python scripts run inside Docker containers.

#### Quick Start (Gemini Only)

The simplest workflow uses the serverless Gemini model, which requires no custom deployment:

```bash
make tf-init           # Initialize Terraform (first time only)
make tf-apply          # Deploy BigQuery dataset, connection, IAM, and OOTB embedding model
make docker-build      # Build the Docker image
make docker-run        # Run the embedding pipeline with Gemini
```

> **Note**: `make tf-apply` registers a BigQuery ML remote model pointing to `text-embedding-004` by default.
> To use a different OOTB model, override the Terraform variable:
> ```bash
> make tf-apply TF_ARGS='-var="embedding_model_endpoint=text-embedding-005"'
> ```


#### Deep Dive: Hugging Face TEI & Hardware Provisioning

To use custom models from Hugging Face, the project provisions a dedicated serving stack on Vertex AI.

##### 1. Loading Custom Models
By default, the project uses `sentence-transformers/all-MiniLM-L6-v2`. You can load **any** compatible embedding model from the [Hugging Face Hub](https://huggingface.co/models?pipeline_tag=feature-extraction) by overriding the `hf_model_id` variable.

```bash
make tf-apply-all TF_ARGS='-var="hf_model_id=BAAI/bge-small-en-v1.5"'
```

##### 2. Optimised Container (TEI)
Serving is handled by the Hugging Face **Text Embeddings Inference (TEI)** container.
- **Image**: `huggingface-text-embeddings-inference-cu122.1-6.ubuntu2204`
- **Why?**: TEI is written in Rust and uses Continuous Batching and Flash Attention to provide sub-millisecond per-batch latency, significantly outperforming standard Python-based transformers for production BigQuery ML workloads.

##### 3. Hardware Requirements & Provisioning
Modern embedding models require GPU acceleration for peak efficiency. The project is pre-configured to use **NVIDIA L4** GPUs (the G2 machine family) in `us-central1`.

- **Machine Type**: `g2-standard-4` (4 vCPUs, 16GB RAM)
- **Accelerator**: `nvidia-l4` (24GB VRAM)
- **Provisioning**: Hardware is automatically provisioned via **Terraform** during the `make tf-apply-all` step. 

> [!IMPORTANT]
> **GPU Quota**: Ensure your GCP project has `L4` GPU quota in your selected region. L4 GPUs are newer and more widely available in `us-central1` compared to legacy T4/P4 types.

```bash
# Provision G2/L4 hardware and deploy the model
make tf-apply-all
```

#### Makefile Reference

| Command                  | Description                                                                     |
| ------------------------ | ------------------------------------------------------------------------------- |
| **Infrastructure**       |                                                                                 |
| `make tf-init`           | Initialize Terraform (first time only)                                          |
| `make tf-plan`           | Preview base infrastructure changes                                             |
| `make tf-plan-all`       | Preview base + HuggingFace infrastructure changes                               |
| `make tf-apply`          | Deploy base infrastructure (BigQuery dataset, connection, IAM, embedding model) |
| `make tf-apply-all`      | Deploy base + HuggingFace stack (Vertex AI endpoint, model, BQML)               |
| `make tf-destroy`        | Destroy all infrastructure (base + HF if deployed)                              |
| **Docker**               |                                                                                 |
| `make docker-build`      | Build the Docker image                                                          |
| **Pipeline**             |                                                                                 |
| `make docker-run`        | Run embedding pipeline with Gemini (default)                                    |
| `make docker-run-hf`     | Run embedding pipeline with HuggingFace model                                   |
| **Legacy HF Deployment** |                                                                                 |
| `make hf-deploy`         | Deploy HF model via Python SDK (alternative to Terraform)                       |
| `make hf-destroy`        | Destroy HF model via Python SDK                                                 |
| **Full Lifecycle**       |                                                                                 |
| `make deploy-all`        | Deploy everything via Terraform (`tf-apply-all`)                                |
| `make destroy-all`       | Destroy everything via Terraform (`tf-destroy`)                                 |
| **Web Interface**        |                                                                                 |
| `make compose-up`        | Start Streamlit web interface                                                   |
| `make compose-down`      | Stop Streamlit web interface                                                    |

#### Customizing Pipeline Parameters

Pass additional arguments to the pipeline via `ARGS`:

```bash
# Customize search parameters
make docker-run ARGS="search.top_k=10 search.limit=1000"

# Run HF pipeline with custom parameters
make docker-run-hf ARGS="search.top_k=10"
```

#### Customizing HF Deployment

Override default HF deployment settings via Terraform variables:

```bash
# Deploy with a different model
make tf-apply-all TF_ARGS='-var="hf_model_id=BAAI/bge-small-en-v1.5"'

# Deploy with a different machine type
make tf-apply-all TF_ARGS='-var="hf_machine_type=g2-standard-4" -var="hf_accelerator_type=NVIDIA_L4"'
```

#### Cleanup

To destroy all resources (Vertex AI endpoints/models and BigQuery infrastructure):

```bash
make destroy-all       # Equivalent to: make tf-destroy
```

### Multi-Model Support

This project supports comparing different embedding models to evaluate search relevancy and performance:

#### 1. Gemini (Gecko) - `text-embedding-004`
- **Provider**: Google (Serverless via Vertex AI)
- **Dimensions**: 768
- **Best For**: High accuracy, large-scale production use, and zero-maintenance infrastructure.
- **Workflow**: Direct BigQuery ML integration without custom containers.

#### 2. Hugging Face - `all-MiniLM-L6-v2`
- **Provider**: [Hugging Face](https://huggingface.co/sentence-transformers/all-MiniLM-L6-v2) (Deployed via TEI on Vertex AI)
- **Dimensions**: 384
- **Max Sequence Length**: 256 tokens (can be extended to 512, but 256 is recommended for best performance).
- **Size**: ~80 MB (very compact).
- **Characteristics**:
    - **Efficiency**: Part of the `sentence-transformers` family, optimized for speed and low latency.
    - **Performance**: Despite its small size, it provides high-quality embeddings suitable for semantic search and clustering.
    - **Deployment**: Hosted using the Hugging Face **Text Embeddings Inference (TEI)** container on Vertex AI, which enables sub-millisecond per-batch latency on GPU.

The Streamlit interface allows you to toggle between these models to compare search relevancy in real-time.

### Web Search Interface

A Streamlit-based web interface is provided for interactive semantic search.

![Search Interface](image/search_interface.png)

To run the web interface using Docker Compose:
```bash
make compose-up
```
Access the app at [http://localhost:8501](http://localhost:8501).

### Manual Execution

If you prefer to run commands manually or inspect the SQL:

-   **Infrastructure**: Configurations are in `terraform/`.
-   **SQL Scripts**: Located in `sql/`. You can run these in the BigQuery console.
    -   `1_register_model.sql`: Creates the remote model.
    -   `2_generate_embeddings.sql`: Generates embeddings.
    -   `3_vector_search.sql`: Performs similarity search.
    -   `4_create_index.sql`: Creates a vector index (for larger datasets).
-   **Python Scripts**:
    -   `scripts/main.py`: Orchestrates the SQL execution for the embedding pipeline.
    -   `scripts/manage_deployment.py`: Manages Vertex AI model lifecycle (create endpoint, upload, deploy, undeploy, delete).

## Project Structure

```
.
├── Makefile                # Command shortcuts for all workflows
├── README.md               # Documentation
├── pyproject.toml          # Python project metadata
├── conf/
│   └── config.yaml         # Pipeline and model configuration
├── docker/
│   ├── .Dockerfile         # CLI pipeline container (Python 3.11)
│   ├── web.Dockerfile      # Streamlit app container
│   └── requirements.txt    # Python dependencies
├── docker-compose.yml      # Orchestration for web interface
├── image/
│   └── search_interface.png
├── scripts/
│   ├── main.py             # Embedding pipeline orchestration
│   └── manage_deployment.py # Vertex AI deployment management
├── sql/                    # SQL queries for BQML
│   ├── 1_register_model.sql
│   ├── 2_generate_embeddings.sql
│   ├── 3_vector_search.sql
│   └── 4_create_index.sql
├── terraform/              # Infrastructure as Code
│   ├── main.tf             # BigQuery dataset, connection, IAM, OOTB embedding model
│   ├── hf.tf              # HuggingFace TEI stack (conditional on deploy_hf)
│   ├── outputs.tf          # Base + conditional HF outputs
│   └── variables.tf        # Base + HF variables with deploy_hf flag
└── web/
    ├── app.py              # Streamlit application
    └── requirements.txt    # Web app dependencies
```
