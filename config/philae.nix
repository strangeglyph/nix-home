{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:
let
  globals = config.globals;
in
{
  imports = [
    ./services
    # ./utils/pgsql_update.nix
    #    ./tests/oauth2-proxy.nix
  ];

  boot.loader.grub.enable = true;
  boot.loader.grub.device = "/dev/vda";
  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;

  services.qemuGuest.enable = true;

  glyph = {
    users.glyph = {
      privileged = true;
      with-pw = true;
    };

    nginx.edge.enable = true;
    nextcloud.enable = true;
    kanidm.enable = true;
    headscale.enable = true;
    vaultwarden.enable = true;
    minecraft.enable = false;
    forgejo.enable = true;
    paperless.enable = true;
    actualbudget.enable = true;
    crowdsec = {
      server.enable = true;
      agent.enable = true;
      edge.enable = true;
    };
  };

  services = {
    cookbook = {
      enable = true;
      vhost = "cookbook.${globals.domains.base}";
      site-name = "Glyph's Cookbook";
      recipe-folder = inputs.cookbook-recipes;
      acme-uses-dns = true;
      acme-host = "${globals.domains.base}";
    };
    cartograph = {
      enable = true;
      vhost = "wo-ist-ole.${globals.domains.base}";
      site-name = "Wo Ist Ole?";
    };
    nextcloud = {
      hostName = globals.services.nextcloud.domain;
      package = pkgs.nextcloud35;
    };
    postgresql.package = pkgs.postgresql_18;
  };
}
