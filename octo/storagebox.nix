# Hetzner Storage Box u341051 (same location, Falkenstein), reachable from the tailnet
# through octo. The box's "external reachability" is off, so it only accepts logins from
# Hetzner's network; octo forwards to it.
#
# A proxy (not a subnet route) because Storage Box IPs aren't static: socat resolves the
# hostname on every connection, so IP changes don't matter.
#
#   sftp -P 23 u341051@octo.tail12b39.ts.net          # SFTP / rsync / borg (port 23)
#   smb://octo.tail12b39.ts.net/backup                  # SMB (Finder: Cmd+K)
#
# Each port is a systemd socket bound to tailscale0 only (BindToDevice), so it doesn't
# exist on the public interface regardless of firewalls. One short-lived, unprivileged
# socat per connection.
{ lib, pkgs, ... }:
let
  storageBox = "u341051.your-storagebox.de";
  ports = {
    sftp = 23; # SSH: SFTP, SCP, rsync, BorgBackup, restic
    smb = 445; # Samba/CIFS
  };
  tailscaleDevice = "sys-subsystem-net-devices-tailscale0.device";
in
{
  systemd.sockets = lib.mapAttrs' (
    name: port:
    lib.nameValuePair "storagebox-${name}" {
      description = "Storage Box ${name} proxy (port ${toString port}, tailnet only)";
      # Start once Tailscale's interface exists; stop if it goes away. The device wants it
      # (started when tailscale0 appears, e.g. at boot or after a tailscaled restart);
      # multi-user.target wants it too, so a deploy starts it when tailscale0 already exists.
      wantedBy = [
        tailscaleDevice
        "multi-user.target"
      ];
      bindsTo = [ tailscaleDevice ];
      after = [ tailscaleDevice ];
      socketConfig = {
        ListenStream = port;
        BindToDevice = "tailscale0";
        Accept = true;
      };
    }
  ) ports;

  systemd.services = lib.mapAttrs' (
    name: port:
    lib.nameValuePair "storagebox-${name}@" {
      description = "Storage Box ${name} proxy connection";
      serviceConfig = {
        ExecStart = "${lib.getExe pkgs.socat} STDIO TCP:${storageBox}:${toString port}";
        StandardInput = "socket";
        StandardOutput = "socket";
        StandardError = "journal";
        DynamicUser = true;
        # Sandboxing: socat only needs to resolve a name and open a TCP connection.
        CapabilityBoundingSet = "";
        NoNewPrivileges = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX" # name resolution (nscd/resolved)
        ];
        RestrictNamespaces = true;
        LockPersonality = true;
        MemoryDenyWriteExecute = true;
        SystemCallArchitectures = "native";
      };
    }
  ) ports;
}
