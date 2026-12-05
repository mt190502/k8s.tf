## ============================================================================================= ##
#  modules/manifests/core/thanos/helm.tf                                                          #
#                                                                                                 #
#  Thanos Query (serves the union of the live sidecar and the S3 history via the                  #
#  Store Gateway), Store Gateway (S3 -> StoreAPI) and Compactor (bucket retention                 #
#  and downsampling), deployed into the monitoring namespace. Query discovers the                 #
#  Prometheus sidecars via a static dnssrv endpoint (thanos-discovery service) and                #
#  the in-chart Store Gateway through the chart's autogen endpoints.                              #
## ============================================================================================= ##

resource "helm_release" "this" {
  name            = "thanos"
  repository      = "https://thanos-community.github.io/helm-charts"
  chart           = "thanos"
  version         = "0.54.1"
  namespace       = var.config.monitoring_namespace
  upgrade_install = true

  set = [
    { name = "compactor.enabled", value = true },
    { name = "compactor.persistence.enabled", value = false },
    { name = "global.objstore.createSecret", value = false },
    { name = "global.serviceMonitor.enabled", value = true },
    { name = "query.endpoints.autogen.enabled", value = true },
    { name = "receive.enabled", value = false },
    { name = "storegateway.enabled", value = true },
    { name = "storegateway.persistence.enabled", value = false },
  ]

  values = [yamlencode({
    compactor = {
      retention = {
        resolutionRaw = var.config.retention_resolution_raw
        resolution5m  = var.config.retention_resolution_5m
        resolution1h  = var.config.retention_resolution_1h
      }
      resources = {
        requests = {
          cpu    = "100m"
          memory = "512Mi"
        }
        limits = {
          memory = "2Gi"
        }
      }
    }
    query = {
      endpoints = {
        static = [
          "dnssrv+_grpc._tcp.${var.config.sidecars_service}.${var.config.monitoring_namespace}.svc.cluster.local",
        ]
      }
      resources = {
        requests = {
          cpu    = "100m"
          memory = "256Mi"
        }
        limits = {
          memory = "1Gi"
        }
      }
    }
    storegateway = {
      resources = {
        requests = {
          cpu    = "100m"
          memory = "256Mi"
        }
        limits = {
          memory = "2Gi"
        }
      }
    }
  })]
}
