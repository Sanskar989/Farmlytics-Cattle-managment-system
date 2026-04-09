output "bastion_instance_id" {
  description = "The ID of the bastion host instance"
  value       = aws_instance.bastion.id
}

output "bastion_instance_arn" {
  description = "The ARN of the bastion host instance"
  value       = aws_instance.bastion.arn
}

output "bastion_elastic_ip" {
  description = "The Elastic IP address of the bastion host"
  value       = aws_eip.bastion.public_ip
}

output "bastion_public_ip" {
  description = "The public IP address of the bastion host (Elastic IP)"
  value       = aws_eip.bastion.public_ip
}

output "bastion_private_ip" {
  description = "The private IP address of the bastion host"
  value       = aws_instance.bastion.private_ip
}

output "bastion_public_ipv6" {
  description = "The public IPv6 address of the bastion host"
  value       = aws_instance.bastion.ipv6_addresses
}

output "bastion_security_group_id" {
  description = "The ID of the bastion host security group"
  value       = aws_security_group.bastion.id
}

output "bastion_security_group_arn" {
  description = "The ARN of the bastion host security group"
  value       = aws_security_group.bastion.arn
}

output "bastion_iam_role_arn" {
  description = "The ARN of the bastion host IAM role"
  value       = aws_iam_role.bastion.arn
}

output "bastion_ssh_command" {
  description = "SSH command to connect to the bastion host"
  value       = var.key_name != "" ? "ssh -i ${var.key_name}.pem ec2-user@${aws_eip.bastion.public_ip}" : "ssh ec2-user@${aws_eip.bastion.public_ip}"
}

output "bastion_ssh_command_ipv6" {
  description = "SSH command to connect to the bastion host via IPv6"
  value       = var.enable_ipv6 && length(aws_instance.bastion.ipv6_addresses) > 0 ? (var.key_name != "" ? "ssh -i ${var.key_name}.pem ec2-user@${aws_instance.bastion.ipv6_addresses[0]}" : "ssh ec2-user@${aws_instance.bastion.ipv6_addresses[0]}") : null
}
