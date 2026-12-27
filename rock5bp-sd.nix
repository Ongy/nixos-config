{ config, pkgs, lib, modulesPath, ... }:

{
  imports = [
    "${modulesPath}/installer/sd-card/sd-image.nix"
    ./rock5b-plus.nix
  ];

  # Allow Rockchip's rkbin (LPDDR5 TPL blob) required by pkgs.ubootRock5ModelB.
  nixpkgs.config.allowUnfreePredicate = pkg:
    builtins.elem (lib.getName pkg) [ "rkbin" ];

  fileSystems."/".options = [ "noatime" ];

  # Keep the installer SD image lean.
  documentation.nixos.enable = false;

  sdImage = {
    # Default 8 MiB (sector 16384) collides with Rockchip u-boot.itb at sector 16384.
    firmwarePartitionOffset = 16;
    firmwareSize = 1;
    populateFirmwareCommands = "";
    populateRootCommands = ''
      mkdir -p ./files/boot
      ${config.boot.loader.generic-extlinux-compatible.populateCmd} \
        -c ${config.system.build.toplevel} -d ./files/boot
    '';
    # Embed SPL/TPL + U-Boot FIT image at sector 64 (32 KiB).
    postBuildCommands = ''
      dd if=${pkgs.ubootRock5ModelB}/u-boot-rockchip.bin of=$img bs=512 seek=64 conv=notrunc
    '';
  };

  # Expose U-Boot binaries at /etc/uboot/ on the booted SD system so they can be
  # written directly to eMMC (or SPI NOR) during installation.
  environment.etc."uboot".source = pkgs.ubootRock5ModelB;
}
