import streamlit as st
import hydra
from omegaconf import DictConfig, OmegaConf
from google.cloud import bigquery
import os
import pandas as pd

# Load configuration using Hydra
# Since Hydra typically expects to run as the main script, we'll initialize it manually for Streamlit
try:
    hydra.initialize(version_base=None, config_path="../conf")
    cfg = hydra.compose(config_name="config")
except Exception:
    # Fallback if already initialized
    cfg = hydra.compose(config_name="config")


# Initialize BigQuery Client
@st.cache_resource
def get_bq_client():
    project_id = os.getenv("PROJECT_ID", cfg.project_id)
    region = os.getenv("REGION", cfg.region)
    return bigquery.Client(project=project_id, location=region)


client = get_bq_client()

# Sidebar Configuration
st.sidebar.header("Search Settings")
model_type = st.sidebar.selectbox(
    "Select Model", options=["gemini", "huggingface"], index=0
)
top_k = st.sidebar.slider(
    "Number of Results", min_value=1, max_value=20, value=cfg.search.top_k
)

# Get current model config
model_cfg = cfg.models[model_type]

st.title("BBC News Semantic Search")
st.write(
    f"Search for articles using natural language. Powered by **{model_type.capitalize()}** embeddings."
)

query_text = st.text_input("Enter your search query:", "Technological advances in AI")

if st.button("Search") or query_text:
    if not model_cfg.endpoint:
        st.error(
            f"The {model_type} model endpoint is not configured. Please deploy it first."
        )
    else:
        with st.spinner(f"Searching using {model_type}..."):
            try:
                # Using the ML.DISTANCE fallback query for compatibility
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
                    base.title,
                    base.category,
                    base.content,
                    ML.DISTANCE(base.text_embedding, (SELECT q_vec FROM query_vec), 'COSINE') as distance
                FROM `{cfg.dataset_id}.{model_cfg.table}` as base
                ORDER BY distance
                LIMIT {top_k}
                """

                query_job = client.query(search_sql)
                results = query_job.result()

                # Collect results
                data = []
                for row in results:
                    data.append(
                        {
                            "title": row.title,
                            "category": row.category,
                            "content": row.content,
                            "distance": row.distance,
                            "similarity": 1 - row.distance,
                        }
                    )

                if data:
                    for item in data:
                        with st.expander(
                            f"{item['title']} ({item['category']}) - Similarity: {item['similarity']:.4f}"
                        ):
                            st.write(item["content"][:500] + "...")
                            st.caption(f"Cosine Distance: {item['distance']:.4f}")
                else:
                    st.info(
                        "No results found. Have you generated embeddings for this modelyet?"
                    )

            except Exception as e:
                st.error(f"An error occurred: {e}")

# Footer
st.markdown("---")
st.caption(
    f"Project: {cfg.project_id} | Region: {cfg.region} | Model: {model_cfg.name} | Table: {model_cfg.table}"
)
