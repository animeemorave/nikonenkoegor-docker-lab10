packer {
  required_version = ">= 1.11.0"
  required_plugins {
    qemu = {
      source  = "github.com/hashicorp/qemu"
      version = "= 1.1.8"
    }
    ansible = {
      source  = "github.com/hashicorp/ansible"
      version = "= 1.1.6"
    }
  }
}

variable "qemu_prefix" {
  type    = string
  default = "/opt/homebrew/opt/qemu"
}

locals {
  image_id = "lab13-${formatdate("YYYYMMDD-hhmmss", timestamp())}"
}

source "qemu" "ubuntu" {
  qemu_binary       = "${var.qemu_prefix}/bin/qemu-system-aarch64"
  accelerator       = "hvf"
  machine_type      = "virt"
  cpus              = 2
  memory            = 2048
  headless          = true
  disk_image        = true
  disk_size         = "12288M"
  format            = "qcow2"
  disk_interface    = "virtio"
  cdrom_interface   = "virtio-scsi"
  net_device        = "virtio-net-pci"
  iso_url           = "https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-arm64.img"
  iso_checksum      = "file:https://cloud-images.ubuntu.com/noble/current/SHA256SUMS"
  output_directory  = "${path.root}/.build/image"
  vm_name           = "lab13.qcow2"
  efi_boot          = true
  efi_firmware_code = "${var.qemu_prefix}/share/qemu/edk2-aarch64-code.fd"
  efi_firmware_vars = fileexists("${var.qemu_prefix}/share/qemu/edk2-aarch64-vars.fd") ? "${var.qemu_prefix}/share/qemu/edk2-aarch64-vars.fd" : "${var.qemu_prefix}/share/qemu/edk2-arm-vars.fd"
  efi_drop_efivars  = true
  qemuargs          = [["-cpu", "host"]]
  cd_label          = "cidata"
  cd_content = {
    "user-data" = templatefile("${path.root}/cloud-init/user-data.pkrtpl", {
      public_key = trimspace(file("${path.root}/.build/packer-ssh.pub"))
    })
    "meta-data" = "instance-id: ${local.image_id}\nlocal-hostname: lab13-build\n"
  }
  ssh_username              = "ubuntu"
  ssh_private_key_file      = "${path.root}/.build/packer-ssh"
  ssh_clear_authorized_keys = true
  ssh_timeout               = "15m"
  shutdown_command          = "sudo /sbin/shutdown -P now"
  shutdown_timeout          = "5m"
}

build {
  sources = ["source.qemu.ubuntu"]

  provisioner "ansible" {
    playbook_file   = "${path.root}/ansible/provision.yml"
    user            = "ubuntu"
    use_proxy       = false
    extra_arguments = ["--extra-vars", "image_id=${local.image_id}"]
  }

  post-processor "manifest" {
    output = "${path.root}/.build/manifest.json"
    custom_data = {
      image_id = local.image_id
    }
  }
}
