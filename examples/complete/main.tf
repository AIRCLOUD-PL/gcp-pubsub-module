terraform {
  required_version = ">= 1.5.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}

provider "google" {
  project = "example-project"
}

module "pubsub" {
  source = "../../"

  project_id = "example-project"

  topics = {
    "payment-events" = {
      message_retention_duration = "604800s"
      message_storage_policy = {
        allowed_persistence_regions = ["europe-west1", "europe-west4"]
        enforce_in_transit          = true
      }
    }
    "payment-events-dlq" = {}
  }

  subscriptions = {
    # Ordered pull subscription with exactly-once delivery, for a worker
    # that must process events for the same key in order.
    "payment-events-ordered-worker" = {
      topic_key                    = "payment-events"
      ack_deadline_seconds         = 60
      enable_message_ordering      = true
      enable_exactly_once_delivery = true
      filter                       = "attributes.event_type = \"payment.settled\""
      dead_letter_topic_key        = "payment-events-dlq"
      max_delivery_attempts        = 10

      retry_policy = {
        minimum_backoff = "10s"
        maximum_backoff = "600s"
      }
    }

    # Push subscription delivering to a Cloud Run service, authenticated
    # with an OIDC token minted for the given service account.
    "payment-events-push-notifier" = {
      topic_key                       = "payment-events"
      ack_deadline_seconds            = 30
      push_endpoint                   = "https://notifier.example.com/pubsub/push"
      push_oidc_service_account_email = "pubsub-push-invoker@example-project.iam.gserviceaccount.com"
      push_oidc_audience              = "https://notifier.example.com/pubsub/push"
    }

    "payment-events-dlq-sink" = {
      topic_key      = "payment-events-dlq"
      expiration_ttl = "" # never expire - this is the terminal queue
    }
  }
}
