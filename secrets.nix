# Secrets via sops-nix. Encrypted values live in secrets/*.yaml (see .sops.yaml for who
# can decrypt them). At activation they are decrypted with the machine's SSH host key into
# /run/secrets/ (RAM only), never into the world-readable Nix store.
#
# Edit on the Mac:  sops secrets/<host>.yaml
# Each secret is declared next to the module that uses it (e.g. tailscale-auth-key in
# common.nix).
{ config, ... }:
{
  sops = {
    defaultSopsFile = ./secrets + "/${config.networking.hostName}.yaml";
    age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    # Don't also import the RSA host key as a GPG key (sops-nix's default); nothing is
    # encrypted for it.
    gnupg.sshKeyPaths = [ ];
  };
}
