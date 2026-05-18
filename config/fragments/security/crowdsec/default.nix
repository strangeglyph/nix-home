{
  config,
  lib,
  name,
  ...
}:
let
  inherit (lib) mkIf mkMerge;
  cfg = config.glyph.crowdsec;
  gservices = config.globals.services;
  crowdsec = gservices.crowdsec;
  needs-engine = cfg.agent.enable || cfg.server.enable;
in
{
  imports = [
    ./agent.nix # log aggregation agent
    ./server.nix # central decision server
    ./edge.nix # edge remediation
  ];

  config = mkIf needs-engine {
    sops.secrets."crowdsec/machines/${name}" = { };
    sops.templates."crowdsec-lapi.yaml" = {
      owner = config.services.crowdsec.user;
      restartUnits = [ "crowdsec.service" ];
      content = ''
        url: http://${crowdsec.lapi.domain}:${toString crowdsec.lapi.bindport}
        login: ${name}
        password: ${config.sops.placeholder."crowdsec/machines/${name}"}
      '';
    };

    services.crowdsec = {
      enable = true;
      name = name;
      autoUpdateService = true;
      extraGroups = [ "systemd-journal" ];

      settings.config = {
        api.client.credentials_path = config.sops.templates."crowdsec-lapi.yaml".path;
        api.server.enable = cfg.server.enable;
        crowdsec_service.enable = cfg.agent.enable;
        prometheus = {
          enabled = true;
          level = "full";
          listen_addr = gservices.crowdsec.metrics.bindaddr;
          listen_port = gservices.crowdsec.metrics.bindport;
        };
        cscli.prometheus_uri = "http://${gservices.crowdsec.metrics.bindaddr}:${toString gservices.crowdsec.metrics.bindport}/metrics";
      };
    };

    # lapi access via tailnet
    systemd.services.crowdsec.after = [ "tailscaled.service" ];
  };
}
