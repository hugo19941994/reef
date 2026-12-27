# Runs compose.yaml with Docker. When the file changes, a deploy recreates only the
# containers that changed.
#
#   docker ps
#   docker logs -f homebridge
#   journalctl -u pi-containers
{ config, ... }:
{
  virtualisation.docker = {
    enable = true;
    autoPrune.enable = true; # weekly: remove images of old versions
    autoPrune.flags = [ "--all" ];
  };

  systemd.services.pi-containers = {
    description = "The Pi's Docker Compose apps";
    wantedBy = [ "multi-user.target" ];
    requires = [ "docker.service" ];
    wants = [ "network-online.target" ];
    after = [
      "docker.service"
      "network-online.target"
    ];
    # On a new install, wait until the data has been restored. Otherwise the apps would
    # start empty and create new identities (Homebridge would need pairing again).
    #   touch /srv/.data-restored && systemctl start pi-containers
    unitConfig.ConditionPathExists = "/srv/.data-restored";
    path = [ config.virtualisation.docker.package ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      # E.g. an image that can't be pulled right now.
      Restart = "on-failure";
      RestartSec = "1min";
    };
    # No `docker compose down` on stop: a deploy would then restart every app.
    script = "docker compose -f ${./compose.yaml} up --detach --remove-orphans";
  };
}
