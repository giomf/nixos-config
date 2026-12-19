{
  ...
}:

{
  flake.modules.nixos.systemd-boot = {
    boot = {
      kernelParams = [ "quiet" ];
      loader = {
        systemd-boot.enable = true;
        systemd-boot.configurationLimit = 10;
        efi.canTouchEfiVariables = true;
      };
    };
  };
}
