terraform {
  required_version = ">= 1.11"
  required_providers {
    aws     = { source = "hashicorp/aws", version = "~> 6.0" }
    random  = { source = "hashicorp/random", version = "~> 3.7" }
    archive = { source = "hashicorp/archive", version = "~> 2.7" }
  }
}

provider "aws" {
  region = var.region
  default_tags { tags = local.tags }
}

# CloudFront solo acepta certificados emitidos en us-east-1.
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
  default_tags { tags = local.tags }
}

locals {
  name = "apugo"
  tags = { Project = "apugo", ManagedBy = "terraform" }
  azs  = ["${var.region}a", "${var.region}b"]
}

data "aws_caller_identity" "current" {}
