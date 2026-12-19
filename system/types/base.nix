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
      # Same CLI tools and fish setup after `sudo -i` / `su`
      users.users.root.shell = pkgs.fish;
      # Live boot/shutdown job tree on tty12, instead of plymouth
      services.bootvine.enable = true;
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
