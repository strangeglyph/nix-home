{
  config,
  lib,
  nodes,
  ...
}:
let
  inherit (lib)
    concatMapStrings
    filterAttrs
    attrNames
    mkEnableOption
    mkIf
    optional
    ;
  cfg = config.glyph.crowdsec.server;
  gservices = config.globals.services;
  crowdsec = gservices.crowdsec;
  cscli = lib.getExe' config.services.crowdsec.package "cscli";

  # Discover clients from every node's config; nodes without the module have none
  crowdsec-hosts = lib.mapAttrs (_: n: n.config.glyph.crowdsec or null) nodes;
  hosts-with = pred: attrNames (filterAttrs (_: c: c != null && pred c) crowdsec-hosts);

  machines = hosts-with (c: c.agent.enable || c.server.enable);
  bouncers = map (h: {
    id = "${h}-firewall";
    secret = "crowdsec/bouncers/${h}/firewall";
  }) (hosts-with (c: c.edge.enable && c.edge.firewall.enable));

  machineSecret = h: "crowdsec/machines/${h}";
  secretNames = map machineSecret machines ++ map (b: b.secret) bouncers;
  # credential names must not contain slashes
  cred-name = lib.replaceStrings [ "/" ] [ "_" ];
in
{
  options.glyph.crowdsec.server = {
    enable = mkEnableOption "CrowdSec central decision server";
    enroll = mkEnableOption "enrollment in the CrowdSec console (needs sops key crowdsec/enroll_key)";
  };

  config = mkIf cfg.enable {
    sops.secrets =
      lib.genAttrs
        (
          secretNames
          ++ [
            "crowdsec/capi/login"
            "crowdsec/capi/password"
          ]
          ++ optional cfg.enroll "crowdsec/enroll_key"
        )
        (_: {
          restartUnits = [ "crowdsec.service" ];
        });

    sops.templates."crowdsec-capi.yaml" = {
      owner = config.services.crowdsec.user;
      restartUnits = [ "crowdsec.service" ];
      content = ''
        url: https://api.crowdsec.net/
        login: ${config.sops.placeholder."crowdsec/capi/login"}
        password: ${config.sops.placeholder."crowdsec/capi/password"}
      '';
    };

    services.crowdsec.settings = {
      config = {
        db_config.use_wal = true;
        api.server = {
          listen_uri = "${gservices.headscale.myAddr}:${toString crowdsec.lapi.bindport}";
          online_client.credentials_path = config.sops.templates."crowdsec-capi.yaml".path;
        };
      };

      console.enrollKeyFile = mkIf cfg.enroll config.sops.secrets."crowdsec/enroll_key".path;

      # Ban duration grows for repeat offenders
      profiles =
        map
          (scope: {
            name = "ban_${lib.toLower scope}";
            filters = [ "Alert.Remediation == true && Alert.GetScope() == '${scope}'" ];
            decisions = [
              {
                type = "ban";
                duration = "4h";
              }
            ];
            duration_expr = "Sprintf('%dh', (GetDecisionsCount(Alert.GetValue()) + 1) * 4)";
            on_success = "break";
          })
          [
            "Ip"
            "Range"
          ];
    };

    # re-provision machines and bouncers
    systemd.services.crowdsec = {
      serviceConfig.LoadCredential = map (
        s: "${cred-name s}:${config.sops.secrets.${s}.path}"
      ) secretNames;
      preStart = ''
        ${concatMapStrings (h: ''
          ${cscli} machines add ${h} --password "$(cat "$CREDENTIALS_DIRECTORY/${cred-name (machineSecret h)}")" --force --file /dev/null
        '') machines}
        ${concatMapStrings (b: ''
          ${cscli} bouncers delete ${b.id} --ignore-missing
          ${cscli} bouncers add ${b.id} --key "$(cat "$CREDENTIALS_DIRECTORY/${cred-name b.secret}")" >/dev/null
        '') bouncers}
      '';
    };

    glyph.transpose.headscale.dns = [
      (gservices.headscale.mkDnsEntry crowdsec.lapi.host)
    ];
  };
}
