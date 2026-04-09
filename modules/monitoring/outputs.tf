output "monitoring_namespace" {
  description = "The namespace where monitoring stack is deployed"
  value       = kubernetes_namespace.monitoring.metadata[0].name
}

output "grafana_service_type" {
  description = "The service type used for Grafana"
  value       = var.grafana_service_type
}

output "prometheus_iam_role_arn" {
  description = "IAM role ARN for Prometheus (IRSA)"
  value       = aws_iam_role.prometheus.arn
}

output "helm_release_status" {
  description = "Status of the kube-prometheus-stack Helm release"
  value       = helm_release.kube_prometheus_stack.status
}
