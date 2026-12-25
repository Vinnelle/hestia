output "namespace" {
  description = "Namespace holding Vaultwarden"
  value       = kubernetes_namespace_v1.vaultwarden.metadata[0].name
}
