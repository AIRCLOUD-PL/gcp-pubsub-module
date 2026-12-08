variable "project_id" {
  description = "ID of the GCP project where the topics and subscriptions will be created"
  type        = string
}

variable "topics" {
  description = "Map of Pub/Sub topics to create, keyed by logical topic name"
  type = map(object({
    message_retention_duration = optional(string, null)
    kms_key_name               = optional(string, null)
    labels                     = optional(map(string), {})

    message_storage_policy = optional(object({
      allowed_persistence_regions = list(string)
      enforce_in_transit          = optional(bool, false)
    }), null)

    schema_settings = optional(object({
      schema   = string
      encoding = optional(string, "ENCODING_UNSPECIFIED")
    }), null)
  }))
  default = {}

  validation {
    condition = alltrue([
      for k, v in var.topics : contains(["ENCODING_UNSPECIFIED", "JSON", "BINARY"], try(v.schema_settings.encoding, "ENCODING_UNSPECIFIED"))
    ])
    error_message = "schema_settings.encoding must be one of ENCODING_UNSPECIFIED, JSON, BINARY."
  }
}

variable "subscriptions" {
  description = "Map of Pub/Sub subscriptions to create, keyed by logical subscription name"
  type = map(object({
    topic_key = string

    ack_deadline_seconds         = optional(number, 10)
    message_retention_duration   = optional(string, "604800s")
    retain_acked_messages        = optional(bool, false)
    enable_message_ordering      = optional(bool, false)
    enable_exactly_once_delivery = optional(bool, false)
    filter                       = optional(string, null)
    labels                       = optional(map(string), {})

    # null = GCP default (~31 days of inactivity); "" = never expire; any other
    # value = an explicit duration string, e.g. "2678400s".
    expiration_ttl = optional(string, null)

    # Key into var.topics identifying the dead-letter topic. Leave null to
    # disable dead-lettering for this subscription.
    dead_letter_topic_key = optional(string, null)
    max_delivery_attempts = optional(number, 5)

    # Leave null for a pull subscription. Set to create a push subscription.
    push_endpoint                   = optional(string, null)
    push_oidc_service_account_email = optional(string, null)
    push_oidc_audience              = optional(string, null)

    retry_policy = optional(object({
      minimum_backoff = optional(string, "10s")
      maximum_backoff = optional(string, "600s")
    }), null)
  }))
  default = {}

  validation {
    condition = alltrue([
      for k, v in var.subscriptions : v.ack_deadline_seconds >= 10 && v.ack_deadline_seconds <= 600
    ])
    error_message = "ack_deadline_seconds must be between 10 and 600 seconds."
  }

  validation {
    condition = alltrue([
      for k, v in var.subscriptions : v.max_delivery_attempts >= 5 && v.max_delivery_attempts <= 100
    ])
    error_message = "max_delivery_attempts must be between 5 and 100."
  }
}

# Cross-map referential integrity (subscriptions.topic_key and
# subscriptions.dead_letter_topic_key must point at a key that exists in
# var.topics) can't be expressed in a `validation` block without referencing
# another variable, so it's enforced here instead.
check "subscription_topic_keys_exist" {
  assert {
    condition = alltrue([
      for k, v in var.subscriptions : contains(keys(var.topics), v.topic_key)
    ])
    error_message = "Every subscriptions[*].topic_key must match a key in var.topics."
  }

  assert {
    condition = alltrue([
      for k, v in var.subscriptions : v.dead_letter_topic_key == null || contains(keys(var.topics), v.dead_letter_topic_key)
    ])
    error_message = "Every subscriptions[*].dead_letter_topic_key must match a key in var.topics, or be null."
  }
}
