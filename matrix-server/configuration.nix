{
  config,
  lib,
  pkgs,
  ...
}:
let
  # This server's IPv6 from the Hetzner console, as ::1 of its /64, e.g. "2001:db8:1:2::1/64".
  ipv6Address = "2a01:4f8:1c1a:5a84::1/64";
in
{
  imports = [
    ./hardware-configuration.nix
    ./matrix.nix
  ];

  # Hybrid BIOS/UEFI; disko adds the EF02 disk to grub.devices.
  boot.loader.grub = {
    efiSupport = true;
    efiInstallAsRemovable = true;
    configurationLimit = 10;
  };

  networking.hostName = "nixos-matrix";

  # Hetzner Cloud: IPv4 via DHCP; IPv6 must be static.
  networking.useNetworkd = true;
  networking.useDHCP = false;
  systemd.network.networks."10-wan" = {
    matchConfig.Name = "en*";
    networkConfig.DHCP = "ipv4";
    address = [ ipv6Address ];
    routes = [ { Gateway = "fe80::1"; } ];
  };

  time.timeZone = "Europe/Berlin";

  users.users.vi = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
  };

  # Deploy target for nixos-anywhere and nixos-rebuild --target-host root@...
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDIKTTrQMtdhg2sU94RsEG8lXcfkx88XNpT4Wbi9Y+Lz v.gruenwaldt@protonmail.com"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINoDFr9RBBqxrnmHiCqk1KgYYGPgrdXXedKEP1Y0lS+Q v.gruenwaldt@protonmail.com"
  ];

  assertions = [
    {
      assertion = config.users.users.root.openssh.authorizedKeys.keys != [ ];
      message = "matrix-server: add an SSH public key for root, or the server is unreachable.";
    }
  ];

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };
  services.nginx = {
    enable = true;
    recommendedTlsSettings = true;
    recommendedOptimisation = true;
    recommendedProxySettings = true;
    # Unknown hostnames: refuse the TLS handshake, drop plain HTTP.
    virtualHosts."_" = {
      default = true;
      rejectSSL = true;
      # Exactly one vhost must set reuseport; it owns the shared QUIC socket.
      quic = true;
      reuseport = true;
      locations."/".return = "444";
    };
  };

  security.acme = {
    acceptTerms = true;
    defaults.email = "v.gruenwaldt@protonmail.com";
  };

  nix.gc = {
    automatic = true;
    options = "--delete-older-than 14d";
  };

  environment.systemPackages = with pkgs; [
    helix
    git
  ];

  system.stateVersion = "26.11";
}
