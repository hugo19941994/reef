# SSH public keys allowed to log into octo as root: one key per device.
#
# Adding a device: create a key on it (Secretive on macOS, Windows Hello / YubiKey
# elsewhere), add a line here, open a PR. Removing a device: delete its line.
# Comment format: <purpose>@<device>.
{
  # Secure Enclave key (Secretive) on the work MacBook; requires Touch ID per use.
  # Remove when leaving the job.
  work-mbp = "ecdsa-sha2-nistp256 AAAAE2VjZHNhLXNoYTItbmlzdHAyNTYAAAAIbmlzdHAyNTYAAABBBFEfrF3Gy58miZXitpfRUw3vdITEWXFqn45qAUvViMxhMjj2SuC2QgrtWvaedho6h91OrOxQuBstjITgt+tT/f0= octo@work-mbp";
}
