## ============================================================================================= ##
#  modules/manifests/core/descheduler/helm.tf                                                     #
## ============================================================================================= ##
resource "helm_release" "this" {
  name            = "descheduler"
  repository      = "https://kubernetes-sigs.github.io/descheduler/"
  chart           = "descheduler"
  version         = "0.37.0"
  namespace       = data.kubernetes_namespace_v1.this.metadata[0].name
  upgrade_install = true
  set = [
    { name = "deschedulerPolicyAPIVersion", value = "descheduler/v1alpha2", },
    { name = "deschedulerPolicy.nodeSelector", value = "!node-role.kubernetes.io/control-plane", },
    { name = "deschedulingInterval", value = var.config.descheduling_interval, },
    { name = "kind", value = "Deployment", },
    { name = "leaderElection.enabled", value = "true", },
    { name = "replicas", value = var.config.replicas, },
    { name = "service.enabled", value = "true", },
    { name = "serviceMonitor.enabled", value = "true", }
  ]
  values = [yamlencode({
    deschedulerPolicy = {
      profiles = [
        {
          name = "default"
          pluginConfig = [
            {
              name = "DefaultEvictor"
              args = {
                minReplicas = 2
                podProtections = {
                  defaultDisabled = [
                    "PodsWithLocalStorage",
                  ]
                  extraEnabled = [
                    "PodsWithPVC",
                    "PodsWithoutPDB",
                  ]
                }
              }
            },
            {
              name = "LowNodeUtilization"
              args = {
                thresholds = {
                  cpu    = 70
                  memory = 65
                  pods   = 35
                }
                targetThresholds = {
                  cpu    = 75
                  memory = 70
                  pods   = 40
                }
                numberOfNodes = 0
                evictableNamespaces = {
                  exclude = [
                    "kube-system",
                    "cert-manager",
                    "longhorn-system",
                    "traefik-system",
                    "cnpg-system",
                  ]
                }
              }
            },
            {
              name = "RemoveDuplicates"
              args = {
                excludeOwnerKinds = [
                  "StatefulSet",
                ]
              }
            },
          ]
          plugins = {
            balance = {
              enabled = [
                "LowNodeUtilization",
                "RemoveDuplicates",
              ]
            }
          }
        },
      ]
    }
    tolerations = [
      {
        key      = "node-role.kubernetes.io/control-plane"
        operator = "Exists"
        effect   = "NoSchedule"
      }
    ]
    nodeSelector = {
      "node-role.kubernetes.io/control-plane" = ""
    }
    affinity = {
      podAntiAffinity = {
        preferredDuringSchedulingIgnoredDuringExecution = [
          {
            weight = 100
            podAffinityTerm = {
              labelSelector = {
                matchLabels = {
                  "app.kubernetes.io/name" = "descheduler"
                }
              }
              topologyKey = "kubernetes.io/hostname"
            }
          }
        ]
      }
    }
  })]
  depends_on = [data.kubernetes_namespace_v1.this]
}
