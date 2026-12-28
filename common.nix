# Settings shared by every machine.
{ config, pkgs, ... }:
{
  # Tailscale on the host, so it keeps working even if the containers are broken.
  # On a fresh install it joins the tailnet by itself (tailscaled-autoconnect) using an
  # OAuth client secret from secrets/<host>.yaml. OAuth-registered nodes must be tagged;
  # tag:<host> is declared under tagOwners in the tailnet policy. Once logged in, the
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
    extraUpFlags = [ "--advertise-tags=tag:${config.networking.hostName}" ];
  };

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };
  # One key per device for each machine; see keys.nix.
  users.users.root.openssh.authorizedKeys.keys =
    builtins.attrValues
      (import ./keys.nix).${config.networking.hostName};

  # Small machines: compressed swap in RAM, keep the Nix store tidy.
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

  # zsh as the login shell, also for root. Completion is on by default. Bash stays
  # installed, and scripts and services still use it.
  programs.zsh = {
    enable = true;
    # Without a ~/.zshrc, zsh would start its setup wizard on login.
    shellInit = "zsh-newuser-install() { :; }";
  };
  users.defaultUserShell = pkgs.zsh;

  # Neovim as the editor; `vi` and `vim` still work as aliases.
  programs.neovim = {
    enable = true;
    defaultEditor = true; # sets $EDITOR
    viAlias = true;
    vimAlias = true;
  };
}
