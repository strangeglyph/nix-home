{
  lib,
  pkgs,
  config,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.glyph.tools.editors;
in
{
  options.glyph.tools.editors = mkEnableOption "Editors";

  config = mkIf cfg {
    environment.systemPackages = [
      pkgs.obsidian
      pkgs.vscode-fhs
    ];

    home-manager.users = config.glib.eachHumanUser' (_: {
      programs.codex = {
        enable = true;
        enableMcpIntegration = true;
        mutableSettings = true;
        settings = {
          default_permissions = "workspace-restricted";
          approvals_reviewer = "user";
          approval_policy.granular = {
            request_permissions = true;
            sandbox_approval = false;
            rules = false;
            mcp_elicitations = false;
            skill_approval = false;
          };

          features = {
            request_permissions_tool = true;
          };

          permissions = {
            workspace-restricted = {
              description = ":workspace with additional restrictions";
              extends = ":workspace";

              filesystem = {
                ":root" = "deny";
                ":minimal" = "read";
                ":tmpdir" = "deny";
                ":slash_tmp" = "deny";
                ":workspace_roots" = {
                  "." = "read";
                };
              };
            };
          };
        };
      };
    });
  };
}
