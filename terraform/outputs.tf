
output "connection_id" {
  value = google_bigquery_connection.vertex_conn.name
}

output "service_account_id" {
  value = google_bigquery_connection.vertex_conn.cloud_resource[0].service_account_id
}
