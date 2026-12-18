{
  ...
}:
{
  flake.modules.homeManager.rustel =
    { pkgs, lib, ... }:
    let
      # Upstream pins rust 1.100, default rustc is still 1.99
      rustel = pkgs.rust_1_100.packages.stable.rustPlatform.buildRustPackage rec {
        pname = "rustel";
        version = "0.1.13";
        src = pkgs.fetchFromGitHub {
          owner = "tzfm";
          repo = "rustel";
          tag = "v${version}";
          hash = "sha256-EXFfYKVnn4ywCm7xaqeoyxmip0L48oVlEtL+Dv7TYZI=";
        };
        cargoHash = "sha256-/pfoS5umWlAbxxhxBdj5JC7uL5Tg0Vj+igH68Ys/bJU";
        cargoBuildFlags = [
          "-p"
          "rustel"
        ];
        nativeBuildInputs = [ pkgs.pkg-config ];
        buildInputs = with pkgs; [
          alsa-lib
          dbus
          udev
        ];
        # Workspace tests need audio devices and a terminal
        doCheck = false;
        meta.mainProgram = "rustel";
      };
    in
    {
      home.packages = [ rustel ];
    };
}
