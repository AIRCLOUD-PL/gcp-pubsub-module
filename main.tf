# GCP Pub/Sub topics and subscriptions
# Every topic and subscription is keyed by a stable logical name chosen by
# the caller, not by the GCP resource name - so reordering a map entry never
# forces a replace.

resource "google_pubsub_topic" "this" {
  for_each = var.topics

  name    = each.key
  project = var.project_id

  message_retention_duration = each.value.message_retention_duration
  kms_key_name               = each.value.kms_key_name
  labels                     = each.value.labels

  dynamic "message_storage_policy" {
    for_each = each.value.message_storage_policy != null ? [each.value.message_storage_policy] : []
    content {
      allowed_persistence_regions = message_storage_policy.value.allowed_persistence_regions
      enforce_in_transit          = message_storage_policy.value.enforce_in_transit
    }
  }

  dynamic "schema_settings" {
    for_each = each.value.schema_settings != null ? [each.value.schema_settings] : []
    content {
      schema   = schema_settings.value.schema
      encoding = schema_settings.value.encoding
    }
  }
}

resource "google_pubsub_subscription" "this" {
  for_each = var.subscriptions

  name    = each.key
  project = var.project_id
  topic   = google_pubsub_topic.this[each.value.topic_key].id

  ack_deadline_seconds         = each.value.ack_deadline_seconds
  message_retention_duration   = each.value.message_retention_duration
  retain_acked_messages        = each.value.retain_acked_messages
  enable_message_ordering      = each.value.enable_message_ordering
  enable_exactly_once_delivery = each.value.enable_exactly_once_delivery
  filter                       = each.value.filter
  labels                       = each.value.labels

  dynamic "expiration_policy" {
    for_each = each.value.expiration_ttl != null ? [each.value.expiration_ttl] : []
    content {
      ttl = expiration_policy.value
    }
  }

  dynamic "dead_letter_policy" {
    for_each = each.value.dead_letter_topic_key != null ? [each.value.dead_letter_topic_key] : []
    content {
      dead_letter_topic     = google_pubsub_topic.this[dead_letter_policy.value].id
      max_delivery_attempts = each.value.max_delivery_attempts
    }
  }

  dynamic "push_config" {
    for_each = each.value.push_endpoint != null ? [each.value] : []
    content {
      push_endpoint = push_config.value.push_endpoint

      dynamic "oidc_token" {
        for_each = push_config.value.push_oidc_service_account_email != null ? [push_config.value] : []
        content {
          service_account_email = oidc_token.value.push_oidc_service_account_email
          audience              = oidc_token.value.push_oidc_audience
        }
      }
    }
  }

  dynamic "retry_policy" {
    for_each = each.value.retry_policy != null ? [each.value.retry_policy] : []
    content {
      minimum_backoff = retry_policy.value.minimum_backoff
      maximum_backoff = retry_policy.value.maximum_backoff
    }
  }
}

# Dead-lettering subscriptions need the Pub/Sub service agent to have
# publish/subscribe rights on the dead-letter topic and the source
# subscription, per GCP's documented dead-letter setup. Granted narrowly,
# only for topics actually used as a DLQ by one of var.subscriptions.
data "google_project" "this" {
  project_id = var.project_id
}

locals {
  dead_letter_topic_keys = toset([
    for k, v in var.subscriptions : v.dead_letter_topic_key
    if v.dead_letter_topic_key != null
  ])
  pubsub_service_account = "service-${data.google_project.this.number}@gcp-sa-pubsub.iam.gserviceaccount.com"
}

resource "google_pubsub_topic_iam_member" "dead_letter_publisher" {
  for_each = local.dead_letter_topic_keys

  project = var.project_id
  topic   = google_pubsub_topic.this[each.value].name
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:${local.pubsub_service_account}"
}

resource "google_pubsub_subscription_iam_member" "dead_letter_subscriber" {
  for_each = { for k, v in var.subscriptions : k => v if v.dead_letter_topic_key != null }

  project      = var.project_id
  subscription = google_pubsub_subscription.this[each.key].name
  role         = "roles/pubsub.subscriber"
  member       = "serviceAccount:${local.pubsub_service_account}"
}
