output "cp_public_ips" {
  value = module.cluster.cp_public_ips
}

output "worker_public_ips" {
  value = module.cluster.worker_public_ips
}

output "nlb_dns_name" {
  value = module.cluster.nlb_dns_name
}

output "cp_count" {
  value = var.cp_count
}
