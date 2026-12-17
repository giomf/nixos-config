{ inputs, ... }:
{
  # Laptops only (unstable); servers on stable would need a release-branch input
  flake-file.inputs.stylix = {
    url = "github:nix-community/stylix";
    inputs.nixpkgs.follows = "nixpkgs-unstable";
  };

  flake.modules.nixos.stylix =
    { pkgs, ... }:
    {
      imports = [ inputs.stylix.nixosModules.stylix ];

      stylix = {
        enable = true;
        # Opt in per app instead of theming everything at once
        autoEnable = false;
        polarity = "dark";
        base16Scheme = "${pkgs.base16-schemes}/share/themes/precious-dark-eleven.yaml";
        fonts = {
          # Installed and set as system default in font.nix
          monospace.name = "FiraCode Nerd Font Mono";
          # Points, 15 px at 96 dpi
          sizes.terminal = 11.25;
        };
      };

      home-manager.sharedModules = [
        (
          { config, lib, ... }:
          {
            stylix.targets = {
              bat.enable = true;
              btop.enable = true;
              # Browser UI via the Firefox Color extension; pages stay with Dark Reader
              firefox = {
                enable = true;
                profileNames = [ "guif" ];
                # Keep Firefox on the fontconfig defaults from font.nix
                fonts.enable = false;
                colorTheme.enable = true;
                # Accent base0A like COSMIC and Thunderbird instead of blue base0D
                colors.override = with config.lib.stylix.colors; {
                  base0D-rgb-r = base0A-rgb-r;
                  base0D-rgb-g = base0A-rgb-g;
                  base0D-rgb-b = base0A-rgb-b;
                };
              };
              lazygit.enable = true;
              yazi.enable = true;
            };

            # All accents are equally bright, so highlights need a dark background
            programs.lazygit.settings.gui.theme = with config.lib.stylix.colors.withHashtag; {
              selectedLineBgColor = lib.mkForce [ base02 ];
              cherryPickedCommitFgColor = lib.mkForce [ base0C ];
              markedBaseCommitBgColor = [ base02 ];
              markedBaseCommitFgColor = [ base0A ];
            };
          }
        )
      ];
    };
}
