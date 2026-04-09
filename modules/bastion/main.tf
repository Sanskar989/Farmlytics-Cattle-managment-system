# Data source for latest Amazon Linux 2023 ARM64 AMI
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-kernel-*-arm64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Security Group for Bastion Host
resource "aws_security_group" "bastion" {
  name_prefix = "${var.name_prefix}-bastion-"
  description = "Security group for bastion host"
  vpc_id      = var.vpc_id

  # SSH access - only if enabled AND CIDR blocks are specified
  dynamic "ingress" {
    for_each = var.enable_ssh && length(var.allowed_cidr_blocks) > 0 ? [1] : []
    content {
      description = "SSH access"
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = var.allowed_cidr_blocks
    }
  }

  # SSH access over IPv6 - only if enabled AND IPv6 CIDR blocks are specified
  dynamic "ingress" {
    for_each = var.enable_ssh && var.enable_ipv6 && length(var.allowed_ipv6_cidr_blocks) > 0 ? [1] : []
    content {
      description      = "SSH access over IPv6"
      from_port        = 22
      to_port          = 22
      protocol         = "tcp"
      ipv6_cidr_blocks = var.allowed_ipv6_cidr_blocks
    }
  }

  # Egress rule - allow all outbound traffic
  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Egress rule for IPv6
  dynamic "egress" {
    for_each = var.enable_ipv6 ? [1] : []
    content {
      description      = "Allow all outbound IPv6 traffic"
      from_port        = 0
      to_port          = 0
      protocol         = "-1"
      ipv6_cidr_blocks = ["::/0"]
    }
  }

  tags = merge(var.tags, {
    Name    = "${var.name_prefix}-bastion-sg"
    Type    = "Security Group"
    Purpose = "Bastion Host"
  })

  lifecycle {
    create_before_destroy = true
  }
}

# IAM Role for Bastion Host
resource "aws_iam_role" "bastion" {
  name = "${var.name_prefix}-bastion-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-bastion-role"
    Type = "IAM Role"
  })
}

# Attach SSM Managed Instance Core policy for Session Manager
resource "aws_iam_role_policy_attachment" "bastion_ssm" {
  role       = aws_iam_role.bastion.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# IAM Instance Profile
resource "aws_iam_instance_profile" "bastion" {
  name = "${var.name_prefix}-bastion-profile"
  role = aws_iam_role.bastion.name

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-bastion-profile"
    Type = "IAM Instance Profile"
  })
}

# User Data script for bastion host
locals {
  user_data = <<-EOF
#!/bin/bash
# Update system
yum update -y

# Install useful tools
yum install -y \
  htop \
  vim \
  wget \
  curl \
  git \
  unzip \
  jq \
  tree \
  net-tools \
  telnet \
  nc

# Install kubectl for EKS cluster management
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/arm64/kubectl"
chmod +x kubectl
mv kubectl /usr/local/bin/

# Install Helm
curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

# Configure SSH for better security
sed -i 's/#PermitRootLogin yes/PermitRootLogin no/' /etc/ssh/sshd_config
sed -i 's/#PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config
systemctl restart sshd

# Create a welcome message
cat > /etc/motd << 'MOTD_EOF'
===========================================
   FARMLYTICS EKS BASTION HOST
===========================================
This is a bastion host for secure access to
the Farmlytics EKS infrastructure.

Tools available:
- kubectl (Kubernetes CLI)
- helm (Kubernetes package manager)
- aws (AWS CLI)

For security reasons:
- Root login is disabled
- Password authentication is disabled
- Use SSH key-based authentication only

===========================================
MOTD_EOF

echo "Bastion host setup completed successfully!"
EOF
}

# EC2 Instance for Bastion Host
resource "aws_instance" "bastion" {
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = var.instance_type
  subnet_id              = var.public_subnet_ids[0]
  vpc_security_group_ids = [aws_security_group.bastion.id]
  iam_instance_profile   = aws_iam_instance_profile.bastion.name
  key_name               = var.key_name != "" ? var.key_name : null
  user_data              = base64encode(local.user_data)

  # Enable IPv6 if supported
  ipv6_address_count = var.enable_ipv6 ? 1 : 0

  # Disable public IP assignment since we'll use Elastic IP
  associate_public_ip_address = false

  # Root block device configuration
  root_block_device {
    volume_type           = "gp3"
    volume_size           = 8
    delete_on_termination = true
    encrypted             = true

    tags = merge(var.tags, {
      Name = "${var.name_prefix}-bastion-root-volume"
      Type = "Root Volume"
    })
  }

  # Metadata options for IMDSv2
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  monitoring = true

  tags = merge(var.tags, {
    Name    = "${var.name_prefix}-bastion"
    Type    = "EC2 Instance"
    Purpose = "Bastion Host"
    Role    = "Bastion"
  })

  depends_on = [aws_security_group.bastion, aws_iam_instance_profile.bastion]
}

# Elastic IP for Bastion Host
resource "aws_eip" "bastion" {
  domain = "vpc"

  tags = merge(var.tags, {
    Name    = "${var.name_prefix}-bastion-eip"
    Type    = "Elastic IP"
    Purpose = "Bastion Host"
  })

  depends_on = [aws_instance.bastion]
}

# Associate Elastic IP with Bastion Instance
resource "aws_eip_association" "bastion" {
  instance_id   = aws_instance.bastion.id
  allocation_id = aws_eip.bastion.id

  depends_on = [aws_instance.bastion, aws_eip.bastion]
}
