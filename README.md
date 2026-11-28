# nixos-tiny

NixOS configuration for a Hetzner Cloud CAX11 (ARM64), deployed from a Mac.

- IPv4: `2.31.221.121`
- IPv6: `2a01:4f8:c013:3c9::1/64`

## Prerequisites (on the Mac)

```sh
curl -fsSL https://install.determinate.systems/nix | sh -s -- install
```

## First install (WIPES THE DISK)

```sh
nix run github:nix-community/nixos-anywhere -- \
  --flake .#tiny --build-on remote --target-host root@2.31.221.121
ssh-keygen -R 2.31.221.121   # host key changes after install
```

## Deploy changes

```sh
nix run nixpkgs#nixos-rebuild -- switch --flake .#tiny \
  --target-host root@2.31.221.121 --build-host root@2.31.221.121
```

## Update packages

```sh
nix flake update && git commit -am "flake update"   # then deploy as above
```

## Rollback

`nixos-rebuild switch --rollback` on the server, or pick an older generation
in the boot menu via the Hetzner web console.

## kubectl from the Mac

```sh
scp root@2.31.221.121:/etc/rancher/k3s/k3s.yaml ~/.kube/tiny.yaml
sed -i '' 's/127.0.0.1/2.31.221.121/' ~/.kube/tiny.yaml
KUBECONFIG=~/.kube/tiny.yaml kubectl get nodes
```
