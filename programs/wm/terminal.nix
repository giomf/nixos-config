{
  ...
}:
{
  flake.modules.homeManager.terminal =
    { config, ... }:
    let
      inherit (config.stylix) fonts;
      terminalBlock = with config.lib.stylix.colors.withHashtag; ''
        terminal {
            font "${fonts.monospace.name}"
            font_size ${toString fonts.sizes.terminal}
            cursor_style "bar"
            cursor_blink true
            theme {
                foreground "${base05}"
                background "${base00}"
                cursor "${base05}"
                black "${base01}"
                red "${base08}"
                green "${base0B}"
                yellow "${base0A}"
                blue "${base0D}"
                magenta "${base0E}"
                cyan "${base0C}"
                white "${base05}"
                // Comment grey, readable for fish autosuggestions
                bright_black "${base03}"
                bright_red "${base08}"
                bright_green "${base0B}"
                bright_yellow "${base0A}"
                bright_blue "${base0D}"
                bright_magenta "${base0E}"
                bright_cyan "${base0C}"
                bright_white "${base05}"
            }
        }
      '';
    in
    {
      # Desktop only, the base config is shared with the servers
      xdg.configFile."zellij/config.kdl".text = terminalBlock;

      # Window for a single app: no bars, frames or zellij shortcuts
      xdg.configFile."zellij/single.kdl".text = ''
        session_serialization false
        show_startup_tips false
        show_release_notes false
        pane_frames false
        bars_hidden_on_start "all"
        hidden_bars_notification false
        on_force_close "quit"
        keybinds clear-defaults=true {
        }
        ${terminalBlock}'';
    };
}
