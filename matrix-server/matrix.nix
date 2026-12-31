{
  config,
  pkgs,
  lib,
  ...
}:
let
  # vikt.gr itself is left for the homepage; user IDs are @name:matrix.vikt.gr.
  serverName = "matrix.vikt.gr";
  tuwunelPort = 6167;
  rtcDomain = "matrix-rtc.vikt.gr";
  jwtPort = 8080;
  # "lk-jwt-service: <secret>", generated on first boot by livekit-key.service.
  livekitKeyFile = "/etc/secrets/livekit.key";
  livekit = config.services.livekit.settings;
  # Browsers only try HTTP/3 after seeing this header.
  altSvc = ''
    add_header Alt-Svc 'h3=":443"; ma=86400' always;
  '';
in
{
  # Flat (pre-2.0) option names only: the module sets them, and mixing spellings is an error.
  services.matrix-tuwunel = {
    enable = true;
    # Holds TUWUNEL_REGISTRATION_TOKEN=...; create it on the server, never in the store.
    environmentFile = "/etc/secrets/tuwunel.env";
    settings.global = {
      server_name = serverName;
      port = [ tuwunelPort ];
      max_request_size = 100 * 1024 * 1024;
      # Closed now that accounts exist; flip true temporarily to register another.
      allow_registration = false;
      # Btrfs is CoW: WAL fallocate cannot reserve space and pins extra disk.
      rocksdb_allow_fallocate = false;
      # Matches Synapse's url_preview_enabled; the default CIDR denylist still applies.
      url_preview_domain_contains_allowlist = [ "*" ];
      http.ip_source = "rightmost_x_forwarded_for";
      # tuwunel serves .well-known and /rtc/transports from these, so they cannot disagree.
      well_known = {
        client = "https://${serverName}";
        server = "${serverName}:443";
        livekit_url = "https://${rtcDomain}";
      };
    };
  };

  # Element Call (MatrixRTC): LiveKit SFU plus lk-jwt-service for call tokens.
  services.livekit = {
    enable = true;
    keyFile = livekitKeyFile;
    settings = {
      rtc = {
        tcp_port = 7881;
        enable_loopback_candidate = false;
      };
      # Only lk-jwt-service creates rooms, and only for this homeserver's users.
      room.auto_create = false;
    };
  };

  # Standalone mode: tuwunel lacks MSC4502/4512, which appservice mode needs.
  services.lk-jwt-service = {
    enable = true;
    livekitUrl = "wss://${rtcDomain}";
    keyFile = livekitKeyFile;
    port = jwtPort;
  };
  systemd.services.lk-jwt-service.environment.LIVEKIT_FULL_ACCESS_HOMESERVERS = serverName;

  systemd.services.livekit-key = {
    description = "Generate the LiveKit API secret";
    requiredBy = [
      "livekit.service"
      "lk-jwt-service.service"
    ];
    before = [
      "livekit.service"
      "lk-jwt-service.service"
    ];
    unitConfig.ConditionPathExists = "!${livekitKeyFile}";
    serviceConfig.Type = "oneshot";
    path = [ pkgs.openssl ];
    script = ''
      install -d -m 700 ${dirOf livekitKeyFile}
      (umask 077; echo "lk-jwt-service: $(openssl rand -hex 32)" > ${livekitKeyFile})
    '';
  };

  services.nginx.virtualHosts.${serverName} = {
    enableACME = true;
    forceSSL = true;
    quic = true;
    extraConfig = altSvc;
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString tuwunelPort}";
      extraConfig = ''
        client_max_body_size 100M;
      '';
    };
  };

  services.nginx.virtualHosts.${rtcDomain} = {
    enableACME = true;
    forceSSL = true;
    quic = true;
    extraConfig = altSvc;
    locations."~ ^/(sfu/get|get_token|delegate_delayed_leave|healthz)" = {
      proxyPass = "http://127.0.0.1:${toString jwtPort}";
    };
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString livekit.port}";
      proxyWebsockets = true;
      extraConfig = ''
        proxy_read_timeout 300s;
        proxy_send_timeout 300s;
      '';
    };
  };

  # .well-known/matrix/server points federation at :443, so 8448 stays closed.
  # LiveKit signalling (7880) goes through nginx; media uses ICE over UDP, or TCP 7881.
  networking.firewall = {
    allowedTCPPorts = [
      80
      443
      livekit.rtc.tcp_port
    ];
    # HTTP/3
    allowedUDPPorts = [ 443 ];
    allowedUDPPortRanges = [
      {
        from = livekit.rtc.port_range_start;
        to = livekit.rtc.port_range_end;
      }
    ];
  };
}
