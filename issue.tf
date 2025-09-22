terraform {
  required_version = ">=1.9.0"

  # Lock DA into an exact provider version - renovate automation will keep it updated
  required_providers {
    ibm = {
      source  = "IBM-Cloud/ibm"
      version = "1.82.1"
    }
  }
}

provider "ibm" {
  ibmcloud_api_key      = var.ibmcloud_api_key
  region                = "eu-de"
  visibility            = "private"
}

variable "ibmcloud_api_key" {
  type = string 
  description = "API KEY"
  sensitive = true 
}

variable "vpc_id" {
  type = string 
  description = "VPC ID"
}

variable "subnet_id" {
  type = string 
  description = "VPC ID"
}

variable "kms_instance_id" {
  type = string 
  description = "KMS Instance ID"
}

variable "resource_group_id" {
  type = string 
  description = "Resource Group ID"
}

variable "use_legacy_network_interface" {
  description = "Set this to true to use legacy network interface for the created instances."
  type        = bool
  nullable    = false
  default     = false
}

resource "ibm_kms_key_rings" "key_ring" {
  endpoint_type = "private"
  instance_id   = var.kms_instance_id
  key_ring_id   = "key-ring-id"
}

resource "ibm_kms_key" "key" {
  instance_id   = var.kms_instance_id
  key_name      = "sample-key"
  key_ring_id   = ibm_kms_key_rings.key_ring.key_ring_id
  standard_key  = "false"
  endpoint_type = "private"
  force_delete  = "false"
}

resource "ibm_is_virtual_network_interface" "primary_vni" {

  count = 1
  name           = "vsi-vni"
  subnet         = var.subnet_id
  resource_group = var.resource_group_id
  security_groups = []
  allow_ip_spoofing         = "true"
  auto_delete               = false
  enable_infrastructure_nat = true
}

resource "ibm_is_instance" "vsi" {

  for_each = {0: 1}
  name            = "vsi1"
  image           = "r010-17a6c2b3-c93b-4018-87ca-f078ef21e02b"
  profile         = "bx3d-2x10"
  resource_group  = var.resource_group_id
  vpc             = var.vpc_id
  zone            = "eu-de-1"
  lifecycle {
    ignore_changes = [
      image
    ]
  }

  dynamic "primary_network_attachment" {
    for_each = var.use_legacy_network_interface ? [] : [1]
    content {
      name = ibm_is_virtual_network_interface.primary_vni[each.key].name
      virtual_network_interface {
        id = ibm_is_virtual_network_interface.primary_vni[each.key].id
      }
    }
  }


  boot_volume {
    encryption = ibm_kms_key.key.crn
    name       = "boot-key"
    size       = 100
  }
}

