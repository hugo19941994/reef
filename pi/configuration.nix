# Raspberry Pi 4 (8 GB) at home, booting from a USB SSD.
{ pkgs, ... }:
{
  # The SSD is written from the stock NixOS aarch64 SD image: the Pi's firmware loads
  # U-Boot from the FIRMWARE partition, and U-Boot reads /boot/extlinux on the root one.
  # firmware.nix keeps the FIRMWARE partition up to date.
  boot.loader.grub.enable = false;
  boot.loader.generic-extlinux-compatible = {
    enable = true;
    configurationLimit = 10;
  };
  # Newest kernel, like octo. If one doesn't boot, there's no remote console here: pick an
  # older generation in the boot menu with a screen and keyboard.
  boot.kernelPackages = pkgs.linuxPackages_latest;
  # Needed to find the root disk: PCIe -> USB controller -> USB SATA adapter.
  boot.initrd.availableKernelModules = [
    "pcie-brcmstb"
    "reset-raspberrypi"
    "xhci_pci"
    "usb_storage"
    "uas"
  ];

  fileSystems."/" = {
    device = "/dev/disk/by-label/NIXOS_SD";
    fsType = "ext4";
    options = [ "noatime" ];
  };

  networking.hostName = "pi";
  time.timeZone = "Europe/Madrid";

  # Address by DHCP. The router must keep giving it 192.168.0.58: UniFi devices look for
  # the controller there (UOS_SYSTEM_IP in compose.yaml).
  networking.useNetworkd = true;
  systemd.network.networks."10-lan" = {
    matchConfig.Name = "end0"; # the built-in Ethernet port
    networkConfig.DHCP = "yes";
    dhcpV4Config = {
      # Same DHCP identity as any other OS on this Pi, so the router sees the same device.
      ClientIdentifier = "mac";
      # Keep the address across restarts: the UniFi devices look for their server there.
      # The router decides, so also reserve it there.
      RequestAddress = "192.168.0.58";
      SendRelease = false;
    };
  };

  # SSH stays open on the home network too (keys only), in case Tailscale breaks.
  services.openssh.openFirewall = true;

  networking.firewall = {
    enable = true;
    trustedInterfaces = [ "tailscale0" ];
    # Only for containers on the host network (Homebridge, Matterbridge). Ports published
    # by Docker (UniFi, ASF) bypass this firewall. oxyROMon (8000) is left out on purpose:
    # it has no login, so only the tailnet can reach it.
    interfaces.end0 = {
      allowedTCPPorts = [
        5540 # Matterbridge: Matter
        8283 # Matterbridge: web UI
        8485 # Matterbridge
        8581 # Homebridge: web UI
      ];
      # Homebridge's bridges. The LG TV is a separate accessory that gets a new random
      # port on every start, so this has to be the whole ephemeral range.
      allowedTCPPortRanges = [
        {
          from = 32768;
          to = 60999;
        }
      ];
      allowedUDPPorts = [
        5353 # mDNS: how Apple Home and Matter find the bridges
        5540 # Matterbridge: Matter
        5683 # Matterbridge: CoAP (Shelly)
      ];
    };
  };

  # Set once at install time. Do not change it when upgrading NixOS.
  system.stateVersion = "27.05";
}
