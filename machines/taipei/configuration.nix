{ lib, pkgs, pkgs-stable, systemSettings, userSettings, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../system/networking/wireguard.nix
    ../../system/gui/nvidia.nix
    ../../system/gui/hyprland.nix
    ../../system/gui/thunar.nix
    ../../system/gui/fonts
    # ../../system/gui/steam.nix
    ../../system/keyboards/keyd.nix
  ];

  # Bootloader.
  boot.loader.systemd-boot.enable =
    if (systemSettings.bootMode == "uefi") then true else false;
  boot.loader.efi.canTouchEfiVariables =
    if (systemSettings.bootMode == "uefi") then true else false;
  boot.loader.efi.efiSysMountPoint = systemSettings.bootMountPath;
  boot.loader.grub.enable =
    if (systemSettings.bootMode == "uefi") then false else true;
  boot.loader.grub.device =
    systemSettings.grubDevice; # does nothing if running uefi rather than bios

  # The ESP contains systemd's random seed, so keep it private to root.
  fileSystems."/boot".options =
    lib.mkForce [ "fmask=0077" "dmask=0077" ];

  networking.hostName = "taipei";
  networking.enableIPv6 = false;
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager.enable = true;
  # Astra VPN (Cisco IKEv1 + XAUTH). networkmanager-vpnc was removed from
  # nixpkgs (2026-09); libreswan's NM plugin needs the pluto daemon running.
  # The NM profile is stateful (not managed here). Gateway negotiates
  # 3des-md5/modp1024 in Aggressive Mode and wants the group as ID_KEY_ID
  # (`@[VPN]`, not `VPN` which goes out as FQDN); Phase 2 picks aes128-sha1.
  # Recreate with (secrets: pskvalue / xauthpassword via `+vpn.secrets`):
  #   nmcli connection add type vpn vpn-type libreswan con-name Astra-IPsec vpn.data \
  #     'ikev2=never, right=officevpn.astra.cloud, leftid=@[VPN], leftxauthusername=<user>,
  #      aggrmode=yes, remote-peer-type=cisco, cisco-unity=yes, ike=3des-md5;modp1024,
  #      esp=aes128-sha1\,3des-md5, pskinputmodes=save, xauthpasswordinputmodes=save'
  networking.networkmanager.plugins = with pkgs; [ networkmanager-libreswan ];
  services.libreswan = {
    enable = true;
    # Libreswan 5 drops IKEv1 globally (RFC 9395); the Astra gateway is IKEv1-only.
    # Replaces the module default, whose virtual_private= is obsolete in 5.x.
    configSetup = ''
      protostack=netkey
      ikev1-policy=accept
    '';
  };
  # Use NetworkManager to manage the network interfaces.
  networking.useDHCP = false;

  # Set your time zone.
  time.timeZone = systemSettings.timezone;
  time.hardwareClockInLocalTime = true;

  # Select internationalisation properties.
  i18n.defaultLocale = systemSettings.locale;

  i18n.extraLocaleSettings = {
    LC_ADDRESS = systemSettings.locale;
    LC_IDENTIFICATION = systemSettings.locale;
    LC_MEASUREMENT = systemSettings.locale;
    LC_MONETARY = systemSettings.locale;
    LC_NAME = systemSettings.locale;
    LC_NUMERIC = systemSettings.locale;
    LC_PAPER = systemSettings.locale;
    LC_TELEPHONE = systemSettings.locale;
    LC_TIME = systemSettings.locale;
  };

  virtualisation.docker = {
    enable = true;
    daemon.settings.features.cdi = true;
  };

  hardware.nvidia-container-toolkit.enable = true;

  # Enable CUPS to print documents.
  services.printing.enable = true;

  services.atd.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.xserver.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  programs.zsh.enable = true;
  users.users.${userSettings.username} = {
    isNormalUser = true;
    description = userSettings.name;
    extraGroups = [ "networkmanager" "wheel" "docker" "input" "uinput" "dialout"];
    shell = pkgs.zsh;
    packages = with pkgs; [ firefox ];
  };

  # RustDesk (and other remote-control tools) inject mouse/keyboard input on
  # Wayland/Hyprland via a virtual uinput device. The kernel module isn't
  # loaded by default and /dev/uinput is root-only until this udev rule opens
  # it up to the `input` group the user above already belongs to.
  boot.kernelModules = [ "uinput" ];
  services.udev.extraRules = ''
    KERNEL=="uinput", GROUP="input", MODE="0660", OPTIONS+="static_node=uinput"
  '';

  # nh
  programs.nh = {
    enable = true;
    clean.enable = true;
    clean.extraArgs = "--keep-since 14d --keep 3";
  };

  # Hyprlock
  security.pam.services.hyprlock = { };

  # gpu-screen-recorder: setcap wrapper for gsr-kms-server so recording
  # doesn't need a polkit/root prompt each time.
  programs.gpu-screen-recorder.enable = true;

  # Stream the Hyprland desktop to Moonlight on the living-room TV.
  # Disabled for now; flip `enable` back on to stream again.
  services.sunshine = {
    enable = false;
    autoStart = true;
    openFirewall = true;
    capSysAdmin = true; # Allow DRM/KMS capture on Wayland.
    # NVENC is compiled out of the default package without CUDA support.
    package = pkgs.sunshine.override { cudaSupport = true; };
  };

  # Color scheme
  stylix.enable = true;
  stylix.image = ./wallpaper.png; # dummy image
  stylix.base16Scheme = "${pkgs.base16-schemes}/share/themes/nord.yaml";
  console = {
    earlySetup = true;
    packages = with pkgs; [ terminus_font powerline-fonts ];
    font = "ter-powerline-v24b";
  };

  services.gnome.gnome-keyring.enable = true;

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [ vim git wayland pulseaudio ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # Game

  # List services that you want to enable:

  services.openssh = {
    enable = true;
    ports = [ 22 ];
  };

  services.tailscale = {
    enable = true;
    useRoutingFeatures = "client";
  };

  services.fstrim.enable = true;

  # Open ports in the firewall. 8000 for web development
  networking.firewall.allowedTCPPorts = [ 8000 37020 37021 9876 8211 8080 8081 8082 7333 21118 ];
  # Chrome discovers Google Cast receivers through mDNS on the wired LAN.
  networking.firewall.interfaces.enp6s0.allowedUDPPorts = [ 5353 ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  system.stateVersion = "24.05";

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.auto-optimise-store = true;
  nix.settings.warn-dirty = false;
  nix.settings.allowed-users = [ "root" userSettings.username ];
  # codex-nix 的 release tarball 直接走 GitHub 很慢；cachix 有同 hash 的 FOD 可直接 substitute。
  nix.settings.extra-substituters = [ "https://codex-cli.cachix.org" ];
  nix.settings.extra-trusted-public-keys = [
    "codex-cli.cachix.org-1:1Br3H1hHoRYG22n//cGKJOk3cQXgYobUel6O8DgSing="
  ];

  # use for nvidia physx
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [ 
      libxcrypt-legacy
      stdenv.cc.cc.lib   # libstdc++ — torch / numpy 必需
      zlib               # 各種 wheel
      glib               # opencv
      libGL              # opencv
      libGLU
      libx11             # opencv GUI 後端（即使不用 GUI，import 時會 dlopen）
      glibc
      openssl
      bzip2
      xz
    ];

  fileSystems."/home/jason9075/data" = {
    device = "/dev/disk/by-uuid/d497f145-bc34-4ae5-83a3-05b7386ec412";
    fsType = "ext4";
    # "user" 會隱含 noexec/nosuid/nodev；專案腳本與 venv 需要執行權，故補回 "exec"。
    options = [ "defaults" "user" "exec" "rw" ];
  };

}
