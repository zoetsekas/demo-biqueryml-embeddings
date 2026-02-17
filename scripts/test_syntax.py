from google.cloud import bigquery
import sys

project_id = "trading-477516"
client = bigquery.Client(project=project_id, location="US")


def test_query(q):
    print(f"Testing query: {q}")
    try:
        results = client.query(q).result()
        print("SUCCESS")
        return True
    except Exception as e:
        print(f"FAILED: {e}")
        return False


# Test 1: ML.VECTOR_SEARCH
q1 = """
SELECT * FROM ML.VECTOR_SEARCH(
    TABLE bbc_news_analytics.news_embeddings,
    'text_embedding',
    (SELECT ARRAY_FILL(0.0, 768) as query_embedding),
    top_k => 1
)
"""

# Test 2: VECTOR_SEARCH (without ML. prefix)
q2 = """
SELECT * FROM VECTOR_SEARCH(
    TABLE bbc_news_analytics.news_embeddings,
    'text_embedding',
    (SELECT ARRAY_FILL(0.0, 768) as query_embedding),
    top_k => 1
)
"""

# Test 3: ML.VECTOR_SEARCH with different array length (matching gecko default 768)
q3 = """
SELECT * FROM ML.VECTOR_SEARCH(
  TABLE bbc_news_analytics.news_embeddings,
  'text_embedding',
  (SELECT ml_generate_embedding_result as query_embedding FROM ML.GENERATE_EMBEDDING(MODEL `bbc_news_analytics.gemini_embedding`, (SELECT 'test' as content), STRUCT(TRUE AS flatten_json_output))),
  top_k => 1
)
"""

test_query(q1)
test_query(q2)
test_query(q3)
