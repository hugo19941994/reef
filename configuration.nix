{ modulesPath, pkgs, ... }: {
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = false;

  networking.hostName = "octo";

  # IPv4 via DHCP, IPv6 static (Hetzner doesn't hand it out via DHCP/RA).
  # Matched by MAC so the interface name (eth0 vs enp1s0) doesn't matter.
  networking.useNetworkd = true;
  systemd.network.networks."10-wan" = {
    matchConfig.MACAddress = "96:00:02:82:cb:ad";
    networkConfig.DHCP = "ipv4";
    address = [ "2a01:4f8:c013:3c9::1/64" ];
    routes = [ { Gateway = "fe80::1"; } ];
  };

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
      80 443   # Traefik ingress (bundled with k3s)
      6443     # Kubernetes API (for kubectl from your Mac)
    ];
    # cni0/flannel.1: let pods reach services on the host (e.g. CoreDNS -> API server).
    # tailscale0: anything coming over the tailnet is trusted.
    trustedInterfaces = [ "cni0" "flannel.1" "tailscale0" ];
  };

  # Tailscale on the host, so it keeps working even if k3s is broken.
  # After the first boot, run `tailscale up` once to log in to your tailnet.
  services.tailscale = {
    enable = true;
    openFirewall = true;   # UDP 41641 for direct (non-relayed) connections
  };

  # Single-node k3s server. Kubeconfig ends up in /etc/rancher/k3s/k3s.yaml
  services.k3s = {
    enable = true;
    role = "server";
    # Pinned Kubernetes minor version. `nix flake update` only brings patch
    # releases; bump this one minor at a time (1.35 -> 1.36), never skip.
    package = pkgs.k3s_1_35;
    extraFlags = [
      "--tls-san=2.31.221.121"
      "--tls-san=octo"   # kubectl over Tailscale (MagicDNS name)
      "--write-kubeconfig-mode=0600"
    ];
  };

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
