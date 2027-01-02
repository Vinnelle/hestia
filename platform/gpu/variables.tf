variable "namespace" {
  description = "Privileged namespace the GPU Operator and dcgm-exporter run in; the operator's DaemonSets mount host directories, and its NRI plugin gives dcgm-exporter the GPU only in its own namespace"
  type        = string
}
