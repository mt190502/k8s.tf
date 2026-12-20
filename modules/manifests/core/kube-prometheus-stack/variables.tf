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
#      prometheus_hostname       --- VMSingle HTTPRoute hostname prefix                             #
#      storage_size              --- Volume size for Grafana                                        #
#      vmsingle_retention        --- Maximum time to retain VMSingle metrics                        #
#      vmsingle_storage_size     --- VMSingle TSDB PVC size                                         #
#      vlsingle_retention        --- Maximum time to retain VLSingle logs                           #
#      vlsingle_storage_size     --- VLSingle log storage PVC size                                  #
## =============================================================================================== ##
variable "enabled" {
  description = "Enable this module"
  type        = bool
  default     = false
}

variable "config" {
  description = "Application configuration"
  type = object({
    alertmanager_hostname    = optional(string, "alertmanager.srv")
    basic_auth               = optional(bool, false)
    domain                   = optional(string)
    gateway_name             = optional(string)
    gateway_namespace        = optional(string)
    gotify_enabled           = optional(bool, false)
    gotify_bridge_endpoints  = optional(map(string), {})
    discord_adapter_endpoint = optional(string, "")
    hostname                 = optional(string)
    preferred_gateway        = optional(string, "cilium")
    prometheus_hostname      = optional(string, "prometheus.srv")
    storage_size             = optional(string, "1Gi")
    vmsingle_retention       = optional(string, "7d")
    vmsingle_storage_size    = optional(string, "5Gi")
    vlsingle_retention       = optional(string, "30d")
    vlsingle_storage_size    = optional(string, "2Gi")
  })
  default = {}
}

variable "secrets" {
  description = "Application secrets"
  type        = map(map(string))
  sensitive   = true
  default     = {}
}
