# Pull-based auto-deploy: every minute, check whether `main` on GitHub moved.
# If it did, `nixos-rebuild switch` to exactly that commit.
#
# The repo is public, so it's read over HTTPS without credentials. (If it ever goes
# private again, this needs a read-only deploy key.)
#
#   journalctl -u reef-deploy -f       # watch deploys
#   systemctl start reef-deploy        # check right now instead of waiting
#   rm /var/lib/reef-deploy/last-rev   # retry a commit that failed to deploy
{ config, pkgs, ... }:
let
  stateDir = "/var/lib/reef-deploy";
  repo = "https://github.com/hugo19941994/reef.git";
  flakeUrl = "git+${repo}?ref=main";
in
{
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
      nixos-rebuild switch --refresh --flake "${flakeUrl}&rev=$rev#${config.networking.hostName}"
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
