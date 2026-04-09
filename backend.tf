terraform {
  backend "s3" {
    bucket                 = "farmlytics-eks-terraform-state"
    key                    = "eks-infra/terraform.tfstate"
    region                 = "ap-south-1"
    encrypt                = true
    use_lockfile           = true
    skip_region_validation = true
  }
}
