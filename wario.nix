{ pkgs, lib, view-server, nixpkgs-unstable, ... }:

let
  pkgsUnstable = nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  viewServerPkg = view-server.packages.${pkgs.stdenv.hostPlatform.system}.default;

  # Stock nixpkgs aarch64 Chromium is already built with use_v4l2_codec=true;
  # overriding commandLineArgs only rebuilds the lightweight wrapper, not Chromium.
  chromiumPkg = pkgsUnstable.chromium.override {
    commandLineArgs = lib.concatStringsSep " " [
      "--ozone-platform-hint=auto"
      "--enable-features=AcceleratedVideoDecoder,AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL"
      "--ignore-gpu-blocklist"
      "--enable-gpu-rasterization"
      "--enable-zero-copy"
      "--no-first-run"
      "--no-default-browser-check"
      "--remote-debugging-port=9222"
      "--autoplay-policy=no-user-gesture-required"
    ];
  };
in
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

  # Single declarative Wi-Fi connection with credentials injected at runtime via
  # /etc/nixos/wifi-secrets (chmod 600, owned by root), keeping secrets out of
  # this public repository and the Nix store:
  #   WIFI_SSID=YourNetworkName
  #   WIFI_PASSWORD=YourWifiPassword
  networking.networkmanager = {
    enable = true;
    ensureProfiles = {
      environmentFiles = [ "/etc/nixos/wifi-secrets" ];
      profiles.wifi = {
        connection = {
          id = "wifi";
          type = "wifi";
          autoconnect = true;
        };
        wifi = {
          mode = "infrastructure";
          ssid = "$WIFI_SSID";
        };
        wifi-security = {
          # Use "sae" instead of "wpa-psk" if your AP is WPA3-only.
          key-mgmt = "wpa-psk";
          psk = "$WIFI_PASSWORD";
        };
        ipv4.method = "auto";
        ipv6.method = "auto";
      };
    };
  };

  # HDMI / media audio via PipeWire
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  # Autostart Chromium inside Cage on tty1 as user `ongy`.
  services.cage = {
    enable = true;
    user = "ongy";
    program = "${chromiumPkg}/bin/chromium";
    extraArguments = [ "-s" ];
    environment = {
      NIXOS_OZONE_WL = "1";
      # Allow Cage/wlroots to start even when no keyboard/mouse is attached at boot.
      WLR_LIBINPUT_NO_DEVICES = "1";
    };
  };

  # Restart Cage + Chromium automatically if it crashes or exits.
  systemd.services."cage-tty1" = {
    serviceConfig = {
      Restart = "always";
      RestartSec = "3s";
    };
    unitConfig.StartLimitIntervalSec = 0;
  };

  # Prevent `nixos-rebuild switch` from starting autovt@tty1 / getty@tty1,
  # which conflicts with cage-tty1 and kills Cage.
  systemd.services."getty@tty1".enable = false;
  systemd.services."autovt@tty1".enable = false;

  networking.firewall.allowedTCPPorts = [ 3000 ];

  systemd.services.view-server = {
    description = "Video view-queue server for Chromium CDP";
    after = [ "network-online.target" "cage-tty1.service" ];
    wants = [ "network-online.target" "cage-tty1.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      User = "ongy";
      Group = "users";
      ExecStart = "${viewServerPkg}/bin/view-server --bind 0.0.0.0:3000 --cdp-url http://127.0.0.1:9222";
      Restart = "always";
      RestartSec = "3s";
    };
  };

  # Access to /dev/dri/* (Panthor), /dev/video* (V4L2 stateless decoders), audio, input, and NetworkManager
  users.users.ongy.extraGroups = [ "video" "render" "audio" "input" "networkmanager" ];

  # Ensure Chromium uses Wayland natively (required for zero-copy V4L2 DMABUF rendering on Panthor).
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  environment.systemPackages = with pkgs; [
    cage
    chromiumPkg
    viewServerPkg
    v4l-utils
    mesa-demos
  ];
}
