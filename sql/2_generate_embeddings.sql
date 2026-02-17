
-- 2. Generate Embeddings and Store them
CREATE OR REPLACE TABLE `bbc_news_analytics.news_embeddings` AS
SELECT 
    * EXCEPT(ml_generate_embedding_result, ml_generate_embedding_status),
    ml_generate_embedding_result as text_embedding
FROM ML.GENERATE_EMBEDDING(
    MODEL `bbc_news_analytics.gemma_embedding`,
    (
        SELECT body AS content, title, category, filename
        FROM `bigquery-public-data.bbc_news.fulltext`
        LIMIT 500 -- Adjust limit based on quota and needs
    ),
    STRUCT(TRUE AS flatten_json_output)
);
