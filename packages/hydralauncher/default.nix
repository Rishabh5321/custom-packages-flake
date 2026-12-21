{ lib
, fetchurl
, appimageTools
, nix-update-script
,
}:
let
  pname = "hydralauncher";
  version = "5.0.3";
  appimageName = "Hydra-Neo-5.0.3-7b6420b-x86_64.AppImage";
  src = fetchurl {
    url = "https://github.com/hydralauncher/hydra/releases/download/v${version}/${appimageName}";
    hash = "sha256-89qJ6n3kS/MIOkyjpxrmlm2LZppUnOjnMTqVvv4O/Bc=";
  };

  appimageContents = appimageTools.extract { inherit pname src version; };
in
appimageTools.wrapType2 {
  inherit pname src version;

  # Hydra 5.x is a Tauri app and expects the system WebKitGTK 4.1 / libsoup 3 runtime.
  extraPkgs = pkgs: [
    pkgs.webkitgtk_4_1
    pkgs.libsoup_3
    pkgs.libva
  ];

  extraInstallCommands = ''
    install -Dm644 ${appimageContents}/usr/share/icons/hicolor/256x256/apps/hydra-neo.png \
      $out/share/icons/hicolor/256x256/apps/hydra-neo.png

    install -Dm644 ${appimageContents}/usr/share/applications/hydra-neo.desktop \
      $out/share/applications/hydra-neo.desktop
    substituteInPlace $out/share/applications/hydra-neo.desktop \
      --replace-fail 'Exec=hydra %U' 'Exec=${placeholder "out"}/bin/hydralauncher %U'
  '';

  meta = {
    description = "Game launcher with its own embedded bittorrent client";
    homepage = "https://github.com/hydralauncher/hydra";
    changelog = "https://github.com/hydralauncher/hydra/releases/tag/v${version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ ];
    mainProgram = "hydralauncher";
    platforms = lib.platforms.linux;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
