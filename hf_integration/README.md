# Hugging Face Integration with Vertex AI & BigQuery

This directory contains scripts to deploy Hugging Face models using Text Embeddings Inference (TEI) and consume them in BigQuery.

## 1. Deploy TEI to Vertex AI

Run the deployment script to provision a Vertex AI Endpoint running the TEI container.
**Note**: This requires GPU quota (e.g., L4 GPUs for `g2-standard-4`).

```bash
# Set environment variables
export PROJECT_ID=your-project-id
export REGION=us-central1

# Install requirements
pip install google-cloud-aiplatform

# Run Deployment
python hf_integration/deploy_tei.py
```

Take note of the **Endpoint ID** printed at the end.

## 2. Connect to BigQuery

Edit `hf_integration/bq_remote_model.sql` and replace `YOUR_PROJECT_ID` and `YOUR_ENDPOINT_ID` with your actual values.

Run the SQL to register the model:

```sql
-- In BigQuery Console
-- Run the CREATE MODEL statement from bq_remote_model.sql
```

## 3. Generate Embeddings

Use `ML.PREDICT` to generate embeddings.

```sql
SELECT *
FROM ML.PREDICT(
  MODEL `bbc_news_analytics.hf_tei_model`,
  (SELECT body as inputs FROM `bigquery-public-data.bbc_news.fulltext` LIMIT 10)
);
```
