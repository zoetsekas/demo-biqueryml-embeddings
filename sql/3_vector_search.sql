
-- 3. Vector Search Implementation
SELECT 
    query.query_text,
    base.title,
    base.category,
    distance
FROM ML.VECTOR_SEARCH(
    TABLE `bbc_news_analytics.news_embeddings`,
    'text_embedding',
    (
        SELECT ml_generate_embedding_result as query_embedding, content as query_text
        FROM ML.GENERATE_EMBEDDING(
            MODEL `bbc_news_analytics.gemma_embedding`,
            (SELECT 'Technological advances in mobile computing and smartphones' as content),
            STRUCT(TRUE AS flatten_json_output)
        )
    ),
    top_k => 5,
    options => '{"fraction_lists_to_search": 0.5}'
);
