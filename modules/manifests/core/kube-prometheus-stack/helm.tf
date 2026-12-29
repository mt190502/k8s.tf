## ============================================================================================= ##
#  modules/manifests/core/kube-prometheus-stack/helm.tf                                           #
## ============================================================================================= ##
locals {
  gotify_info_routes = var.config.gotify_enabled ? [
    for name, endpoint in var.config.gotify_bridge_endpoints : {
      receiver = "gotify-${name}"
      matchers = ["severity=\"info\""]
      continue = true
    } if name == "alertmanager-info"
  ] : []
  gotify_regular_routes = var.config.gotify_enabled ? [
    for name, endpoint in var.config.gotify_bridge_endpoints : {
      receiver = "gotify-${name}"
      matchers = ["severity!=\"info\""]
      continue = true
    } if name != "loki" && name != "alertmanager-info"
  ] : []
  discord_adapter_enabled = trimspace(var.config.discord_adapter_endpoint) != ""
  alert_subtree = concat(
    local.discord_adapter_enabled ? [{
      receiver = "discord"
      continue = true
    }] : [],
    local.gotify_info_routes,
    local.gotify_regular_routes,
    [{ receiver = "null" }]
  )
  alert_subtree_no_info = concat(
    local.discord_adapter_enabled ? [{
      receiver = "discord"
      continue = true
    }] : [],
    local.gotify_regular_routes,
    [{ receiver = "null" }]
  )

  namespace    = kubernetes_namespace_v1.this.metadata[0].name
  release_name = "victoria-metrics"

  # renovate: datasource=github-tags depName=VictoriaMetrics/VictoriaMetrics
  vm_ref = "v1.159.0"

  # renovate: datasource=github-tags depName=VictoriaMetrics/VictoriaLogs
  vl_ref = "v1.57.0"

  # renovate: datasource=github-tags depName=VictoriaMetrics/operator
  vm_operator_ref = "v0.76.0"

  # renovate: datasource=github-tags depName=prometheus-operator/kube-prometheus
  kube_prometheus_ref = "v0.19.0"

  # renovate: datasource=github-tags depName=dotdc/grafana-dashboards-kubernetes
  k8s_dashboards_ref = "v3.4.0"

  # rfmoz/grafana-dashboards has no git tags, so the source is pinned to a commit
  # hash without a renovate comment (renovate cannot track untagged commits).
  node_exporter_full_ref = "974cb9ef80d97ca45e084de717bb42b9307b347f"
}

resource "helm_release" "this" {
  name            = local.release_name
  repository      = "https://victoriametrics.github.io/helm-charts"
  chart           = "victoria-metrics-k8s-stack"
  version         = "0.102.0"
  namespace       = kubernetes_namespace_v1.this.metadata[0].name
  wait            = false
  skip_crds       = false
  upgrade_install = true
  set = [
    { name = "alertmanager.route.apiVersion", value = "gateway.networking.k8s.io/v1", },
    { name = "alertmanager.route.enabled", value = "true", },
    { name = "alertmanager.route.hostnames[0]", value = "${var.config.alertmanager_hostname}.${var.config.domain}", },
    { name = "alertmanager.route.kind", value = "HTTPRoute", },
    { name = "alertmanager.route.matches[0].path.type", value = "PathPrefix", },
    { name = "alertmanager.route.matches[0].path.value", value = "/", },
    { name = "alertmanager.route.parentRefs[0].name", value = var.config.gateway_name, },
    { name = "alertmanager.route.parentRefs[0].namespace", value = var.config.gateway_namespace, },
    { name = "alertmanager.route.parentRefs[0].sectionName", value = "srv-websecure", },
    { name = "alertmanager.spec.externalURL", value = "http://vmalertmanager-vm.${local.namespace}.svc.cluster.local:9093", },
    { name = "alertmanager.spec.resources.limits.memory", value = "64Mi", },
    { name = "alertmanager.spec.resources.requests.cpu", value = "10m", },
    { name = "alertmanager.spec.resources.requests.memory", value = "48Mi", },
    { name = "fullnameOverride", value = "vm", },
    { name = "global.cluster.dnsDomain", value = "cluster.local", },
    { name = "grafana.deploymentStrategy.type", value = "Recreate", },
    { name = "grafana.downloadDashboards.resources.limits.memory", value = "32Mi", },
    { name = "grafana.downloadDashboards.resources.requests.cpu", value = "10m", },
    { name = "grafana.downloadDashboards.resources.requests.memory", value = "16Mi", },
    { name = "grafana.initChownData.resources.limits.memory", value = "32Mi", },
    { name = "grafana.initChownData.resources.requests.cpu", value = "10m", },
    { name = "grafana.initChownData.resources.requests.memory", value = "16Mi", },
    { name = "grafana.persistence.accessModes[0]", value = "ReadWriteOnce", },
    { name = "grafana.persistence.enabled", value = "true", },
    { name = "grafana.persistence.size", value = var.config.storage_size, },
    { name = "grafana.resources.limits.memory", value = "1312Mi", },
    { name = "grafana.resources.requests.cpu", value = "25m", },
    { name = "grafana.resources.requests.memory", value = "352Mi", },
    { name = "grafana.route.main.apiVersion", value = "gateway.networking.k8s.io/v1", },
    { name = "grafana.route.main.enabled", value = "true", },
    { name = "grafana.route.main.hostnames[0]", value = "${var.config.hostname}.${var.config.domain}", },
    { name = "grafana.route.main.kind", value = "HTTPRoute", },
    { name = "grafana.route.main.matches[0].path.type", value = "PathPrefix", },
    { name = "grafana.route.main.matches[0].path.value", value = "/", },
    { name = "grafana.route.main.parentRefs[0].name", value = var.config.gateway_name, },
    { name = "grafana.route.main.parentRefs[0].namespace", value = var.config.gateway_namespace, },
    { name = "grafana.sidecar.dashboards.folder", value = "/tmp/dashboards", },
    { name = "grafana.sidecar.dashboards.provider.name", value = "sidecarProvider", },
    { name = "grafana.sidecar.dashboards.searchNamespace", value = "ALL", },
    { name = "grafana.sidecar.resources.limits.memory", value = "128Mi", },
    { name = "grafana.sidecar.resources.requests.cpu", value = "10m", },
    { name = "grafana.sidecar.resources.requests.memory", value = "96Mi", },
    { name = "grafana.testFramework.enabled", value = "false", },
    { name = "internal.vmauth.spec.resources.limits.memory", value = "128Mi", },
    { name = "internal.vmauth.spec.resources.requests.cpu", value = "10m", },
    { name = "internal.vmauth.spec.resources.requests.memory", value = "32Mi", },
    { name = "kube-state-metrics.resources.limits.memory", value = "256Mi", },
    { name = "kube-state-metrics.resources.requests.cpu", value = "10m", },
    { name = "kube-state-metrics.resources.requests.memory", value = "64Mi", },
    { name = "kubeEtcd.enabled", value = "false", },
    { name = "kubeProxy.enabled", value = "false", },
    { name = "prometheus-node-exporter.resources.limits.memory", value = "32Mi", },
    { name = "prometheus-node-exporter.resources.requests.cpu", value = "10m", },
    { name = "prometheus-node-exporter.resources.requests.memory", value = "16Mi", },
    { name = "vlagent.enabled", value = "true", },
    { name = "vlagent.spec.resources.limits.memory", value = "512Mi", },
    { name = "vlagent.spec.resources.requests.cpu", value = "50m", },
    { name = "vlagent.spec.resources.requests.memory", value = "128Mi", },
    { name = "vlsingle.enabled", value = "true", },
    { name = "vlsingle.spec.resources.limits.memory", value = "1Gi", },
    { name = "vlsingle.spec.resources.requests.cpu", value = "50m", },
    { name = "vlsingle.spec.resources.requests.memory", value = "128Mi", },
    { name = "vlsingle.spec.retentionPeriod", value = var.config.vlsingle_retention, },
    { name = "vlsingle.spec.storage.resources.requests.storage", value = var.config.vlsingle_storage_size, },
    { name = "vlsingle.spec.storage.storageClassName", value = "longhorn", },
    { name = "vmagent.spec.resources.limits.memory", value = "1Gi", },
    { name = "vmagent.spec.resources.requests.cpu", value = "200m", },
    { name = "vmagent.spec.resources.requests.memory", value = "256Mi", },
    { name = "vmagent.spec.scrapeInterval", value = "30s", },
    { name = "vmalert.spec.resources.limits.memory", value = "512Mi", },
    { name = "vmalert.spec.resources.requests.cpu", value = "50m", },
    { name = "vmalert.spec.resources.requests.memory", value = "128Mi", },
    { name = "vmsingle.route.apiVersion", value = "gateway.networking.k8s.io/v1", },
    { name = "vmsingle.route.enabled", value = "true", },
    { name = "vmsingle.route.hostnames[0]", value = "${var.config.prometheus_hostname}.${var.config.domain}", },
    { name = "vmsingle.route.kind", value = "HTTPRoute", },
    { name = "vmsingle.route.matches[0].path.type", value = "PathPrefix", },
    { name = "vmsingle.route.matches[0].path.value", value = "/", },
    { name = "vmsingle.route.parentRefs[0].name", value = var.config.gateway_name, },
    { name = "vmsingle.route.parentRefs[0].namespace", value = var.config.gateway_namespace, },
    { name = "vmsingle.route.parentRefs[0].sectionName", value = "srv-websecure", },
    { name = "vmsingle.spec.resources.limits.memory", value = "2Gi", },
    { name = "vmsingle.spec.resources.requests.cpu", value = "250m", },
    { name = "vmsingle.spec.resources.requests.memory", value = "512Mi", },
    { name = "vmsingle.spec.retentionPeriod", value = var.config.vmsingle_retention, },
    { name = "vmsingle.spec.storage.resources.requests.storage", value = var.config.vmsingle_storage_size, },
    { name = "vmsingle.spec.storage.storageClassName", value = "longhorn", },
  ]
  values = [sensitive(yamlencode({
    alertmanager = {
      config = {
        global = {
          resolve_timeout = "5m"
        }
        inhibit_rules = [
          {
            source_matchers = ["severity=\"warning\""]
            target_matchers = ["severity=\"info\""]
            equal           = ["namespace"]
          },
        ]
        route = {
          receiver        = "null"
          group_by        = ["alertname", "namespace", "severity"]
          group_wait      = "30s"
          group_interval  = "5m"
          repeat_interval = "15m"
          routes = concat(
            [{
              matchers = ["alertname=\"Watchdog\""]
              receiver = "null"
            }],
            [{
              matchers = ["alertname=\"InfoInhibitor\""]
              receiver = "null"
            }],
            [{
              matchers        = ["alertname=\"LonghornVolumeNearlyFull\""]
              repeat_interval = "24h"
              routes          = local.alert_subtree
            }],
            [{
              matchers        = ["alertname=\"LonghornVolumeSpaceUsageHigh\""]
              repeat_interval = "3h"
              routes          = local.alert_subtree
            }],
            [{
              matchers        = ["alertname=~\"Miniflux.*\""]
              repeat_interval = "6h"
              routes          = local.alert_subtree
            }],
            [{
              matchers        = ["alertname=\"TraefikHighLatency\""]
              repeat_interval = "1h"
              routes          = local.alert_subtree
            }],
            [{
              matchers        = ["alertname=\"TrivyImageCriticalVulnerabilities\""]
              repeat_interval = "6h"
              routes          = local.alert_subtree_no_info
            }],
            local.discord_adapter_enabled ? [{
              receiver = "discord"
              continue = true
            }] : [],
            var.config.gotify_enabled ? [
              for name, endpoint in var.config.gotify_bridge_endpoints : {
                receiver = "gotify-${name}"
                matchers = ["alertname=\"LokiErrorLog\""]
              } if name == "loki"
            ] : [],
            local.gotify_info_routes,
            local.gotify_regular_routes
          )
        }
        receivers = concat(
          [{ name = "null" }],
          local.discord_adapter_enabled ? [{
            name = "discord"
            webhook_configs = [{
              url           = var.config.discord_adapter_endpoint
              send_resolved = true
            }]
          }] : [],
          var.config.gotify_enabled ? [
            for name, endpoint in var.config.gotify_bridge_endpoints : {
              name = "gotify-${name}"
              webhook_configs = [{
                url           = endpoint
                send_resolved = true
              }]
            }
          ] : []
        )
      }
    }
    defaultRules = {
      rules = {
        CPUThrottlingHigh    = { enabled = false }
        NodeDiskIOSaturation = { enabled = false }
      }
      groups = {
        "kube-apiserver-burnrate.rules"  = { enabled = false }
        "kube-apiserver-histogram.rules" = { enabled = false }
        "kube-apiserver-slos"            = { enabled = false }
      }
      sources = {
        etcd           = { enabled = false }
        vmcluster      = { enabled = false }
        victoriatraces = { enabled = false }
        vthealth       = { enabled = false }
        alertmanager = {
          url = "https://raw.githubusercontent.com/prometheus-operator/kube-prometheus/${local.kube_prometheus_ref}/manifests/alertmanager-prometheusRule.yaml"
        }
        kubernetes-control-plane = {
          url = "https://raw.githubusercontent.com/prometheus-operator/kube-prometheus/${local.kube_prometheus_ref}/manifests/kubernetesControlPlane-prometheusRule.yaml"
        }
        kubernetes = {
          url = "https://raw.githubusercontent.com/prometheus-operator/kube-prometheus/${local.kube_prometheus_ref}/manifests/kubePrometheus-prometheusRule.yaml"
        }
        kube-state-metrics = {
          url = "https://raw.githubusercontent.com/prometheus-operator/kube-prometheus/${local.kube_prometheus_ref}/manifests/kubeStateMetrics-prometheusRule.yaml"
        }
        node-exporter = {
          url = "https://raw.githubusercontent.com/prometheus-operator/kube-prometheus/${local.kube_prometheus_ref}/manifests/nodeExporter-prometheusRule.yaml"
        }
        vlagent = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/VictoriaLogs/${local.vl_ref}/deployment/docker/rules/alerts-vlagent.yml"
        }
        vlhealth = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/VictoriaLogs/${local.vl_ref}/deployment/docker/rules/alerts-health.yml"
        }
        victorialogs = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/VictoriaLogs/${local.vl_ref}/deployment/docker/rules/alerts-vlogs.yml"
        }
        vmhealth = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/VictoriaMetrics/${local.vm_ref}/deployment/docker/rules/alerts-health.yml"
        }
        vmagent = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/VictoriaMetrics/${local.vm_ref}/deployment/docker/rules/alerts-vmagent.yml"
        }
        vmalert = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/VictoriaMetrics/${local.vm_ref}/deployment/docker/rules/alerts-vmalert.yml"
        }
        vmsingle = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/VictoriaMetrics/${local.vm_ref}/deployment/docker/rules/alerts-single-node.yml"
        }
        vmoperator = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/operator/${local.vm_operator_ref}/config/alerting/vmoperator-rules.yaml"
        }
      }
    }
    defaultDashboards = {
      dashboards = {
        k8s-resources-cluster             = { enabled = true }
        k8s-resources-namespace           = { enabled = true }
        k8s-resources-node                = { enabled = true }
        k8s-resources-nodes-overview      = { enabled = true }
        k8s-resources-pod                 = { enabled = true }
        k8s-resources-workload            = { enabled = true }
        k8s-resources-workloads-namespace = { enabled = true }
        node-cluster-rsrc-use             = { enabled = true }
        node-rsrc-use                     = { enabled = true }
        nodes                             = { enabled = true }
        persistentvolumesusage            = { enabled = true }
      }
      sources = {
        etcd                          = { enabled = false }
        victoriatraces-cluster        = { enabled = false }
        victoriatraces-single-node    = { enabled = false }
        victorialogs-cluster          = { enabled = false }
        victoriametrics-cluster       = { enabled = false }
        victoriametrics-backupmanager = { enabled = false }
        victorialogs-single-node = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/VictoriaLogs/${local.vl_ref}/dashboards/victorialogs.json"
        }
        victorialogs-vlagent = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/VictoriaLogs/${local.vl_ref}/dashboards/vlagent.json"
        }
        victoriametrics-single-node = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/VictoriaMetrics/${local.vm_ref}/dashboards/victoriametrics.json"
        }
        victoriametrics-vmagent = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/VictoriaMetrics/${local.vm_ref}/dashboards/vmagent.json"
        }
        victoriametrics-vmalert = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/VictoriaMetrics/${local.vm_ref}/dashboards/vmalert.json"
        }
        victoriametrics-operator = {
          url = "https://raw.githubusercontent.com/VictoriaMetrics/VictoriaMetrics/${local.vm_ref}/dashboards/operator.json"
        }
        kubernetes-views-global = {
          url = "https://raw.githubusercontent.com/dotdc/grafana-dashboards-kubernetes/${local.k8s_dashboards_ref}/dashboards/k8s-views-global.json"
        }
        kubernetes-views-namespaces = {
          url = "https://raw.githubusercontent.com/dotdc/grafana-dashboards-kubernetes/${local.k8s_dashboards_ref}/dashboards/k8s-views-namespaces.json"
        }
        kubernetes-views-pods = {
          url = "https://raw.githubusercontent.com/dotdc/grafana-dashboards-kubernetes/${local.k8s_dashboards_ref}/dashboards/k8s-views-pods.json"
        }
        kubernetes-views-nodes = {
          url = "https://raw.githubusercontent.com/dotdc/grafana-dashboards-kubernetes/${local.k8s_dashboards_ref}/dashboards/k8s-views-nodes.json"
        }
        kubernetes-system-coredns = {
          url = "https://raw.githubusercontent.com/dotdc/grafana-dashboards-kubernetes/${local.k8s_dashboards_ref}/dashboards/k8s-system-coredns.json"
        }
        kubernetes-system-api-server = {
          url = "https://raw.githubusercontent.com/dotdc/grafana-dashboards-kubernetes/${local.k8s_dashboards_ref}/dashboards/k8s-system-api-server.json"
        }
        node-exporter-full = {
          url = "https://raw.githubusercontent.com/rfmoz/grafana-dashboards/${local.node_exporter_full_ref}/prometheus/node-exporter-full.json"
        }
        kube-prometheus = {
          url = "https://raw.githubusercontent.com/prometheus-operator/kube-prometheus/${local.kube_prometheus_ref}/manifests/grafana-dashboardDefinitions.yaml"
        }
      }
    }
    defaultDatasources = {
      victoriametrics = {
        datasources = [
          {
            name      = "VM"
            type      = "prometheus"
            access    = "proxy"
            uid       = "prometheus"
            isDefault = true
          },
        ]
      }
      alertmanager = {
        datasources = [
          {
            name   = "Alertmanager"
            access = "proxy"
            uid    = "alertmanager"
            jsonData = {
              implementation = "prometheus"
            }
          },
        ]
      }
      victorialogs = {
        datasources = [
          {
            name   = "VL"
            type   = "victoriametrics-logs-datasource"
            access = "proxy"
            uid    = "victorialogs"
            plugin = true
          },
        ]
      }
    }
    extraRules = {
      "loki-error-log" = {
        groups = [
          {
            name     = "loki-rules"
            type     = "vlogs"
            interval = "5m"
            rules = [
              {
                alert = "LokiErrorLog"
                expr  = <<-EOT
                kubernetes.pod_namespace:~".+"
                | unpack_logfmt
                | filter (
                    level:~"(?i)(error|fatal|panic)"
                    OR _msg:~"^[EF][0-9]{4}\\s+[0-9]{2}:[0-9]{2}:[0-9]{2}"
                    OR (
                      _msg:~"(?i)\\b(error|fatal|panic)\\b"
                      NOT _msg:~"^[EFIW][0-9]{4}\\s+[0-9]{2}:[0-9]{2}:[0-9]{2}"
                      NOT level:~"(?i)(info|warn|debug)"
                    )
                  )
                  and NOT (
                    _msg:~"(?i)query_hash=|timestamp too old|Handler timeout|context canceled|Post-timeout activity|Unhandled Error|write a (fallback )?JSON response|apiserver received an error"
                    OR msg:~"(?i)query_hash=|timestamp too old|Handler timeout|context canceled|Post-timeout activity|Unhandled Error|write a (fallback )?JSON response|apiserver received an error"
                    OR message:~"(?i)query_hash=|timestamp too old|Handler timeout|context canceled|Post-timeout activity|Unhandled Error|write a (fallback )?JSON response|apiserver received an error"
                  )
                | copy kubernetes.pod_namespace as namespace, kubernetes.pod_name as pod, kubernetes.container_name as container
                | stats by (namespace, pod, container) count() as error_logs
                | filter error_logs:>20
                EOT
                for   = "5m"
                labels = {
                  severity = "warning"
                }
                annotations = {
                  summary     = "Error log in {{ index .Labels \"namespace\" }}/{{ index .Labels \"pod\" }}"
                  description = "{{ $value }} error lines in the last 5 minutes on {{ index .Labels \"pod\" }}/{{ index .Labels \"container\" }} ({{ index .Labels \"namespace\" }})"
                }
              },
            ]
          },
        ]
      }
    }
    grafana = {
      plugins = [
        "victoriametrics-logs-datasource",
      ]
      datasources = {
        "00-delete-datasources.yaml" = {
          apiVersion = 1
          deleteDatasources = [
            {
              name  = "Loki"
              orgId = 1
            },
            {
              name  = "Prometheus"
              orgId = 1
            },
          ]
        }
      }
      dashboardProviders = {
        "dashboardproviders.yaml" = {
          apiVersion = 1
          providers = [
            {
              name            = "gnet"
              orgId           = 1
              folder          = ""
              type            = "file"
              disableDeletion = false
              editable        = true
              options = {
                path = "/var/lib/grafana/dashboards/gnet"
              }
            }
          ]
        }
      }
      dashboards = {
        gnet = {
          atlantis     = { gnetId = 23419, revision = 1, datasource = "VM", }
          cert_manager = { gnetId = 11001, revision = 1, datasource = "VM", }
          longhorn     = { gnetId = 13032, revision = 6, datasource = "VM", }
          traefik      = { gnetId = 17346, revision = 9, datasource = "VM", }
        }
      }
      route = {
        main = {
          filters = var.config.basic_auth && var.config.preferred_gateway == "traefik" ? [
            {
              type = "ExtensionRef"
              extensionRef = {
                group = "traefik.io"
                kind  = "Middleware"
                name  = "${local.release_name}-basic-auth"
              }
            }
          ] : []
        }
      }
    }
    kubeControllerManager = {
      vmScrape = {
        spec = {
          endpoints = [
            {
              bearerTokenFile = "/var/run/secrets/kubernetes.io/serviceaccount/token"
              port            = "http-metrics"
              scheme          = "https"
              tlsConfig = {
                insecureSkipVerify = true
              }
            },
          ]
        }
      }
    }
    kubeScheduler = {
      vmScrape = {
        spec = {
          endpoints = [
            {
              bearerTokenFile = "/var/run/secrets/kubernetes.io/serviceaccount/token"
              port            = "http-metrics"
              scheme          = "https"
              tlsConfig = {
                insecureSkipVerify = true
              }
            },
          ]
        }
      }
    }
    kubeApiServer = {
      vmScrape = {
        spec = {
          endpoints = [
            {
              bearerTokenFile = "/var/run/secrets/kubernetes.io/serviceaccount/token"
              port            = "https"
              scheme          = "https"
              tlsConfig = {
                caFile     = "/var/run/secrets/kubernetes.io/serviceaccount/ca.crt"
                serverName = "kubernetes"
              }
              metricRelabelConfigs = [
                {
                  action        = "drop"
                  regex         = "(etcd_request|apiserver_request_slo|apiserver_request_sli|apiserver_request)_duration_seconds_bucket;(0\\.15|0\\.2|0\\.3|0\\.35|0\\.4|0\\.45|0\\.6|0\\.7|0\\.8|0\\.9|1\\.25|1\\.5|1\\.75|2|3|3\\.5|4|4\\.5|6|7|8|9|15|20|40|45|50)(\\.0)?"
                  source_labels = ["__name__", "le"]
                },
                {
                  action        = "drop"
                  regex         = "^(apiserver_watch|apiserver_storage_list|apiserver_request_body_size|apiserver_response_sizes|etcd_request|informer_processing_latency).*_bucket$"
                  source_labels = ["__name__"]
                },
              ]
            }
          ]
          jobLabel          = "component"
          namespaceSelector = { matchNames = ["default"] }
          selector          = { matchLabels = { component = "apiserver", provider = "kubernetes" } }
        }
      }
    }
    syncJob = {
      resources = {
        requests = {
          cpu    = "10m"
          memory = "64Mi"
        }
        limits = {
          memory = "128Mi"
        }
      }
    }
    victoria-metrics-operator = {
      crds = {
        plain = true
      }
      operator = {
        disable_prometheus_converter = false
        enable_converter_ownership   = true
      }
      env = [
        {
          name  = "VM_CONFIG_RELOADER_REQUEST_CPU"
          value = "10m"
        },
        {
          name  = "VM_CONFIG_RELOADER_REQUEST_MEMORY"
          value = "16Mi"
        },
        {
          name  = "VM_CONFIG_RELOADER_LIMIT_MEMORY"
          value = "32Mi"
        },
      ]
      resources = {
        requests = {
          cpu    = "50m"
          memory = "48Mi"
        }
        limits = {
          memory = "128Mi"
        }
      }
    }
    vlagent = {
      spec = {
        tolerations = [
          {
            key      = "node-role.kubernetes.io/control-plane"
            operator = "Exists"
            effect   = "NoSchedule"
          },
        ]
      }
    }
    vlsingle = {
      spec = {
        retentionMaxDiskSpaceUsageBytes = "1610612736"
        storageMetadata = {
          labels = {
            "recurring-job.longhorn.io/source"                 = "enabled"
            "recurring-job-group.longhorn.io/no-recurring-job" = "enabled"
            "recurring-job-group.longhorn.io/trim"             = "enabled"
          }
        }
      }
    }
    vmagent = {
      spec = {
        inlineRelabelConfig = [
          {
            action        = "drop"
            regex         = "kubernetes_feature_enabled|node_nfs_.*|grafana_http_response_size_bytes_bucket"
            source_labels = ["__name__"]
          },
          {
            action        = "drop"
            regex         = "apiserver_(storage_list_.*|watch_events_.*|watch_list_.*|flowcontrol_(request_execution|priority_level_request_utilization|work_estimated_seats|request_wait_duration)_.*|admission_controller_admission_duration_seconds_bucket|longrunning_requests|storage_(size|objects|events_received).*|cache_list_.*)|apiextensions_openapi_.*|etcd_request(s_total|_duration_seconds_(sum|count))"
            source_labels = ["__name__"]
          },
          {
            action        = "drop"
            regex         = "prober_probe_duration_seconds_bucket|container_(blkio_device_usage_total|memory_failures_total|memory_events_.*|memory_failcnt|creation_time_seconds|health_state|last_seen|tasks_state|threads(_max)?|ulimits_soft|file_descriptors|sockets|processes|start_time_seconds|spec_.*)"
            source_labels = ["__name__"]
          },
          {
            action        = "drop"
            regex         = "longhorn_(rest_client_.*|workqueue_.*)_bucket|scheduler_(plugin_execution|event_handling|framework_extension_point)_duration_seconds_bucket|informer_processing_latency_seconds_bucket"
            source_labels = ["__name__"]
          },
          {
            action = "drop"
            if     = "{__name__=~\"workqueue_(work|queue)_duration_seconds_bucket\", job!=\"kube-controller-manager\"}"
          },
        ]
      }
    }
    vmsingle = {
      spec = {
        storageMetadata = {
          labels = {
            "recurring-job.longhorn.io/source"                 = "enabled"
            "recurring-job-group.longhorn.io/no-recurring-job" = "enabled"
            "recurring-job-group.longhorn.io/trim"             = "enabled"
          }
        }
      }
    }
  }))]
  depends_on = [kubernetes_namespace_v1.this]
}
