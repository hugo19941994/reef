<p align="center">
  <img src=".github/logo.svg" alt="reef" width="420">
</p>

NixOS configurations for `octo` (Hetzner Cloud) and `pi` (Raspberry Pi 4 at home), deployed from a Mac.

## Machines

| Host | Type | IPv4 | IPv6 |
|------|------|------|------|
| `octo` | CAX11 (ARM64), k3s | `2.31.221.121` | `2a01:4f8:c013:3c9::1/64` |
| `pi` | Raspberry Pi 4 (8 GB), USB SSD, Docker Compose | `192.168.0.58` (home network) | – |

Each machine's own files are in `octo/` and `pi/`; what they share is in the repo root
(`common.nix`, `secrets.nix`, `deploy.nix`, `auto-reboot.nix`, `keys.nix`) and `secrets/`. Unless
it says otherwise, the rest of this README is about octo.


## Prerequisites (on the Mac)

```sh
curl -fsSL https://install.determinate.systems/nix | sh -s -- install
```

## First install (WIPES THE DISK)

Boot the Hetzner rescue system, then:

```sh
ssh-keygen -R 2.31.221.121   # the rescue system has its own host key
octo/reinstall.sh            # Touch ID to decrypt octo's host key, then nixos-anywhere
```

The script restores octo's SSH host key from `secrets/octo-host-key.yaml`, so the new install
can decrypt `secrets/octo.yaml` immediately and `ssh root@octo` keeps the same host key.

## Deploy changes

**Automatic:** push to `main`. Within ~1 minute octo and pi pull the new commit and run
`nixos-rebuild switch` on themselves (see `deploy.nix`). Watch it with:

```sh
ssh root@octo.tail12b39.ts.net journalctl -u reef-deploy -f
ssh root@octo.tail12b39.ts.net nixos-version --configuration-revision   # commit currently deployed
```

A commit that fails to deploy is not retried; push a fix (or `rm /var/lib/reef-deploy/last-rev`).
Note: a manual deploy from the Mac (below) is only temporary; the next push to `main` replaces it.

**Manual** (testing uncommitted changes):

```sh
nix run nixpkgs#nixos-rebuild -- switch --flake .#octo \
  --target-host root@octo.tail12b39.ts.net --build-host root@octo.tail12b39.ts.net
```

## Update packages

```sh
nix flake update && git commit -am "flake update"   # then deploy as above
```

## Rollback

`nixos-rebuild switch --rollback` on the server, or pick an older generation
in the boot menu via the Hetzner web console.

## kubectl from the Mac

Adds an `octo` context to `~/.kube/config`. The API is only reachable over Tailscale
(`octo.tail12b39.ts.net`).

```sh
scp root@octo.tail12b39.ts.net:/etc/rancher/k3s/k3s.yaml ~/.kube/octo.yaml
sed -i '' -e 's/127.0.0.1/octo.tail12b39.ts.net/' -e 's/: default$/: octo/' ~/.kube/octo.yaml
chmod 600 ~/.kube/octo.yaml
KUBECONFIG=~/.kube/config:~/.kube/octo.yaml kubectl config view --flatten > /tmp/kc && mv /tmp/kc ~/.kube/config
kubectl --context octo get nodes
```

## Tailscale

A fresh install joins the tailnet by itself on first boot (`tailscaled-autoconnect`), using the
`tailscale-auth-key` in `secrets/octo.yaml`: an OAuth client secret (scope Auth Keys: Write,
tag `tag:octo`) that doesn't expire. octo is registered as `tag:octo`, pre-approved, with key
expiry off. Afterwards `ssh root@octo.tail12b39.ts.net` works from any device on the tailnet
whose key is in `keys.nix`.

**SSH keys** (`keys.nix`): each machine has its own list, with one key per device, comment
`<purpose>@<device>` (e.g. `octo@work-mbp`, a Secure Enclave key in Secretive). Adding or
removing a device is a small PR. octo's key should also be in the Hetzner Cloud project's SSH
keys, so the rescue system used by `octo/reinstall.sh` accepts it.

Before a reinstall, delete the old `octo` machine in the Tailscale admin console, so the new
one gets the name `octo` (not `octo-1`). Its Tailscale IP will change; k3s still lists the old
IP as a TLS SAN, so use the `octo.tail12b39.ts.net` name for kubectl.

**No public TCP ports**: SSH and kubectl only work over Tailscale, and web traffic comes in
through the Cloudflare Tunnel. The only open public port is UDP 41641 (Tailscale).
If Tailscale is broken: Hetzner web console -> pick the previous generation in the boot menu,
or boot the Hetzner rescue system.

### Storage Box via Tailscale

The Hetzner Storage Box `u341051.your-storagebox.de` (same location) has external
reachability off: it only accepts logins from Hetzner's network. octo forwards ports 23
(SFTP/rsync/borg) and 445 (SMB) to it, on its **Tailscale interface only**
(`octo/storagebox.nix`, systemd sockets bound to `tailscale0`). The box is resolved by hostname on
every connection, since its IPs aren't static.

```sh
sftp -P 23 u341051@octo.tail12b39.ts.net     # first time: accept the box's host key
open smb://u341051@octo.tail12b39.ts.net/backup
```

Optional alias: a DNS-only `A` record (e.g. `storage.hugofs.com`) → octo's Tailscale IP
`100.96.240.72`.

## Secrets

Encrypted with [sops](https://github.com/getsops/sops) + age, decrypted on octo by
[sops-nix](https://github.com/Mic92/sops-nix) into `/run/secrets/` (never the Nix store).
`.sops.yaml` lists who can decrypt each file:

| Key | Where | Used for |
|---|---|---|
| `age1tagpq1mqf…` | Secure Enclave on the Mac (Touch ID), post-quantum | Daily editing |
| `age1pq15sf3w…` | Backup key: Apple Passwords + offline copy, post-quantum | Backup if the Mac is lost |
| `age1j2sa…` | octo's SSH host key | Decrypting `secrets/octo.yaml` and `secrets/flux.yaml` at boot |
| `age1ttxm…` | pi's SSH host key | Decrypting `secrets/pi.yaml` at boot |
| `age1gv6q…` | Flux, in the cluster (`sops-age` Secret) | Decrypting `octo/k8s/**/*.sops.yaml` |

```sh
brew install sops age age-plugin-se
sops secrets/octo.yaml                  # edit (decrypts, opens $EDITOR, re-encrypts)
sops updatekeys secrets/*.yaml          # after changing keys in .sops.yaml
```

octo's age key comes from its host key:
`ssh root@octo.tail12b39.ts.net cat /etc/ssh/ssh_host_ed25519_key.pub | nix run nixpkgs#ssh-to-age`.
`secrets/octo-host-key.yaml` holds a backup of that host key, readable only by Hugo's keys;
`octo/reinstall.sh` puts it back on a fresh install so the age key never changes.

## Kubernetes (Flux)

Everything inside k3s is managed by [Flux](https://fluxcd.io) from `octo/k8s/cluster/`:
commit there, and Flux applies it within ~1 minute (and deletes what you remove).

- **Bootstrap** (`octo/flux.nix`): k3s auto-deploys Flux's own manifests
  (`octo/k8s/cluster/flux-system/`), and `flux-sops-age` gives Flux its age key from
  `secrets/flux.yaml`. A fresh install needs no manual steps.
- **Secrets**: name them `*.sops.yaml` under `octo/k8s/` and encrypt with `sops -e -i <file>`;
  only `data`/`stringData` get encrypted. Flux decrypts them with its own key, so the cluster
  never holds octo's host key.
  In the cluster, k3s encrypts Secrets at rest (`--secrets-encryption`; check with
  `k3s secrets-encrypt status` on octo).
- **Upgrades**: Renovate regenerates `gotk-components.yaml` for new Flux releases; automerged
  once CI passes.
- Controllers: source, kustomize, helm. Add `notification-controller` to the `--components`
  list (regenerate with `flux install --export`) for alerts or commit statuses.

```sh
kubectl --context octo -n flux-system get gitrepository,kustomization
kubectl --context octo -n flux-system logs deploy/kustomize-controller
```

Layout: `octo/k8s/cluster/` holds Flux's own config (`flux-system/`) and `apps.yaml`, which
applies `octo/k8s/apps/`: one folder per app (cloudflared, the blog, …), listed in
`octo/k8s/apps/kustomization.yaml`. Apps are a separate Flux sync, so a broken app can't block
Flux's own updates. Renovate bumps container images in `octo/k8s/apps/`.

### Public traffic: Cloudflare Tunnel

Public HTTP(S) reaches the cluster only through the Cloudflare Tunnel `octo`
(`octo/k8s/apps/cloudflared/`): cloudflared connects *out* to Cloudflare, so nothing
listens on public ports. Cloudflare terminates TLS for `*.hugofs.com`.

To publish a hostname:
1. `cloudflared tunnel route dns octo <name>.hugofs.com` on the Mac (creates the CNAME; needs
   `~/.cloudflared/cert.pem` from `cloudflared tunnel login`, which never goes in the repo)
2. add an `ingress` rule in `octo/k8s/apps/cloudflared/config.yaml` above the 404 rule,
   e.g. `service: http://blog.blog.svc:80`

### Apps

| App | Folder | Public URL |
|---|---|---|
| Blog (static site on nginx; source: [hugofs](https://github.com/hugo19941994/hugofs)) | `octo/k8s/apps/hugofs/` | https://hugofs.com |
| Cloudflare Tunnel | `octo/k8s/apps/cloudflared/` | – |

The blog image (`ghcr.io/hugo19941994/hugofs`) is pinned as `latest@sha256:…`. hugofs's CD pushes
a new `latest` on every push to its `main`; Renovate opens a digest bump, which is
**automerged** once `check` and `build` pass, and Flux rolls it out. It runs as the image's
nginx user (uid 101) with a read-only root filesystem.

## Raspberry Pi

`pi/compose.yaml` runs Homebridge, Matterbridge, UniFi OS Server, ArchiSteamFarm and oxyROMon
(`pi/containers.nix`). Their data is in `/srv` on the Pi, never in this public repo.

| App | URL |
|---|---|
| Homebridge | http://192.168.0.58:8581 |
| Matterbridge | http://192.168.0.58:8283 |
| UniFi | https://192.168.0.58:11443 |
| ArchiSteamFarm | http://192.168.0.58:1242 |
| oxyROMon | http://pi.tail12b39.ts.net:8000 (Tailscale only: it has no login) |

- **File share:** `smb://192.168.0.58/share`, or `smb://pi.tail12b39.ts.net/share` over
  Tailscale (`pi/samba.nix`, files in `/srv/share`). User `smb`; password:
  `sops decrypt --extract '["smb-password"]' secrets/pi.yaml`.
- **ROMs:** oxyROMon keeps them in `roms/library` on the file share. Import DAT files in its web
  UI, put new ROMs in `roms/import`, then:

  ```sh
  docker exec -it oxyromon oxyromon import-roms /roms/import   # moves the ROMs it recognises
  docker exec -it oxyromon oxyromon sort-roms                  # shows every move and asks first
  ```
- **Updates:** Renovate opens a PR for each new image version. They aren't automerged: export
  a UniFi backup before merging a UniFi one.
- **Backups:** none yet.
- **Boot firmware:** deploys also update the `FIRMWARE` partition (`pi/firmware.nix`). An older
  generation doesn't undo that. The EEPROM is updated by hand (`rpi-eeprom-update`).
- **SSH:** `ssh root@pi.tail12b39.ts.net`, or `root@192.168.0.58` if Tailscale is broken.

**Install:** write the stock NixOS aarch64 SD image to the SSD, then, before the first boot,
put these on its `NIXOS_SD` partition:

- `/etc/ssh/ssh_host_ed25519_key` (mode 600), from `secrets/pi-host-key.yaml`, so the Pi can
  decrypt `secrets/pi.yaml`
- `/root/.ssh/authorized_keys`, from the `pi` keys in `keys.nix`

Boot it and deploy:

```sh
nix run nixpkgs#nixos-rebuild -- switch --flake .#pi \
  --target-host root@192.168.0.58 --build-host root@192.168.0.58
```

The apps don't start until their data is in `/srv` (copied from the old system, keeping owners):

```sh
touch /srv/.data-restored && systemctl start pi-containers
```

## Tooling

| Command | What it does |
|---|---|
| `nix fmt` | Format all `.nix` files (nixfmt) |
| `nix flake check --no-build --all-systems` | Evaluate the full NixOS config: catches typos, wrong types, removed options |
| `nix run nixpkgs#statix -- check .` | Lint for anti-patterns (config in `statix.toml`) |
| `nix run nixpkgs#deadnix -- --fail .` | Find unused code |

CI (`.github/workflows/check.yml`) runs all four on every push and PR, plus a `build` job that
builds both machines' full systems natively on an ARM runner (both are aarch64). A red `build`
means one of them would fail to deploy that commit.

A ruleset on `main` requires `check` and `build` to pass before merging, and blocks deleting
or force-pushing `main`. Repo admins can bypass it in an emergency.

**Renovate** (`.github/renovate.json`) opens PRs for:
- `flake.lock` updates, daily before 6am (Madrid); **automerged** once `check` and `build` pass, then deployed by octo
- GitHub Actions versions
- The blog image digest (`octo/k8s/apps/hugofs/`); **automerged** once `check` and `build` pass, then deployed by Flux
- The Pi's container images (`pi/compose.yaml`); merged by hand
- Nothing else for nixpkgs: both machines follow `nixos-unstable`, so lock file maintenance brings everything. That includes k3s, which follows nixpkgs' default version (new Kubernetes minors arrive automatically).

Merged PRs deploy to octo automatically (see above). A new kernel takes effect after a reboot:
`auto-reboot.nix` reboots each machine at 06:30 (Madrid) when the deployed kernel differs from the running
one (`journalctl -u reboot-if-needed`). **Never change `system.stateVersion`.**
