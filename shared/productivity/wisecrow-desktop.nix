{
  lib,
  rustPlatform,
  dioxus-cli,
  copyDesktopItems,
  makeDesktopItem,
  pkg-config,
  wrapGAppsHook3,
  glib-networking,
  gtk3,
  openssl,
  sqlite,
  webkitgtk_4_1,
  xdotool,
  src,
}:
rustPlatform.buildRustPackage {
  pname = "wisecrow-desktop";
  version =
    (builtins.fromTOML (builtins.readFile "${src}/wisecrow-mobile/Cargo.toml")).package.version;
  inherit src;

  cargoLock.lockFile = "${src}/Cargo.lock";
  nativeBuildInputs = [
    copyDesktopItems
    dioxus-cli
    pkg-config
    wrapGAppsHook3
  ];
  buildInputs = [
    glib-networking
    gtk3
    openssl
    sqlite
    webkitgtk_4_1
    xdotool
  ];

  # dx collects the hashed assets referenced by the shared web interface.
  buildPhase = ''
    runHook preBuild
    export HOME="$TMPDIR"
    export CARGO_BUILD_JOBS="$NIX_BUILD_CORES"
    dx build -p wisecrow-mobile --platform linux --features desktop --release --frozen
    runHook postBuild
  '';

  # Sync tests share one profile ID and a process-wide lock for that ID.
  dontUseCargoParallelTests = true;
  cargoTestFlags = [
    "-p"
    "wisecrow-mobile"
    "--features"
    "desktop"
  ];

  installPhase = ''
    runHook preInstall
    app=target/dx/wisecrow-mobile/release/linux/app
    install -Dm755 "$app/wisecrow-mobile" "$out/bin/wisecrow-desktop"
    mkdir -p "$out/lib/wisecrow-desktop"
    cp -r "$app/assets" "$out/lib/wisecrow-desktop/"
    install -Dm644 "$app/assets/app-icon-512.png" \
      "$out/share/icons/hicolor/512x512/apps/wisecrow-desktop.png"
    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "wisecrow-desktop";
      desktopName = "Wise Crow";
      genericName = "Language Learning";
      exec = "wisecrow-desktop";
      icon = "wisecrow-desktop";
      categories = [
        "Education"
        "Languages"
      ];
    })
  ];

  meta = {
    description = "Wise Crow language learning desktop client";
    homepage = "https://github.com/glottologist/wisecrow";
    mainProgram = "wisecrow-desktop";
    platforms = lib.platforms.linux;
  };
}
