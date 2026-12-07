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
    services = {
      fwupd.enable = true;
    };
  };
}
