{ config, pkgs, ... }:

{
  programs.thunar = {
    enable = true;
    plugins = with pkgs; [ thunar-archive-plugin thunar-volman ];
  };

  services.gvfs.enable = true; # Mount, trash, and other functionalities
  services.tumbler.enable = true; # Thumbnail support for images

  # thunar-archive-plugin is only a frontend: it dispatches to the .tap script of the
  # archive MIME type's default app, so a backend archive manager must be installed.
  environment.systemPackages = [ pkgs.file-roller ];
}
