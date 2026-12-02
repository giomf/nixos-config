{
  ...
}:
{
  flake.modules.homeManager.cad =
    { pkgs, lib, ... }:
    let
      # One source for both halves: FreeCAD addon (RPC server) + MCP bridge
      freecad-mcp = pkgs.python3Packages.buildPythonApplication rec {
        pname = "freecad-mcp";
        version = "0.1.33";
        pyproject = true;
        src = pkgs.fetchFromGitHub {
          owner = "neka-nat";
          repo = "freecad-mcp";
          rev = "v${version}";
          hash = "sha256-WdQmclRIo+WxQqwe8oonG09Q6fFpVkm7Xy8WBgGGXCc=";
        };
        build-system = [ pkgs.python3Packages.hatchling ];
        dependencies =
          with pkgs.python3Packages;
          [
            anyio
            certifi
            pyjwt
            pydantic
            validators
          ]
          ++ mcp.optional-dependencies.cli
          ++ [ mcp ];
        # Upstream pins security floors newer than nixpkgs may carry
        pythonRelaxDeps = true;
        pythonImportsCheck = [ "freecad_mcp" ];
        meta.mainProgram = "freecad-mcp";
      };
    in
    {
      # Read-only addon; path is per FreeCAD minor version, bump on 1.2
      xdg.dataFile."FreeCAD/v1-1/Mod/FreeCADMCP".source = "${freecad-mcp.src}/addon/FreeCADMCP";

      programs.claude-code.mcpServers.freecad.command = lib.getExe freecad-mcp;

      home.packages = with pkgs; [
        cura-appimage
        freecad
        # kicad with extra Python packages available to plugins (scipy, shapely).
        # overrideAttrs extends the pythonPath list used by wrapPython, which
        # builds the PYTHONPATH that kicad sets on all its wrapped binaries.
        (kicad.overrideAttrs (old: {
          pythonPath =
            old.pythonPath
            ++ (with python3Packages; [
              # Used for KiCad Routing tools
              scipy
              shapely
            ]);
        }))
        easyeda2kicad
        temurin-jre-bin-25 # Needed for kicads plugin freerouting
      ];
    };
}
