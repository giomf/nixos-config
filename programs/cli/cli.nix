{ ... }:
{
  # Small set for every host; laptops add cli-extra
  flake.modules.homeManager.cli =
    { pkgs, ... }:
    {
      programs = {
        # Via programs.* so stylix can theme them on laptops
        bat.enable = true;
        btop.enable = true;
        zoxide.enable = true;
      };

      home.packages = with pkgs; [
        doggo
        dua
        duf
        eza
        fd
        file
        openssl
        pciutils
        procs
        ripgrep
        sd
        unzip
        usbutils
        wget
      ];
    };
}
