terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket       = "k8s-ec2-sm-tfstate-058264184252"
    key          = "mgmt/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
    encrypt      = true
  }
}

provider "aws" {
  region = var.aws_region
}

module "vpc" {
  source  = "../../modules/vpc"
  project = var.project
  env     = "mgmt"

  vpc_cidr            = "10.10.0.0/16"
  public_subnet_cidrs = ["10.10.1.0/24"]
  availability_zones  = [var.availability_zone]
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

module "cluster" {
  source  = "../../modules/k8s-cluster"
  project = var.project
  env     = "mgmt"

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.public_subnet_ids
  vpc_cidr   = module.vpc.vpc_cidr

  cp_count             = var.cp_count
  worker_count         = var.worker_count
  cp_instance_type     = var.cp_instance_type
  worker_instance_type = var.worker_instance_type
  ami_id               = data.aws_ami.ubuntu.id
  ssh_public_key       = var.ssh_public_key
}
