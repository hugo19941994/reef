{ modulesPath, pkgs, ... }: {
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = false;

  networking.hostName = "tiny";

  # IPv4 via DHCP, IPv6 static (Hetzner doesn't hand it out via DHCP/RA).
  # Matched by MAC so the interface name (eth0 vs enp1s0) doesn't matter.
  networking.useNetworkd = true;
  systemd.network.networks."10-wan" = {
    matchConfig.MACAddress = "96:00:02:82:cb:ad";
    networkConfig.DHCP = "ipv4";
    address = [ "2a01:4f8:c013:3c9::1/64" ];
    routes = [ { Gateway = "fe80::1"; } ];
  };

  networking.firewall.enable = true;   # only SSH (22) is open by default

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMe++Go5VnWGDXPAnShJf6sFpXQPSwstuvOWTQikt3rs hfs@ken"
  ];

  # Small box: compressed swap in RAM, keep the Nix store tidy.
  zramSwap.enable = true;
  nix.settings = {
    auto-optimise-store = true;
    experimental-features = [ "nix-command" "flakes" ];
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  environment.systemPackages = with pkgs; [ vim git htop ];

  # Set once at install time. Do not change it when upgrading NixOS.
  system.stateVersion = "26.05";
}
