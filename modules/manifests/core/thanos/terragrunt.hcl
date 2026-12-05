## ============================================================================================= ##
#  modules/manifests/core/thanos/terragrunt.hcl                                                   #
#                                                                                                 #
#  Terragrunt wrapper for the thanos-community thanos helm chart (Query + Store Gateway +         #
#  Compactor).                                                                                    #
#  Everything deploys into the monitoring namespace (from kube-prometheus-stack); the objstore    #
#  secret is the single copy owned by core/kube-prometheus-stack, and query discovers the         #
#  Prometheus sidecars via the thanos-discovery DNS service (additionalEndpoints).                #
#  Config is provided from stack values.                                                          #
#                                                                                                 #
#  Apply order: kube-prometheus-stack/pre -> kube-prometheus-stack -> [thanos]                    #
## ============================================================================================= ##
include "common" {
  path   = find_in_parent_folders("modules/common.hcl")
  expose = true
}

exclude {
  if      = !try(values.enabled, false)
  actions = ["all"]
}

terraform {
  source = "./"
}

generate "providers" {
  path      = "providers.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<-EOF
    provider "kubernetes" {
      config_path = "~/.kube/config"
    }
    provider "helm" {
      kubernetes = {
        config_path = "~/.kube/config"
      }
    }
  EOF
}

generate "versions" {
  path      = "versions.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<-EOF
    terraform {
      required_providers {
        kubernetes = { source = "hashicorp/kubernetes", version = "~> 3.6.0" }
        helm       = { source = "hashicorp/helm",       version = "~> 3.3.0" }
      }
    }
  EOF
}

## --------------------------------------------------------------------------------------------- ##
#  Dependencies -  enforce apply order and wire outputs from upstream modules as inputs.          #
## --------------------------------------------------------------------------------------------- ##
dependency "kube_prometheus_stack_pre" {
  config_path  = "../kube-prometheus-stack/pre"
  skip_outputs = true
}

dependency "kube_prometheus_stack" {
  config_path = "../kube-prometheus-stack"
  mock_outputs = {
    namespace = "monitoring"
  }
  mock_outputs_allowed_terraform_commands = include.common.locals.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = include.common.locals.mock_outputs_merge_strategy_with_state
}

inputs = {
  enabled = try(values.enabled, false)
  config = merge(
    try(values.config, {}),
    {
      monitoring_namespace = dependency.kube_prometheus_stack.outputs.namespace
    }
  )
  secrets = try(values.secrets, {})
}
