{ ... }:

let
  fileRoller = [ "org.gnome.FileRoller.desktop" ];

  archiveMimeTypes = [
    "application/zip"
    "application/x-tar"
    "application/x-compressed-tar"
    "application/x-bzip2-compressed-tar"
    "application/x-xz-compressed-tar"
    "application/x-zstd-compressed-tar"
    "application/gzip"
    "application/x-7z-compressed"
    "application/x-rar"
    "application/vnd.rar"
  ];
in
{
  # thunar-archive-plugin picks its backend (.tap script) from the archive MIME type's default
  # app. zathura-cb registers itself for zip/tar/7z/rar, which the plugin cannot drive, so the
  # defaults must point at file-roller (installed by system/gui/thunar.nix).
  xdg.mimeApps = {
    enable = true;
    defaultApplications = builtins.listToAttrs
      (map (mime: { name = mime; value = fileRoller; }) archiveMimeTypes);
  };
}
