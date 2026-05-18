{
  config,
  lib,
  ...
}:
let
  inherit (lib)
    mkOption
    mkIf
    mkMerge
    types
    ;
  gservices = config.globals.services;
  default-keys = [
    "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAWwEFexOokRpaEyD+vubEKn4CpH6Kn6ZfYJPmFGEsLyM7zgb+Mff4VMECePSAPc0jx++s0Gdsmx91KJ6uD+xTh1R+22yA3xVOtfQUXpd254Jr9i/9pTXN9zlB6VRWQ1U8b63U/rzInB3I59LuswRnen5VIDqr7760crPdrXoEXAXwI7Vo01HCjEK5tWOnt2F55jUVS/doYaueMAUsEGD4mC+cXKat7Ny/9wu8D24bwaW8AvbJPXTwZXmx+O0jTA1smHPcZ6/+qr27Nh4np1GjqWslD5+D2G5pZxEDKQjOqPvvYGgSb0nsY1QqsBmYStawYw15vqDZNmXXsTy+m+4gecF9IvA6++Rqv/3ZtYDx/cVpUzHxZuAk/Jgh5p+NYnaCym9i45QhJcn6qAGoub0gRqoiYNExM3eiuVLJD04LAKEA8sAqWlU04GDbKkhyKXhsV8WSR4S9wBEr1yd6G4kOvU98vfnZZH74UOpfoT7Hc1OYWie4oS3dL26z2G5muawYSP4fqwgM9K52Po+RiD241K8Fp1txfHjUYvwKXmKkYHlrhQnZF5loCAq0+VwPichU9w4vwL7vuGUp6lAJKVbHc//6HGjdRTbYs+fikJb/R/jR4xkcbjQp4S5u4cEiqSKzamBMJefZYodrekmq4tIM3mgr2cTdtfLYzdvyVc9D6b18ChQlaeHoROl6l43fwH55VAW9X0Znd45ztMaGvQtK+8U8tr9GstH75HlJs3d2xEKIYuJMCQNSUqJKPL1skH3+5aSD5RSEe58ydWmu5CsBHmLI5lbam5Or3y/RAJ9x3Y5NUMd1N4CEPuLO1T+zj4EZb9qjfireVaZwn6BQ3Fa5lN/LFCOvyQghyeqmG/QM5aAVne2tGicFrbIQokqo2QcEmlxXb+dUmc0yFKRZ53hG9Zig+P6KNCrcx3/Vr31YIvt84RMBguz3QatF3q+grflxU1G7H+gLoWqV762la0SFQpqSMNjiiBloBkzVTXtmZvvxwvrPIck2JTb8QQNjZUzq3w1znfHZxizcaqiSR4MeDJGdi198tB29aafrTjRoBX/I4XBmHAkOcIljISeOkvZNYD/ouTh7qN89tK8cUOJcq1BqjwP+QrG/e+aaFOzOmYC1k0Mk/SyP4J50vnH1f9MwXvWo84S9vaKjXRZ9gH4EYVdHiVQZQQKGRQtCcgpRcEwSud8ZfPm7gBrBlsYqWZ96H8+Ex87jYhJ4Ffo6O4J/mBrN+Hh48KG4mkHLmD0e/xyAdyDCza7xYuVwlA6A/vyxzD929FygkeM1ULKY4PK4akotXpiQ1gA1MYMq/OwTnipxlOU0/6ROzGDJZhWFMx7WmDeJko/xcefUI/RXB/MnqThZEh0TjHAxdOkSg6L0IY+dbWqOZzPyImncrptstsVV/3YDv1dczCgfkaRcMDCMKpwTs0LKLuQMKqI9p9RMr70NRCdwIwspG8yEHF8tlYqXRPMNNFdnSVjNQ0gROTMwj6wgWGz6hlkTAJbCqxips9wfU92UnUk/mHSqx+i0sSOjHH/we/9BYFr5ZyJ0FG1yGrGnskP6hZ7usJODh8IhpbqWbeHJ7D4Z1o7mwFsoSkqUiHjjkMC9z1DvUVCp3cHmYQdo5pwlMTdmvuWvYZcUBPlJ9TYBya0KRcbWDCeafsWR+d2lFWStyyi4e94jjgnB+NX328TwpCfoSY/SceZq4hdxMJjUU93BADuV2aAlw8I7Z/O9n3sxYDjX0b1JF4Zyry6I2Q2q6ln99RMGFV1516JgkYAg2di2Kon3vPUuklGp lschuetze@aeolus"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILRwfYnEBA8Pdsqui9xxLkk7KYpKjA01YvzHx8Sfe1PW lschuetze@aeolus"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICFCfbpXsvpFUdCa6QL9PMloDtbTyqvvxLML7o/7w2Pi glyph@rosetta"
  ];
in
{
  options.glyph = {

    ssh = {
      enable = mkOption {
        description = "Enable sshd";
        default = true;
        type = types.bool;
      };
    };

    users = mkOption {
      type = types.attrsOf (
        types.submodule {
          options.pubkeys = mkOption {
            description = "SSH keys with login privileges";
            default = default-keys;
            type = types.listOf types.str;
          };
        }
      );
    };
  };

  config = mkIf config.glyph.ssh.enable {
    services.openssh = {
      enable = true;
      openFirewall = true;
      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
      };
      allowSFTP = false;

      extraConfig = lib.mkAfter ''
        Match Address ${gservices.headscale.address_space_v4}
            PermitRootLogin yes
            
        Match Address ${gservices.headscale.address_space_v6}
            PermitRootLogin yes
      '';
    };

    users.users = mkMerge [
      (config.glib.eachHumanUser (
        name: cfg: {
          openssh.authorizedKeys.keys = cfg.pubkeys;
        }
      ))
      {
        root.openssh.authorizedKeys.keys = default-keys;
      }
    ];
  };
}
