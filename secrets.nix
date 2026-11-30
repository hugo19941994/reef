# Secrets via sops-nix. Encrypted values live in secrets/*.yaml (see .sops.yaml for who
# can decrypt them). At activation they are decrypted with octo's SSH host key into
# /run/secrets/ (RAM only), never into the world-readable Nix store.
#
# Edit on the Mac:  sops secrets/octo.yaml
# Each secret is declared next to the module that uses it (e.g. tailscale-auth-key in
# configuration.nix).
{
  sops = {
    defaultSopsFile = ./secrets/octo.yaml;
    age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    # Don't also import the RSA host key as a GPG key (sops-nix's default); nothing is
    # encrypted for it.
    gnupg.sshKeyPaths = [ ];
  };
}
