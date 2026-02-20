import time
import hydra
from omegaconf import DictConfig, OmegaConf
from google.cloud import bigquery
from google.api_core.exceptions import GoogleAPICallError


def run_query(client, sql, description):
    print(f"--- {description} ---")
    try:
        query_job = client.query(sql)
        result = query_job.result()
        print(f"Success: {description}\n")
        return result
    except Exception as e:
        print(f"Error during {description}: {e}")
        raise


def setup_embedding_pipeline(client, cfg: DictConfig, model_cfg: DictConfig):
    # 1. Register the Remote Model
    register_model_sql = f"""
    CREATE OR REPLACE MODEL `{cfg.dataset_id}.{model_cfg.name}`
    REMOTE WITH CONNECTION `{cfg.connection_id}`
    OPTIONS (
        ENDPOINT = '{model_cfg.endpoint}'
    );
    """
    run_query(
        client, register_model_sql, f"Registering Embedding Model: {model_cfg.name}"
    )

    # 2. Generate Embeddings and Store them
    generate_embeddings_sql = f"""
    CREATE OR REPLACE TABLE `{cfg.dataset_id}.{model_cfg.table}` AS
    SELECT 
        * EXCEPT(ml_generate_embedding_result, ml_generate_embedding_status),
        ml_generate_embedding_result as text_embedding
    FROM ML.GENERATE_EMBEDDING(
        MODEL `{cfg.dataset_id}.{model_cfg.name}`,
        (
            SELECT body AS content, title, category, filename
            FROM `{cfg.tables.source}`
            LIMIT {cfg.search.limit}
        ),
        STRUCT(TRUE AS flatten_json_output)
    );
    """
    run_query(
        client,
        generate_embeddings_sql,
        f"Generating and Saving Embeddings to {model_cfg.table}",
    )


def perform_vector_search(client, cfg: DictConfig, model_cfg: DictConfig, query_text):
    # 3. Vector Search Implementation
    search_sql = f"""
    WITH query_vec AS (
        SELECT ml_generate_embedding_result as q_vec, content as q_text
        FROM ML.GENERATE_EMBEDDING(
            MODEL `{cfg.dataset_id}.{model_cfg.name}`,
            (SELECT '{query_text}' as content),
            STRUCT(TRUE AS flatten_json_output)
        )
    )
    SELECT 
        (SELECT q_text FROM query_vec) as query_text,
        base.title,
        base.category,
        ML.DISTANCE(base.text_embedding, (SELECT q_vec FROM query_vec), 'COSINE') as distance
    FROM `{cfg.dataset_id}.{model_cfg.table}` as base
    ORDER BY distance
    LIMIT {cfg.search.top_k}
    """
    results = run_query(
        client, search_sql, f"Searching for: '{query_text}' using {model_cfg.name}"
    )

    print(f"Results for '{query_text}' ({model_cfg.name}):")
    for row in results:
        print(f" - [{row.category}] {row.title} (Distance: {row.distance:.4f})")


@hydra.main(version_base=None, config_path="../conf", config_name="config")
def main(cfg: DictConfig):
    print(OmegaConf.to_yaml(cfg))

    # Initialize Client
    client = bigquery.Client(project=cfg.project_id, location=cfg.region)

    # Get active model config
    model_cfg = cfg.models[cfg.model_type]

    if not model_cfg.endpoint:
        print(
            f"Error: No endpoint defined for model type '{cfg.model_type}'. Please deploy the model first."
        )
        return

    # Run the setup once
    setup_embedding_pipeline(client, cfg, model_cfg)

    # Example Searches
    perform_vector_search(
        client,
        cfg,
        model_cfg,
        "Technological advances in mobile computing and smartphones",
    )
    perform_vector_search(
        client,
        cfg,
        model_cfg,
        "International political tensions and diplomatic relations",
    )


if __name__ == "__main__":
    main()
