{ lib
, fetchurl
, appimageTools
, mpv-unwrapped
, webkitgtk_4_1
, libepoxy
, gst_all_1
}:

let
  pname = "nuvio";
  version = "0.1.42-alpha";

  src = fetchurl {
    url = "https://github.com/NuvioMedia/NuvioDesktop/releases/download/${version}/Nuvio-Linux-x86_64-${version}.AppImage";
    hash = "sha256-N2JDYmH0gPHEfLc9aKyu+ClQwO4iqOn/prDVlw9q4PQ=";
  };

  appimageContents = appimageTools.extract { inherit pname src version; };
in
appimageTools.wrapType2 {
  inherit pname src version;

  extraPkgs = pkgs: [
    # libplayer_bridge.so links against libmpv and the WebKit GTK stack.
    mpv-unwrapped
    webkitgtk_4_1
    libepoxy
    # Video/audio playback through GStreamer.
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    gst_all_1.gst-plugins-bad
    gst_all_1.gst-plugins-ugly
    gst_all_1.gst-libav
    # The bundled native libraries are built against the C++ runtime.
    pkgs.stdenv.cc.cc.lib
  ];

  extraInstallCommands = ''
    install -Dm644 ${appimageContents}/Nuvio.png \
      $out/share/icons/hicolor/256x256/apps/${pname}.png

    install -Dm644 ${appimageContents}/Nuvio.desktop \
      $out/share/applications/${pname}.desktop
    substituteInPlace $out/share/applications/${pname}.desktop \
      --replace-fail 'Exec=AppRun %u' 'Exec=${placeholder "out"}/bin/${pname} %u' \
      --replace-fail 'Icon=Nuvio' 'Icon=${pname}'
  '';

  passthru.updateScript = ./update.sh;

  meta = {
    description = "Free and open-source media app for your own sources";
    homepage = "https://nuvio.tv";
    downloadPage = "https://github.com/NuvioMedia/NuvioDesktop/releases";
    changelog = "https://github.com/NuvioMedia/NuvioDesktop/releases/tag/${version}";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ ];
    mainProgram = pname;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryBytecode binaryNativeCode ];
  };
}
