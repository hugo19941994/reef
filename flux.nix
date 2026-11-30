# Flux (GitOps for everything inside k3s), bootstrapped by NixOS so a fresh install
# needs no manual steps:
#
#   1. k3s auto-deploys Flux's own manifests (k8s/clusters/octo/flux-system/), the same
#      files Flux then keeps applying itself. Both read them from the same commit, so they
#      never disagree.
#   2. flux-sops-age creates the sops-age Secret from sops-nix, so Flux can decrypt
#      k8s/**/*.sops.yaml.
#   3. Flux syncs k8s/clusters/octo from GitHub and manages everything in it.
#
# Flux upgrades come from Renovate (flux manager) bumping gotk-components.yaml.
#
#   kubectl --context octo -n flux-system get gitrepository,kustomization
#   flux --context octo get all          # if the flux CLI is installed on the Mac
{ config, ... }:
let
  fluxDir = ./k8s/clusters/octo/flux-system;
in
{
  services.k3s.manifests = {
    flux-components.source = "${fluxDir}/gotk-components.yaml";
    flux-sync.source = "${fluxDir}/gotk-sync.yaml";
  };

  # Flux's age private key (its public key is &flux in .sops.yaml).
  sops.secrets.flux-age-key = {
    sopsFile = ./secrets/flux.yaml;
    restartUnits = [ "flux-sops-age.service" ];
  };

  systemd.services.flux-sops-age = {
    description = "Give Flux its SOPS age key (sops-age Secret)";
    after = [ "k3s.service" ];
    wants = [ "k3s.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      # k3s's API may not be up yet right after boot.
      Restart = "on-failure";
      RestartSec = 15;
    };
    path = [ config.services.k3s.package ];
    script = ''
      k3s kubectl get --raw /readyz >/dev/null
      k3s kubectl create namespace flux-system --dry-run=client -o yaml | k3s kubectl apply -f -
      k3s kubectl -n flux-system create secret generic sops-age \
        --from-file=age.agekey=${config.sops.secrets.flux-age-key.path} \
        --dry-run=client -o yaml | k3s kubectl apply -f -
    '';
  };
}
