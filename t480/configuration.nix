# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
    # "${builtins.fetchTarball "https://github.com/nix-community/disko/archive/master.tar.gz"}/module.nix"
    # ./disko.nix
  ];
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
    "pipe-operators"
  ];
  nix.settings.auto-optimise-store = true;
  nix.gc = {
    automatic = true;
    options = "--delete-older-than 14d";
  };
  # pin nix registry to flake's nixpkgs version (nix shell doesn't have to pull every time)
  nix.registry.nixpkgs.flake = inputs.nixpkgs;
  nixpkgs.config.allowUnfree = true;
  security.sudo.enable = false;
  security.sudo-rs.enable = true;
  # Use the systemd-boot EFI boot loader.
  boot.loader = {
    systemd-boot.enable = true;
    # ESP is 511 MiB.
    systemd-boot.configurationLimit = 10;
    efi.canTouchEfiVariables = true;
    # grub.enable = true;
    # grub.efiSupport = true;
    # grub.device = "nodev";
  };
  # Bus 002 Device 003: ID 1058:2621 Western Digital Technologies, Inc. Elements 2621
  boot.kernelParams = [
    # Replace "VID:PID" with your actual ID from lsusb
    # The ":u" tells Linux to ignore UAS for this device
    "usb-storage.quirks=1058:2621:u"
  ];
  networking.hostName = "nixos"; # Define your hostname.
  # Pick only one of the below networking options.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.
  networking.networkmanager.enable = true; # Easiest to use and most distros use this by default.
  # Set your time zone.
  time.timeZone = "Europe/Amsterdam";

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";
  console = {
    font = "Lat2-Terminus16";
    # keyMap = "us";
    useXkbConfig = true; # use xkb.options in tty.
  };

  # thunar helpers
  services.gvfs.enable = true; # Mount, trash, and other functionalities
  services.tumbler.enable = true; # Thumbnail support for images

  # https://nixos.wiki/wiki/Btrfs#Scrubbing
  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [ "/" ];
  };

  # Enable polkit for sway
  security.polkit = {
    enable = true;
    extraConfig = ''
      polkit.addRule(function (action, subject) {
        if (
          subject.isInGroup("users") &&
          [
            "org.freedesktop.login1.reboot",
            "org.freedesktop.login1.reboot-multiple-sessions",
            "org.freedesktop.login1.power-off",
            "org.freedesktop.login1.power-off-multiple-sessions",
          ].indexOf(action.id) !== -1
        ) {
          return polkit.Result.YES;
        }
      });
    '';
  };
  security.pam = {
    services.greetd.enableGnomeKeyring = true;
    # swaylock comes from Home Manager; without this it can't unlock.
    services.swaylock = { };
    loginLimits = [
      {
        domain = "@users";
        item = "rtprio";
        type = "-";
        value = 1;
      }
    ];
  };
  systemd = {
    # start gnome authentication agent for thunar
    user.services.polkit-gnome-authentication-agent-1 = {
      description = "polkit-gnome-authentication-agent-1";
      wantedBy = [ "graphical-session.target" ];
      wants = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        Type = "simple";
        ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
        Restart = "on-failure";
        RestartSec = 1;
        TimeoutStopSec = 10;
      };
    };
    # https://github.com/NixOS/nixpkgs/pull/96766
    # Instead of cleaning on boot, by default it cleans up files >10d
    # So, I've set it to 3d
    tmpfiles.rules = [
      "q /tmp 1777 root root 3d"
      "q /var/tmp 1777 root root 30d"
    ];
    timers.logrotate.timerConfig = {
      OnBootSec = "10min";
      OnUnitActiveSec = "1d";
    };
  };
  # zramSwap = {
  #   enable = true;
  #   memoryPercent = 25;
  # };
  #  swapDevices = [ {
  #   device = "/var/lib/swapfile";
  #   size = 2*1024;
  # } ];
  # Configure keymap in X11
  # services.xserver.xkb.layout = "us";
  # services.xserver.xkb.options = "eurosign:e,caps:escape";

  # Enable CUPS to print documents.
  # services.printing.enable = true;

  # Enable support for bluetooth.
  hardware.bluetooth = {
    enable = true;
    # Powers up the default Bluetooth controller on boot.
    powerOnBoot = false;
    settings = {
      General = {
        Experimental = true;
      };
    };
  };
  hardware.graphics.extraPackages = lib.mkForce [
    pkgs.intel-media-driver
    pkgs.vpl-gpu-rt
  ];
  # Enable sound.
  # hardware.pulseaudio.enable = true;
  # OR
  services.pipewire = {
    enable = true;
    pulse.enable = true;
    alsa.enable = true;
    # crashed PipeWire <= 1.6.9 when XWayland exited; sway has no X11 bell
    extraConfig.pipewire."99-disable-x11-bell" = {
      "context.properties" = {
        "module.x11.bell" = false;
      };
    };
  };
  # https://discourse.nixos.org/t/how-to-remove-speech-dispatcher
  services.speechd.enable = false;
  # Enable touchpad support (enabled default in most desktopManager).
  # services.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.vi = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "networkmanager"
      "video"
      "audio"
      "lp" # bluetooth?
      # "docker" # eqv to root, read more about rootless docker
    ]; # Enable ‘sudo’ for the user.
    # Throwaway for build-vm and first install; later passwd changes persist.
    initialHashedPassword = "$y$j9T$AKGO/Q.MSASQc5jXZjKQ31$3NEhUjQ.Q/GGohZFSkKwDjdc.Y.ZEAF.q/LypsvAma/";
  };
  programs.steam = {
    enable = true;
  };
  programs.nix-index.package =
    inputs.nix-index-database.packages.${pkgs.stdenv.hostPlatform.system}.nix-index-with-small-db;

  programs.nix-index-database.comma.enable = true;
  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    # (lib.hiPrio uutils-coreutils-noprefix)
    # (lib.hiPrio uutils-findutils)
    # (lib.hiPrio uutils-diffutils)
    ntfs3g
    polkit_gnome
    man-pages
  ];
  # environment.binsh = ''
  #   ${pkgs.dash}/bin/dash
  # '';

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;

  # laptop brightness controll, see https://nixos.wiki/wiki/Backlight
  # programs.light.enable = true;
  # imperative warning! I've created keys with `ssh-keygen`
  # programs.ssh = {
  #   startAgent = true;
  # };
  # services.openssh = {
  #   enable = true;
  #   settings = {
  #     PasswordAuthentication = false;
  #     KbdInteractiveAuthentication = false;
  #     PermitRootLogin = "no";
  #   };
  # };
  # Launch fish unless parent is already fish
  programs.bash = {
    interactiveShellInit = ''
      if [[ $(${pkgs.procps}/bin/ps --no-header --pid=$PPID --format=comm) != "fish" && -z ''${BASH_EXECUTION_STRING} ]]
      then
        shopt -q login_shell && LOGIN_OPTION='--login' || LOGIN_OPTION=""
        exec ${pkgs.fish}/bin/fish $LOGIN_OPTION
      fi
    '';
  };
  programs.thunar = {
    enable = true;
    plugins = with pkgs; [
      thunar-archive-plugin
      thunar-media-tags-plugin
      thunar-volman
    ];
  };
  # programs.steam.enable = true;
  programs.fish.enable = true;
  # For Home Manager's dconf.settings.
  programs.dconf.enable = true;
  # programs.sway.enable = true;

  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the gnome-keyring secrets vault.
  # Will be exposed through DBus to programs willing to store secrets.
  services.gnome.gnome-keyring.enable = true;

  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;

  # Enable greeter daemon to launch sway
  services.greetd = {
    enable = true;
    settings = {
      initial_session = {
        command = "systemd-cat -t sway sway";
        user = "vi";
      };
      default_session = {
        command = "${pkgs.tuigreet}/bin/tuigreet --time --remember --cmd 'systemd-cat -t sway sway'";
        user = "greeter";
      };
    };
  };

  # If you are using a wlroots-based compositor, like sway, and want to be able to share your
  # screen, you might want to activate this option:
  xdg.portal.wlr.enable = true;

  # If you simply want to keep the behaviour in < 1.17, which uses the first
  # portal implementation found in lexicographical order, use the following:
  xdg.portal.config.common.default = "*";

  # Thermald proactively prevents overheating on Intel CPUs and works well with other tools.
  services.thermald.enable = true;
  # tlp is used for saving laptop battery power
  services.tlp.enable = false;
  # use cpu-autofreq instead of tlp
  services.auto-cpufreq.enable = true;
  # firefox is built with upower support
  services.upower.enable = true;
  # wheeee FUCK M$
  # virtualisation.docker.enable = true;
  # virtualisation.docker.rootless = {
  #   enable = true;
  #   setSocketVariable = true;
  # };
  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
  };

  # Sieci komputerowe:
  # virtualisation.virtualbox.host.enable = true;
  virtualisation.libvirtd.enable = true;
  # virtualisation.virtualbox.host.enableKvm = true;
  # virtualisation.virtualbox.host.addNetworkInterface = false;
  # users.extraGroups.vboxusers.members = [ "vi" ];
  users.extraGroups.libvirtd.members = [ "vi" ];
  # boot.extraModprobeConfig = "blacklist kvm_intel\nblacklist kvm";

  # modify the output of build-vm
  # https://nixos.wiki/wiki/NixOS:nixos-rebuild_build-vm
  virtualisation.vmVariant = {
    virtualisation = {
      memorySize = 4096;
      cores = 4;
    };
  };
  # see: https://github.com/viktor-grunwaldt/t480-fingerprint-nixos/blob/main/SETUP.md
  services."06cb-009a-fingerprint-sensor" = {
    enable = true;
    backend = "libfprint-tod";
    calib-data-file = ./fprint/calib-data.bin;
  };
  # See: https://wiki.nixos.org/wiki/Tailscale
  services.tailscale.enable = true;
  networking.nftables.enable = true;
  networking.firewall = {
    enable = true;
    # Always allow traffic from your Tailscale network
    trustedInterfaces = [ config.services.tailscale.interfaceName ];
    # Allow the Tailscale UDP port through the firewall
    allowedUDPPorts = [ config.services.tailscale.port ];
  };

  # 2. Force tailscaled to use nftables (Critical for clean nftables-only systems)
  # This avoids the "iptables-compat" translation layer issues.
  systemd.services.tailscaled.serviceConfig.Environment = [
    "TS_DEBUG_FIREWALL_MODE=nftables"
  ];

  # Don't wait for network-online; tailscaled reconnects on its own.
  systemd.services.tailscaled.wants = lib.mkForce [ ];
  systemd.services.tailscaled.after = lib.mkForce [ ];

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "24.05"; # Did you read the comment?

}
