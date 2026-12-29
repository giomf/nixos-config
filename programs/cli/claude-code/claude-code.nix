{ inputs, ... }:
{
  flake-file.inputs = {
    mattpocock-skills = {
      url = "github:mattpocock/skills";
      flake = false;
    };
  };

  flake.modules.homeManager.claude-code =
    { pkgs, lib, ... }:
    let
      statusline = pkgs.writeShellApplication {
        name = "claude-statusline";
        runtimeInputs = [ pkgs.jq ];
        text = builtins.readFile ./statusline.sh;
      };
    in
    {
      programs.claude-code = {
        enable = true;
        # Only on claude's PATH: node for plugin hooks; jq/python3 as fallback
        # (suffix, so a project devshell's python wins)
        package = pkgs.symlinkJoin {
          name = "claude-code-${pkgs.claude-code.version}";
          paths = [ pkgs.claude-code ];
          nativeBuildInputs = [ pkgs.makeWrapper ];
          postBuild = ''
            wrapProgram $out/bin/claude \
              --prefix PATH : ${lib.makeBinPath [ pkgs.nodejs-slim ]} \
              --suffix PATH : ${lib.makeBinPath [ pkgs.jq pkgs.python3 ]}
          '';
          inherit (pkgs.claude-code) meta;
        };
        # Read-only settings.json: change theme, plugins etc. here, not via /config or /plugin.
        settings = {
          theme = "dark";
          # lobaro marketplace itself comes from the org's managed settings
          enabledPlugins = {
            "lobaro-firmware@lobaro" = true;
            # Marketplace install, not programs.claude-code.plugins: that links per
            # file and Claude Code rejects hooks resolving outside the plugin dir.
            # WORKAROUND(https://github.com/nix-community/home-manager/issues/9906): use plugins once fixed
            "ponytail@ponytail" = true;
          };
          extraKnownMarketplaces.ponytail.source = {
            source = "github";
            repo = "DietrichGebert/ponytail";
          };
          # No Co-Authored-By / "Generated with Claude Code" lines
          attribution = {
            commit = "";
            pr = "";
          };
          statusLine = {
            type = "command";
            command = lib.getExe statusline;
          };
        };
        # codegraph comes from the project dev shell (patched there), not installed globally
        mcpServers.codegraph = {
          command = "codegraph";
          args = [
            "serve"
            "--mcp"
          ];
        };
        skills = {
          grilling = "${inputs.mattpocock-skills}/skills/productivity/grilling";
          git = ./skills/git;
          cpp-review = ./skills/cpp-review;
          rust-review = ./skills/rust-review;
          ssh = ./skills/ssh;
          build = ./skills/build;
          comment = ./skills/comment;
        };
      };
    };
}
