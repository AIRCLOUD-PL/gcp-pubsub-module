<p align="center">
  <a href="https://aircloud.com.pl"><img src=".github/assets/banner.png" alt="AIRCLOUD: DevOps, cloud and AI engineering" width="100%"></a>
</p>

# gcp-pubsub-module

**Google Cloud Pub/Sub Terraform module — topics and subscriptions, parameterised, google 8.x, CI-validated.**

[![CI](https://github.com/AIRCLOUD-PL/gcp-pubsub-module/actions/workflows/ci.yml/badge.svg)](https://github.com/AIRCLOUD-PL/gcp-pubsub-module/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/AIRCLOUD-PL/gcp-pubsub-module?sort=semver)](https://github.com/AIRCLOUD-PL/gcp-pubsub-module/releases)

This Terraform module creates Google Cloud Pub/Sub topics and subscriptions — pull or push, with ordering, filtering, dead-lettering and retry policies, keyed by logical name so callers can add or remove entries without forcing unrelated resources to be replaced.

## Features

- **Topics and Subscriptions as Maps**: Both `topics` and `subscriptions` are `map(object(...))` keyed by a logical name, not a list — add or remove one without reordering the rest
- **Pull and Push**: A subscription is push-based the moment `push_endpoint` is set; otherwise it's a plain pull subscription
- **Dead-Lettering**: Set `dead_letter_topic_key` to a key in `topics` and the module wires up the dead-letter policy *and* grants the Pub/Sub service agent the `roles/pubsub.publisher` / `roles/pubsub.subscriber` bindings that dead-lettering actually requires — a step that's easy to forget by hand
- **Message Ordering & Exactly-Once Delivery**: Both are plain booleans on the subscription
- **Retry Policy**: Optional `minimum_backoff` / `maximum_backoff` per subscription
- **Message Storage Policy & Schema Settings**: Optional per-topic, for data-residency and schema-validated topics
- **Referential Integrity, Enforced at Plan Time**: `subscriptions[*].topic_key` and `subscriptions[*].dead_letter_topic_key` are checked against `topics` with a `check` block, so a typo'd key fails at `terraform plan`, not at `apply` against a real API

## Usage

Pin the module to a release tag:

```hcl
module "pubsub" {
  source = "git::https://github.com/AIRCLOUD-PL/gcp-pubsub-module.git?ref=v1.0.0"

  project_id = "my-gcp-project"

  topics = {
    "orders-created" = {}
  }

  subscriptions = {
    "orders-created-worker" = {
      topic_key             = "orders-created"
      dead_letter_topic_key = "orders-created-dlq"
    }
    "orders-created-dlq" = {
      topic_key = "orders-created-dlq"
    }
  }
}
```

All inputs and outputs are listed in the generated reference below ([Inputs](#inputs), [Outputs](#outputs)). Worked examples live in [`examples/`](examples/):

- [Basic](./examples/basic/) — one topic, a worker subscription and a dead-letter topic
- [Complete](./examples/complete/) — ordered pull subscription with exactly-once delivery and a filter, a push subscription with OIDC auth, data-residency message storage policy, retry policy, and a never-expiring DLQ sink

## Security Features

- **Least-Privilege Dead-Letter IAM**: The Pub/Sub service agent is granted publish/subscribe rights only on topics and subscriptions actually used as a DLQ by a `var.subscriptions` entry — not catalog-wide
- **Data Residency**: `message_storage_policy.allowed_persistence_regions` lets a topic be pinned to specific regions, with `enforce_in_transit` for in-flight enforcement
- **Filter Scoping**: Subscription-level `filter` reduces exposure of a subscriber to messages it has no business processing
- **No Plaintext Secrets**: Push subscriptions authenticate via OIDC tokens (`push_oidc_service_account_email`), not static shared secrets

This module does not configure BigQuery, Cloud Storage or Bigtable subscription sinks — only pull and push (HTTP/OIDC) delivery. Add those as a follow-up if a consumer needs them.

## Contributing

See the [catalog-wide contribution guide](https://github.com/AIRCLOUD-PL/.github/blob/main/.github/CONTRIBUTING.md) — this repo inherits it automatically and doesn't need its own copy.

## License

MIT — see [LICENSE](LICENSE).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.5.0 |
| <a name="requirement_google"></a> [google](#requirement\_google) | ~> 8.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_google"></a> [google](#provider\_google) | 8.12.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [google_pubsub_subscription.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/pubsub_subscription) | resource |
| [google_pubsub_subscription_iam_member.dead_letter_subscriber](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/pubsub_subscription_iam_member) | resource |
| [google_pubsub_topic.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/pubsub_topic) | resource |
| [google_pubsub_topic_iam_member.dead_letter_publisher](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/pubsub_topic_iam_member) | resource |
| [google_project.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/project) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | ID of the GCP project where the topics and subscriptions will be created | `string` | n/a | yes |
| <a name="input_subscriptions"></a> [subscriptions](#input\_subscriptions) | Map of Pub/Sub subscriptions to create, keyed by logical subscription name | <pre>map(object({<br/>    topic_key = string<br/><br/>    ack_deadline_seconds         = optional(number, 10)<br/>    message_retention_duration   = optional(string, "604800s")<br/>    retain_acked_messages        = optional(bool, false)<br/>    enable_message_ordering      = optional(bool, false)<br/>    enable_exactly_once_delivery = optional(bool, false)<br/>    filter                       = optional(string, null)<br/>    labels                       = optional(map(string), {})<br/><br/>    # null = GCP default (~31 days of inactivity); "" = never expire; any other<br/>    # value = an explicit duration string, e.g. "2678400s".<br/>    expiration_ttl = optional(string, null)<br/><br/>    # Key into var.topics identifying the dead-letter topic. Leave null to<br/>    # disable dead-lettering for this subscription.<br/>    dead_letter_topic_key = optional(string, null)<br/>    max_delivery_attempts = optional(number, 5)<br/><br/>    # Leave null for a pull subscription. Set to create a push subscription.<br/>    push_endpoint                   = optional(string, null)<br/>    push_oidc_service_account_email = optional(string, null)<br/>    push_oidc_audience              = optional(string, null)<br/><br/>    retry_policy = optional(object({<br/>      minimum_backoff = optional(string, "10s")<br/>      maximum_backoff = optional(string, "600s")<br/>    }), null)<br/>  }))</pre> | `{}` | no |
| <a name="input_topics"></a> [topics](#input\_topics) | Map of Pub/Sub topics to create, keyed by logical topic name | <pre>map(object({<br/>    message_retention_duration = optional(string, null)<br/>    kms_key_name               = optional(string, null)<br/>    labels                     = optional(map(string), {})<br/><br/>    message_storage_policy = optional(object({<br/>      allowed_persistence_regions = list(string)<br/>      enforce_in_transit          = optional(bool, false)<br/>    }), null)<br/><br/>    schema_settings = optional(object({<br/>      schema   = string<br/>      encoding = optional(string, "ENCODING_UNSPECIFIED")<br/>    }), null)<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_subscription_ids"></a> [subscription\_ids](#output\_subscription\_ids) | Map of subscription logical names to their full Pub/Sub resource IDs |
| <a name="output_subscription_names"></a> [subscription\_names](#output\_subscription\_names) | Map of subscription logical names to their short Pub/Sub subscription names |
| <a name="output_topic_ids"></a> [topic\_ids](#output\_topic\_ids) | Map of topic logical names to their full Pub/Sub resource IDs (projects/{project}/topics/{name}) |
| <a name="output_topic_names"></a> [topic\_names](#output\_topic\_names) | Map of topic logical names to their short Pub/Sub topic names |
<!-- END_TF_DOCS -->

---

## Part of the AIRCLOUD Terraform module catalog

Browse all modules with usage snippets in the [module catalog](https://aircloud-pl.github.io/) or on [github.com/AIRCLOUD-PL](https://github.com/AIRCLOUD-PL). Built and maintained by [AIRCLOUD](https://aircloud.com.pl): DevOps, cloud and AI engineering. Need a hand with GCP landing zones or platform engineering? See [aircloud.com.pl/consulting](https://aircloud.com.pl/consulting).
