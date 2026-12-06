{
  inputs,
  ...
}:
{
  flake.modules.nixos.system-default =
    { pkgs, ... }:
    {
      imports = with inputs.self.modules.nixos; [
        system-minimal

        fonts
        home-manager
        local
        ssh
      ];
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

  flake.modules.homeManager.system-default =
    { pkgs, ... }:
    {
      imports = with inputs.self.modules.homeManager; [
        system-minimal

        cli
        git
        mitos
        shell
        ssh
      ];

      home.packages = with pkgs; [
        usbutils
        pciutils
      ];
    };
}
