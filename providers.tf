terraform {
  required_version = ">= 1.12.0"
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = ">= 8.0.0"
    }
  }

  # --- REMOTE STATE BACKEND ---
  backend "oci" {
    # Required
    bucket    = "trek-terraform-state"
    namespace = "lrahczywbo1y"
    region    = "uk-london-1"
    key       = "trek/terraform.tfstate"

  }
}

provider "oci" {
  tenancy_ocid     = var.tenancy_ocid
  user_ocid        = var.user_ocid
  fingerprint      = var.fingerprint
  private_key_path = var.private_key_path
  region           = var.region
}