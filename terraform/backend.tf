terraform {
  backend "s3" {
    bucket       = "textile-lab-tfstate-04ad60347285a862b0027ba489"
    key          = "lab/terraform.tfstate"
    region       = "ap-southeast-1"
    profile      = "textile-lab"
    encrypt      = true
    use_lockfile = true
  }
}
