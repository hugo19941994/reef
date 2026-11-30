# Reboot when a deploy brought a new kernel: it only takes effect after a reboot.
# Same check as system.autoUpgrade's allowReboot: compare the kernel, initrd and kernel
# modules of the system we booted with those of the currently active system.
#
# Runs at 06:30 Madrid time, after Renovate's nightly lock file update ("before 6am") has
# been merged and deployed. If nothing changed, it does nothing.
#
#   journalctl -u reboot-if-needed      # each run's decision
#   systemctl list-timers reboot-if-needed
{ config, pkgs, ... }:
{
  systemd.services.reboot-if-needed = {
    description = "Reboot if the running kernel is older than the deployed one";
    serviceConfig.Type = "oneshot";
    path = [
      pkgs.coreutils
      pkgs.gnused
      config.systemd.package
    ];
    script = ''
      booted=$(readlink /run/booted-system/{initrd,kernel,kernel-modules})
      current=$(readlink /run/current-system/{initrd,kernel,kernel-modules})
      if [ "$booted" = "$current" ]; then
        echo "Running kernel is current, nothing to do"
        exit 0
      fi
      # Never interrupt nixos-rebuild halfway; try again next time.
      if systemctl is-active --quiet reef-deploy; then
        echo "A deploy is running, skipping"
        exit 0
      fi
      new=$(readlink /run/current-system/kernel | sed -E 's|.*-linux-([^/]+)/.*|\1|')
      echo "New kernel deployed ($(uname -r) -> $new), rebooting"
      systemctl reboot
    '';
  };

  systemd.timers.reboot-if-needed = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 06:30:00 Europe/Madrid";
      # If 06:30 was missed (octo was off), wait for the next day instead of rebooting at
      # a random time.
      Persistent = false;
    };
  };
}
