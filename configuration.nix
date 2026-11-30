{
  config,
  modulesPath,
  pkgs,
  ...
}:
{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = false;

  # Newest mainline kernel instead of the LTS default. nixpkgs moves this to each new
  # kernel release, so daily lock updates can bring a new major version; it takes effect
  # on the next reboot.
  boot.kernelPackages = pkgs.linuxPackages_latest;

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
    # No public TCP ports. SSH (22) and the Kubernetes API (6443) are only reachable over
    # Tailscale; public web traffic arrives through the Cloudflare Tunnel (cloudflared
    # connects out). The only public port is Tailscale's UDP 41641 (openFirewall below).
    allowedTCPPorts = [ ];
    # cni0/flannel.1: let pods reach services on the host (e.g. CoreDNS -> API server).
    # tailscale0: anything coming over the tailnet is trusted (SSH, kubectl, ...).
    trustedInterfaces = [
      "cni0"
      "flannel.1"
      "tailscale0"
    ];
  };

  # Tailscale on the host, so it keeps working even if k3s is broken.
  # On a fresh install it joins the tailnet by itself (tailscaled-autoconnect) using an
  # OAuth client secret from secrets/octo.yaml. OAuth-registered nodes must be tagged;
  # tag:octo is declared under tagOwners in the tailnet policy. Once logged in, the
  # secret isn't used again.
  sops.secrets.tailscale-auth-key = { };
  services.tailscale = {
    enable = true;
    openFirewall = true; # UDP 41641 for direct (non-relayed) connections
    authKeyFile = config.sops.secrets.tailscale-auth-key.path;
    authKeyParameters = {
      preauthorized = true; # no manual device approval
      ephemeral = false; # stay in the tailnet while offline/rebooting
    };
    extraUpFlags = [ "--advertise-tags=tag:octo" ];
  };

  # Single-node k3s server. Kubeconfig ends up in /etc/rancher/k3s/k3s.yaml
  services.k3s = {
    enable = true;
    role = "server";
    # Not pinned on purpose: uses nixpkgs' default `pkgs.k3s`, so Kubernetes follows
    # nixos-unstable and moves to new minor versions with the daily lock updates. A minor
    # upgrade migrates the datastore and can't be rolled back by booting an older generation.
    extraFlags = [
      # Names kubectl may use to reach the API over Tailscale.
      "--tls-san=octo"
      "--tls-san=octo.tail12b39.ts.net"
      "--tls-san=100.96.240.72"
      "--write-kubeconfig-mode=0600"
    ];
    # Bundled add-ons we don't use:
    # - traefik: public traffic comes in through cloudflared (Flux); our own ingress
    #   controller, if any, is managed by Flux too.
    # - servicelb: binds LoadBalancer Services to host ports. Nothing should listen on
    #   public ports; cloudflared makes outbound connections only.
    disable = [
      "traefik"
      "servicelb"
    ];
  };

  services.openssh = {
    enable = true;
    # Don't open port 22 publicly; SSH works over Tailscale (trusted interface).
    # Emergency access: Hetzner web console -> boot the previous generation,
    # or Hetzner rescue system.
    openFirewall = false;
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
    experimental-features = [
      "nix-command"
      "flakes"
    ];
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  environment.systemPackages = with pkgs; [
    git
    btop
  ];

  # Neovim as the editor; `vi` and `vim` still work as aliases.
  programs.neovim = {
    enable = true;
    defaultEditor = true; # sets $EDITOR
    viAlias = true;
    vimAlias = true;
  };

  # Set once at install time. Do not change it when upgrading NixOS.
  system.stateVersion = "26.05";
}
