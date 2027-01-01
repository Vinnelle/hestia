resource "kubernetes_namespace_v1" "vaultwarden" {
  metadata {
    name = "vaultwarden"
  }
}

resource "cloudflare_dns_record" "vaultwarden_vinnel_cloud" {
  zone_id = var.zone_id
  name    = "vaultwarden.vinnel.cloud"
  type    = "A"
  content = var.relay_ip
  ttl     = 60
  proxied = false
}

resource "kubernetes_service_v1" "vaultwarden" {
  metadata {
    name      = "vaultwarden"
    namespace = kubernetes_namespace_v1.vaultwarden.metadata[0].name
  }

  spec {
    type = "ClusterIP"
    selector = {
      app = "vaultwarden"
    }
    port {
      port        = 80
      target_port = "http"
    }
  }
}

resource "kubernetes_stateful_set_v1" "vaultwarden" {
  metadata {
    name      = "vaultwarden"
    namespace = kubernetes_namespace_v1.vaultwarden.metadata[0].name
    labels = {
      app = "vaultwarden"
    }
  }

  spec {
    replicas     = 1
    service_name = kubernetes_service_v1.vaultwarden.metadata[0].name

    selector {
      match_labels = {
        app = "vaultwarden"
      }
    }

    persistent_volume_claim_retention_policy {
      when_deleted = "Retain"
      when_scaled  = "Retain"
    }

    template {
      metadata {
        labels = {
          app = "vaultwarden"
        }
      }

      spec {
        enable_service_links = false

        container {
          name  = "vaultwarden"
          image = "vaultwarden/server:1.38.0"

          port {
            name           = "http"
            container_port = 80
          }

          env {
            name  = "DOMAIN"
            value = "https://vaultwarden.vinnel.cloud"
          }

          env {
            name  = "SIGNUPS_ALLOWED"
            value = "false"
          }

          env {
            name  = "DISABLE_ADMIN_TOKEN"
            value = "true"
          }

          env {
            name  = "ALLOWED_IFRAME_ANCESTORS"
            value = "https://admin.vinnel.cloud"
          }

          resources {
            requests = {
              cpu    = "10m"
              memory = "64Mi"
            }
            limits = {
              cpu    = "1"
              memory = "256Mi"
            }
          }

          volume_mount {
            name       = "data"
            mount_path = "/data"
          }

          readiness_probe {
            http_get {
              path = "/alive"
              port = "http"
            }
            period_seconds    = 10
            timeout_seconds   = 5
            failure_threshold = 6
          }

          liveness_probe {
            http_get {
              path = "/alive"
              port = "http"
            }
            period_seconds  = 30
            timeout_seconds = 5
          }
        }
      }
    }

    volume_claim_template {
      metadata {
        name = "data"
      }
      spec {
        access_modes = ["ReadWriteOnce"]
        resources {
          requests = {
            storage = "2Gi"
          }
        }
      }
    }
  }
}

module "vaultwarden_vpa" {
  source = "../../platform/vpa/resource"

  depends_on = [kubernetes_stateful_set_v1.vaultwarden]

  name        = "vaultwarden"
  namespace   = kubernetes_namespace_v1.vaultwarden.metadata[0].name
  target_kind = "StatefulSet"
  target_name = kubernetes_stateful_set_v1.vaultwarden.metadata[0].name
  update_mode = "Initial"
  container_policies = [
    { container_name = "vaultwarden", min_memory = "64Mi", max_memory = "256Mi" },
  ]
}

resource "kubernetes_ingress_v1" "vaultwarden_vinnel_cloud" {
  metadata {
    name      = "vaultwarden-vinnel-cloud"
    namespace = kubernetes_namespace_v1.vaultwarden.metadata[0].name
    annotations = {
      "cert-manager.io/cluster-issuer"              = var.cluster_issuer
      "nginx.ingress.kubernetes.io/proxy-body-size" = "525m"
    }
  }

  spec {
    ingress_class_name = var.ingress_class_name

    tls {
      hosts       = ["vaultwarden.vinnel.cloud"]
      secret_name = "vaultwarden-vinnel-cloud-tls"
    }

    rule {
      host = "vaultwarden.vinnel.cloud"
      http {
        path {
          path      = "/"
          path_type = "Prefix"
          backend {
            service {
              name = kubernetes_service_v1.vaultwarden.metadata[0].name
              port {
                number = 80
              }
            }
          }
        }
      }
    }
  }
}

resource "kubernetes_ingress_v1" "vaultwarden_admin_vinnel_cloud" {
  depends_on = [kubernetes_ingress_v1.vaultwarden_vinnel_cloud]
  metadata {
    name        = "vaultwarden-admin-vinnel-cloud"
    namespace   = kubernetes_namespace_v1.vaultwarden.metadata[0].name
    annotations = var.authelia_forward_auth_annotations
  }

  spec {
    ingress_class_name = var.ingress_class_name

    tls {
      hosts       = ["vaultwarden.vinnel.cloud"]
      secret_name = "vaultwarden-vinnel-cloud-tls"
    }

    rule {
      host = "vaultwarden.vinnel.cloud"
      http {
        path {
          path      = "/admin"
          path_type = "Prefix"
          backend {
            service {
              name = kubernetes_service_v1.vaultwarden.metadata[0].name
              port {
                number = 80
              }
            }
          }
        }
      }
    }
  }
}
