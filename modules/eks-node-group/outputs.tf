output "node_group_id" {
  description = "The ID of the EKS node group"
  value       = aws_eks_node_group.main.id
}

output "node_group_arn" {
  description = "The ARN of the EKS node group"
  value       = aws_eks_node_group.main.arn
}

output "node_group_status" {
  description = "The status of the EKS node group"
  value       = aws_eks_node_group.main.status
}

output "node_group_name" {
  description = "The name of the EKS node group"
  value       = aws_eks_node_group.main.node_group_name
}

output "node_role_arn" {
  description = "The ARN of the node group IAM role"
  value       = aws_iam_role.node_group.arn
}

output "launch_template_id" {
  description = "The ID of the launch template"
  value       = aws_launch_template.nodes.id
}
