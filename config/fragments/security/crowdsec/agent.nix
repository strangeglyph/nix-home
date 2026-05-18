{
  config,
  lib,
  ...
}:
let
  inherit (lib)
    mkEnableOption
    mkIf
    mkMerge
    mkOption
    optional
    optionals
    types
    ;
  cfg = config.glyph.crowdsec.agent;
  gservices = config.globals.services;
  services = config.services;

  journal-filter = predicate: {
    source = "journalctl";
    journalctl_filter = [ predicate ];
    labels.type = "syslog";
  };
  unit-filter = u: journal-filter "_SYSTEMD_UNIT=${u}.service";
  ident-filter = i: journal-filter "SYSLOG_IDENTIFIER=${i}";
in
{
  options.glyph.crowdsec.agent = {
    enable = mkEnableOption "CrowdSec log agent";
    simulation = mkOption {
      type = types.bool;
      default = true;
      description = "Record local decisions without enforcing them.";
    };
  };

  config = mkIf cfg.enable {
    services.crowdsec = {
      hub.collections = [
        "crowdsecurity/linux"
        "crowdsecurity/whitelist-good-actors"
      ]
      ++ optional services.openssh.enable "crowdsecurity/sshd"
      ++ optionals services.nginx.enable [
        "crowdsecurity/nginx"
        "crowdsecurity/http-cve"
      ]
      ++ optional services.nextcloud.enable "crowdsecurity/nextcloud"
      ++ optional services.forgejo.enable "LePresidente/gitea"
      ++ optional services.vaultwarden.enable "Dominic-Wagner/vaultwarden"
      ++ optional services.immich.enable "gauth-fr/immich"
      ++ optional services.paperless.enable "andreasbrett/paperless-ngx"
      ++ optional services.home-assistant.enable "crowdsecurity/home-assistant";

      readOnlyPaths = optional services.nginx.enable "/var/log/nginx";
      extraGroups = optional services.nginx.enable "nginx";

      settings = {
        simulation.simulation = cfg.simulation;

        acquisitions =
          optional services.openssh.enable (unit-filter "sshd")
          ++ optionals services.nginx.enable [
            (unit-filter "nginx") # error log
            {
              source = "file";
              filenames = [ "/var/log/nginx/crowdsec.log" ];
              labels.type = "nginx";
            }
          ]
          ++ optional services.nextcloud.enable (ident-filter "Nextcloud")
          ++ optional services.forgejo.enable (unit-filter "forgejo")
          ++ optional services.vaultwarden.enable (unit-filter "vaultwarden")
          ++ optional services.immich.enable (unit-filter "immich-server")
          ++ optional services.paperless.enable (unit-filter "paperless-web")
          ++ optional services.home-assistant.enable (unit-filter "home-assistant");

        parsers.s02Enrich = [
          {
            name = "glyph/trusted-whitelist";
            description = "Never ban trusted ranges";
            whitelist = {
              reason = "trusted";
              cidr = [
                gservices.headscale.address_space_v4
                gservices.headscale.address_space_v6
              ];
            };
          }
        ];
      };
    };

    systemd.services = mkMerge [
      (mkIf services.forgejo.enable { forgejo.serviceConfig.SyslogIdentifier = "gitea"; })
      (mkIf services.immich.enable { immich-server.serviceConfig.SyslogIdentifier = "immich"; })
      (mkIf services.paperless.enable { paperless-web.serviceConfig.SyslogIdentifier = "paperless-ngx"; })
    ];

    # dedicated nginx log in a crowdsec-compatible format
    services.nginx.appendHttpConfig = mkIf services.nginx.enable ''
      access_log /var/log/nginx/crowdsec.log combined;
    '';
  };
}
