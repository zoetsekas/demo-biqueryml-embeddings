
-- 4. Create Vector Index (Recommended for >100k rows)
CREATE VECTOR INDEX news_idx 
ON `bbc_news_analytics.news_embeddings`(text_embedding)
OPTIONS(index_type = 'IVF', distance_type = 'COSINE');
