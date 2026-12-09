## ============================================================================================= ##
#  prod.values.hcl --- Single source of truth for the entire stack                                #
#                                                                                                 #
#  Edit this file to configure your cluster.                                                      #
#  Secrets (API tokens, keys) live in secrets.hcl (SOPS encrypted).                               #
## ============================================================================================= ##
locals {
  ## ============================================================================================= ##
  #  Infra Section --- cluster settings, node definitions, Talos options, firewall rules, etc.      #
  ## ============================================================================================= ##
  infra = {
    ## --------------------------------------------------------------------------------------------- ##
    #  Cluster identity                                                                               #
    ## --------------------------------------------------------------------------------------------- ##
    kubernetes = {
      cluster_name = "srv.mtaha.dev"
      cluster_url = {
        dns       = "mtaha.dev"         # base domain -> wildcard cert, hubble peer domain
        main      = "srv.mtaha.dev"     # LB / proxied A record
        apiserver = "k8s.srv.mtaha.dev" # controlplane endpoint
      }
      ipcfg = {
        pod = {
          ipv4 = "10.244.0.0/16"
          ipv6 = "2001:db8:42:0::/56"
        }
        service = {
          ipv4 = "10.96.0.0/12"
          ipv6 = "2001:db8:42:1::/112"
        }
      }
      nodes = [
        { name = "m1", role = "controlplane", taints = [] },
        { name = "m2", role = "controlplane", taints = [] },
        { name = "m3", role = "controlplane", taints = [] },
        { name = "w1", role = "worker", taints = [] },
        { name = "w2", role = "worker", taints = [] },
        { name = "w3", role = "worker", taints = [] },
      ]
      overwrite_dns     = false
      preferred_gateway = "traefik"
    }

    ## --------------------------------------------------------------------------------------------- ##
    #  Provider options                                                                               #
    ## --------------------------------------------------------------------------------------------- ##
    cloudflare = {
      enabled = true
    }
    hetzner = {
      enabled = true
      assignments = [
        {
          selector     = { role = "controlplane" }
          architecture = "amd64"
          locations    = ["hel1", "nbg1", "fsn1"]
          strategy     = "roundrobin"
        },
        {
          selector     = { role = "worker" }
          architecture = "amd64"
          locations    = ["hel1", "nbg1", "fsn1"]
          strategy     = "roundrobin"
        }
      ]
      firewall = {
        enabled = true
        rules = [
          {
            short_name  = "https"
            description = "Allow HTTPS traffic"
            protocol    = "tcp"
            direction   = "in"
            port        = "443"
            source_ips  = ["0.0.0.0/0", "::/0"]
          },
          {
            short_name  = "https-quic"
            description = "Allow HTTPS/QUIC traffic"
            protocol    = "udp"
            direction   = "in"
            port        = "443"
            source_ips  = ["0.0.0.0/0", "::/0"]
          },
          {
            short_name  = "nodeport-tcp"
            description = "Allow Kubernetes NodePort TCP range"
            protocol    = "tcp"
            direction   = "in"
            port        = "30000-32767"
            source_ips  = ["0.0.0.0/0", "::/0"]
          },
          {
            short_name  = "nodeport-udp"
            description = "Allow Kubernetes NodePort UDP range"
            protocol    = "udp"
            direction   = "in"
            port        = "30000-32767"
            source_ips  = ["0.0.0.0/0", "::/0"]
          },
          {
            short_name  = "tailscale"
            description = "Allow Tailscale peer connectivity bootstrap"
            protocol    = "udp"
            direction   = "in"
            port        = "41641"
            source_ips  = ["0.0.0.0/0", "::/0"]
          }
        ]
      }
      images = {
        amd64 = { id = "412483162", code = "cx33" }
      }
      private_network = {
        enabled = true
        cidr    = "10.0.0.0/16"
      }
    }
    tailscale = {
      enabled = true
    }
    talos = {
      dualstack = true
      kubespan  = false
      kubeprism = true
      contract  = "v1.12.0"
    }

    ## --------------------------------------------------------------------------------------------- ##
    #  Versions                                                                                       #
    ## --------------------------------------------------------------------------------------------- ##
    versions = {
      # renovate: datasource=github-releases depName=siderolabs/talos
      talos = "v1.14.8"
      # renovate: datasource=github-releases depName=siderolabs/kubelet
      kubernetes = "v1.37.4"
      # renovate: datasource=github-releases depName=cilium/cilium
      cilium = "1.20.5"
      # renovate: datasource=github-releases depName=kubernetes-sigs/metrics-server
      metrics_server = "v0.9.1"
      # renovate: datasource=github-releases depName=kubernetes-sigs/gateway-api
      gateway_api = "v1.7.0"
      # renovate: datasource=github-releases depName=kubernetes-csi/external-snapshotter
      external_snapshotter = "v8.7.1"
    }
  }

  ## ============================================================================================= ##
  #  Applications --- set enabled = false to skip deploying an app                                  #
  ## ============================================================================================= ##
  manifests = {
    apps = {
      anki = {
        enabled = true
        config = {
          hostname = "anki"
          resources = {
            limits = {
              cpu    = "50m"
              memory = "32Mi"
            }
            requests = {
              cpu    = "10m"
              memory = "16Mi"
            }
          }
          storage_size = "2Gi"
        }
      }
      silverbullet = {
        enabled = true
        config = {
          basic_auth   = true
          hostname     = "md"
          storage_size = "2Gi"
          mcp = {
            enabled = true
            public  = true
          }
          resources = {
            limits = {
              cpu    = "200m"
              memory = "512Mi"
            }
            requests = {
              cpu    = "25m"
              memory = "96Mi"
            }
          }
        }
      }
      hedgedoc = {
        enabled = false
        config = {
          basic_auth = true
          hostname   = "md"
          resources = {
            limits = {
              cpu    = "100m"
              memory = "256Mi"
            }
            requests = {
              cpu    = "25m"
              memory = "144Mi"
            }
          }
          storage_size = "1Gi"
          env = {
            CMD_ALLOW_ANONYMOUS       = "true"
            CMD_ALLOW_ANONYMOUS_EDITS = "true"
            CMD_DB_URL                = "sqlite:///data/database.sqlite"
            CMD_DOCUMENT_MAX_LENGTH   = "100000000"
            CMD_DOMAIN                = "md.mtaha.dev"
            CMD_PROTOCOL_USESSL       = "true"
            CMD_URL_ADDPORT           = "false"
          }
        }
      }
      miniflux = {
        enabled = true
        config = {
          env = {
            CLEANUP_ARCHIVE_READ_DAYS   = "30"
            CLEANUP_ARCHIVE_UNREAD_DAYS = "30"
            POLLING_LIMIT_PER_HOST      = "1"
          }
          hostname = "rss"
          pg = {
            limits = {
              cpu    = "500m"
              memory = "512Mi"
            }
            replicas = 1
            requests = {
              cpu    = "50m"
              memory = "272Mi"
            }
            storage_size = "2Gi"
          }
          replicas = 1
          resources = {
            limits = {
              cpu    = "100m"
              memory = "96Mi"
            }
            requests = {
              cpu    = "25m"
              memory = "48Mi"
            }
          }
        }
      }
      nightscout = {
        enabled = true
        config = {
          env = {
            ALARM_HIGH         = "off"
            ALARM_LOW          = "off"
            ALARM_URGENT_HIGH  = "off"
            ALARM_URGENT_LOW   = "off"
            AUTH_DEFAULT_ROLES = "readable"
            BG_HIGH            = "200"
            BG_LOW             = "60"
            BG_TARGET_BOTTOM   = "70"
            BG_TARGET_TOP      = "180"
            CUSTOM_TITLE       = "Taha's CGM"
            ENABLE             = "careportal iob cob cors rawbg"
            HOSTNAME           = "::"
            INSECURE_USE_HTTP  = "true"
            NODE_ENV           = "production"
            SHOW_PLUGINS       = "careportal iob cob cors dbsize basal"
            THEME              = "colorblindfriendly"
            TIME_FORMAT        = "24"
            TZ                 = "Europe/Istanbul"
          }
          hostname        = "t1d"
          ingress_hash_by = "$http_cf_connecting_ip"
          replicas        = 3
          mongo = {
            limits = {
              cpu    = "600m"
              memory = "960Mi"
            }
            replicas = 3
            requests = {
              cpu    = "150m"
              memory = "640Mi"
            }
            storage_size = "2Gi"
          }
          resources = {
            limits = {
              cpu    = "200m"
              memory = "544Mi"
            }
            requests = {
              cpu    = "20m"
              memory = "320Mi"
            }
          }
        }
      }
      picoshare = {
        enabled = true
        config = {
          hostname            = "link"
          max_expiration_days = 7
          retention_schedule  = "0 */6 * * *"
          storage_size        = "512Mi"
          resources = {
            limits = {
              memory = "256Mi"
            }
            requests = {
              cpu    = "50m"
              memory = "128Mi"
            }
          }
        }
      }
      radicale = {
        enabled = true
        config = {
          hostname = "dav"
          resources = {
            limits = {
              cpu    = "500m"
              memory = "96Mi"
            }
            requests = {
              cpu    = "10m"
              memory = "48Mi"
            }
          }
        }
      }
      redmine = {
        enabled = true
        config = {
          basic_auth = true
          hostname   = "red"
          resources = {
            limits = {
              cpu    = "1"
              memory = "1Gi"
            }
            requests = {
              cpu    = "250m"
              memory = "250Mi"
            }
          }
          task_sync_adapter = {
            calendar_delete_close    = true
            enabled                  = true
            redmine_closed_status_id = 6
            redmine_project          = "tasks"
            radicale_calendar        = "c0cdd77a-af63-ec57-d840-dd8e07853cef"
            resources = {
              limits = {
                cpu    = "250m"
                memory = "256Mi"
              }
              requests = {
                cpu    = "10m"
                memory = "64Mi"
              }
            }
            sync_interval_seconds = 10
          }
          pg = {
            limits = {
              cpu    = "500m"
              memory = "512Mi"
            }
            replicas = 3
            requests = {
              cpu    = "100m"
              memory = "256Mi"
            }
            storage_size = "4Gi"
          }
        }
      }
      slimserve = {
        enabled = true
        config = {
          bucket_name = "files"
          replicas    = 3
          hostname    = "files"
          s3_endpoint = "http://100.100.30.2:3900"
          s3_region   = "us-east-1"
          resources = {
            limits = {
              cpu    = "250m"
              memory = "768Mi"
            }
            requests = {
              cpu    = "10m"
              memory = "128Mi"
            }
          }
        }
      }
      syncstorage_rs = {
        enabled = true
        config = {
          hostname = "ffsync"
          pg = {
            limits = {
              cpu    = "500m"
              memory = "512Mi"
            }
            replicas = 1
            requests = {
              cpu    = "50m"
              memory = "112Mi"
            }
            storage_size = "1Gi"
          }
          resources = {
            limits = {
              cpu    = "50m"
              memory = "96Mi"
            }
            requests = {
              cpu    = "10m"
              memory = "64Mi"
            }
          }
        }
      }
      umami = {
        enabled = true
        config = {
          hostname = "umami"
          pg = {
            limits = {
              cpu    = "750m"
              memory = "512Mi"
            }
            replicas = 2
            requests = {
              cpu    = "100m"
              memory = "192Mi"
            }
            storage_size = "2Gi"
          }
          resources = {
            limits = {
              cpu    = "100m"
              memory = "512Mi"
            }
            requests = {
              cpu    = "25m"
              memory = "304Mi"
            }
          }
        }
      }
    }
    core = {
      alloy = {
        enabled = true
      }
      atlantis = {
        enabled = true
        config = {
          aws_s3_region   = "us-east-1"
          basic_auth      = true
          github_app_slug = "m-taha-s-atlantis-bot"
          hostname        = "atlantis"
          repo_allowlist  = "github.com/mt190502/k8s.tf"
        }
      }
      cert_manager = {
        enabled = true
        config = {
          acme_email = "mt190502@mtaha.dev"
        }
      }
      cnpg = {
        enabled = true
      }
      descheduler = {
        enabled = true
        config = {
          descheduling_interval = "5m"
          replicas              = 2
        }
      }
      dnsutils = {
        enabled = true
      }
      falco = {
        enabled = true
        config = {
          falcosidekick_enabled = true
          minimum_priority      = "error"
          toolchain_namespaces  = ["atlantis-system"]
        }
      }
      gotify = {
        enabled = true
        config = {
          hostname = "ntfy"
          pg = {
            limits = {
              cpu    = "500m"
              memory = "512Mi"
            }
            replicas = 1
            requests = {
              cpu    = "50m"
              memory = "128Mi"
            }
            storage_size = "3Gi"
          }
          resources = {
            limits = {
              cpu    = "50m"
              memory = "32Mi"
            }
            requests = {
              cpu    = "10m"
              memory = "16Mi"
            }
          }
        }
      }
      kube_prometheus_stack = {
        enabled = true
        config = {
          gotify_enabled            = true
          hostname                  = "dash"
          prometheus_node           = "w2"
          prometheus_retention      = "24h"
          prometheus_retention_size = "2GB"
          prometheus_storage_size   = "4Gi"
          storage_size              = "1Gi"
          thanos_bucket             = "thanos"
          thanos_endpoint           = "100.100.30.2:3900"
          thanos_sidecar            = true
        }
      }
      thanos = {
        enabled = true
        config = {
          bucket                   = "thanos"
          endpoint                 = "100.100.30.2:3900"
          retention_resolution_raw = "30d"
          retention_resolution_5m  = "30d"
          retention_resolution_1h  = "1y"
        }
      }
      kyverno = {
        enabled = true
      }
      kyverno_policies = {
        enabled = true
      }
      loki = {
        enabled = true
        config = {
          s3               = "loki"
          endpoint         = "http://100.100.30.2:3900"
          region           = "us-east-1"
          force_path_style = true
        }
      }
      longhorn = {
        enabled = true
      }
      renovate = {
        enabled = true
        config = {
          schedule            = "*/15 * * * *"
          timezone            = "Europe/Istanbul"
          autodiscover        = true
          autodiscover_filter = "mt190502/*"
          require_config      = "optional"
          onboarding          = true
          log_level           = "info"
          storage_size        = "2Gi"
          resources = {
            limits = {
              cpu    = "1"
              memory = "1Gi"
            }
            requests = {
              cpu    = "100m"
              memory = "256Mi"
            }
          }
        }
      }
      # s3-csi disabled: slimserve v1.x serves the Garage bucket directly, no CSI PV needed.
      # The Garage credential values under secrets.manifests.core.s3_csi are still the source
      # for the slimserve deployment, so this block must stay in the secrets file.
      s3_csi = {
        enabled = false
        config = {
          endpoint = "http://100.100.30.2:3900"
          region   = "us-east-1"
        }
      }
      mongodb_community_operator = {
        enabled = true
      }
      psmdb_operator = {
        enabled = false
      }
      reflector = {
        enabled = true
        config = {
          wildcard_reflection_namespaces = ["radicale", "nightscout"]
        }
      }
      tailscale_operator = {
        enabled = true
      }
      traefik = {
        enabled = true
      }
      tests = {
        enabled = false
      }
      trivy = {
        enabled = true
        config = {
          built_in_trivy_server      = true
          severity                   = "CRITICAL,HIGH"
          ignore_unfixed             = true
          scan_jobs_concurrent_limit = 1
          scan_report_ttl            = "168h"
          exclude_namespaces         = ["kube-system", "trivy-system"]
        }
      }
    }
  }
}
