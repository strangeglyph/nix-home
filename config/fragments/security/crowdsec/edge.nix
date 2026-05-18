{
  config,
  lib,
  name,
  ...
}:
let
  inherit (lib)
    mkEnableOption
    mkIf
    mkMerge
    mkOption
    types
    ;
  cfg = config.glyph.crowdsec.edge;
  gservices = config.globals.services;
  crowdsec = gservices.crowdsec;
in
{
  options.glyph.crowdsec.edge = {
    enable = mkEnableOption "CrowdSec edge remediation";
    firewall.enable = mkOption {
      type = types.bool;
      default = true;
      description = "Drop banned addresses in nftables.";
    };
  };

  config = mkIf cfg.enable (mkMerge [
    (mkIf cfg.firewall.enable {
      sops.secrets."crowdsec/bouncers/${name}/firewall".restartUnits = [
        "crowdsec-firewall-bouncer.service"
      ];

      services.crowdsec-firewall-bouncer = {
        enable = true;
        registerBouncer.enable = false; # only decision server registers
        secrets.apiKeyPath = config.sops.secrets."crowdsec/bouncers/${name}/firewall".path;
        settings.api_url = "http://${crowdsec.lapi.domain}:${toString crowdsec.lapi.bindport}";
      };

      systemd.services.crowdsec-firewall-bouncer = {
        after = [ "tailscaled.service" ];
        serviceConfig = {
          Restart = "on-failure"; # the server may be on another host and not up yet
          RestartSec = 30;
        };
        restartTriggers = [ (builtins.toJSON config.networking.nftables.tables) ];
      };
    })
  ]);
}
