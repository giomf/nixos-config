{
  inputs,
  ...
}:
{
  flake.modules.nixos.system-server = {
    imports = with inputs.self.modules.nixos; [
      system-base

      fail2ban
    ];
    # Same editor after `sudo -i` / `su`
    home-manager.users.root.imports = [ inputs.self.modules.homeManager.mitos ];
    services = {
      fwupd.enable = true;
    };
  };

  flake.modules.homeManager.system-server = {
    imports = with inputs.self.modules.homeManager; [
      system-base

      mitos
    ];
  };
}
