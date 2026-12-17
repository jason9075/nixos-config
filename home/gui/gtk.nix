{ config, pkgs, ... }:

{
  gtk = {
    enable = true;
    # HM 26.05 changed the default to null; keep GTK4 apps themed like GTK3.
    gtk4.theme = config.gtk.theme;
    iconTheme = {
      package = (pkgs.catppuccin-papirus-folders.override {
        flavor = "mocha";
        accent = "sapphire";
      });
      name = "Papirus-Dark";
    };
    theme = {
      package = pkgs.nordic;
      name = "Nordic";
    };
    cursorTheme = {
      package = pkgs.nordzy-cursor-theme;
      name = "Nordzy-cursors";
      size = 24;
    };
  };
}
