# terraform-aws-appflow — SCOPE

Composite module for Amazon AppFlow: secure, managed SaaS-to-AWS (and
AWS-to-SaaS) data integration flows, plus the connector profiles that
authenticate them. This is an **aggregation-flavored composite** (this
module suite's "Composite (multi-resource) modules" pattern) — it has two independent `for_each`
collections rather than one keystone `this` resource plus children, because
`aws_appflow_connector_profile` and `aws_appflow_flow` are peers, not a
parent/child pair (a flow may reference zero, one, or many connector profiles
by name, including profiles managed entirely outside this module call).

- **Module type:** Composite (aggregation-flavored — two `for_each`
  collections, no single keystone)
- **Primary resources:** `aws_appflow_connector_profile.this`,
  `aws_appflow_flow.this`

## In-scope resources

- `aws_appflow_connector_profile` — a named, reusable set of SaaS/AWS
  connector credentials + properties (e.g. a Salesforce connected-app OAuth
  grant, a Redshift username/password + JDBC endpoint).
- `aws_appflow_flow` — a named data-movement pipeline: one source connector
  configuration, one-or-more destination connector configurations, a list of
  field-transformation tasks, and a trigger (on-demand / scheduled / event).

These are the **only two `aws_*` resources** that exist for the AppFlow
service in `hashicorp/aws` v6.54.0 (confirmed via the terraform-registry MCP
`search_providers` tool against the live provider — no other `aws_appflow_*`
resource type exists).

## Out-of-scope resources (consumed by reference)

- **Destination/source data stores** — the actual `aws_s3_bucket`,
  `aws_redshift_cluster`, etc. that a flow reads from or writes to. This
  module references them only by `bucket_name` / `object` / ARN; it never
  creates them. Wire from `terraform-aws-s3-bucket` (`name`), `terraform-aws-redshift`
  (not yet authored in this library — supplied as an opaque
  `intermediate_bucket_name`/`database_url` string/ARN per the AppFlow
  provider schema).
- **IAM roles** — `metadata_catalog_config.glue_data_catalog.role_arn` is
  consumed by ARN only. This module never creates IAM roles or policies. Wire
  from `terraform-aws-iam-role` (`arn`).
- **KMS keys** — `kms_arn` on both resources is consumed by ARN only. Wire
  from `terraform-aws-kms` (`arn`).
- **Glue Data Catalog databases** — `metadata_catalog_config.glue_data_catalog
  .database_name` is a plain string reference to an existing Glue database
  (no `terraform-aws-glue` output wired yet in this library at time of authoring).
- **SaaS-side OAuth applications** — the Salesforce connected app, Slack app,
  Zendesk OAuth client, etc. that issue `client_id`/`client_secret`/
  `access_token`/`refresh_token` values. These are configured entirely outside
  AWS and outside Terraform — see "AWS Prerequisites" below.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `connector_profiles[*].kms_arn` | `string` (KMS key ARN) | `terraform-aws-kms` (`arn`) |
| `connector_profiles[*].properties.redshift.bucket_name` | `string` | `terraform-aws-s3-bucket` (`name`) |
| `connector_profiles[*].properties.redshift.role_arn` | `string` (IAM role ARN) | `terraform-aws-iam-role` (`arn`) |
| `flows[*].kms_arn` | `string` (KMS key ARN) | `terraform-aws-kms` (`arn`) |
| `flows[*].source_flow_config.source_connector_properties.s3.bucket_name` | `string` | `terraform-aws-s3-bucket` (`name`) |
| `flows[*].destination_flow_config_list[*].destination_connector_properties.s3.bucket_name` | `string` | `terraform-aws-s3-bucket` (`name`) |
| `flows[*].destination_flow_config_list[*].destination_connector_properties.redshift.intermediate_bucket_name` | `string` | `terraform-aws-s3-bucket` (`name`) |
| `flows[*].metadata_catalog_config.glue_data_catalog.role_arn` | `string` (IAM role ARN) | `terraform-aws-iam-role` (`arn`) |
| `flows[*].source_flow_config.connector_profile_name` / `destination_flow_config_list[*].connector_profile_name` | `string` | This module's own `connector_profiles` map, or an out-of-band profile name |

## Required IAM permissions

| Action | Required for | Notes |
|---|---|---|
| `appflow:CreateConnectorProfile`, `appflow:DescribeConnectorProfiles`, `appflow:UpdateConnectorProfile`, `appflow:DeleteConnectorProfile` | Connector profile lifecycle | Scope `Resource` to `arn:aws:appflow:<region>:<account>:connectorprofile/*` or a name-prefixed pattern |
| `appflow:CreateFlow`, `appflow:DescribeFlow`, `appflow:DescribeFlowExecutionRecords`, `appflow:UpdateFlow`, `appflow:DeleteFlow` | Flow lifecycle | Scope `Resource` to `arn:aws:appflow:<region>:<account>:flow/*` |
| `appflow:UseConnectorProfile` | Attaching a connector profile to a flow | Some AppFlow actions are only enforced via the connector-profile resource policy, not classic IAM — see AWS Prerequisites |
| `appflow:TagResource`, `appflow:UntagResource`, `appflow:ListTagsForResource` | Applying `tags` to `aws_appflow_flow` | Connector profiles are NOT taggable (no such action exists for that resource type) |
| `kms:DescribeKey`, `kms:GenerateDataKey`, `kms:Decrypt` | CMK-encrypted profiles/flows (`kms_arn`) | Only when a customer-managed key is supplied; the KMS key policy must also grant the AppFlow service principal (`appflow.amazonaws.com`) |
| `s3:GetObject`, `s3:ListBucket` | S3 as a flow source | Granted via the destination/source bucket policy to `appflow.amazonaws.com`, not to the Terraform identity — see AWS Prerequisites |
| `s3:PutObject`, `s3:AbortMultipartUpload`, `s3:ListMultipartUploadParts`, `s3:ListBucketMultipartUploads`, `s3:GetBucketAcl`, `s3:PutObjectAcl` | S3 as a flow destination | Same as above — bucket policy grant to the AppFlow service principal, not an IAM policy on the Terraform identity |
| `iam:PassRole` | `metadata_catalog_config.glue_data_catalog.role_arn`, Redshift `role_arn`/`data_api_role_arn` | The Terraform identity applying this module must hold `iam:PassRole` scoped to the EXACT role ARN(s) supplied — never `"*"` |
| `secretsmanager:GetSecretValue` | Salesforce `client_credentials_arn` | Only if the connector profile references a Secrets Manager secret instead of embedding `client_id`/`client_secret` directly |

No `appflow` service-linked role is auto-created by these two resources.

## AWS Prerequisites

- **SaaS-side OAuth app registration is OUTSIDE Terraform.** Before a
  Salesforce, Slack, ServiceNow, or Zendesk connector profile can
  authenticate, an administrator must register an OAuth app / connected app /
  API client in that external system and obtain the resulting
  `client_id`/`client_secret` (or `username`/`password` for ServiceNow) —
  AWS/Terraform has no ability to perform this registration. The AppFlow
  console's "Connect" flow performs an interactive OAuth handshake
  (`auth_code`/`redirect_uri`) that this module cannot automate; in practice
  most Casey's callers will complete the OAuth handshake once via the console or
  CLI to obtain a long-lived `refresh_token`/`access_token`, then supply that
  token to this module for ongoing Terraform-managed reuse.
- **S3 bucket policies for AppFlow are NOT managed by this module.** Both the
  source and destination S3 buckets must have a bucket policy granting the
  `appflow.amazonaws.com` service principal `s3:GetObject`/`s3:ListBucket`
  (source) or `s3:PutObject`/`s3:AbortMultipartUpload`/etc. (destination) —
  see the live provider's own example usage, which models this via
  `aws_s3_bucket_policy` + `aws_iam_policy_document`, not via any AppFlow
  resource argument. Wire this policy from `terraform-aws-s3-bucket`'s policy
  input, not from this module.
- **NPI / change-review posture.** AppFlow can move data containing NPI
  between systems (e.g. Salesforce → S3, ServiceNow → Redshift). Per Casey's
  GLBA/FCA posture, treat every entry in `var.flows` as sensitive
  configuration deserving the same change-review rigor as a database schema
  change — a flow definition determines what regulated data leaves or enters
  which system, on what schedule.
- **Region constraints.** AppFlow is a regional service with no `us-east-1`
  global-resource requirement (unlike CloudFront/WAFv2/ACM). No special
  provider aliasing is needed.
- **Quotas.** Default AppFlow quotas include 100 flows per account/Region and
  100 connector profiles per account/Region (soft limits) — call out any
  large-scale integration program likely to approach these before requesting
  an increase.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `connector_profiles` | Map of profile key → `{ id, arn, credentials_arn, name, connector_type }` | Modules/root config wiring `connector_profile_name` into `flows` |
| `connector_profile_arns` | Map of profile key → `arn` | IAM policy `Resource` blocks scoping `appflow:UseConnectorProfile` |
| `flows` | Map of flow key → `{ id, arn, name, flow_status, tags_all }` | Monitoring/governance tooling reading `flow_status` |
| `flow_arns` | Map of flow key → `arn` | IAM policy `Resource` blocks scoping `appflow:*` actions; EventBridge rules matching AppFlow flow-status-change events |
| `tags_all` | Map of flow key → merged tags (flows only) | Governance/audit tooling |

> Neither resource exposes a short numeric `id` distinct from its ARN/name —
> `id` for both resources is confirmed (via `terraform providers schema
> -json`) to be `Optional+Computed`, equal to the caller-supplied `name` in
> practice, since `name` is the resource's Required identity attribute and
> AppFlow has no separate internal ID. Use `name` (the map key) as the
> practical identifier for cross-referencing; `arn` remains the primary
> cross-resource reference type per house style.

## Provider gotchas

- **`aws_appflow_connector_profile` has NO `tags`/`tags_all` argument at all**
  (confirmed via `terraform providers schema -json` — no `tags` key in the
  resource's attribute schema). This is a documented exception to the
  "tags is universal" rule, parallel to the ASG `dynamic "tag"` exception:
  here there is no tag mechanism whatsoever to hook into, so
  `var.tags` is applied only to `aws_appflow_flow.this`.
- **`flow_status` is COMPUTED ONLY — not a settable argument.** Initial design
  for this module considered defaulting new flows to
  `flow_status = "SUSPENDED"` pending review as a secure-by-default control.
  This was verified against the live schema (`terraform providers schema
  -json`) and found to be **not possible**: `flow_status` has
  `computed = true` with no `optional`/`required` marker, i.e. AWS manages it
  entirely (a flow activates according to its trigger type once created —
  `OnDemand` flows sit idle until manually started via `StartFlow`,
  `Scheduled`/`Event` flows begin running on their configured schedule
  immediately). This module cannot force a "review gate" at the schema level;
  the recommended Casey's process mitigation is to **create new flows with
  `trigger_config.trigger_type = "OnDemand"` initially**, review the flow's
  configuration and a manual test run, then promote to `"Scheduled"`/`"Event"`
  in a follow-up change once approved — a process control, not a Terraform one.
- **Neither resource has a `timeouts {}` block.** Confirmed via the live JSON
  schema — no `timeouts` key under either resource's `block_types`. This
  module therefore has no `timeouts` variable, unlike most composites in this
  library.
- **`var.connector_profiles` is marked `sensitive = true`** because every
  connector type this module supports (Salesforce, Slack, ServiceNow,
  Zendesk, Redshift) carries OAuth tokens, client secrets, or passwords in its
  credentials block, and Terraform cannot mark a single `object()` attribute
  sensitive — only the whole variable. A side effect: **a sensitive value
  cannot be used as a `for_each` argument** ("the sensitive value could be
  exposed as a resource instance key"). This module works around that by
  iterating `nonsensitive(toset(keys(var.connector_profiles)))` (profile
  NAMES only — never sensitive) and re-reading the real, still-sensitive
  object via `var.connector_profiles[each.key]` inside the resource body, so
  every credential value stays marked sensitive in plan/state output; only
  the map keys (profile names) are exposed as resource instance keys.
- **`connector_type` casing is significant and inconsistent with the nested
  block attribute names.** The `connector_type` string argument uses
  AWS's own mixed-case enum (e.g. `"Servicenow"`, `"Salesforce"`,
  `"Slack"`), while the corresponding nested credentials/properties block
  name uses snake_case (`service_now`, `salesforce`, `slack`). Getting this
  wrong produces a `plan`-time value that looks valid but renders no
  credentials block — this module's `validation` blocks catch the
  `connector_type` enum but cannot detect a mismatched nested-object key
  (e.g. supplying `credentials.salesforce` while `connector_type =
  "Servicenow"`); a fourth `validation` block on `connector_profiles` cross-
  checks that the credentials/properties object matching the declared
  `connector_type` is non-null.
- **`bucket_prefix` is REQUIRED on the SOURCE s3 block, contrary to registry
  doc prose.** The registry markdown for `aws_appflow_flow`'s
  `source_connector_properties.s3.bucket_prefix` says "(Optional)", but the
  live v6.54.0 JSON schema marks it `required = true`. This module's
  `source_connector_properties.s3` type therefore requires `bucket_prefix`,
  matching the schema over the doc prose (the same "trust the JSON schema,
  not just the markdown" discipline used in `terraform-aws-kinesis-firehose`).
  The DESTINATION s3 block's `bucket_prefix`, by contrast, is genuinely
  optional per the schema.
- **`destination_flow_config` is a repeatable block (`min_items = 1`, no
  max) on the live schema** — confirmed via `terraform providers schema
  -json` — so `var.flows[*].destination_flow_config_list` is modeled as a
  `list(object(...))`, not a single object, even though most real-world flows
  populate exactly one destination.
- **`task` is a `set` block on the live resource**, not a `list`. This module
  models `var.flows[*].task` as `list(object(...))` for caller ergonomics
  (ordering in the list has no operational meaning to AppFlow, which
  processes all tasks together); Terraform's `dynamic "task"` renders a
  `list(object(...))` correctly against a `set`-nesting block.
- **Genuinely polymorphic connector schemas — an explicit subset is modeled,
  not `any`.** See "Design decisions" below.

## Secure-by-default decisions

| Posture | Default | Opt-out |
|---|---|---|
| Connector profile / flow encryption | `kms_arn = null` (AppFlow-managed key) on both resources | Supply a customer-managed CMK ARN (wire from `terraform-aws-kms`) — Casey's recommends a CMK for any profile/flow touching NPI |
| Connection mode | `connection_mode = "Public"` (AWS's own default and the only mode most SaaS connectors support) | Set `"Private"` where the connector supports AWS PrivateLink, to avoid the public internet path entirely |
| Credential exposure in plan/state | `var.connector_profiles` marked `sensitive = true` in full (OAuth tokens/secrets/passwords never appear in plan output) | Not overridable — this is a hard floor, not a toggle |
| Destination write-failure handling | `error_handling_config` is exposed (not defaulted to a specific bucket) on Salesforce/Redshift/Zendesk/generic destinations | Caller must supply `error_handling_config.bucket_name` to capture failed records; this module does not silently drop failures, but neither does it force a specific error bucket (AWS itself has no default error bucket) |
| Flow activation state | AWS default (no settable "review gate") | See "Provider gotchas" — use `trigger_type = "OnDemand"` as a process-level review gate; not a schema-level control (confirmed `flow_status` is not settable) |
| Salesforce/Zendesk destination write operation | `write_operation_type = "INSERT"` (AWS's own default, append-only) | Set `"UPSERT"`/`"UPDATE"`/`"DELETE"` explicitly — `"UPSERT"` additionally requires `id_field_names` |

## Design decisions

- **Two peer `for_each` collections, no keystone.** A connector profile is
  reusable across many flows and is not owned by any single flow, so modeling
  it as a child of an `aws_appflow_flow` keystone would be wrong. This module
  follows this module suite's aggregation-module allowance: no `this`-as-keystone
  resource; both resource types are named `this` because each is the sole
  resource of its kind in the module, and both are addressed via `for_each`.
- **Why an explicit subset instead of `any`.** AppFlow's
  `connector_profile_credentials` / `connector_profile_properties` support 18
  and 13 connector-specific shapes respectively (confirmed via the live
  schema), and `source_connector_properties` / `destination_connector_
  properties` support 15 and 12 respectively — none sharing one universal
  shape. This module suite's non-negotiable is "no `any`, no loose `map` for
  structured data" with `any` reserved as a documented last resort. This
  module chose to model explicitly:
  - **Connector profiles:** Salesforce, Slack, ServiceNow, Zendesk, Redshift
    — the connector types most likely to appear in Casey's initial AppFlow use
    cases (CRM/ITSM/collaboration SaaS plus the in-VPC Redshift warehouse).
  - **Flow source/destination:** S3 and Salesforce fully typed on both sides;
    Redshift as a destination only (AWS does not support Redshift as an
    AppFlow source); Zendesk on both sides; plus AWS's OWN "Generic Source
    Properties" ({ object }) and "Generic Destination Properties" ({ object,
    error_handling_config }) shared shapes wired in for the remaining
    object-only connector types (Amplitude, Datadog, Dynatrace, Google
    Analytics, Infor Nexus, Marketo, ServiceNow, Singular, Slack, Trend
    Micro, Veeva as sources; EventBridge, Honeycode, Marketo as
    destinations) — these are real AWS-documented shared types, not an `any`
    escape hatch.
  - **Deliberately NOT modeled** (would require a schema extension and
    matching `main.tf` `dynamic` blocks): SAPOData, CustomConnector,
    CustomerProfiles, Snowflake, Upsolver as flow destinations; Veeva's
    document-extract-specific source fields (`document_type`,
    `include_all_versions`, `include_renditions`, `include_source_files` —
    only the shared `object` field is modeled); any connector profile type
    outside the 5 listed above.
  - **No `any` field was added as a placeholder/escape hatch**, even though
    initial design guidance suggested one "as a last resort." Rationale:
    Terraform `dynamic` blocks require a statically-known block name (e.g.
    `dynamic "salesforce"`), so an `any`-typed "generic connector" field
    could never actually be rendered onto the resource without hardcoding a
    matching block name in `main.tf` anyway — at which point it is no longer
    generic. Adding an unrenderable `any` field would be dead schema weight
    that misleads callers into thinking unsupported connector types work.
    Extending this module (new object shape + new `dynamic` block) is the
    correct path, and is documented here as the explicit gap.
- **Connector profile ↔ flow wiring is by NAME, not ARN.** The AppFlow API
  itself takes `connector_profile_name` (a string), not an ARN, on both
  `source_flow_config` and `destination_flow_config`. Callers typically pass
  a key from this same module's `var.connector_profiles` map (which becomes
  the profile's `name`), but the module does not enforce referential
  integrity between `var.flows[*].source_flow_config.connector_profile_name`
  and the keys of `var.connector_profiles` — a profile may legitimately be
  managed by a separate module call or created out-of-band.
