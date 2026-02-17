
-- Replace placeholders with actual values from deploy_tei.py output
-- ENDPOINT_ID: The numeric ID of the Vertex AI Endpoint
-- PROJECT_ID: Your Google Cloud Project ID
-- GEN_REGION: Your region (e.g., us-central1)

-- 1. Create the Remote Model
CREATE OR REPLACE MODEL `bbc_news_analytics.hf_tei_model`
REMOTE WITH CONNECTION `us-central1.vertex-ai-link`
OPTIONS (
    ENDPOINT = 'https://us-central1-aiplatform.googleapis.com/v1/projects/YOUR_PROJECT_ID/locations/us-central1/endpoints/YOUR_ENDPOINT_ID'
);

-- 2. Generate Embeddings (Using ML.PREDICT)
-- TEI expects input format: {"inputs": "text"}
-- BQML ML.PREDICT sends the row as JSON. 
-- We need to structure the input to match TEI's expectation if using raw ML.PREDICT, 
-- or use the BQML Text Embedding logic if the endpoint is compatible.
-- 
-- HOWEVER, for custom containers, generic ML.PREDICT is the standard way.
-- TEI input: { "inputs": "string" }
-- BQML sends: { "inputs": "value_of_column_inputs" } if we select 'inputs' column.

SELECT *
FROM ML.PREDICT(
  MODEL `bbc_news_analytics.hf_tei_model`,
  (
    SELECT "This is a test sentence" AS inputs
  )
);
