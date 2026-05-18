{
  lib,
  config,
  nodes,
  ...
}:
let
  inherit (lib) mkIf;

  base = "apophenic.net";
  mkSub = domain: "${domain}.${base}";

  smtp_server = "smtp.migadu.com";

  nextcloud_host = "cloud";
  nextcloud_domain = "${nextcloud_host}.${base}";

  headscale_host = "ouroboros";
  headscale_domain = "${headscale_host}.${base}";
  tailnet = "interstice";
  tailnet_domain = "${tailnet}.${base}";
  headscale_addresses = {
    philae = "100.64.0.3";
    rosetta = "100.64.0.4";
    moonlight = "100.64.0.7";
  };

  home-assistant_host = "home";
  home-assistant_domain = "${home-assistant_host}.${tailnet_domain}";

  kanidm_host = "gate";
  kanidm_domain = "${kanidm_host}.${base}";

  vaultwarden_host = "vault";
  vaultwarden_domain = "${vaultwarden_host}.${tailnet_domain}";
  vaultwarden_email = "${vaultwarden_host}@${base}";

  forgejo_host = "git";
  forgejo_domain = mkSub forgejo_host;

  sabnzbd_host = "nz";
  sabnzbd_domain = "${sabnzbd_host}.${tailnet_domain}";

  restic_server_host = "deepfreeze";
  restic_server_domain = "${restic_server_host}.${tailnet_domain}";

  paperless_host = "paper";
  paperless_domain = "${paperless_host}.${base}";

  spacebar_host = "satellite";
  spacebar_domain = "${spacebar_host}.${base}";

  immich_host = "photos";
  immich_domain = "${immich_host}.${base}";

  grafana_host = "grafana";
  grafana_domain = "${grafana_host}.${tailnet_domain}";

  prometheus_host = "prometheus";
  prometheus_domain = "${prometheus_host}.${tailnet_domain}";

  crowdsec_host = "lapi.crowdsec";
  crowdsec_domain = "${crowdsec_host}.${tailnet_domain}";

  actualbudget_host = "budget";
  actualbudget_domain = "${actualbudget_host}.${tailnet_domain}";
in
{
  options.globals = lib.mkOption {
    description = "Global settings";
    #type = lib.types.any;
    readOnly = true;
    default = {
      acme = {
        mkChain = domain: "${config.security.acme.certs.${domain}.directory}/fullchain.pem";
        chain = config.globals.acme.mkChain base;
        mkKey = domain: "${config.security.acme.certs.${domain}.directory}/key.pem";
        key = config.globals.acme.mkKey base;
      };

      domains = {
        base = base;
        mkSub = host: "${host}.${base}";
      };

      email.smtp = smtp_server;

      services = {
        nginx = rec {
          mkDefault =
            {
              listen ? null,
              acme_host ? base,
              extraConfig ? "",
            }:
            {
              forceSSL = true;
              useACMEHost = mkIf (acme_host != null) acme_host;
              enableACME = mkIf (acme_host == null) true;
              listenAddresses = mkIf (listen != null) listen;

              kTLS = true;
              quic = true;
              http3 = true;
              # advertise quic support
              extraConfig = ''
                add_header Alt-Svc 'h3=":$server_port"; ma=86400';

              ''
              + extraConfig;
            };

          mkReverseProxy =
            {
              proto ? "https", # protocol to use
              domain ? "[::1]", # target (upstream) host
              port, # target port
              acme_host ? null, # use this certificate (request a new one via http-01 otherwise)
              listen ? null, # bind to this address (default is 0.0.0.0)
              locationExtraConfig ? "", # extra config for location.'/'
              serverExtraConfig ? "", # extra config for server
              useProxySettings ? true, # use recommendedProxySettings (disable if e.g. need to rewrite host header)
            }:
            (
              mkDefault {
                inherit acme_host listen;
                extraConfig = serverExtraConfig;
              }
              // {
                locations."/" = {
                  recommendedProxySettings = useProxySettings;
                  proxyWebsockets = true;
                  proxyPass = "${proto}://${domain}:${toString port}";
                  extraConfig = locationExtraConfig;
                };
              }
            );

          edge-proxy-addrs =
            let
              nodes-with-edge = lib.filterAttrs (_: attrs: attrs.config.glyph.nginx.edge.enable or false) nodes;
              node-addrs = lib.mapAttrsToList (
                _: attrs: headscale_addresses.${attrs.config.networking.hostName}
              ) nodes-with-edge;
            in
            node-addrs
            ++ [
              "127.0.0.1"
              "::1"
            ];
        };

        nextcloud = {
          host = nextcloud_host;
          domain = nextcloud_domain;
        };

        vaultwarden = {
          host = vaultwarden_host;
          domain = vaultwarden_domain;
          email = vaultwarden_email;
          url = "https://${vaultwarden_domain}";
          bindaddr = "127.0.0.1";
          bindport = 8222;
        };

        headscale = {
          host = headscale_host;
          domain = headscale_domain;
          address_space_v4 = "100.64.0.0/10";
          address_space_v6 = "fd7a:115c:a1e0::/48";

          net = {
            name = tailnet;
            domain = tailnet_domain;
          };

          bindaddr = "[::1]";
          bindport = 8081;
          addresses = headscale_addresses;

          myAddr = headscale_addresses."${config.networking.hostName}";

          mkDnsEntry = host: {
            name = "${host}.${tailnet_domain}";
            type = "A";
            value = headscale_addresses."${config.networking.hostName}";
          };

          mkSub = host: "${host}.${tailnet_domain}";
        };

        home-assistant = {
          host = home-assistant_host;
          domain = home-assistant_domain;
          bindport = 34390;
        };

        kanidm = {
          host = kanidm_host;
          domain = kanidm_domain;
          vpn_domain = "${kanidm_host}.${tailnet_domain}";

          machine = "philae";
          bindaddr = "[::1]";
          bindport = 49741;
          ldapbindport = 3636;
          makeOidc = client-id: "https://${kanidm_domain}/oauth2/openid/${client-id}";
          mkDiscoveryUrl = client-id: "https://${kanidm_domain}/oauth2/openid/${client-id}";
        };

        oauth2-proxy = {
          uid = 694;
          gid = 694;
          cert-group-gid = 695;
        };

        forgejo = {
          host = forgejo_host;
          domain = forgejo_domain;
          bindaddr = "::1";
          bindport = 19224;
        };

        sabnzbd = {
          host = sabnzbd_host;
          domain = sabnzbd_domain;
          bindaddr = "127.0.0.1";
          bindport = 52175;
        };

        minecraft.port = 41032;

        restic-server = {
          host = restic_server_host;
          domain = restic_server_domain;
          bindport = 33214;
        };

        paperless = {
          host = paperless_host;
          domain = paperless_domain;
          bindaddr = "127.0.0.1";
          bindport = 44985;
        };

        spacebar = {
          host = spacebar_host;
          domain = spacebar_domain;
          bindaddr = "127.0.0.1";
          admin-api = {
            domain = "admin-api.${spacebar_domain}";
            port = 34411;
          };
          api = {
            domain = "api.${spacebar_domain}";
            port = 34412;
          };
          gateway = {
            domain = "gateway.${spacebar_domain}";
            port = 34413;
          };
          cdn = {
            domain = "cdn.${spacebar_domain}";
            port = 34414;
          };
        };

        immich = {
          host = immich_host;
          domain = immich_domain;
          internal_domain = "immich.${tailnet_domain}";
          bindport = 34420;
        };

        grafana = {
          host = grafana_host;
          domain = grafana_domain;
          bindaddr = "127.0.0.1";
          bindport = 34430;
        };

        prometheus = {
          host = prometheus_host;
          domain = prometheus_domain;
          mkMonitoringDomain =
            exporter: "${exporter}.${config.networking.hostName}.monitoring.${tailnet_domain}";
          bindaddr = "127.0.0.1";
          bindport = 34440;
          exporters = {
            node.port = 34441;
            smartctl.port = 34442;
            systemd.port = 34443;
          };
        };

        alertmanager = {
          bindaddr = "127.0.0.1";
          bindport = 34540;
        };

        crowdsec = {
          lapi = {
            host = crowdsec_host;
            domain = crowdsec_domain;
            bindport = 34550;
          };
          metrics = {
            bindaddr = "127.0.0.1";
            bindport = 34552;
          };
        };

        actualbudget = {
          host = actualbudget_host;
          domain = actualbudget_domain;
          bindaddr = "::1";
          bindport = 29822;
        };
      };
    };
  };
}
