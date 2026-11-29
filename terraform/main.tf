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
  region  = "ap-southeast-1"
  profile = "textile-lab"
}

data "aws_caller_identity" "current" {}

output "iam_identity" {
  value = data.aws_caller_identity.current.arn
}