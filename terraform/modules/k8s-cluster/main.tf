locals {
  name_prefix = "${var.project}-${var.env}"
}

# ── Key Pair ──────────────────────────────────────────────────────────────────
resource "aws_key_pair" "this" {
  key_name   = "${local.name_prefix}-key"
  public_key = var.ssh_public_key
}

# ── IAM ───────────────────────────────────────────────────────────────────────
resource "aws_iam_role" "node" {
  name = "${local.name_prefix}-node-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "node" {
  name = "${local.name_prefix}-node-profile"
  role = aws_iam_role.node.name
}

# ── Security Groups (shells only — rules are separate resources) ──────────────
# Using separate aws_vpc_security_group_{ingress,egress}_rule resources (AWS
# provider v5+ recommended pattern) avoids the cycle that arises when cp and
# worker SGs reference each other in inline ingress blocks.

resource "aws_security_group" "cp" {
  name        = "${local.name_prefix}-cp-sg"
  description = "Kubernetes control plane nodes"
  vpc_id      = var.vpc_id

  tags = { Name = "${local.name_prefix}-cp-sg", Env = var.env, Project = var.project }
}

resource "aws_security_group" "worker" {
  name        = "${local.name_prefix}-worker-sg"
  description = "Kubernetes worker nodes"
  vpc_id      = var.vpc_id

  tags = { Name = "${local.name_prefix}-worker-sg", Env = var.env, Project = var.project }
}

resource "aws_security_group" "shared" {
  name        = "${local.name_prefix}-shared-sg"
  description = "All cluster nodes - Calico + intra-VPC + SSH"
  vpc_id      = var.vpc_id

  tags = { Name = "${local.name_prefix}-shared-sg", Env = var.env, Project = var.project }
}

# ── Control Plane Rules ───────────────────────────────────────────────────────
resource "aws_vpc_security_group_ingress_rule" "cp_api" {
  security_group_id = aws_security_group.cp.id
  description       = "Kubernetes API server"
  from_port         = 6443
  to_port           = 6443
  ip_protocol       = "tcp"
  cidr_ipv4         = var.api_allowed_cidr
}

resource "aws_vpc_security_group_ingress_rule" "cp_etcd" {
  security_group_id            = aws_security_group.cp.id
  description                  = "etcd peer communication (CP nodes only)"
  from_port                    = 2379
  to_port                      = 2380
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.cp.id
}

resource "aws_vpc_security_group_ingress_rule" "cp_kubelet_self" {
  security_group_id            = aws_security_group.cp.id
  description                  = "kubelet/scheduler/controller-manager (self)"
  from_port                    = 10250
  to_port                      = 10259
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.cp.id
}

resource "aws_vpc_security_group_ingress_rule" "cp_kubelet_from_worker" {
  security_group_id            = aws_security_group.cp.id
  description                  = "kubelet health checks from workers"
  from_port                    = 10250
  to_port                      = 10259
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.worker.id
}

resource "aws_vpc_security_group_egress_rule" "cp_all" {
  security_group_id = aws_security_group.cp.id
  description       = "Allow all outbound"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# ── Worker Rules ──────────────────────────────────────────────────────────────
resource "aws_vpc_security_group_ingress_rule" "worker_kubelet" {
  security_group_id            = aws_security_group.worker.id
  description                  = "kubelet from control plane"
  from_port                    = 10250
  to_port                      = 10250
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.cp.id
}

resource "aws_vpc_security_group_ingress_rule" "worker_nodeport" {
  security_group_id = aws_security_group.worker.id
  description       = "NodePort services"
  from_port         = 30000
  to_port           = 32767
  ip_protocol       = "tcp"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "worker_all" {
  security_group_id = aws_security_group.worker.id
  description       = "Allow all outbound"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# ── Shared Rules (all nodes) ──────────────────────────────────────────────────
resource "aws_vpc_security_group_ingress_rule" "shared_ssh" {
  security_group_id = aws_security_group.shared.id
  description       = "SSH for Ansible - restrict to management CIDR in production"
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
  cidr_ipv4         = var.ssh_allowed_cidr
}

resource "aws_vpc_security_group_ingress_rule" "shared_calico_bgp" {
  security_group_id = aws_security_group.shared.id
  description       = "Calico BGP"
  from_port         = 179
  to_port           = 179
  ip_protocol       = "tcp"
  cidr_ipv4         = var.vpc_cidr
}

resource "aws_vpc_security_group_ingress_rule" "shared_calico_vxlan" {
  security_group_id = aws_security_group.shared.id
  description       = "Calico VXLAN"
  from_port         = 4789
  to_port           = 4789
  ip_protocol       = "udp"
  cidr_ipv4         = var.vpc_cidr
}

resource "aws_vpc_security_group_ingress_rule" "shared_intra_vpc" {
  security_group_id = aws_security_group.shared.id
  description       = "All intra-VPC traffic (pod-to-pod, service-to-service)"
  ip_protocol       = "-1"
  cidr_ipv4         = var.vpc_cidr
}

resource "aws_vpc_security_group_egress_rule" "shared_all" {
  security_group_id = aws_security_group.shared.id
  description       = "Allow all outbound"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# ── NLB for API Server ────────────────────────────────────────────────────────
resource "aws_lb" "api" {
  name               = "${local.name_prefix}-api-nlb"
  load_balancer_type = "network"
  internal           = var.nlb_internal
  subnets            = var.subnet_ids

  tags = { Name = "${local.name_prefix}-api-nlb", Env = var.env, Project = var.project }
}

resource "aws_lb_target_group" "api" {
  name        = "${local.name_prefix}-api-tg"
  port        = 6443
  protocol    = "TCP"
  vpc_id      = var.vpc_id
  target_type = "instance"

  health_check {
    protocol            = "TCP"
    port                = 6443
    healthy_threshold   = 2
    unhealthy_threshold = 2
    interval            = 10
  }
}

resource "aws_lb_listener" "api" {
  load_balancer_arn = aws_lb.api.arn
  port              = 6443
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.api.arn
  }
}

resource "aws_lb_target_group_attachment" "cp" {
  count            = var.cp_count
  target_group_arn = aws_lb_target_group.api.arn
  target_id        = aws_instance.cp[count.index].id
  port             = 6443
}

# ── Control Plane Instances ───────────────────────────────────────────────────
resource "aws_instance" "cp" {
  count                  = var.cp_count
  ami                    = var.ami_id
  instance_type          = var.cp_instance_type
  subnet_id              = var.subnet_ids[count.index % length(var.subnet_ids)]
  key_name               = aws_key_pair.this.key_name
  iam_instance_profile   = aws_iam_instance_profile.node.name
  vpc_security_group_ids = [aws_security_group.cp.id, aws_security_group.shared.id]

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name    = "${local.name_prefix}-cp-${count.index + 1}"
    Role    = "control-plane"
    Env     = var.env
    Project = var.project
  }
}

# ── Worker Instances ──────────────────────────────────────────────────────────
resource "aws_instance" "worker" {
  count                  = var.worker_count
  ami                    = var.ami_id
  instance_type          = var.worker_instance_type
  subnet_id              = var.subnet_ids[count.index % length(var.subnet_ids)]
  key_name               = aws_key_pair.this.key_name
  iam_instance_profile   = aws_iam_instance_profile.node.name
  vpc_security_group_ids = [aws_security_group.worker.id, aws_security_group.shared.id]

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name    = "${local.name_prefix}-worker-${count.index + 1}"
    Role    = "worker"
    Env     = var.env
    Project = var.project
  }
}
