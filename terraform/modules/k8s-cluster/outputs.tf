output "cp_public_ips" {
  description = "Public IP addresses of control plane nodes"
  value       = aws_instance.cp[*].public_ip
}

output "cp_private_ips" {
  description = "Private IP addresses of control plane nodes"
  value       = aws_instance.cp[*].private_ip
}

output "worker_public_ips" {
  description = "Public IP addresses of worker nodes"
  value       = aws_instance.worker[*].public_ip
}

output "worker_private_ips" {
  description = "Private IP addresses of worker nodes"
  value       = aws_instance.worker[*].private_ip
}

output "nlb_dns_name" {
  description = "DNS name of the NLB fronting the Kubernetes API server (use as controlPlaneEndpoint)"
  value       = aws_lb.api.dns_name
}

output "cp_instance_ids" {
  description = "EC2 instance IDs of control plane nodes"
  value       = aws_instance.cp[*].id
}

output "worker_instance_ids" {
  description = "EC2 instance IDs of worker nodes"
  value       = aws_instance.worker[*].id
}
