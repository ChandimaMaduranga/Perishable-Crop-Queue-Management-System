terraform {
  required_version = ">= 1.15.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.23.0, < 7.0.0"
    }
  }
}

provider "aws" {
  region  = "ap-southeast-2"
  profile = "cropqueue"

  default_tags {
    tags = {
      Project     = "CropQueue"
      Environment = "development"
      ManagedBy   = "Terraform"
    }
  }
}
