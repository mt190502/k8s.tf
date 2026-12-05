## ============================================================================================= ##
#  modules/manifests/terragrunt.stack.hcl --- Manifests sub-stack (core + apps)                   #
#                                                                                                 #
#  Receives from root stack:                                                                      #
#    values.manifests --- raw manifests config from prod.values.hcl                               #
#    values.secrets   --- raw secrets from secrets.hcl                                            #
#    values.infra     --- raw infra config (for rootvars derivation)                              #
#                                                                                                 #
#  Computes internally:                                                                           #
#    rootvars         --- derived values (cluster_url, preferred_gateway)                         #
#    app secrets      --- injected from values.secrets into each app unit                         #
#    core secrets     --- injected from values.secrets into core units (cert_manager, tailscale)  #
## ============================================================================================= ##
locals {
  # Raw inputs from root stack
  manifests = try(values.manifests, {})
  secrets   = try(values.secrets, {})
  infra     = try(values.infra, {})

  # Derived values for modules
  rootvars = {
    cluster_url       = try(local.infra.kubernetes.cluster_url, { dns = "mock.local" })
    preferred_gateway = try(local.infra.kubernetes.preferred_gateway, "cilium")
  }

  # Core module configs (with secrets injected)
  core = try(local.manifests.core, {})
  apps = try(local.manifests.apps, {})
}

## --------------------------------------------------------------------------------------------- ##
#  Core manifests units                                                                           #
## --------------------------------------------------------------------------------------------- ##
unit "alloy" {
  source = "./core/alloy"
  path   = "core/alloy"
  values = {
    enabled = try(local.core.alloy.enabled, false)
  }
}

unit "atlantis" {
  source = "./core/atlantis"
  path   = "core/atlantis"
  values = {
    enabled = try(local.core.atlantis.enabled, false)
    config = merge(
      try(local.core.atlantis.config, {}),
      {
        domain            = local.rootvars.cluster_url.dns
        preferred_gateway = local.rootvars.preferred_gateway
        gateway_name      = try(local.core.traefik.config.gateway_name, "traefik-gateway")
        gateway_namespace = "traefik-system"
        port              = 80
      }
    )
    secrets = {
      app = {
        aws_access_key         = try(local.secrets.manifests.core.atlantis.aws_access_key, "")
        aws_s3_bucket          = try(local.secrets.manifests.core.atlantis.aws_s3_bucket, "")
        aws_s3_endpoint        = try(local.secrets.manifests.core.atlantis.aws_s3_endpoint, "")
        aws_secret_key         = try(local.secrets.manifests.core.atlantis.aws_secret_key, "")
        github_app_key         = try(local.secrets.manifests.core.atlantis.github_app_key, "")
        github_app_id          = try(local.secrets.manifests.core.atlantis.github_app_id, "")
        github_installation_id = try(local.secrets.manifests.core.atlantis.github_installation_id, "")
        sops_age_key           = try(local.secrets.manifests.core.atlantis.sops_age_key, "")
        tf_encryption_pass     = try(local.secrets.manifests.core.atlantis.tf_encryption_pass, "")
        webhook_secret         = try(local.secrets.manifests.core.atlantis.webhook_secret, "")
      }
      basic_auth = try(local.secrets.manifests.core.atlantis.basic_auth, try(local.secrets.manifests.apps.misc.basic_auth, { username = "", password_hash = "" }))
    }
  }
}

unit "cert_manager" {
  source = "./core/cert-manager"
  path   = "core/cert-manager"
  values = {
    enabled = try(local.core.cert_manager.enabled, false)
    config = {
      acme_email                     = try(local.core.cert_manager.config.acme_email, "")
      dns_domain                     = local.rootvars.cluster_url.dns
      preferred_gateway              = local.rootvars.preferred_gateway
      wildcard_reflection_namespaces = try(local.core.reflector.config.wildcard_reflection_namespaces, [])
    }
    secrets = {
      api_token = try(local.secrets.infra.cloudflare.api_token, "")
    }
    rootvars = local.rootvars
  }
}

unit "cnpg" {
  source = "./core/cnpg"
  path   = "core/cnpg"
  values = {
    enabled = try(local.core.cnpg.enabled, false)
    config = {
      controlplane_count = try(length([for node in local.infra.kubernetes.nodes : node if node.role == "controlplane"]), 1)
    }
  }
}

unit "descheduler" {
  source = "./core/descheduler"
  path   = "core/descheduler"
  values = {
    enabled = try(local.core.descheduler.enabled, false)
    config  = try(local.core.descheduler.config, {})
  }
}

unit "dnsutils" {
  source = "./core/dnsutils"
  path   = "core/dnsutils"
  values = {
    enabled = try(local.core.dnsutils.enabled, false)
  }
}

unit "falco" {
  source = "./core/falco"
  path   = "core/falco"
  values = {
    enabled = try(local.core.falco.enabled, false)
    config  = try(local.core.falco.config, {})
  }
}

unit "gotify" {
  source = "./core/gotify"
  path   = "core/gotify"
  values = {
    enabled = try(local.core.gotify.enabled, false)
    config = merge(
      try(local.core.gotify.config, {}),
      { domain = local.rootvars.cluster_url.dns, preferred_gateway = local.rootvars.preferred_gateway }
    )
    secrets = {
      app = {
        password = try(local.secrets.manifests.core.gotify.app.password, "")
      }
      bridges             = try(local.secrets.manifests.core.gotify.bridges, {})
      discord_webhook_url = try(local.secrets.manifests.core.kube_prometheus_stack.alertmanager.discord_webhook_url, "")
      pg = {
        password = try(local.secrets.manifests.core.gotify.pg.password, "")
      }
    }
  }
}

unit "kube_prometheus_stack" {
  source = "./core/kube-prometheus-stack"
  path   = "core/kube-prometheus-stack"
  values = {
    enabled = try(local.core.kube_prometheus_stack.enabled, false)
    config = merge(
      try(local.core.kube_prometheus_stack.config, {}),
      { domain = local.rootvars.cluster_url.dns, preferred_gateway = local.rootvars.preferred_gateway }
    )
    secrets = {
      basic_auth = try(local.secrets.manifests.core.kube_prometheus_stack.basic_auth, try(local.secrets.manifests.apps.misc.basic_auth, { username = "", password_hash = "" }))
      thanos_objstore = {
        access_key = try(local.secrets.manifests.core.kube_prometheus_stack.thanos_objstore.access_key, "")
        secret_key = try(local.secrets.manifests.core.kube_prometheus_stack.thanos_objstore.secret_key, "")
      }
    }
  }
}

unit "kyverno" {
  source = "./core/kyverno"
  path   = "core/kyverno"
  values = {
    enabled = try(local.core.kyverno.enabled, false)
  }
}

unit "kyverno_policies" {
  source = "./core/kyverno/policies"
  path   = "core/kyverno/policies"
  values = {
    enabled = try(local.core.kyverno_policies.enabled, false)
  }
}

unit "loki" {
  source = "./core/loki"
  path   = "core/loki"
  values = {
    enabled = try(local.core.loki.enabled, false)
    config  = try(local.core.loki.config, {})
    secrets = try(local.secrets.manifests.core.loki, {})
  }
}

unit "longhorn" {
  source = "./core/longhorn"
  path   = "core/longhorn"
  values = {
    enabled = try(local.core.longhorn.enabled, false)
    secrets = try(local.secrets.manifests.core.longhorn, {})
  }
}

unit "longhorn_jobs" {
  source = "./core/longhorn/jobs"
  path   = "core/longhorn/jobs"
  values = {
    enabled = try(local.core.longhorn.enabled, false)
  }
}

unit "s3_csi" {
  source = "./core/s3-csi"
  path   = "core/s3-csi"
  values = {
    enabled = try(local.core.s3_csi.enabled, false)
    config  = try(local.core.s3_csi.config, {})
    secrets = try(local.secrets.manifests.core.s3_csi, {})
  }
}

unit "mongodb_community_operator" {
  source = "./core/mongodb-community-operator"
  path   = "core/mongodb-community-operator"
  values = {
    enabled = try(local.core.mongodb_community_operator.enabled, false)
  }
}

unit "psmdb_operator" {
  source = "./core/psmdb-operator"
  path   = "core/psmdb-operator"
  values = {
    enabled = try(local.core.psmdb_operator.enabled, false)
  }
}

unit "renovate" {
  source = "./core/renovate"
  path   = "core/renovate"
  values = {
    enabled = try(local.core.renovate.enabled, false)
    config  = try(local.core.renovate.config, {})
    secrets = {
      "app-id"              = try(local.secrets.manifests.core.renovate.app_id, "")
      "app-installation-id" = try(local.secrets.manifests.core.renovate.app_installation_id, "")
      "app-private-key"     = try(local.secrets.manifests.core.renovate.private_key, "")
      "github-com-token"    = try(local.secrets.manifests.core.renovate.github_com_token, "")
    }
  }
}

unit "reflector" {
  source = "./core/reflector"
  path   = "core/reflector"
  values = {
    enabled = try(local.core.reflector.enabled, false)
    config = {
      wildcard_reflection_namespaces = try(local.core.reflector.config.wildcard_reflection_namespaces, [])
    }
  }
}

unit "tailscale_operator" {
  source = "./core/tailscale-operator"
  path   = "core/tailscale-operator"
  values = {
    enabled = try(local.core.tailscale_operator.enabled, false)
    config = {
      subnet_router_advertised_cidrs = concat(
        try([local.infra.kubernetes.ipcfg.service.ipv4], []),
        try(local.infra.talos.dualstack, true) ? try([local.infra.kubernetes.ipcfg.service.ipv6], []) : []
      )
    }
    secrets = {
      auth_key      = try(local.secrets.infra.tailscale.auth_key, "")
      client_id     = try(local.secrets.infra.tailscale.client_id, "")
      client_secret = try(local.secrets.infra.tailscale.client_secret, "")
    }
  }
}

unit "traefik" {
  source = "./core/traefik"
  path   = "core/traefik"
  values = {
    enabled = try(local.core.traefik.enabled, false) && local.rootvars.preferred_gateway == "traefik"
    config = {
      gateway_name = try(local.core.traefik.config.gateway_name, "traefik-gateway")
      dns_domain   = local.rootvars.cluster_url.dns
    }
    versions = try(local.core.traefik.versions, { main = "", crds = "" })
  }
}

unit "tests" {
  source = "./core/testing"
  path   = "core/testing"
  values = {
    enabled = try(local.core.tests.enabled, false)
    config = {
      domain            = local.rootvars.cluster_url.dns
      gateway_name      = try(local.core.tests.config.gateway_name, "")
      gateway_namespace = try(local.core.tests.config.gateway_namespace, "")
    }
  }
}

unit "thanos" {
  source = "./core/thanos"
  path   = "core/thanos"
  values = {
    enabled = try(local.core.thanos.enabled, false)
    config  = try(local.core.thanos.config, {})
  }
}

unit "trivy" {
  source = "./core/trivy"
  path   = "core/trivy"
  values = {
    enabled = try(local.core.trivy.enabled, false)
    config  = try(local.core.trivy.config, {})
  }
}

## --------------------------------------------------------------------------------------------- ##
#  App manifests units                                                                            #
## --------------------------------------------------------------------------------------------- ##
unit "anki" {
  source = "./apps/anki"
  path   = "apps/anki"
  values = {
    enabled = try(local.apps.anki.enabled, false)
    config = merge(
      try(local.apps.anki.config, {}),
      { domain = local.rootvars.cluster_url.dns, preferred_gateway = local.rootvars.preferred_gateway }
    )
    secrets = {
      app = {
        accounts = try(local.secrets.manifests.apps.anki.app.accounts, [])
      }
    }
  }
}

unit "miniflux" {
  source = "./apps/miniflux"
  path   = "apps/miniflux"
  values = {
    enabled = try(local.apps.miniflux.enabled, false)
    config = merge(
      try(local.apps.miniflux.config, {}),
      {
        domain            = local.rootvars.cluster_url.dns
        preferred_gateway = local.rootvars.preferred_gateway
        env = merge(
          try(local.apps.miniflux.config.env, {}),
          {
            METRICS_ALLOWED_NETWORKS = join(",", compact([
              try(local.infra.kubernetes.ipcfg.pod.ipv4, "127.0.0.1/8"),
              try(local.infra.kubernetes.ipcfg.pod.ipv6, ""),
            ]))
          }
        )
      }
    )
    secrets = {
      app = {
        admin_username = try(local.secrets.manifests.apps.miniflux.app.admin_username, "")
        admin_password = try(local.secrets.manifests.apps.miniflux.app.admin_password, "")
      }
      pg = {
        password = try(local.secrets.manifests.apps.miniflux.pg.password, "")
      }
    }
  }
}

unit "nightscout" {
  source = "./apps/nightscout"
  path   = "apps/nightscout"
  values = {
    enabled = try(local.apps.nightscout.enabled, false)
    config = merge(
      try(local.apps.nightscout.config, {}),
      { domain = local.rootvars.cluster_url.dns, preferred_gateway = local.rootvars.preferred_gateway }
    )
    secrets = {
      app = {
        api_secret = try(local.secrets.manifests.apps.nightscout.app.api_secret, "")
      }
      mongo = {
        password = try(local.secrets.manifests.apps.nightscout.mongo.password, "")
      }
    }
  }
}

unit "picoshare" {
  source = "./apps/picoshare"
  path   = "apps/picoshare"
  values = {
    enabled = try(local.apps.picoshare.enabled, false)
    config = merge(
      try(local.apps.picoshare.config, {}),
      { domain = local.rootvars.cluster_url.dns, preferred_gateway = local.rootvars.preferred_gateway }
    )
    secrets = {
      shared_secret = try(local.secrets.manifests.apps.picoshare.shared_secret, "")
    }
  }
}

unit "radicale" {
  source = "./apps/radicale"
  path   = "apps/radicale"
  values = {
    enabled = try(local.apps.radicale.enabled, false)
    config = merge(
      try(local.apps.radicale.config, {}),
      { domain = local.rootvars.cluster_url.dns, preferred_gateway = local.rootvars.preferred_gateway }
    )
    secrets = {
      username = try(local.secrets.manifests.apps.radicale.username, "")
      password = try(local.secrets.manifests.apps.radicale.password, "")
    }
  }
}

unit "redmine" {
  source = "./apps/redmine"
  path   = "apps/redmine"
  values = {
    enabled = try(local.apps.redmine.enabled, false)
    config = merge(
      try(local.apps.redmine.config, {}),
      { domain = local.rootvars.cluster_url.dns, preferred_gateway = local.rootvars.preferred_gateway }
    )
    secrets = {
      basic_auth = try(local.secrets.manifests.apps.redmine.basic_auth, try(local.secrets.manifests.apps.misc.basic_auth, { username = "", password_hash = "" }))
      task_sync_adapter = {
        redmine_api_key   = try(local.secrets.manifests.apps.redmine.task_sync_adapter.redmine_api_key, try(local.secrets.manifests.apps.redmine.gateway.redmine_api_key, try(local.secrets.manifests.apps.redmine_gateway.redmine_api_key, "")))
        radicale_username = try(local.secrets.manifests.apps.redmine.task_sync_adapter.radicale_username, try(local.secrets.manifests.apps.redmine.gateway.radicale_username, try(local.secrets.manifests.apps.redmine_gateway.radicale_username, "")))
        radicale_password = try(local.secrets.manifests.apps.redmine.task_sync_adapter.radicale_password, try(local.secrets.manifests.apps.redmine.gateway.radicale_password, try(local.secrets.manifests.apps.redmine_gateway.radicale_password, "")))
      }
      pg = {
        password = try(local.secrets.manifests.apps.redmine.pg.password, "")
      }
    }
  }
}

unit "silverbullet" {
  source = "./apps/silverbullet"
  path   = "apps/silverbullet"
  values = {
    enabled = try(local.apps.silverbullet.enabled, false)
    config = merge(
      try(local.apps.silverbullet.config, {}),
      { domain = local.rootvars.cluster_url.dns, preferred_gateway = local.rootvars.preferred_gateway }
    )
    secrets = {
      basic_auth = try(local.secrets.manifests.apps.silverbullet.basic_auth, try(local.secrets.manifests.apps.misc.basic_auth, { username = "", password_hash = "" }))
      mcp = {
        token = try(local.secrets.manifests.apps.silverbullet.mcp.token, "")
      }
    }
  }
}

unit "hedgedoc" {
  source = "./apps/hedgedoc"
  path   = "apps/hedgedoc"
  values = {
    enabled = try(local.apps.hedgedoc.enabled, false)
    config = merge(
      try(local.apps.hedgedoc.config, {}),
      {
        domain            = try(local.apps.hedgedoc.config.domain, local.rootvars.cluster_url.dns)
        preferred_gateway = local.rootvars.preferred_gateway
      }
    )
    secrets = {
      app = {
        session_secret = try(local.secrets.manifests.apps.hedgedoc.app.session_secret, "")
      }
      basic_auth = try(local.secrets.manifests.apps.hedgedoc.basic_auth, try(local.secrets.manifests.apps.misc.basic_auth, { username = "", password_hash = "" }))
    }
  }
}

unit "slimserve" {
  source = "./apps/slimserve"
  path   = "apps/slimserve"
  values = {
    enabled = try(local.apps.slimserve.enabled, false)
    config = merge(
      try(local.apps.slimserve.config, {}),
      { domain = local.rootvars.cluster_url.dns }
    )
    secrets = merge(
      try(local.secrets.manifests.core.s3_csi, {}),
      {
        release_cookie  = try(local.secrets.manifests.apps.slimserve.app.release_cookie, "")
        secret_key_base = try(local.secrets.manifests.apps.slimserve.app.secret_key_base, "")
      }
    )
  }
}

unit "syncstorage_rs" {
  source = "./apps/syncstorage-rs"
  path   = "apps/syncstorage-rs"
  values = {
    enabled = try(local.apps.syncstorage_rs.enabled, false)
    config = merge(
      try(local.apps.syncstorage_rs.config, {}),
      { domain = local.rootvars.cluster_url.dns, preferred_gateway = local.rootvars.preferred_gateway }
    )
    secrets = {
      app = {
        master_secret = try(local.secrets.manifests.apps.syncstorage_rs.app.master_secret, "")
      }
      pg = {
        password = try(local.secrets.manifests.apps.syncstorage_rs.pg.password, "")
      }
    }
  }
}

unit "umami" {
  source = "./apps/umami"
  path   = "apps/umami"
  values = {
    enabled = try(local.apps.umami.enabled, false)
    config = merge(
      try(local.apps.umami.config, {}),
      { domain = local.rootvars.cluster_url.dns, preferred_gateway = local.rootvars.preferred_gateway }
    )
    secrets = {
      app = {
        app_secret = try(local.secrets.manifests.apps.umami.app.app_secret, "")
      }
      basic_auth = try(local.secrets.manifests.apps.umami.basic_auth, try(local.secrets.manifests.apps.misc.basic_auth, { username = "", password_hash = "" }))
      pg = {
        password = try(local.secrets.manifests.apps.umami.pg.password, "")
      }
    }
  }
}
