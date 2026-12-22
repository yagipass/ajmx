{
  lib,
  stdenvNoCC,
  fetchurl,
  makeWrapper,
  versionCheckHook,
}:

let
  assets = {
    aarch64-darwin = "darwin-arm64";
    aarch64-linux = "linux-arm64-musl";
    x86_64-linux = "linux-x64-musl";
  };
  hashes = {
    darwin-arm64 = "sha256-Rxi7KQisIc6rFqvE2dB12e9MSZiYLpWzNIRvk4Y4GlI=";
    linux-arm64-musl = "sha256-B0PZiBtvtTHtRMDJL96aBk53wCJ9l2J5Tl7+Slt7rQE=";
    linux-x64-musl = "sha256-yZaJXiSH3GlGM2V20YjySsLtMVdZ8Qm+oO9Sne6sOwY=";
  };
  inherit (stdenvNoCC.hostPlatform) system;
  asset = assets.${system} or (throw "pnpm: unsupported system ${system}");
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "pnpm";
  version = lib.removePrefix "pnpm@" (lib.importJSON ../docs/package.json).packageManager;
  __structuredAttrs = true;

  src = fetchurl {
    url = "https://github.com/pnpm/pnpm/releases/download/v${finalAttrs.version}/pnpm-${asset}.tar.gz";
    hash = hashes.${asset};
  };

  sourceRoot = ".";

  nativeBuildInputs = [ makeWrapper ];

  dontConfigure = true;
  dontBuild = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/libexec/pnpm" "$out/bin"
    cp -R pnpm dist "$out/libexec/pnpm/"
    ln -s "$out/libexec/pnpm/pnpm" "$out/bin/pnpm"
    makeWrapper "$out/bin/pnpm" "$out/bin/pnpx" --add-flag dlx
    ln -s pnpm "$out/bin/pn"
    ln -s pnpx "$out/bin/pnx"

    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  meta = {
    description = "Fast, disk space efficient package manager for JavaScript";
    homepage = "https://pnpm.io/";
    changelog = "https://github.com/pnpm/pnpm/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = lib.attrNames assets;
    mainProgram = "pnpm";
  };
})
