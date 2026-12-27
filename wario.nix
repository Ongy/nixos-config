{ pkgs, lib, ... }:

{
  imports = [
    ./rock5b-plus.nix
  ];

  # Root filesystem on onboard eMMC (or NVMe). Format with `mkfs.ext4 -L nixos ...`
  # (or switch to /dev/disk/by-uuid/... after partitioning).
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
    options = [ "noatime" ];
  };

  hardware = {
    graphics.enable = true;
    bluetooth.enable = true;
  };

  # HDMI / media audio via PipeWire
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  # Access to /dev/dri/* (Panthor), /dev/video* (V4L2 stateless decoders), audio, and input
  users.users.ongy.extraGroups = [ "video" "render" "audio" "input" ];

  # Ensure Chromium uses Wayland natively once a Wayland compositor is started
  # (required for zero-copy V4L2 DMABUF rendering on Panthor).
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  # Stock nixpkgs aarch64 Chromium is already built with use_v4l2_codec=true;
  # overriding commandLineArgs only rebuilds the lightweight wrapper, not Chromium.
  environment.systemPackages = with pkgs; [
    (chromium.override {
      commandLineArgs = lib.concatStringsSep " " [
        "--ozone-platform-hint=auto"
        "--enable-features=AcceleratedVideoDecoder,AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL"
        "--ignore-gpu-blocklist"
        "--enable-gpu-rasterization"
        "--enable-zero-copy"
      ];
    })
    v4l-utils
    mesa-demos
  ];
}
