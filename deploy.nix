# Pull-based auto-deploy: every minute, check whether `main` on GitHub moved.
# If it did, `nixos-rebuild switch` to exactly that commit.
#
# The read-only deploy key (registered as a deploy key on the GitHub repo) is the
# `reef-deploy-key` secret in secrets/octo.yaml, decrypted by sops-nix to
# /run/secrets/reef-deploy-key.
#
#   journalctl -u reef-deploy -f       # watch deploys
#   systemctl start reef-deploy        # check right now instead of waiting
#   rm /var/lib/reef-deploy/last-rev   # retry a commit that failed to deploy
{ config, pkgs, ... }:
let
  stateDir = "/var/lib/reef-deploy";
  repo = "git@github.com:hugo19941994/reef.git";
  flakeUrl = "git+ssh://git@github.com/hugo19941994/reef.git?ref=main";
in
{
  sops.secrets.reef-deploy-key = { }; # root-only (0400) by default

  programs.ssh = {
    knownHosts."github.com".publicKey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
    extraConfig = ''
      Host github.com
        IdentityFile ${config.sops.secrets.reef-deploy-key.path}
    '';
  };

  # Delete the old hand-copied deploy key (replaced by the sops secret above).
  # Can be dropped once octo has applied it.
  systemd.tmpfiles.rules = [ "r ${stateDir}/id_ed25519" ];

  systemd.services.reef-deploy = {
    description = "Deploy the latest commit on reef's main branch";
    # This unit runs nixos-rebuild itself: never restart or stop it mid-switch.
    restartIfChanged = false;
    unitConfig.X-StopOnRemoval = false;
    serviceConfig = {
      Type = "oneshot";
      StateDirectory = "reef-deploy";
      StateDirectoryMode = "0700";
    };
    path = [
      config.nix.package
      config.system.build.nixos-rebuild
      pkgs.git
      pkgs.openssh
      pkgs.coreutils
    ];
    script = ''
      rev=$(git ls-remote ${repo} refs/heads/main | cut -f1)
      if [ -z "$rev" ]; then
        echo "Could not read main from GitHub" >&2
        exit 1
      fi

      # Only try each commit once; a failed deploy is retried on the next push.
      if [ "$rev" = "$(cat ${stateDir}/last-rev 2>/dev/null)" ]; then
        exit 0
      fi
      echo "$rev" > ${stateDir}/last-rev

      echo "Deploying $rev"
      nixos-rebuild switch --refresh --flake "${flakeUrl}&rev=$rev#octo"
      echo "Deployed $rev"
    '';
  };

  systemd.timers.reef-deploy = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "2min";
      OnUnitInactiveSec = "1min";
    };
  };
}
