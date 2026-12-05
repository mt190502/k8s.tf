## ============================================================================================= ##
#  modules/manifests/core/kube-prometheus-stack/secret.tf                                         #
#                                                                                                 #
#  objstore.yml shared by the Prometheus thanos sidecar and the whole Thanos stack                #
#  (core/thanos deploys into the monitoring namespace and consumes this same secret);             #
#  the credentials come from manifests.core.kube_prometheus_stack.secrets.thanos_objstore.        #
## ============================================================================================= ##
resource "kubernetes_secret_v1" "thanos_objstore" {
  count = (var.enabled && var.config.thanos_sidecar) ? 1 : 0

  metadata {
    name      = "thanos-objstore"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }

  data = {
    "objstore.yml" = yamlencode({
      type = "S3"
      config = {
        bucket     = var.config.thanos_bucket
        endpoint   = var.config.thanos_endpoint
        access_key = try(var.secrets.thanos_objstore.access_key, "")
        secret_key = try(var.secrets.thanos_objstore.secret_key, "")
        insecure   = true
      }
    })
  }
}
