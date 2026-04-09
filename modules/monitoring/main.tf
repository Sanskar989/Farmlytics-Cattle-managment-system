# Data sources
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Extract OIDC provider ID from URL
locals {
  oidc_provider_id = replace(var.cluster_oidc_issuer_url, "https://", "")
}

# ============================================================================
# OIDC Provider for IRSA (IAM Roles for Service Accounts)
# ============================================================================

data "tls_certificate" "eks" {
  url = var.cluster_oidc_issuer_url
}

resource "aws_iam_openid_connect_provider" "eks" {
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.eks.certificates[0].sha1_fingerprint]
  url             = var.cluster_oidc_issuer_url

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-eks-oidc-provider"
    Type = "OIDC Provider"
  })
}

# ============================================================================
# Monitoring Namespace
# ============================================================================

resource "kubernetes_namespace" "monitoring" {
  metadata {
    name = "monitoring"

    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
      "app.kubernetes.io/part-of"    = "farmlytics-monitoring"
      purpose                        = "monitoring"
    }
  }
}

# ============================================================================
# IAM Role for Prometheus (IRSA)
# ============================================================================

resource "aws_iam_role" "prometheus" {
  name = "${var.name_prefix}-prometheus-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.eks.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "${local.oidc_provider_id}:aud" = "sts.amazonaws.com"
            "${local.oidc_provider_id}:sub" = "system:serviceaccount:monitoring:kube-prometheus-stack-prometheus"
          }
        }
      }
    ]
  })

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-prometheus-role"
    Type = "IAM Role"
  })
}

# CloudWatch read-only access for Prometheus
resource "aws_iam_role_policy_attachment" "prometheus_cloudwatch" {
  role       = aws_iam_role.prometheus.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchReadOnlyAccess"
}

# ============================================================================
# kube-prometheus-stack Helm Release
# ============================================================================

resource "helm_release" "kube_prometheus_stack" {
  name       = "kube-prometheus-stack"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = var.chart_version
  namespace  = kubernetes_namespace.monitoring.metadata[0].name

  timeout = 900

  # ---- Custom Alert Rules & ServiceMonitor via values YAML ----
  # Using values block instead of kubernetes_manifest to avoid
  # plan-time cluster connectivity requirements
  values = [yamlencode({
    # ---- Prometheus Configuration ----
    prometheus = {
      enabled = true
      prometheusSpec = {
        retention = var.prometheus_retention
        resources = {
          requests = {
            cpu    = "200m"
            memory = "512Mi"
          }
          limits = {
            cpu    = "500m"
            memory = "1Gi"
          }
        }
        # Scrape all namespaces
        podMonitorSelectorNilUsesHelmValues     = false
        serviceMonitorSelectorNilUsesHelmValues = false
        ruleSelectorNilUsesHelmValues           = false
      }
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = aws_iam_role.prometheus.arn
        }
      }
      # ServiceMonitor for Farmlytics application pods
      additionalServiceMonitors = [
        {
          name = "${var.name_prefix}-farmlytics-apps"
          selector = {
            matchLabels = {
              "app.kubernetes.io/part-of" = "farmlytics"
            }
          }
          namespaceSelector = {
            matchNames = ["farmlytics"]
          }
          endpoints = [
            {
              port     = "http"
              path     = "/metrics"
              interval = "30s"
            }
          ]
        }
      ]
    }

    # ---- Grafana Configuration ----
    grafana = {
      enabled       = true
      adminUser     = "admin"
      adminPassword = var.grafana_admin_password
      service = {
        type = var.grafana_service_type
      }
      resources = {
        requests = {
          cpu    = "100m"
          memory = "256Mi"
        }
        limits = {
          cpu    = "300m"
          memory = "512Mi"
        }
      }
      defaultDashboardsEnabled  = true
      defaultDashboardsTimezone = "Asia/Kolkata"
    }

    # ---- Alertmanager Configuration ----
    alertmanager = {
      enabled = var.enable_alertmanager
      alertmanagerSpec = {
        resources = {
          requests = {
            cpu    = "50m"
            memory = "128Mi"
          }
          limits = {
            cpu    = "200m"
            memory = "256Mi"
          }
        }
      }
    }

    # ---- Node Exporter ----
    nodeExporter = {
      enabled = true
    }

    # ---- kube-state-metrics ----
    kubeStateMetrics = {
      enabled = true
    }

    # ---- Default Alerting Rules ----
    defaultRules = {
      create = true
      rules = {
        alertmanager        = true
        general             = true
        kubernetesApps      = true
        kubernetesResources = true
        kubernetesSystem    = true
        node                = true
        prometheus          = true
      }
    }

    # ---- Custom Pod Alert Rules ----
    additionalPrometheusRulesMap = {
      farmlytics-pod-alerts = {
        groups = [
          {
            name = "farmlytics-pod-alerts"
            rules = [
              {
                alert = "PodCrashLoopBackOff"
                expr  = "max_over_time(kube_pod_container_status_waiting_reason{reason=\"CrashLoopBackOff\"}[5m]) >= 1"
                for   = "5m"
                labels = {
                  severity = "critical"
                  team     = "farmlytics"
                }
                annotations = {
                  summary     = "Pod {{ $labels.namespace }}/{{ $labels.pod }} is in CrashLoopBackOff"
                  description = "Pod {{ $labels.namespace }}/{{ $labels.pod }} ({{ $labels.container }}) is in CrashLoopBackOff state for more than 5 minutes."
                }
              },
              {
                alert = "PodOOMKilled"
                expr  = "kube_pod_container_status_last_terminated_reason{reason=\"OOMKilled\"} == 1"
                for   = "0m"
                labels = {
                  severity = "warning"
                  team     = "farmlytics"
                }
                annotations = {
                  summary     = "Pod {{ $labels.namespace }}/{{ $labels.pod }} was OOMKilled"
                  description = "Container {{ $labels.container }} in pod {{ $labels.namespace }}/{{ $labels.pod }} was terminated due to OOM."
                }
              },
              {
                alert = "PodNotReady"
                expr  = "min_over_time(sum by (namespace, pod) (kube_pod_status_phase{phase=~\"Pending|Unknown\"})[5m:]) > 0"
                for   = "5m"
                labels = {
                  severity = "warning"
                  team     = "farmlytics"
                }
                annotations = {
                  summary     = "Pod {{ $labels.namespace }}/{{ $labels.pod }} is not ready"
                  description = "Pod {{ $labels.namespace }}/{{ $labels.pod }} has been in a non-ready state for more than 5 minutes."
                }
              },
              {
                alert = "DeploymentReplicasMismatch"
                expr  = "kube_deployment_spec_replicas != kube_deployment_status_replicas_available"
                for   = "10m"
                labels = {
                  severity = "warning"
                  team     = "farmlytics"
                }
                annotations = {
                  summary     = "Deployment {{ $labels.namespace }}/{{ $labels.deployment }} replicas mismatch"
                  description = "Deployment {{ $labels.namespace }}/{{ $labels.deployment }} has not met desired replica count for more than 10 minutes."
                }
              },
              {
                alert = "HighPodRestartCount"
                expr  = "increase(kube_pod_container_status_restarts_total[1h]) > 5"
                for   = "5m"
                labels = {
                  severity = "warning"
                  team     = "farmlytics"
                }
                annotations = {
                  summary     = "Pod {{ $labels.namespace }}/{{ $labels.pod }} restarted frequently"
                  description = "Pod {{ $labels.namespace }}/{{ $labels.pod }} ({{ $labels.container }}) has restarted more than 5 times in the last hour."
                }
              },
              {
                alert = "ContainerHighCPUUsage"
                expr  = "(sum(rate(container_cpu_usage_seconds_total{container!=\"\"}[5m])) by (namespace, pod, container) / sum(kube_pod_container_resource_limits{resource=\"cpu\", container!=\"\"}) by (namespace, pod, container)) * 100 > 80"
                for   = "10m"
                labels = {
                  severity = "warning"
                  team     = "farmlytics"
                }
                annotations = {
                  summary     = "Container {{ $labels.container }} in {{ $labels.pod }} using >80% CPU"
                  description = "Container {{ $labels.container }} in pod {{ $labels.namespace }}/{{ $labels.pod }} is using more than 80% of its CPU limit for 10+ minutes."
                }
              },
              {
                alert = "ContainerHighMemoryUsage"
                expr  = "(sum(container_memory_working_set_bytes{container!=\"\"}) by (namespace, pod, container) / sum(kube_pod_container_resource_limits{resource=\"memory\", container!=\"\"}) by (namespace, pod, container)) * 100 > 85"
                for   = "10m"
                labels = {
                  severity = "warning"
                  team     = "farmlytics"
                }
                annotations = {
                  summary     = "Container {{ $labels.container }} in {{ $labels.pod }} using >85% memory"
                  description = "Container {{ $labels.container }} in pod {{ $labels.namespace }}/{{ $labels.pod }} is using more than 85% of its memory limit for 10+ minutes."
                }
              }
            ]
          }
        ]
      }
    }
  })]
}
