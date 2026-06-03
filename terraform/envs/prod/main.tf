terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Uncomment after running bootstrap:
  # backend "s3" {
  #   bucket         = "<bucket-name-from-bootstrap-output>"
  #   key            = "prod/terraform.tfstate"
  #   region         = "us-east-1"
  #   dynamodb_table = "k8s-ec2-sm-tfstate-lock"
  #   encrypt        = true
  # }
}

provider "aws" {
  region = var.aws_region
}

module "vpc" {
  source  = "../../modules/vpc"
  project = var.project
  env     = "prod"

  vpc_cidr            = "10.30.0.0/16"
  public_subnet_cidrs = ["10.30.1.0/24", "10.30.2.0/24", "10.30.3.0/24"]
  availability_zones  = ["us-east-1a", "us-east-1b", "us-east-1c"]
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
  env     = "prod"

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.public_subnet_ids
  vpc_cidr   = module.vpc.vpc_cidr

  cp_count             = var.cp_count
  worker_count         = var.worker_count
  cp_instance_type     = var.cp_instance_type
  worker_instance_type = var.worker_instance_type
  ami_id               = data.aws_ami.ubuntu.id
  ssh_public_key       = var.ssh_public_key
  nlb_internal         = true
}
