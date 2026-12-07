{
  inputs,
  ...
}:
{
  flake-file.inputs.nix-index-database.url = "github:nix-community/nix-index-database";

  flake.modules.homeManager.cli-extra =
    { pkgs, ... }:
    {
      imports = [
        inputs.nix-index-database.homeModules.default
      ];

      programs = {
        # This will still use the nix-index-database
        nix-index.enable = true;
        nix-index-database = {
          comma.enable = true;
        };
        direnv = {
          enable = true;
          nix-direnv.enable = true;
        };
      };

      home.packages = with pkgs; [
        docker-compose
        hexyl
        kmon
        mcat
        mdcat
        nmap
        numbat
        pwgen
        tldr
        wavemon

        # Coding
        gh
        git-crypt
        gnupg
        nix-update
        nixpkgs-review
      ];
    };
}
