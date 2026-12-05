## ============================================================================================= ##
#  modules/manifests/core/thanos/variables.tf                                                     #
#                                                                                                 #
#    enabled                   --- Enable this module                                             #
#    config                    --- Configuration object                                           #
#      bucket                  --- Object storage bucket for Thanos blocks                        #
#      endpoint                --- Object storage endpoint (host:port, plain HTTP via insecure)   #
#      retention_resolution_raw --- Compactor raw resolution retention (bucket size bound)        #
#      retention_resolution_5m  --- Compactor 5m downsampled resolution retention                 #
#      retention_resolution_1h  --- Compactor 1h downsampled resolution retention                 #
#      sidecars_service        --- DNS service of the Prometheus thanos sidecars                  #
#      monitoring_namespace    --- Namespace to deploy into (monitoring, from kps output)         #
## ============================================================================================= ##
variable "enabled" {
  description = "Enable this module"
  type        = bool
  default     = false
}

variable "config" {
  description = "Application configuration"
  type = object({
    bucket                   = optional(string, "thanos")
    endpoint                 = optional(string)
    retention_resolution_raw = optional(string, "30d")
    retention_resolution_5m  = optional(string, "30d")
    retention_resolution_1h  = optional(string, "10y")
    sidecars_service         = optional(string, "kube-prometheus-stack-thanos-discovery")
    monitoring_namespace     = optional(string, "monitoring")
  })
  default = {}
}
