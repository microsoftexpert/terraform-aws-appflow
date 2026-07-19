###############################################################################
# Connector profiles
###############################################################################

output "connector_profiles" {
 description = <<EOT
Map (keyed the same as var.connector_profiles) of each connector profile's
id, arn, credentials_arn, name, and connector_type. Note: aws_appflow_connector_profile
has no tags/tags_all attribute in the live provider schema -- not included here.
EOT
 value = {
 for k, v in aws_appflow_connector_profile.this: k => {
 id = v.id
 arn = v.arn
 credentials_arn = v.credentials_arn
 name = v.name
 connector_type = v.connector_type
 }
 }
}

###############################################################################
# Flows
###############################################################################

output "flows" {
 description = <<EOT
Map (keyed the same as var.flows) of each flow's id, arn, name, flow_status,
and tags_all. flow_status is a provider-computed attribute only -- it cannot
be set as an input (confirmed via the live provider schema; see SCOPE.md
"Provider gotchas"), so this module cannot force a flow to start in a
suspended state pending review.
EOT
 value = {
 for k, v in aws_appflow_flow.this: k => {
 id = v.id
 arn = v.arn
 name = v.name
 flow_status = v.flow_status
 tags_all = v.tags_all
 }
 }
}

###############################################################################
# Primary outputs (id + arn) -- convenience top-level maps for the common case
# of a caller wiring a single flow/profile's identity into another module.
###############################################################################

output "flow_arns" {
 description = "Map of flow key -> ARN (arn:aws:appflow:<region>:<account>:flow/<name>) -- the cross-resource reference type. Consumed by IAM policy Resource blocks scoping appflow:* actions, and by CloudWatch/EventBridge wiring on flow-status-change monitoring."
 value = { for k, v in aws_appflow_flow.this: k => v.arn }
}

output "connector_profile_arns" {
 description = "Map of connector profile key -> ARN (arn:aws:appflow:<region>:<account>:connectorprofile/<name>) -- the cross-resource reference type. Consumed by IAM policy Resource blocks scoping appflow:UseConnectorProfile / appflow:DescribeConnectorProfiles."
 value = { for k, v in aws_appflow_connector_profile.this: k => v.arn }
}

###############################################################################
# Tags
###############################################################################

output "tags_all" {
 description = "Map of flow key -> all tags on that aws_appflow_flow, including those inherited from provider default_tags (resource tags win on key conflict). Connector profiles have no tags_all -- the resource type has no tags attribute."
 value = { for k, v in aws_appflow_flow.this: k => v.tags_all }
}
