{ lib
, stdenv
, fetchurl
, autoPatchelfHook
, installShellFiles
}:

let
  pname = "opencode";
  version = "2.7.0";

  sources = {
    x86_64-linux = {
      url = "https://registry.npmjs.org/@opencode/cli-linux-x64/-/cli-linux-x64-${version}.tgz";
      hash = "sha256-9jnInKi/L0jzjySu8AEgI4WUVAys+J8yJy4W3MLpluE=";
    };
    aarch64-linux = {
      url = "https://registry.npmjs.org/@opencode/cli-linux-arm64/-/cli-linux-arm64-${version}.tgz";
      hash = "sha256-xs4S4Z6w+P1i8vbpxxHEaP/e1Vq0wedtwbRMA0+ERuY=";
    };
  };

  srcInfo = sources.${stdenv.hostPlatform.system}
    or (throw "Unsupported system: ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  inherit pname version;

  src = fetchurl {
    inherit (srcInfo) url hash;
  };

  nativeBuildInputs = [
    autoPatchelfHook
    installShellFiles
  ];

  buildInputs = [
    stdenv.cc.cc.lib
  ];

  sourceRoot = "package";

  dontStrip = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 bin/opencode $out/bin/opencode
    ln -s $out/bin/opencode $out/bin/opencode2

    runHook postInstall
  '';

  postFixup = lib.optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform) ''
    autoPatchelf "$out"
    export HOME=$(mktemp -d)
    installShellCompletion --cmd opencode       --bash <($out/bin/opencode --completions bash)       --zsh <($out/bin/opencode --completions zsh)       --fish <($out/bin/opencode --completions fish)
  '';

  passthru.updateScript = ./update.sh;

  meta = with lib; {
    description = "The open source coding agent";
    homepage = "https://opencode.ai";
    license = licenses.mit;
    maintainers = with maintainers; [ Rishabh5321 ];
    platforms = builtins.attrNames sources;
    mainProgram = "opencode";
    sourceProvenance = with sourceTypes; [ binaryNativeCode ];
  };
}
