# Keeps the Pi's boot files (startup firmware, U-Boot, config.txt) on the FIRMWARE partition
# up to date: every deploy copies them there. They run before the boot menu, so picking an
# older generation does NOT undo a bad update: put the files back from another computer.
# The EEPROM isn't covered; update it by hand with rpi-eeprom-update.
{ pkgs, ... }:
let
  # Only the Pi 4's files. The full package has every model's, and copying those needs more
  # free space than this 30 MB partition has.
  pi4Firmware = pkgs.runCommand "raspberrypi-firmware-pi4" { } ''
    src=${pkgs.raspberrypifw}/share/raspberrypi/boot
    dst=$out/share/raspberrypi/boot
    mkdir -p $dst
    cp $src/{bootcode.bin,start4*.elf,fixup4*.dat,bcm2711-rpi-4-b.dtb} $dst/
  '';
in
{
  fileSystems."/boot/firmware" = {
    device = "/dev/disk/by-label/FIRMWARE";
    fsType = "vfat";
    options = [
      "nofail"
      "noatime"
      "umask=0077"
    ];
  };

  hardware.raspberry-pi = {
    firmware = {
      enable = true;
      package = pi4Firmware;
      uboot.enable = true;
    };
    # config.txt: the profile's defaults, without what a Pi with no screen doesn't need.
    configtxt = {
      settings.all = {
        camera_auto_detect = null;
        display_auto_detect = null;
        disable_fw_kms_setup = null; # graphics
        max_framebuffers = null; # graphics
        dtparam = null; # audio
      };
      # As in the NixOS SD image. Should be the default, but reports differ.
      settings.pi4.enable_gic = true;
      deviceTreeOverlays.all = [ ]; # graphics (vc4-kms-v3d)
    };
  };

  # The device tree tells Linux what hardware the Pi has. Use the one built with each kernel,
  # so they always match, also when picking an older generation. uboot.enable would turn this
  # off and use the one on the FIRMWARE partition, made for Raspberry Pi's own kernel.
  # The catch: overlays in config.txt (some HATs, screens and fans need them) are ignored. If
  # we ever need one, use hardware.deviceTree.overlays or set this to false.
  boot.loader.generic-extlinux-compatible.useGenerationDeviceTree = true;
}
