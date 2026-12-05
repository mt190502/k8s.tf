## =============================================================================================== ##
#  modules/manifests/core/kube-prometheus-stack/variables.tf                                        #
#                                                                                                   #
#    enabled                     --- Enable this module                                             #
#    config                      --- Configuration object                                           #
#      alertmanager_hostname     --- Alertmanager HTTPRoute hostname prefix                         #
#      basic_auth                --- Enable basic authentication for Grafana (only with Traefik)    #
#      domain                    --- Base domain for HTTPRoute hostname                             #
#      gateway_name              --- Gateway name (from cert-manager)                               #
#      gateway_namespace         --- Gateway namespace (from cert-manager)                          #
#      gotify_enabled            --- Enable Alertmanager -> Gotify webhook receivers                # 
#      gotify_bridge_endpoints   --- Map of bridge name -> webhook URL (e.g., {loki="http://..."})  #       
#      discord_adapter_endpoint  --- Discord webhook endpoint hosted by the Gotify notification Pod #
#      hostname                  --- HTTPRoute hostname subdomain (e.g., "app" -> app.{domain})     #
#      preferred_gateway         --- Preferred Gateway for basic auth (e.g., "traefik")             #
#      prometheus_retention      --- Maximum time to retain Prometheus metrics                      #
#      prometheus_hostname       --- Prometheus HTTPRoute hostname prefix                           #
#      prometheus_retention_size --- Maximum Prometheus TSDB block size                             #
#      prometheus_storage_class  --- StorageClass for the Prometheus TSDB PVC                       #
#      prometheus_storage_size   --- Prometheus TSDB PVC size                                       #
#      prometheus_node           --- Preferred node hostname for the Prometheus pod (soft)          #
#      storage_size              --- Volume size for Grafana                                        #
#      thanos_bucket            --- Bucket for Thanos sidecar blocks (S3-compatible)                #
#      thanos_endpoint          --- Bucket endpoint host:port (plain HTTP via insecure)             #
#      thanos_sidecar           --- Enable the Prometheus thanos sidecar (requires core/thanos)     #
## =============================================================================================== ##
variable "enabled" {
  description = "Enable this module"
  type        = bool
  default     = false
}

variable "config" {
  description = "Application configuration"
  type = object({
    alertmanager_hostname     = optional(string, "alertmanager.srv")
    basic_auth                = optional(bool, false)
    domain                    = optional(string)
    gateway_name              = optional(string)
    gateway_namespace         = optional(string)
    gotify_enabled            = optional(bool, false)
    gotify_bridge_endpoints   = optional(map(string), {})
    discord_adapter_endpoint  = optional(string, "")
    hostname                  = optional(string)
    preferred_gateway         = optional(string, "cilium")
    prometheus_hostname       = optional(string, "prometheus.srv")
    prometheus_node           = optional(string)
    prometheus_retention      = optional(string, "7d")
    prometheus_retention_size = optional(string, "6GB")
    prometheus_storage_size   = optional(string, "8Gi")
    storage_size              = optional(string, "1Gi")
    thanos_bucket             = optional(string, "thanos")
    thanos_endpoint           = optional(string)
    thanos_sidecar            = optional(bool, false)
  })
  default = {}
}

variable "secrets" {
  description = "Application secrets"
  type        = map(map(string))
  sensitive   = true
  default     = {}
}