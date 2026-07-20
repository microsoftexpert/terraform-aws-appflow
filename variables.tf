###############################################################################
# Connector profiles (aws_appflow_connector_profile) -- map(object), for_each
#
# MODELING NOTE (see SCOPE.md "Provider gotchas" / "Design decisions"): the live
# aws_appflow_connector_profile schema (provider v6.54.0, confirmed via
# `terraform providers schema -json`, not just doc prose) supports 22
# connector_type values, each with its own connector_profile_credentials AND
# connector_profile_properties nested block shape -- genuinely polymorphic and
# not modelable as a single closed object() without either (a) an `any` escape
# hatch or (b) picking an explicit subset to model deeply. This module takes
# option (b): it deeply types the 5 connector types most relevant to our
# initial SaaS-integration use cases -- Salesforce, Slack, ServiceNow, Zendesk,
# and Redshift -- and deliberately does NOT expose `any`. Callers needing
# Amplitude, Datadog, Dynatrace, Google Analytics, Honeycode, Infor Nexus,
# Marketo, SAPOData, Singular, Snowflake, Trend Micro, Veeva, EventBridge,
# LookoutMetrics, Upsolver, CustomerProfiles, S3, or CustomConnector connector
# profiles must extend this module's `credentials` / `properties` object
# schemas and the matching `dynamic` blocks in main.tf -- see SCOPE.md "Design
# decisions" for why `any` was rejected in favor of a documented gap.
###############################################################################

variable "connector_profiles" {
 description = <<EOT
Map of AppFlow connector profiles (aws_appflow_connector_profile), keyed by a
caller-supplied stable name (becomes the profile's `name`, which is also its
FORCE-NEW identity -- AppFlow has no RenameConnectorProfile operation).

 - connector_type: (Required) One of: "Salesforce", "Slack", "Servicenow",
 "Zendesk", "Redshift" (the 5 connector types this module
 models explicitly -- see the file-header note above).
 - connector_label: (Optional) Required only when connector_type would be
 "CustomConnector" -- not modeled by this module (see
 above); left here only for schema completeness and is
 always null in practice for the 5 supported types.
 - connection_mode: (Optional) "Public" (default) or "Private". "Private"
 routes data over AWS PrivateLink instead of the public
 internet -- prefer "Private" for PII-bearing flows
 where the SaaS connector supports it.
 - kms_arn: (Optional) ARN of a customer-managed KMS key (CMK) used
 to encrypt the profile's stored credentials. Null
 (default) uses the AppFlow-managed key. Wire from
 terraform-aws-kms (arn output) for PII-bearing profiles
 per our CMK-preferred posture (see SCOPE.md
 "Secure-by-default decisions").
 - credentials: (Required) Exactly one of salesforce / slack /
 service_now / zendesk / redshift populated, matching
 connector_type. ALL fields across every credential
 object in this module are secret-bearing (OAuth
 tokens, client secrets, passwords) -- the whole
 `connector_profiles` variable is marked sensitive =
 true below as a result (Terraform cannot mark a
 single object() attribute sensitive, only the whole
 variable).
 - salesforce: { access_token?, client_credentials_arn?, jwt_token?,
 oauth2_grant_type? ("AUTHORIZATION_CODE" default |
 "CLIENT_CREDENTIALS" | "JWT_BEARER"), refresh_token?,
 oauth_request? { auth_code?, redirect_uri? } }.
 Prefer client_credentials_arn (a Secrets Manager ARN)
 over embedding client_id/client_secret in state.
 - slack: { client_id (Required), client_secret (Required),
 access_token?, oauth_request? { auth_code?,
 redirect_uri? } }.
 - service_now: { username (Required), password (Required) }. AWS has
 no OAuth path for ServiceNow -- basic auth only.
 - zendesk: { client_id (Required), client_secret (Required),
 access_token?, oauth_request? { auth_code?,
 redirect_uri? } }.
 - redshift: { username (Required), password (Required) }.
 - properties: (Required) Exactly one of salesforce / slack /
 service_now / zendesk / redshift populated, matching
 connector_type. Non-secret connection metadata.
 - salesforce: { instance_url?, is_sandbox_environment? (default
 false), use_privatelink_for_metadata_and_authorization?
 (default false) }.
 - slack: { instance_url (Required) }.
 - service_now: { instance_url (Required) }.
 - zendesk: { instance_url (Required) }.
 - redshift: { bucket_name (Required), bucket_prefix?,
 cluster_identifier?, database_name?, database_url?,
 data_api_role_arn?, role_arn (Required) }. bucket_name
 wires from terraform-aws-s3-bucket (name); role_arn wires
 from terraform-aws-iam-role (arn).

SaaS-side OAuth app registration (Salesforce connected app, Slack app, Zendesk
OAuth client, etc.) must be completed OUTSIDE Terraform before a connector
profile using access_token/refresh_token/oauth_request can authenticate --
see SCOPE.md "AWS Prerequisites".
EOT
 type = map(object({
 connector_type = string
 connector_label = optional(string)
 connection_mode = optional(string, "Public")
 kms_arn = optional(string)

 credentials = object({
 salesforce = optional(object({
 access_token = optional(string)
 client_credentials_arn = optional(string)
 jwt_token = optional(string)
 oauth2_grant_type = optional(string, "AUTHORIZATION_CODE")
 refresh_token = optional(string)
 oauth_request = optional(object({
 auth_code = optional(string)
 redirect_uri = optional(string)
 }))
 }))
 slack = optional(object({
 client_id = string
 client_secret = string
 access_token = optional(string)
 oauth_request = optional(object({
 auth_code = optional(string)
 redirect_uri = optional(string)
 }))
 }))
 service_now = optional(object({
 username = string
 password = string
 }))
 zendesk = optional(object({
 client_id = string
 client_secret = string
 access_token = optional(string)
 oauth_request = optional(object({
 auth_code = optional(string)
 redirect_uri = optional(string)
 }))
 }))
 redshift = optional(object({
 username = string
 password = string
 }))
 })

 properties = object({
 salesforce = optional(object({
 instance_url = optional(string)
 is_sandbox_environment = optional(bool, false)
 use_privatelink_for_metadata_and_authorization = optional(bool, false)
 }))
 slack = optional(object({
 instance_url = string
 }))
 service_now = optional(object({
 instance_url = string
 }))
 zendesk = optional(object({
 instance_url = string
 }))
 redshift = optional(object({
 bucket_name = string
 bucket_prefix = optional(string)
 cluster_identifier = optional(string)
 database_name = optional(string)
 database_url = optional(string)
 data_api_role_arn = optional(string)
 role_arn = string
 }))
 })
 }))
 default = {}
 sensitive = true

 validation {
 condition = alltrue([
 for k, v in var.connector_profiles:
 contains(["Salesforce", "Slack", "Servicenow", "Zendesk", "Redshift"], v.connector_type)
 ])
 error_message = "connector_profiles[*].connector_type must be one of: Salesforce, Slack, Servicenow, Zendesk, Redshift (the connector types this module supports -- see variables.tf file-header note to extend)."
 }
 validation {
 condition = alltrue([
 for k, v in var.connector_profiles: contains(["Public", "Private"], v.connection_mode)
 ])
 error_message = "connector_profiles[*].connection_mode must be one of: Public, Private."
 }
 validation {
 condition = alltrue([
 for k, v in var.connector_profiles:
 (v.connector_type == "Salesforce" ? v.credentials.salesforce != null && v.properties.salesforce != null: true) &&
 (v.connector_type == "Slack" ? v.credentials.slack != null && v.properties.slack != null: true) &&
 (v.connector_type == "Servicenow" ? v.credentials.service_now != null && v.properties.service_now != null: true) &&
 (v.connector_type == "Zendesk" ? v.credentials.zendesk != null && v.properties.zendesk != null: true) &&
 (v.connector_type == "Redshift" ? v.credentials.redshift != null && v.properties.redshift != null: true)
 ])
 error_message = "connector_profiles[*]: the credentials AND properties object matching connector_type must both be set (e.g. connector_type = \"Slack\" requires credentials.slack and properties.slack)."
 }
}

###############################################################################
# Flows (aws_appflow_flow) -- map(object), for_each
#
# MODELING NOTE (see SCOPE.md): source_connector_properties and
# destination_connector_properties are likewise polymorphic across AppFlow's
# connector types. This module deeply types:
# - S3 and Salesforce on BOTH source and destination (the two most common
# data-integration directions),
# - Redshift on destination only (Redshift is not a valid AppFlow source),
# - Zendesk on both source and destination (source uses AWS's own "Generic
# Source Properties" shape; destination has its own write-operation shape),
# - the remaining "Generic Source Properties" connectors (Amplitude, Datadog,
# Dynatrace, Google Analytics, Infor Nexus, Marketo, ServiceNow, Singular,
# Slack, Trend Micro, Veeva) as SOURCES ONLY, because AWS itself documents
# these as sharing one identical {object} shape -- reusing that shape here
# is a real type, not an `any` escape hatch,
# - the "Generic Destination Properties" connectors (EventBridge, Honeycode,
# Marketo) as DESTINATIONS ONLY, sharing AWS's {object,
# error_handling_config} shape.
# NOT modeled (would require a schema extension + matching main.tf dynamic
# blocks): SAPOData, CustomConnector, CustomerProfiles, Snowflake, Upsolver as
# destinations; Veeva's document-extract-specific source fields (modeled here
# only via the generic {object} shape, which drops document_type /
# include_all_versions / include_renditions / include_source_files).
###############################################################################

variable "flows" {
 description = <<EOT
Map of AppFlow flows (aws_appflow_flow), keyed by a caller-supplied stable
name (becomes the flow's `name`, which is also its FORCE-NEW identity).

 - description: (Optional) Free-text description of the flow.
 - kms_arn: (Optional) ARN of a customer-managed KMS key
 (CMK) for the flow's stored definition. Null
 (default) uses the AppFlow-managed key. Wire
 from terraform-aws-kms (arn output) -- our
 secure-by-default recommendation is to always
 supply a CMK for flows that move PII (see
 SCOPE.md "Secure-by-default decisions").
 - source_flow_config: (Required) Exactly one connector type object
 populated in source_connector_properties,
 matching connector_type.
 - connector_type: (Required) One of the connector_type
 values this module supports as a SOURCE
 -- see the file-header note above.
 - connector_profile_name: (Optional) Name of the connector profile
 to use (must match a key in
 var.connector_profiles, or an
 out-of-band profile ARN/name). Not
 required for connector_type = "S3"
 (S3 is accessed via IAM, not a profile).
 - api_version: (Optional) API version override.
 - incremental_pull_config: (Optional) { datetime_type_field_name? }.
 - source_connector_properties.s3: { bucket_name (Required),
 bucket_prefix (Required -- confirmed via live provider schema;
 the registry doc prose lists it as Optional, but the real v6.54.0
 schema marks it Required for the SOURCE s3 block),
 s3_input_format_config? { s3_input_file_type? ("CSV" default |
 "JSON") } }.
 - source_connector_properties.salesforce: { object (Required),
 enable_dynamic_field_update? (default false),
 include_deleted_records? (default false), data_transfer_api? }.
 - source_connector_properties.{amplitude,datadog,dynatrace,
 google_analytics,infor_nexus,marketo,service_now,singular,slack,
 trend_micro,veeva,zendesk}: { object (Required) } -- AWS's shared
 "Generic Source Properties" shape.
 - destination_flow_config_list: (Required, list -- the live schema allows
 repeating destination_flow_config blocks,
 min 1) Each entry: exactly one connector
 type object populated in
 destination_connector_properties,
 matching connector_type.
 - connector_type: (Required) One of the connector_type
 values this module supports as a
 DESTINATION -- see the file-header note.
 - connector_profile_name: (Optional) As above; not required for S3.
 - api_version: (Optional).
 - destination_connector_properties.s3: { bucket_name (Required),
 bucket_prefix?, s3_output_format_config? { file_type? ("PARQUET"
 default | "CSV" | "JSON"), preserve_source_data_typing? (default
 false), aggregation_config? { aggregation_type? ("None" default |
 "SingleFile"), target_file_size? }, prefix_config? { prefix_type?
 ("PATH" default | "FILENAME" | "PATH_AND_FILENAME"), prefix_format?
 ("YEAR"|"MONTH"|"DAY"|"HOUR"|"MINUTE"), prefix_hierarchy? (list of
 "EXECUTION_ID" | "SCHEMA_VERSION") } }.
 - destination_connector_properties.salesforce: { object (Required),
 id_field_names? (list), write_operation_type? ("INSERT" default |
 "UPSERT" | "UPDATE" | "DELETE" -- id_field_names required when
 "UPSERT"), data_transfer_api?, error_handling_config? { bucket_name?,
 bucket_prefix?, fail_on_first_destination_error? (default false) } }.
 - destination_connector_properties.redshift: { intermediate_bucket_name
 (Required), object (Required), bucket_prefix?,
 error_handling_config? (as above) }.
 - destination_connector_properties.zendesk: { object (Required),
 id_field_names? (list), write_operation_type? ("INSERT" default |
 "UPSERT" | "UPDATE" | "DELETE"), error_handling_config? (as above) }.
 - destination_connector_properties.{event_bridge,honeycode,marketo}:
 { object (Required), error_handling_config? (as above) } -- AWS's
 shared "Generic Destination Properties" shape.
 - task: (Required, list -- rendered as a `set` block on
 the live resource; list ordering does not
 matter to AppFlow) One entry per field
 transformation.
 - source_fields: (Required) list(string) of source field names
 this task applies to.
 - task_type: (Required) One of: "Arithmetic", "Filter",
 "Map", "Map_all", "Mask", "Merge",
 "Passthrough", "Truncate", "Validate".
 - destination_field: (Optional) Target field name / validation
 value.
 - task_properties: (Optional) map(string) of task-specific
 key/value pairs (e.g. VALUE, DATA_TYPE,
 MASK_VALUE) -- left as a free-form map because
 AWS documents the value shape as varying by
 task_type rather than a single closed schema.
 - connector_operator: (Optional) One of s3 / salesforce / zendesk /
 slack / service_now populated with an operator
 string, matching the flow's source
 connector_type (validated per-connector against
 its documented operator enum).
 - trigger_config: (Required) { trigger_type (Required) one of
 "Scheduled" | "Event" | "OnDemand",
 trigger_properties? { scheduled? {
 schedule_expression (Required, e.g.
 "rate(1hours)"), data_pull_mode? ("Incremental"
 default | "Complete"), first_execution_from?,
 schedule_end_time?, schedule_offset? (max
 36000), schedule_start_time?, timezone? } } }.
 - metadata_catalog_config: (Optional) { glue_data_catalog? {
 database_name (Required), role_arn (Required,
 wire from terraform-aws-iam-role arn),
 table_prefix (Required) } }.

> AppFlow can move data containing PII between systems -- treat every flow
> definition in this map as sensitive configuration deserving change review
> (see SCOPE.md "AWS Prerequisites").
EOT
 type = map(object({
 description = optional(string)
 kms_arn = optional(string)

 source_flow_config = object({
 connector_type = string
 connector_profile_name = optional(string)
 api_version = optional(string)
 incremental_pull_config = optional(object({ datetime_type_field_name = optional(string) }))

 source_connector_properties = object({
 s3 = optional(object({
 bucket_name = string
 bucket_prefix = string
 s3_input_format_config = optional(object({ s3_input_file_type = optional(string, "CSV") }))
 }))
 salesforce = optional(object({
 object = string
 enable_dynamic_field_update = optional(bool, false)
 include_deleted_records = optional(bool, false)
 data_transfer_api = optional(string)
 }))
 # AWS's shared "Generic Source Properties" shape ({ object }).
 amplitude = optional(object({ object = string }))
 datadog = optional(object({ object = string }))
 dynatrace = optional(object({ object = string }))
 google_analytics = optional(object({ object = string }))
 infor_nexus = optional(object({ object = string }))
 marketo = optional(object({ object = string }))
 service_now = optional(object({ object = string }))
 singular = optional(object({ object = string }))
 slack = optional(object({ object = string }))
 trend_micro = optional(object({ object = string }))
 veeva = optional(object({ object = string }))
 zendesk = optional(object({ object = string }))
 })
 })

 destination_flow_config_list = list(object({
 connector_type = string
 connector_profile_name = optional(string)
 api_version = optional(string)

 destination_connector_properties = object({
 s3 = optional(object({
 bucket_name = string
 bucket_prefix = optional(string)
 s3_output_format_config = optional(object({
 file_type = optional(string, "PARQUET")
 preserve_source_data_typing = optional(bool, false)
 aggregation_config = optional(object({
 aggregation_type = optional(string, "None")
 target_file_size = optional(number)
 }))
 prefix_config = optional(object({
 prefix_type = optional(string, "PATH")
 prefix_format = optional(string)
 prefix_hierarchy = optional(list(string))
 }))
 }))
 }))
 salesforce = optional(object({
 object = string
 id_field_names = optional(list(string))
 write_operation_type = optional(string, "INSERT")
 data_transfer_api = optional(string)
 error_handling_config = optional(object({
 bucket_name = optional(string)
 bucket_prefix = optional(string)
 fail_on_first_destination_error = optional(bool, false)
 }))
 }))
 redshift = optional(object({
 intermediate_bucket_name = string
 object = string
 bucket_prefix = optional(string)
 error_handling_config = optional(object({
 bucket_name = optional(string)
 bucket_prefix = optional(string)
 fail_on_first_destination_error = optional(bool, false)
 }))
 }))
 zendesk = optional(object({
 object = string
 id_field_names = optional(list(string))
 write_operation_type = optional(string, "INSERT")
 error_handling_config = optional(object({
 bucket_name = optional(string)
 bucket_prefix = optional(string)
 fail_on_first_destination_error = optional(bool, false)
 }))
 }))
 # AWS's shared "Generic Destination Properties" shape ({ object, error_handling_config }).
 event_bridge = optional(object({
 object = string
 error_handling_config = optional(object({
 bucket_name = optional(string)
 bucket_prefix = optional(string)
 fail_on_first_destination_error = optional(bool, false)
 }))
 }))
 honeycode = optional(object({
 object = string
 error_handling_config = optional(object({
 bucket_name = optional(string)
 bucket_prefix = optional(string)
 fail_on_first_destination_error = optional(bool, false)
 }))
 }))
 marketo = optional(object({
 object = string
 error_handling_config = optional(object({
 bucket_name = optional(string)
 bucket_prefix = optional(string)
 fail_on_first_destination_error = optional(bool, false)
 }))
 }))
 })
 }))

 task = list(object({
 source_fields = list(string)
 task_type = string
 destination_field = optional(string)
 task_properties = optional(map(string), {})
 connector_operator = optional(object({
 s3 = optional(string)
 salesforce = optional(string)
 zendesk = optional(string)
 slack = optional(string)
 service_now = optional(string)
 }))
 }))

 trigger_config = object({
 trigger_type = string
 trigger_properties = optional(object({
 scheduled = optional(object({
 schedule_expression = string
 data_pull_mode = optional(string, "Incremental")
 first_execution_from = optional(string)
 schedule_end_time = optional(string)
 schedule_offset = optional(number)
 schedule_start_time = optional(string)
 timezone = optional(string)
 }))
 }))
 })

 metadata_catalog_config = optional(object({
 glue_data_catalog = optional(object({
 database_name = string
 role_arn = string
 table_prefix = string
 }))
 }))
 }))

 validation {
 condition = alltrue([
 for k, v in var.flows: contains([
 "S3", "Salesforce", "Zendesk", "Amplitude", "Datadog", "Dynatrace",
 "Googleanalytics", "Infornexus", "Marketo", "Servicenow", "Singular",
 "Slack", "Trendmicro", "Veeva"
 ], v.source_flow_config.connector_type)
 ])
 error_message = "flows[*].source_flow_config.connector_type must be one of the source connector types this module supports: S3, Salesforce, Zendesk, Amplitude, Datadog, Dynatrace, Googleanalytics, Infornexus, Marketo, Servicenow, Singular, Slack, Trendmicro, Veeva."
 }
 validation {
 condition = alltrue([
 for k, v in var.flows: alltrue([
 for d in v.destination_flow_config_list: contains(["S3", "Salesforce", "Redshift", "Zendesk", "EventBridge", "Honeycode", "Marketo"],
 d.connector_type)
 ])
 ])
 error_message = "flows[*].destination_flow_config_list[*].connector_type must be one of the destination connector types this module supports: S3, Salesforce, Redshift, Zendesk, EventBridge, Honeycode, Marketo."
 }
 validation {
 condition = alltrue([
 for k, v in var.flows: length(v.destination_flow_config_list) >= 1
 ])
 error_message = "flows[*].destination_flow_config_list must contain at least one entry (the live aws_appflow_flow schema requires min 1 destination_flow_config block)."
 }
 validation {
 condition = alltrue([
 for k, v in var.flows: length(v.task) >= 1
 ])
 error_message = "flows[*].task must contain at least one entry (the live aws_appflow_flow schema requires min 1 task block)."
 }
 validation {
 condition = alltrue([
 for k, v in var.flows: contains(["Scheduled", "Event", "OnDemand"], v.trigger_config.trigger_type)
 ])
 error_message = "flows[*].trigger_config.trigger_type must be one of: Scheduled, Event, OnDemand."
 }
 validation {
 condition = alltrue([
 for k, v in var.flows: alltrue([
 for t in v.task: contains(["Arithmetic", "Filter", "Map", "Map_all", "Mask", "Merge", "Passthrough", "Truncate", "Validate"],
 t.task_type)
 ])
 ])
 error_message = "flows[*].task[*].task_type must be one of: Arithmetic, Filter, Map, Map_all, Mask, Merge, Passthrough, Truncate, Validate."
 }
}

###############################################################################
# Universal tail -- tags only (NO timeouts variable)
#
# NOTE: neither aws_appflow_flow nor aws_appflow_connector_profile defines a
# Terraform `timeouts {}` block in the live v6.54.0 schema (confirmed via
# `terraform providers schema -json` -- no "timeouts" key in either
# resource's block_types), so this module deliberately omits the usual
# `timeouts` tail variable found in most terraform-aws-* composites.
#
# NOTE: `tags` applies ONLY to aws_appflow_flow.this -- the live
# aws_appflow_connector_profile schema has NO `tags` / `tags_all` argument at
# all (confirmed via the same schema dump), so connector profiles in this
# module are never tagged. This is a documented exception to the "tags is
# universal" rule, parallel to the ASG tag-block exception (see SCOPE.md
# "Provider gotchas").
###############################################################################

variable "tags" {
 description = <<EOT
A map of tags to assign to every aws_appflow_flow created by this module.
These merge with provider-level default_tags; resource tags win on key
conflict. The computed tags_all output reflects the merged set.

NOT applied to aws_appflow_connector_profile resources -- the live provider
schema has no tags argument on that resource type.
EOT
 type = map(string)
 default = {}
}
