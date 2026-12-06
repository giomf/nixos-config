{
  inputs,
  ...
}:
{
  flake.modules.nixos.system-server = {
    imports = with inputs.self.modules.nixos; [
      system-default

      fail2ban
    ];
    services = {
      fwupd.enable = true;
    };
  };

  flake.modules.homeManager.system-server = {
    imports = with inputs.self.modules.homeManager; [
      system-default
    ];
  };
}
