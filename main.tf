###############################################################################
# Connector profiles (aws_appflow_connector_profile) -- for_each, no keystone
#
# This module has two independent for_each collections rather than one
# keystone `this` resource plus children -- an aggregation-flavored composite
# per this module suite's "Composite (multi-resource) modules" convention. Both
# resources are still named `this` (per-key via for_each) because each is the
# sole resource type of its kind in the module.
###############################################################################

resource "aws_appflow_connector_profile" "this" {
 # var.connector_profiles is marked sensitive = true (it carries OAuth
 # tokens/secrets/passwords in `credentials`), and a sensitive value cannot
 # be used as a for_each argument (Terraform: "the sensitive value could be
 # exposed as a resource instance key"). for_each therefore iterates the
 # profile NAMES only (never sensitive) via nonsensitive(keys(...)); every
 # value reference below re-reads the real (still-sensitive) object via
 # var.connector_profiles[each.key], so sensitivity is preserved everywhere
 # except the resource instance key itself.
 for_each = nonsensitive(toset(keys(var.connector_profiles)))

 name = each.key
 connector_type = var.connector_profiles[each.key].connector_type
 connection_mode = var.connector_profiles[each.key].connection_mode
 connector_label = try(var.connector_profiles[each.key].connector_label, null)
 kms_arn = try(var.connector_profiles[each.key].kms_arn, null)

 connector_profile_config {
 connector_profile_credentials {
 dynamic "salesforce" {
 for_each = try(var.connector_profiles[each.key].credentials.salesforce, null) != null ? [var.connector_profiles[each.key].credentials.salesforce]: []
 content {
 access_token = try(salesforce.value.access_token, null)
 client_credentials_arn = try(salesforce.value.client_credentials_arn, null)
 jwt_token = try(salesforce.value.jwt_token, null)
 oauth2_grant_type = try(salesforce.value.oauth2_grant_type, null)
 refresh_token = try(salesforce.value.refresh_token, null)

 dynamic "oauth_request" {
 for_each = try(salesforce.value.oauth_request, null) != null ? [salesforce.value.oauth_request]: []
 content {
 auth_code = try(oauth_request.value.auth_code, null)
 redirect_uri = try(oauth_request.value.redirect_uri, null)
 }
 }
 }
 }

 dynamic "slack" {
 for_each = try(var.connector_profiles[each.key].credentials.slack, null) != null ? [var.connector_profiles[each.key].credentials.slack]: []
 content {
 client_id = slack.value.client_id
 client_secret = slack.value.client_secret
 access_token = try(slack.value.access_token, null)

 dynamic "oauth_request" {
 for_each = try(slack.value.oauth_request, null) != null ? [slack.value.oauth_request]: []
 content {
 auth_code = try(oauth_request.value.auth_code, null)
 redirect_uri = try(oauth_request.value.redirect_uri, null)
 }
 }
 }
 }

 dynamic "service_now" {
 for_each = try(var.connector_profiles[each.key].credentials.service_now, null) != null ? [var.connector_profiles[each.key].credentials.service_now]: []
 content {
 username = service_now.value.username
 password = service_now.value.password
 }
 }

 dynamic "zendesk" {
 for_each = try(var.connector_profiles[each.key].credentials.zendesk, null) != null ? [var.connector_profiles[each.key].credentials.zendesk]: []
 content {
 client_id = zendesk.value.client_id
 client_secret = zendesk.value.client_secret
 access_token = try(zendesk.value.access_token, null)

 dynamic "oauth_request" {
 for_each = try(zendesk.value.oauth_request, null) != null ? [zendesk.value.oauth_request]: []
 content {
 auth_code = try(oauth_request.value.auth_code, null)
 redirect_uri = try(oauth_request.value.redirect_uri, null)
 }
 }
 }
 }

 dynamic "redshift" {
 for_each = try(var.connector_profiles[each.key].credentials.redshift, null) != null ? [var.connector_profiles[each.key].credentials.redshift]: []
 content {
 username = redshift.value.username
 password = redshift.value.password
 }
 }
 }

 connector_profile_properties {
 dynamic "salesforce" {
 for_each = try(var.connector_profiles[each.key].properties.salesforce, null) != null ? [var.connector_profiles[each.key].properties.salesforce]: []
 content {
 instance_url = try(salesforce.value.instance_url, null)
 is_sandbox_environment = try(salesforce.value.is_sandbox_environment, null)
 use_privatelink_for_metadata_and_authorization = try(salesforce.value.use_privatelink_for_metadata_and_authorization, null)
 }
 }

 dynamic "slack" {
 for_each = try(var.connector_profiles[each.key].properties.slack, null) != null ? [var.connector_profiles[each.key].properties.slack]: []
 content {
 instance_url = slack.value.instance_url
 }
 }

 dynamic "service_now" {
 for_each = try(var.connector_profiles[each.key].properties.service_now, null) != null ? [var.connector_profiles[each.key].properties.service_now]: []
 content {
 instance_url = service_now.value.instance_url
 }
 }

 dynamic "zendesk" {
 for_each = try(var.connector_profiles[each.key].properties.zendesk, null) != null ? [var.connector_profiles[each.key].properties.zendesk]: []
 content {
 instance_url = zendesk.value.instance_url
 }
 }

 dynamic "redshift" {
 for_each = try(var.connector_profiles[each.key].properties.redshift, null) != null ? [var.connector_profiles[each.key].properties.redshift]: []
 content {
 bucket_name = redshift.value.bucket_name
 bucket_prefix = try(redshift.value.bucket_prefix, null)
 cluster_identifier = try(redshift.value.cluster_identifier, null)
 database_name = try(redshift.value.database_name, null)
 database_url = try(redshift.value.database_url, null)
 data_api_role_arn = try(redshift.value.data_api_role_arn, null)
 role_arn = redshift.value.role_arn
 }
 }
 }
 }
}

###############################################################################
# Flows (aws_appflow_flow) -- for_each
###############################################################################

resource "aws_appflow_flow" "this" {
 for_each = var.flows

 name = each.key
 description = try(each.value.description, null)
 kms_arn = try(each.value.kms_arn, null)

 source_flow_config {
 connector_type = each.value.source_flow_config.connector_type
 connector_profile_name = try(each.value.source_flow_config.connector_profile_name, null)
 api_version = try(each.value.source_flow_config.api_version, null)

 dynamic "incremental_pull_config" {
 for_each = try(each.value.source_flow_config.incremental_pull_config, null) != null ? [each.value.source_flow_config.incremental_pull_config]: []
 content {
 datetime_type_field_name = try(incremental_pull_config.value.datetime_type_field_name, null)
 }
 }

 source_connector_properties {
 dynamic "s3" {
 for_each = try(each.value.source_flow_config.source_connector_properties.s3, null) != null ? [each.value.source_flow_config.source_connector_properties.s3]: []
 content {
 bucket_name = s3.value.bucket_name
 bucket_prefix = s3.value.bucket_prefix

 dynamic "s3_input_format_config" {
 for_each = try(s3.value.s3_input_format_config, null) != null ? [s3.value.s3_input_format_config]: []
 content {
 s3_input_file_type = try(s3_input_format_config.value.s3_input_file_type, null)
 }
 }
 }
 }

 dynamic "salesforce" {
 for_each = try(each.value.source_flow_config.source_connector_properties.salesforce, null) != null ? [each.value.source_flow_config.source_connector_properties.salesforce]: []
 content {
 object = salesforce.value.object
 enable_dynamic_field_update = try(salesforce.value.enable_dynamic_field_update, null)
 include_deleted_records = try(salesforce.value.include_deleted_records, null)
 data_transfer_api = try(salesforce.value.data_transfer_api, null)
 }
 }

 # AWS's shared "Generic Source Properties" shape ({ object }).
 dynamic "amplitude" {
 for_each = try(each.value.source_flow_config.source_connector_properties.amplitude, null) != null ? [each.value.source_flow_config.source_connector_properties.amplitude]: []
 content {
 object = amplitude.value.object
 }
 }
 dynamic "datadog" {
 for_each = try(each.value.source_flow_config.source_connector_properties.datadog, null) != null ? [each.value.source_flow_config.source_connector_properties.datadog]: []
 content {
 object = datadog.value.object
 }
 }
 dynamic "dynatrace" {
 for_each = try(each.value.source_flow_config.source_connector_properties.dynatrace, null) != null ? [each.value.source_flow_config.source_connector_properties.dynatrace]: []
 content {
 object = dynatrace.value.object
 }
 }
 dynamic "google_analytics" {
 for_each = try(each.value.source_flow_config.source_connector_properties.google_analytics, null) != null ? [each.value.source_flow_config.source_connector_properties.google_analytics]: []
 content {
 object = google_analytics.value.object
 }
 }
 dynamic "infor_nexus" {
 for_each = try(each.value.source_flow_config.source_connector_properties.infor_nexus, null) != null ? [each.value.source_flow_config.source_connector_properties.infor_nexus]: []
 content {
 object = infor_nexus.value.object
 }
 }
 dynamic "marketo" {
 for_each = try(each.value.source_flow_config.source_connector_properties.marketo, null) != null ? [each.value.source_flow_config.source_connector_properties.marketo]: []
 content {
 object = marketo.value.object
 }
 }
 dynamic "service_now" {
 for_each = try(each.value.source_flow_config.source_connector_properties.service_now, null) != null ? [each.value.source_flow_config.source_connector_properties.service_now]: []
 content {
 object = service_now.value.object
 }
 }
 dynamic "singular" {
 for_each = try(each.value.source_flow_config.source_connector_properties.singular, null) != null ? [each.value.source_flow_config.source_connector_properties.singular]: []
 content {
 object = singular.value.object
 }
 }
 dynamic "slack" {
 for_each = try(each.value.source_flow_config.source_connector_properties.slack, null) != null ? [each.value.source_flow_config.source_connector_properties.slack]: []
 content {
 object = slack.value.object
 }
 }
 dynamic "trendmicro" {
 for_each = try(each.value.source_flow_config.source_connector_properties.trend_micro, null) != null ? [each.value.source_flow_config.source_connector_properties.trend_micro]: []
 content {
 object = trendmicro.value.object
 }
 }
 dynamic "veeva" {
 for_each = try(each.value.source_flow_config.source_connector_properties.veeva, null) != null ? [each.value.source_flow_config.source_connector_properties.veeva]: []
 content {
 object = veeva.value.object
 }
 }
 dynamic "zendesk" {
 for_each = try(each.value.source_flow_config.source_connector_properties.zendesk, null) != null ? [each.value.source_flow_config.source_connector_properties.zendesk]: []
 content {
 object = zendesk.value.object
 }
 }
 }
 }

 dynamic "destination_flow_config" {
 for_each = each.value.destination_flow_config_list
 content {
 connector_type = destination_flow_config.value.connector_type
 connector_profile_name = try(destination_flow_config.value.connector_profile_name, null)
 api_version = try(destination_flow_config.value.api_version, null)

 destination_connector_properties {
 dynamic "s3" {
 for_each = try(destination_flow_config.value.destination_connector_properties.s3, null) != null ? [destination_flow_config.value.destination_connector_properties.s3]: []
 content {
 bucket_name = s3.value.bucket_name
 bucket_prefix = try(s3.value.bucket_prefix, null)

 dynamic "s3_output_format_config" {
 for_each = try(s3.value.s3_output_format_config, null) != null ? [s3.value.s3_output_format_config]: []
 content {
 file_type = try(s3_output_format_config.value.file_type, null)
 preserve_source_data_typing = try(s3_output_format_config.value.preserve_source_data_typing, null)

 dynamic "aggregation_config" {
 for_each = try(s3_output_format_config.value.aggregation_config, null) != null ? [s3_output_format_config.value.aggregation_config]: []
 content {
 aggregation_type = try(aggregation_config.value.aggregation_type, null)
 target_file_size = try(aggregation_config.value.target_file_size, null)
 }
 }

 dynamic "prefix_config" {
 for_each = try(s3_output_format_config.value.prefix_config, null) != null ? [s3_output_format_config.value.prefix_config]: []
 content {
 prefix_type = try(prefix_config.value.prefix_type, null)
 prefix_format = try(prefix_config.value.prefix_format, null)
 prefix_hierarchy = try(prefix_config.value.prefix_hierarchy, null)
 }
 }
 }
 }
 }
 }

 dynamic "salesforce" {
 for_each = try(destination_flow_config.value.destination_connector_properties.salesforce, null) != null ? [destination_flow_config.value.destination_connector_properties.salesforce]: []
 content {
 object = salesforce.value.object
 id_field_names = try(salesforce.value.id_field_names, null)
 write_operation_type = try(salesforce.value.write_operation_type, null)
 data_transfer_api = try(salesforce.value.data_transfer_api, null)

 dynamic "error_handling_config" {
 for_each = try(salesforce.value.error_handling_config, null) != null ? [salesforce.value.error_handling_config]: []
 content {
 bucket_name = try(error_handling_config.value.bucket_name, null)
 bucket_prefix = try(error_handling_config.value.bucket_prefix, null)
 fail_on_first_destination_error = try(error_handling_config.value.fail_on_first_destination_error, null)
 }
 }
 }
 }

 dynamic "redshift" {
 for_each = try(destination_flow_config.value.destination_connector_properties.redshift, null) != null ? [destination_flow_config.value.destination_connector_properties.redshift]: []
 content {
 intermediate_bucket_name = redshift.value.intermediate_bucket_name
 object = redshift.value.object
 bucket_prefix = try(redshift.value.bucket_prefix, null)

 dynamic "error_handling_config" {
 for_each = try(redshift.value.error_handling_config, null) != null ? [redshift.value.error_handling_config]: []
 content {
 bucket_name = try(error_handling_config.value.bucket_name, null)
 bucket_prefix = try(error_handling_config.value.bucket_prefix, null)
 fail_on_first_destination_error = try(error_handling_config.value.fail_on_first_destination_error, null)
 }
 }
 }
 }

 dynamic "zendesk" {
 for_each = try(destination_flow_config.value.destination_connector_properties.zendesk, null) != null ? [destination_flow_config.value.destination_connector_properties.zendesk]: []
 content {
 object = zendesk.value.object
 id_field_names = try(zendesk.value.id_field_names, null)
 write_operation_type = try(zendesk.value.write_operation_type, null)

 dynamic "error_handling_config" {
 for_each = try(zendesk.value.error_handling_config, null) != null ? [zendesk.value.error_handling_config]: []
 content {
 bucket_name = try(error_handling_config.value.bucket_name, null)
 bucket_prefix = try(error_handling_config.value.bucket_prefix, null)
 fail_on_first_destination_error = try(error_handling_config.value.fail_on_first_destination_error, null)
 }
 }
 }
 }

 # AWS's shared "Generic Destination Properties" shape ({ object, error_handling_config }).
 dynamic "event_bridge" {
 for_each = try(destination_flow_config.value.destination_connector_properties.event_bridge, null) != null ? [destination_flow_config.value.destination_connector_properties.event_bridge]: []
 content {
 object = event_bridge.value.object

 dynamic "error_handling_config" {
 for_each = try(event_bridge.value.error_handling_config, null) != null ? [event_bridge.value.error_handling_config]: []
 content {
 bucket_name = try(error_handling_config.value.bucket_name, null)
 bucket_prefix = try(error_handling_config.value.bucket_prefix, null)
 fail_on_first_destination_error = try(error_handling_config.value.fail_on_first_destination_error, null)
 }
 }
 }
 }

 dynamic "honeycode" {
 for_each = try(destination_flow_config.value.destination_connector_properties.honeycode, null) != null ? [destination_flow_config.value.destination_connector_properties.honeycode]: []
 content {
 object = honeycode.value.object

 dynamic "error_handling_config" {
 for_each = try(honeycode.value.error_handling_config, null) != null ? [honeycode.value.error_handling_config]: []
 content {
 bucket_name = try(error_handling_config.value.bucket_name, null)
 bucket_prefix = try(error_handling_config.value.bucket_prefix, null)
 fail_on_first_destination_error = try(error_handling_config.value.fail_on_first_destination_error, null)
 }
 }
 }
 }

 dynamic "marketo" {
 for_each = try(destination_flow_config.value.destination_connector_properties.marketo, null) != null ? [destination_flow_config.value.destination_connector_properties.marketo]: []
 content {
 object = marketo.value.object

 dynamic "error_handling_config" {
 for_each = try(marketo.value.error_handling_config, null) != null ? [marketo.value.error_handling_config]: []
 content {
 bucket_name = try(error_handling_config.value.bucket_name, null)
 bucket_prefix = try(error_handling_config.value.bucket_prefix, null)
 fail_on_first_destination_error = try(error_handling_config.value.fail_on_first_destination_error, null)
 }
 }
 }
 }
 }
 }
 }

 dynamic "task" {
 for_each = each.value.task
 content {
 source_fields = task.value.source_fields
 task_type = task.value.task_type
 destination_field = try(task.value.destination_field, null)
 task_properties = try(task.value.task_properties, null)

 dynamic "connector_operator" {
 for_each = try(task.value.connector_operator, null) != null ? [task.value.connector_operator]: []
 content {
 s3 = try(connector_operator.value.s3, null)
 salesforce = try(connector_operator.value.salesforce, null)
 zendesk = try(connector_operator.value.zendesk, null)
 slack = try(connector_operator.value.slack, null)
 service_now = try(connector_operator.value.service_now, null)
 }
 }
 }
 }

 trigger_config {
 trigger_type = each.value.trigger_config.trigger_type

 dynamic "trigger_properties" {
 for_each = try(each.value.trigger_config.trigger_properties, null) != null ? [each.value.trigger_config.trigger_properties]: []
 content {
 dynamic "scheduled" {
 for_each = try(trigger_properties.value.scheduled, null) != null ? [trigger_properties.value.scheduled]: []
 content {
 schedule_expression = scheduled.value.schedule_expression
 data_pull_mode = try(scheduled.value.data_pull_mode, null)
 first_execution_from = try(scheduled.value.first_execution_from, null)
 schedule_end_time = try(scheduled.value.schedule_end_time, null)
 schedule_offset = try(scheduled.value.schedule_offset, null)
 schedule_start_time = try(scheduled.value.schedule_start_time, null)
 timezone = try(scheduled.value.timezone, null)
 }
 }
 }
 }
 }

 dynamic "metadata_catalog_config" {
 for_each = try(each.value.metadata_catalog_config, null) != null ? [each.value.metadata_catalog_config]: []
 content {
 dynamic "glue_data_catalog" {
 for_each = try(metadata_catalog_config.value.glue_data_catalog, null) != null ? [metadata_catalog_config.value.glue_data_catalog]: []
 content {
 database_name = glue_data_catalog.value.database_name
 role_arn = glue_data_catalog.value.role_arn
 table_prefix = glue_data_catalog.value.table_prefix
 }
 }
 }
 }

 tags = var.tags
}
