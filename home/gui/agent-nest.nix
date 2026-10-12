# Extra config for the hypr-computer-use-mcp "nest": the nested Hyprland on workspace 1 where the
# agent works. The nest sources ~/.config/hypr-cu/nest.conf at startup.
{ config, pkgs, ... }:

let
  # The profile hypr-computer-use-mcp's open_url uses. Firefox remoting is scoped to the profile,
  # so this opens a window in the nest's Firefox (or starts it there) and never reaches the
  # default-profile Firefox on the host.
  nestFirefox = pkgs.writeShellScript "nest-firefox" ''
    profile=${config.xdg.dataHome}/hypr-cu/firefox-profile
    mkdir -p "$profile"
    exec firefox --profile "$profile" --new-window
  '';

  # A small dock instead of keybinds: host binds own SUPER and take precedence over the nest.
  dockConfig = pkgs.writeText "nest-dock.json" (builtins.toJSON {
    layer = "top";
    position = "bottom";
    height = 56;
    margin-bottom = 10;
    modules-center =
      [ "custom/firefox" "custom/kitty" "custom/thunar" "custom/launcher" "custom/close" ];
    "custom/firefox" = {
      format = "󰈹";
      tooltip-format = "Firefox (nest profile)";
      on-click = "${nestFirefox}";
    };
    "custom/kitty" = {
      format = "󰆍";
      tooltip-format = "kitty";
      on-click = "kitty";
    };
    # Thunar is a D-Bus single instance: on the shared session bus it would open the window in
    # the host's Thunar. A private bus keeps it inside the nest.
    "custom/thunar" = {
      format = "󰉋";
      tooltip-format = "Thunar";
      on-click = "dbus-run-session -- thunar";
    };
    "custom/launcher" = {
      format = "󰀻";
      tooltip-format = "Launch an app";
      on-click = "rofi -show drun -show-icons";
    };
    # There is no super+q inside the nest: on the host it closes the whole nest window.
    "custom/close" = {
      format = "󰅖";
      tooltip-format = "Close the focused window";
      on-click = "hyprctl dispatch killactive";
    };
  });

  dockStyle = pkgs.writeText "nest-dock.css" ''
    * {
      font-family: "Hack Nerd Font";
      font-size: 30px;
      border: none;
      min-height: 0;
    }
    window#waybar {
      background: transparent;
    }
    .modules-center {
      background: rgba(46, 52, 64, 0.85);
      border: 1px solid #4c566a;
      border-radius: 14px;
      padding: 0 6px;
    }
    #custom-firefox,
    #custom-kitty,
    #custom-thunar,
    #custom-launcher,
    #custom-close {
      color: #eceff4;
      padding: 0 18px;
    }
    #custom-firefox:hover,
    #custom-kitty:hover,
    #custom-thunar:hover,
    #custom-launcher:hover {
      color: #88c0d0;
    }
    #custom-close:hover {
      color: #bf616a;
    }
  '';
in {
  xdg.configFile."hypr-cu/nest.conf".text = ''
    exec-once = ${pkgs.swaybg}/bin/swaybg -i ${../../assets/agent-nest-wallpaper.png} -m fill
    exec-once = ${pkgs.waybar}/bin/waybar -c ${dockConfig} -s ${dockStyle}
  '';
}
