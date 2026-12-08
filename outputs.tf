output "topic_ids" {
  description = "Map of topic logical names to their full Pub/Sub resource IDs (projects/{project}/topics/{name})"
  value       = { for k, v in google_pubsub_topic.this : k => v.id }
}

output "topic_names" {
  description = "Map of topic logical names to their short Pub/Sub topic names"
  value       = { for k, v in google_pubsub_topic.this : k => v.name }
}

output "subscription_ids" {
  description = "Map of subscription logical names to their full Pub/Sub resource IDs"
  value       = { for k, v in google_pubsub_subscription.this : k => v.id }
}

output "subscription_names" {
  description = "Map of subscription logical names to their short Pub/Sub subscription names"
  value       = { for k, v in google_pubsub_subscription.this : k => v.name }
}
