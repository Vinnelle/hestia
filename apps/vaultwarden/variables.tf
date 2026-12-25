variable "zone_id" {
  description = "Cloudflare zone ID the Vaultwarden hostname attaches to"
  type        = string
}

variable "relay_ip" {
  description = "Public relay IP the Vaultwarden A record points to"
  type        = string
}

variable "cluster_issuer" {
  description = "cert-manager ClusterIssuer name issuing the Vaultwarden TLS certificate"
  type        = string
}

variable "ingress_class_name" {
  description = "IngressClass the Vaultwarden ingresses are served by"
  type        = string
}

variable "authelia_forward_auth_annotations" {
  description = "ingress-nginx annotations that put Vaultwarden's /admin page behind Authelia"
  type        = map(string)
}
