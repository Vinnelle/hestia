locals {
  deployment_enabled = false
}

resource "helm_release" "chaos_mesh" {
  count = local.deployment_enabled ? 1 : 0

  name       = "chaos-mesh"
  repository = "https://charts.chaos-mesh.org"
  chart      = "chaos-mesh"
  version    = "2.8.10"
  namespace  = var.namespace

  values = [
    yamlencode({
      controllerManager = {
        podAnnotations = {
          "prometheus.io/scrape" = "true"
          "prometheus.io/port"   = "10080"
        }
      }
      chaosDaemon = {
        runtime    = "containerd"
        socketPath = "/run/containerd/containerd.sock"
        podAnnotations = {
          "prometheus.io/scrape" = "true"
          "prometheus.io/port"   = "31766"
        }
      }
      dashboard = {
        service = { type = "ClusterIP" }
      }
    })
  ]
}

resource "kubectl_manifest" "chaos_pod_kill_sites" {
  count      = local.deployment_enabled ? 1 : 0
  depends_on = [helm_release.chaos_mesh]
  yaml_body = yamlencode({
    apiVersion = "chaos-mesh.org/v1alpha1"
    kind       = "Schedule"
    metadata = {
      name      = "pod-kill-sites"
      namespace = var.namespace
    }
    spec = {
      schedule          = "*/30 * * * *"
      concurrencyPolicy = "Forbid"
      historyLimit      = 5
      type              = "PodChaos"
      podChaos = {
        action = "pod-kill"
        mode   = "one"
        selector = {
          namespaces = var.site_namespaces
        }
      }
    }
  })
}

resource "kubectl_manifest" "chaos_stress_sites" {
  count      = local.deployment_enabled ? 1 : 0
  depends_on = [helm_release.chaos_mesh]
  yaml_body = yamlencode({
    apiVersion = "chaos-mesh.org/v1alpha1"
    kind       = "Schedule"
    metadata = {
      name      = "stress-sites"
      namespace = var.namespace
    }
    spec = {
      schedule          = "0 * * * *"
      concurrencyPolicy = "Forbid"
      historyLimit      = 5
      type              = "StressChaos"
      stressChaos = {
        mode = "one"
        selector = {
          namespaces = var.site_namespaces
        }
        stressors = {
          cpu    = { workers = 1, load = 50 }
          memory = { workers = 1, size = "128MB" }
        }
        duration = "5m"
      }
    }
  })
}
