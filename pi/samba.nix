# File share on the Pi's SSD, for the home network and the tailnet. There are no backups:
# don't keep the only copy of anything here.
#
#   smb://192.168.0.58/share            # at home (Finder: Cmd+K)
#   smb://pi.tail12b39.ts.net/share     # over Tailscale
#
# Log in as `smb`, with smb-password from secrets/pi.yaml.
{ config, ... }:
let
  user = "smb";
  folder = "/srv/share";
in
{
  # Only for the share: no login shell, SSH key or sudo.
  # Fixed IDs, because oxyROMon runs as this user in its container (compose.yaml).
  users.users.${user} = {
    isSystemUser = true;
    uid = 994;
    group = user;
  };
  users.groups.${user}.gid = 992;

  systemd.tmpfiles.rules = [
    "d ${folder} 0750 ${user} ${user} -"
    # oxyROMon: its database, the ROMs it manages, and new ROMs to import.
    "d /srv/oxyromon 0750 ${user} ${user} -"
    "d ${folder}/roms 0750 ${user} ${user} -"
    "d ${folder}/roms/library 0750 ${user} ${user} -"
    "d ${folder}/roms/import 0750 ${user} ${user} -"
  ];

  services.samba = {
    enable = true;
    # Only file sharing: no NetBIOS names, no Windows domains.
    nmbd.enable = false;
    winbindd.enable = false;
    settings = {
      global = {
        "server min protocol" = "SMB3";
        # Encrypt only for clients that ask: the Pi 4 has no AES hardware, so encrypting is slow.
        # Tailscale encrypts its own traffic, but on the home network files go unencrypted.
        "server smb encrypt" = "if_required";
        "smb ports" = 445;
        "map to guest" = "never";
        "load printers" = false;
        "disable spoolss" = true;
        # Store macOS metadata in extended attributes instead of ._ files.
        "vfs objects" = "catia fruit streams_xattr";
        "fruit:metadata" = "stream";
      };
      share = {
        path = folder;
        "valid users" = user;
        "read only" = false;
        "create mask" = "0640";
        "directory mask" = "0750";
      };
    };
  };

  # The tailnet is already trusted (configuration.nix).
  networking.firewall.interfaces.end0.allowedTCPPorts = [ 445 ];

  # Samba has its own password database, so load the password from the secret. Runs at boot
  # and when the secret changes.
  sops.secrets.smb-password.restartUnits = [ "samba-password.service" ];
  systemd.services.samba-password = {
    description = "Set the Samba password of ${user}";
    wantedBy = [ "multi-user.target" ];
    before = [ "samba-smbd.service" ];
    path = [ config.services.samba.package ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      StateDirectory = "samba/private";
      StateDirectoryMode = "0700";
    };
    script = ''
      password=$(< ${config.sops.secrets.smb-password.path})
      printf '%s\n%s\n' "$password" "$password" | smbpasswd -s -a ${user}
    '';
  };
}
