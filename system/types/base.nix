{
  inputs,
  ...
}:
{
  flake.modules.nixos.system-base =
    { pkgs, ... }:
    {
      imports = with inputs.self.modules.nixos; [
        home-manager
        local
        nix-settings
        ssh
      ];
      # TERM=xterm-rio over ssh, else ncurses apps like nano refuse to start
      environment.systemPackages = [ pkgs.rio.terminfo ];
      # Same CLI tools and fish setup after `sudo -i` / `su`
      users.users.root.shell = pkgs.fish;
      home-manager.users.root = {
        imports = with inputs.self.modules.homeManager; [
          cli
          shell
        ];
        home.stateVersion = "23.05";
      };
    };

  flake.modules.homeManager.system-base =
    { config, ... }:
    {
      imports = with inputs.self.modules.homeManager; [
        cli
        git
        shell
        ssh
      ];

      home.stateVersion = "23.05";
      home.homeDirectory = "/home/${config.home.username}";
      programs.home-manager.enable = true;
    };
}
