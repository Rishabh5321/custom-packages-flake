{ lib
, fetchurl
, appimageTools
, stdenv
, alsa-lib
, libdisplay-info
, libepoxy
, libva
}:

let
  pname = "vysetv";
  version = "1.1.8";

  src = fetchurl {
    url = "https://gitlab.com/ayman707-ux/vysetvdownloads/-/releases/v${version}/downloads/VyseTV-x86_64.AppImage";
    hash = "sha256-64T+z0Rs6QBbviVxDz8fxOvAUQVgcIx0iQkiKjUsJx0=";
  };

  appimageContents = appimageTools.extract { inherit pname src version; };

  # Flutter release builds force Impeller on Linux, where it is still noticeably
  # jankier than Skia. The app ships no way to opt out, so preload a shim that
  # answers the embedder's enable-impeller query with "no".
  disableImpeller = stdenv.mkDerivation {
    name = "${pname}-disable-impeller";

    dontUnpack = true;

    buildPhase = ''
      runHook preBuild
      $CC -shared -fPIC -O2 -o libdisable-impeller.so ${./disable-impeller.c}
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm755 libdisable-impeller.so $out/lib/libdisable-impeller.so
      runHook postInstall
    '';
  };
in
appimageTools.wrapType2 {
  inherit pname src version;

  extraPkgs = pkgs: [
    # Playback is handled by the bundled libmpv, which loads these at runtime.
    alsa-lib
    libdisplay-info
    libva
    # Flutter's GTK embedder uses libepoxy for its GL context.
    libepoxy
    # The FHS environment has no cursor theme of its own, so GTK fails to load
    # one and falls back to an empty theme.
    pkgs.adwaita-icon-theme
    # The "external player" setting looks for VLC at hardcoded paths such as
    # /usr/bin/vlc, none of which exist in the FHS. Provide one, preferring the
    # host's VLC so the user's own installation and configuration are used.
    (pkgs.writeShellScriptBin "vlc" ''
      # Do not leak the AppImage's bundled libs or the Impeller shim into VLC.
      unset LD_LIBRARY_PATH LD_PRELOAD
      for candidate in \
        /run/current-system/sw/bin/vlc \
        "/etc/profiles/per-user/''${USER}/bin/vlc" \
        "''${HOME}/.nix-profile/bin/vlc"
      do
        if [ -x "$candidate" ]; then
          exec "$candidate" "$@"
        fi
      done
      echo "vysetv: VLC not found; install it or disable the external-player setting" >&2
      exit 127
    '')
  ];

  extraInstallCommands = ''
        install -Dm644 ${appimageContents}/usr/share/icons/hicolor/256x256/apps/vysetv.png \
          $out/share/icons/hicolor/256x256/apps/${pname}.png

        install -Dm644 ${appimageContents}/com.vyse.vyse_tv.desktop \
          $out/share/applications/${pname}.desktop
        substituteInPlace $out/share/applications/${pname}.desktop \
          --replace-fail 'Exec=vyse_tv' 'Exec=${placeholder "out"}/bin/${pname}' \
          --replace-fail 'Icon=vysetv' 'Icon=${pname}'

        # Replace the FHS entry point with a launcher that disables Impeller. Skia
        # is still the renderer upstream recommends when Impeller misbehaves; set
        # VYSETV_IMPELLER=1 to use Impeller again.
        mv $out/bin/${pname} $out/bin/.${pname}-wrapped
        cat > $out/bin/${pname} <<'EOF'
    #!${stdenv.shell}
    if [ "''${VYSETV_IMPELLER:-0}" = "1" ]; then
      exec ${placeholder "out"}/bin/.${pname}-wrapped "$@"
    fi
    export LD_PRELOAD="${disableImpeller}/lib/libdisable-impeller.so''${LD_PRELOAD:+:$LD_PRELOAD}"
    exec ${placeholder "out"}/bin/.${pname}-wrapped "$@"
    EOF
        chmod +x $out/bin/${pname}
  '';

  passthru.updateScript = ./update.sh;

  meta = {
    description = "Free app for movies, shows, anime, live TV, music and audiobooks";
    homepage = "https://vysetv.cc";
    downloadPage = "https://vysetv.cc/download/";
    changelog = "https://gitlab.com/ayman707-ux/vysetvdownloads/-/releases";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ ];
    mainProgram = pname;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryBytecode binaryNativeCode ];
  };
}
