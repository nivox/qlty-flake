{
  lib,
  stdenvNoCC,
  fetchurl,
}:

let
  sources = builtins.fromJSON (builtins.readFile ./sources.json);
  platform =
    sources.platforms.${stdenvNoCC.hostPlatform.system}
    or (throw "Unsupported system: ${stdenvNoCC.hostPlatform.system}");
in
stdenvNoCC.mkDerivation rec {
  pname = "qlty";
  version = sources.version;

  src = fetchurl {
    inherit (platform) url hash;
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 qlty "$out/bin/qlty"
    install -Dm644 LICENSE.md "$out/share/licenses/qlty/LICENSE.md"
    install -Dm644 README.md "$out/share/doc/qlty/README.md"
    install -Dm644 CHANGELOG.md "$out/share/doc/qlty/CHANGELOG.md"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME="$TMPDIR" "$out/bin/qlty" --version | grep -F "qlty ${version}"
    runHook postInstallCheck
  '';

  meta = {
    description = "Code quality CLI for universal linting, auto-formatting, security scanning, and maintainability";
    homepage = "https://qlty.sh/";
    changelog = "https://github.com/qltysh/qlty/releases/tag/v${version}";
    license = lib.licenses.bsl11;
    mainProgram = "qlty";
    platforms = builtins.attrNames sources.platforms;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
