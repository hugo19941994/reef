# SSH public keys allowed to log in as root, per machine: one key per device.
#
# Adding a device: create a key on it for each machine (Secretive on macOS, Windows Hello /
# YubiKey elsewhere), add the lines here, open a PR. Removing a device: delete its lines.
# Comment format: <purpose>@<device>.
{
  # work-mbp: Secretive keys on the work MacBook; require Touch ID per use.
  # Remove when leaving the job.
  octo.work-mbp = "ecdsa-sha2-nistp384 AAAAE2VjZHNhLXNoYTItbmlzdHAzODQAAAAIbmlzdHAzODQAAABhBFgEdOcJkZb9GpYnS1Zo2jUBo4Rb3ccbRMvv3nDNHiACA2awfPwWnW0/vxoebXlnotOiyQRsvDJkh9HUzKbQ+Gvbht6HJhzLhcK10fGhAjVGfXqDcp2ycQuCbytV9x7e0g== octo@work-mbp";

  pi.work-mbp = "ecdsa-sha2-nistp384 AAAAE2VjZHNhLXNoYTItbmlzdHAzODQAAAAIbmlzdHAzODQAAABhBOGyEM8dCY2/xliArTXX06GLML4iOv1k0tULP8EBBumZxBe2VMiH6grnVan/muxUkEjF+PrYQP6/vLqDy0yKXJtT46lg2J6dPAgwl0rRPk9LXR+4ds2qpP0kou2iJok7Zg== pi@work-mbp";
}
