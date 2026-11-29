#!/usr/bin/env bash
# Reinstall octo from scratch (WIPES THE DISK), keeping its SSH host key.
#
# The host key is restored from secrets/octo-host-key.yaml (encrypted for Hugo's keys only;
# decrypting asks for Touch ID). Keeping it means:
#   - sops-nix on the new install can decrypt secrets/octo.yaml right away
#   - SSH clients don't see a changed host key
#
# Usage: boot the Hetzner rescue system, then from the repo root:
#   scripts/reinstall.sh [root@2.31.221.121]
set -euo pipefail

target=${1:-root@2.31.221.121}
cd "$(dirname "$0")/.."

read -r -p "This WIPES the disk of $target and reinstalls octo. Type 'octo' to continue: " answer
if [ "$answer" != octo ]; then
  echo "Aborted."
  exit 1
fi

extra=$(mktemp -d)
trap 'rm -rf "$extra"' EXIT
install -d -m 755 "$extra/etc" "$extra/etc/ssh"

key="$extra/etc/ssh/ssh_host_ed25519_key"
(
  umask 077
  sops decrypt --extract '["ssh_host_ed25519_key"]' secrets/octo-host-key.yaml >"$key"
)
ssh-keygen -y -f "$key" >"$key.pub"
chmod 600 "$key"
chmod 644 "$key.pub"
echo "Restoring host key: $(ssh-keygen -lf "$key.pub")"

nix run github:nix-community/nixos-anywhere -- \
  --flake .#octo \
  --build-on remote \
  --extra-files "$extra" \
  --target-host "$target"
