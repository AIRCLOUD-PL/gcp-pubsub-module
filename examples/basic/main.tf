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
    "orders-created" = {
      message_retention_duration = "86400s"
    }
    "orders-created-dlq" = {
      message_retention_duration = "604800s"
    }
  }

  subscriptions = {
    "orders-created-worker" = {
      topic_key             = "orders-created"
      ack_deadline_seconds  = 30
      dead_letter_topic_key = "orders-created-dlq"
      max_delivery_attempts = 5
    }

    "orders-created-dlq-sink" = {
      topic_key = "orders-created-dlq"
    }
  }
}
