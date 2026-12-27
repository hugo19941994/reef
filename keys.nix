# SSH public keys allowed to log into octo and pi as root: one key per device.
#
# Adding a device: create a key on it (Secretive on macOS, Windows Hello / YubiKey
# elsewhere), add a line here, open a PR. Removing a device: delete its line.
# Comment format: <purpose>@<device>.
{
  # Secretive key on the work MacBook; requires Touch ID per use.
  # Remove when leaving the job.
  work-mbp = "ecdsa-sha2-nistp384 AAAAE2VjZHNhLXNoYTItbmlzdHAzODQAAAAIbmlzdHAzODQAAABhBFgEdOcJkZb9GpYnS1Zo2jUBo4Rb3ccbRMvv3nDNHiACA2awfPwWnW0/vxoebXlnotOiyQRsvDJkh9HUzKbQ+Gvbht6HJhzLhcK10fGhAjVGfXqDcp2ycQuCbytV9x7e0g== octo@work-mbp";
}
