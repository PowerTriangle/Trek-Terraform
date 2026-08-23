resource "oci_core_vcn" "trek_vcn" {
  compartment_id = var.compartment_id
  cidr_block     = "10.0.0.0/16"
  display_name   = "trek-vcn"
  dns_label      = "trekvenv"
}

resource "oci_core_internet_gateway" "trek_igw" {
  compartment_id = var.compartment_id
  vcn_id         = oci_core_vcn.trek_vcn.id
  display_name   = "trek-igw"
}

resource "oci_core_default_route_table" "trek_default_route_table" {
  manage_default_resource_id = oci_core_vcn.trek_vcn.default_route_table_id
  display_name               = "trek-route-table"

  route_rules {
    destination       = "0.0.0.0/0"
    network_entity_id = oci_core_internet_gateway.trek_igw.id
  }
}

resource "oci_core_security_list" "trek_security_list" {
  compartment_id = var.compartment_id
  vcn_id         = oci_core_vcn.trek_vcn.id
  display_name   = "trek-security-list"

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "all"
  }

  ingress_security_rules {
    protocol = "6"
    source   = "0.0.0.0/0"
    tcp_options {
      min = 22
      max = 22
    }
  }

  ingress_security_rules {
    protocol = "6"
    source   = "0.0.0.0/0"
    tcp_options {
      min = 80
      max = 80
    }
  }

  ingress_security_rules {
    protocol = "6"
    source   = "0.0.0.0/0"
    tcp_options {
      min = 443
      max = 443
    }
  }
}

resource "oci_core_subnet" "trek_subnet" {
  compartment_id             = var.compartment_id
  vcn_id                     = oci_core_vcn.trek_vcn.id
  cidr_block                 = "10.0.1.0/24"
  display_name               = "trek-subnet"
  dns_label                  = "treksub"
  security_list_ids          = [oci_core_security_list.trek_security_list.id]
  route_table_id             = oci_core_vcn.trek_vcn.default_route_table_id
  prohibit_public_ip_on_vnic = false
}

data "oci_core_images" "ubuntu_image" {
  compartment_id           = var.compartment_id
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "22.04"
  shape                    = var.instance_shape
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

data "oci_identity_availability_domains" "ads" {
  compartment_id = var.compartment_id
}

resource "oci_core_instance" "trek_server" {
  compartment_id      = var.compartment_id
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  display_name        = "trek-server"
  shape               = var.instance_shape

  shape_config {
    ocpus         = var.instance_ocpus
    memory_in_gbs = var.instance_memory_gb
  }

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.ubuntu_image.images[0].id
    boot_volume_size_in_gbs = 200 # <--- Right here inside the VM resource block
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.trek_subnet.id
    assign_public_ip = false

  }

  metadata = {
    ssh_authorized_keys = var.ssh_public_key
    user_data           = filebase64("${path.module}/cloud-init.yaml")
  }
}

# 1. Grab the VNIC attachment ID from your server instance
data "oci_core_vnic_attachments" "server_vnics" {
  compartment_id = var.compartment_id
  instance_id    = oci_core_instance.trek_server.id
}

# 2. Get the actual primary private IP object using that VNIC ID
data "oci_core_private_ips" "server_private_ips" {
  vnic_id = data.oci_core_vnic_attachments.server_vnics.vnic_attachments[0]["vnic_id"]
}

# 3. Create the Reserved Public IP and bind it to the correct private IP OCID
resource "oci_core_public_ip" "trek_reserved_ip" {
  compartment_id = var.compartment_id
  lifetime       = "RESERVED"
  display_name   = "trek-reserved-ip"
  private_ip_id  = data.oci_core_private_ips.server_private_ips.private_ips[0]["id"]
}

output "instance_public_ip" {
  description = "The public IP address of your Trek server instance."
  value       = oci_core_instance.trek_server.public_ip
}