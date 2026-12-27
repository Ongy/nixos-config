{ pkgs, ... }:

{
  boot = {
    # Mainline Linux via linuxPackages_latest (7.3.4 in locked nixos-26.05):
    # includes upstream rk3588-rock-5b-plus.dtb, Panthor (Mali-G610), VDPU381
    # rkvdec (H.264/HEVC), Hantro (AV1), rtw89_8852be Wi-Fi 6, and native pwm-fan
    # thermal control.
    kernelPackages = pkgs.linuxPackages_latest;

    # Mainline Rockchip U-Boot uses 1.5Mbaud on UART2 (ttyS2).
    # cma=256M reserves contiguous memory for 4K video buffers if needed.
    kernelParams = [
      "console=ttyS2,1500000n8"
      "console=tty1"
      "cma=256M"
    ];

    # Support booting/accessing either M.2 NVMe slot (PCIe3 x2+x2),
    # soldered onboard eMMC, microSD, USB, and SPI NOR.
    # Note: CONFIG_PCIE_ROCKCHIP_DW_HOST (RK3588 DesignWare PCIe host) is a bool
    # built into the kernel image, so it has no loadable module.
    initrd.availableKernelModules = [
      "nvme"
      "phy_rockchip_snps_pcie3"
      "phy_rockchip_naneng_combphy"
      "sdhci_of_dwcmshc"
      "dw_mmc_rockchip"
      "spi_rockchip_sfc"
      "spi_nor"
      "xhci_plat_hcd"
      "dwc3_of_simple"
      "phy_rockchip_usbdp"
      "phy_rockchip_inno_usb2"
      "usbhid"
      "usb_storage"
    ];

    loader = {
      grub.enable = false;
      generic-extlinux-compatible.enable = true;
    };
  };

  # Explicitly emit `FDT .../rockchip/rk3588-rock-5b-plus.dtb` in extlinux.conf
  # so U-Boot loads the Rock 5B+ DTB even if $fdtfile defaults to rk3588-rock-5b.dtb.
  hardware = {
    deviceTree.name = "rockchip/rk3588-rock-5b-plus.dtb";

    # Provides Panthor Mali-G610 CSF firmware (arm/mali/arch10.8/mali_csffw.bin),
    # onboard Realtek RTL8852BE Wi-Fi 6 / BT 5.2 firmware (rtw89), and RTL8125B 2.5GbE firmware.
    enableRedistributableFirmware = true;
  };
}
