# Disktree — graphical disk usage treemap for Omarchy (https://github.com/tobi/disktree).
# Prebuilt Rust/GPUI x86_64-linux release tarball; not in nixpkgs, and upstream
# requires Rust 1.97 while release-26.05 ships 1.95.
#
# To update: bump `version` and refresh `hash` from the GitHub release asset
#   disktree-<version>-x86_64-linux.tar.gz.sha256
#   (convert hex digest via `nix hash convert --hash-algo sha256 --to sri <hex>`).
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  libxcb,
  libxkbcommon,
  vulkan-loader,
  wayland,
  libGL,
  fontconfig,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "disktree";
  version = "0.11.0";

  src = fetchurl {
    url = "https://github.com/tobi/disktree/releases/download/v${finalAttrs.version}/disktree-${finalAttrs.version}-x86_64-linux.tar.gz";
    hash = "sha256-fnWvoig8i0+SkNUurb/ADZ8UwTrtLSJMzfD3gm/MBbI=";
  };

  dontConfigure = true;
  dontBuild = true;

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [
    libxcb
    libxkbcommon
    stdenv.cc.cc.lib
  ];

  # GPUI dlopens Vulkan, Wayland, EGL and fontconfig at runtime; put them in
  # RUNPATH rather than LD_LIBRARY_PATH so child processes (xdg-open, git, ssh)
  # stay unpolluted and /proc/self/exe remains the real binary.
  appendRunpaths = map (pkg: "${lib.getLib pkg}/lib") [
    vulkan-loader
    wayland
    libGL
    fontconfig
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 disktree "$out/bin/disktree"
    install -Dm644 disktree.svg "$out/share/icons/hicolor/scalable/apps/disktree.svg"
    mkdir -p "$out/share/applications"
    substitute disktree.desktop.in "$out/share/applications/disktree.desktop" \
      --replace-fail "@BINDIR@" "$out/bin" \
      --replace-fail "@VERSION@" "${finalAttrs.version}"
    chmod 644 "$out/share/applications/disktree.desktop"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    "$out/bin/disktree" --help >/dev/null
  '';

  meta = {
    description = "Treemap disk usage explorer for Omarchy (Rust + GPUI)";
    homepage = "https://github.com/tobi/disktree";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "disktree";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
