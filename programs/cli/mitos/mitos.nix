{ inputs, ... }:

{
  # WORKAROUND(https://github.com/NixOS/nixpkgs/pull/576743): drop input and use pkgs.mitos once it lands
  flake-file.inputs.mitos-pr = {
    url = "github:giomf/nixpkgs/mitos-0.1.1";
    flake = false;
  };

  flake.modules.homeManager.mitos =
    { pkgs, ... }:
    let
      # Formatters per language, written to mitos/languages.toml
      languages = {
        language = [
          {
            name = "nix";
            auto-format = true;
            formatter = {
              command = "nixfmt";
              # args = [ "-" "-w" "120" "-q" ];
            };
          }
          {
            name = "python";
            formatter = {
              command = "bash";
              args = [
                "-c"
                "ruff check --select I --fix - | ruff format -"
              ];
            };
            auto-format = true;
          }
          {
            name = "cpp";
            formatter = {
              command = "clang-format";
            };
            auto-format = true;
          }
        ];
      };
    in
    {
      home.sessionVariables.EDITOR = "ms";

      home.packages =
        let
          mitosPkgs = import inputs.mitos-pr { inherit (pkgs.stdenv.hostPlatform) system; };
        in
        with pkgs;
        [
          # nix language server and formatter
          nil
          nixfmt
          mitosPkgs.mitos
        ];

      xdg.configFile = {
        "mitos/config.toml".source = ./config.toml;
        "mitos/languages.toml".source = (pkgs.formats.toml { }).generate "languages.toml" languages;
        # mitos ignores the .aff SET line and only reads UTF-8; de_DE ships ISO8859-1
        "mitos/runtime/dictionaries/de_DE".source =
          pkgs.runCommand "hunspell-de_DE-utf8" { nativeBuildInputs = [ pkgs.iconv ]; }
            ''
              mkdir $out
              d=${pkgs.hunspellDicts.de_DE}/share/hunspell
              iconv -f ISO-8859-1 -t UTF-8 $d/de_DE.dic > $out/de_DE.dic
              iconv -f ISO-8859-1 -t UTF-8 $d/de_DE.aff | sed 's/^SET ISO8859-1/SET UTF-8/' > $out/de_DE.aff
            '';
      };
    };
}
