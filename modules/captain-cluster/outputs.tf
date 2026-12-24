# For callers that set gluekube_openbao_address. The caller writes the secret, so that this module
# doesn't add the vault provider to the lock file of every tenant.
output "gluekube_secret_path" {
  description = "Path under the KV mount to store gluekube_tfvars at: <github owner>/<tenant domain>/<environment>/config."
  value       = one([for name in keys(local.environment_map) : local.gluekube_secret_paths[name]])
}

output "gluekube_tfvars" {
  description = "Contents of the GlueKube .tfvars file. Null without provider_credentials."
  value       = one([for name in keys(local.environment_map) : try(module.generate_gluekube_creds[name].gluekube_tfvars, null)])
  sensitive   = true
}
