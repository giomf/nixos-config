{
  flake.modules.nixos.qlcplus =
    { pkgs, ... }:
    {
      # Upstream master for fixes not yet released; add fetchpatch entries to `patches` for fork branches
      nixpkgs.overlays = [
        (final: prev: {
          qlcplus = prev.qlcplus.overrideAttrs {
            # Matches APPVERSION in variables.cmake, checked by versionCheckHook
            version = "5.4.0";
            src = final.fetchFromGitHub {
              owner = "mcallegari";
              repo = "qlcplus";
              rev = "ed6cab27fb80652cfc145eec6531b02583b6fd14";
              hash = "sha256-DV+e3NZoUznd0Mp1WOemkNN0jH/n2C9JtP3EvKf8YVQ=";
            };
          };
        })
      ];

      environment.systemPackages = [ pkgs.qlcplus ];

      # QLC+ servers announce themselves by UDP broadcast to the clients
      networking.firewall.allowedUDPPorts = [ 9997 ];
    };
}
