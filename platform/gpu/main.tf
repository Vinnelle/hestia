resource "helm_release" "gpu_operator" {
  name       = "gpu-operator"
  repository = "https://helm.ngc.nvidia.com/nvidia"
  chart      = "gpu-operator"
  version    = "v26.7.3"
  namespace  = var.namespace
  wait       = false

  values = [
    yamlencode({
      driver = { enabled = false }
      toolkit = {
        enabled    = true
        installDir = "/var/lib/nvidia"
      }
      cdi = {
        enabled          = true
        nriPluginEnabled = true
      }
      hostPaths    = { driverInstallDir = "/usr/local" }
      dcgmExporter = { enabled = false }
      gfd          = { enabled = false }
      devicePlugin = {
        resources = {
          requests = { memory = "48Mi" }
          limits   = { memory = "128Mi" }
        }
      }
    })
  ]
}

resource "kubernetes_config_map_v1" "dcgm_counters" {
  metadata {
    name      = "dcgm-counters"
    namespace = var.namespace
  }

  data = {
    "counters.csv" = file("${path.module}/dcgm-counters.csv")
  }
}

resource "helm_release" "dcgm_exporter" {
  name       = "dcgm-exporter"
  repository = "https://nvidia.github.io/dcgm-exporter/helm-charts"
  chart      = "dcgm-exporter"
  version    = "4.10.0"
  namespace  = var.namespace
  wait       = false

  values = [
    yamlencode({
      podAnnotations = {
        "nvidia.cdi.k8s.io/container.exporter" = "management.nvidia.com/gpu=all"
      }
      serviceMonitor = { enabled = false }
      config = {
        metrics = [{
          name       = "default"
          file       = "/etc/dcgm-exporter/counters.csv"
          every      = "30s"
          enrichment = { kubernetes = false }
        }]
      }
      service = {
        annotations = {
          "prometheus.io/scrape" = "true"
          "prometheus.io/port"   = "9400"
        }
      }
      securityContext = {
        runAsNonRoot             = true
        runAsUser                = 1000
        allowPrivilegeEscalation = false
        capabilities = {
          add  = []
          drop = ["ALL"]
        }
      }
      extraEnv = [
        { name = "NVIDIA_VISIBLE_DEVICES", value = "all" },
        { name = "NVIDIA_MIG_MONITOR_DEVICES", value = "" },
      ]
      extraConfigMapVolumes = [
        { name = "counters", configMap = { name = kubernetes_config_map_v1.dcgm_counters.metadata[0].name } },
      ]
      extraVolumeMounts = [
        { name = "counters", mountPath = "/etc/dcgm-exporter/counters.csv", subPath = "counters.csv" },
      ]
      resources = {
        requests = { cpu = "20m", memory = "384Mi" }
        limits   = { cpu = "200m", memory = "1Gi" }
      }
    })
  ]
}
