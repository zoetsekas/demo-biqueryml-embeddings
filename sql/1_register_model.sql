
-- 1. Register the Remote Model
CREATE OR REPLACE MODEL `bbc_news_analytics.gemma_embedding`
REMOTE WITH CONNECTION `us-central1.vertex-ai-link`
OPTIONS (
    ENDPOINT = 'publishers/google/models/embedding-gemma-v1'
);
