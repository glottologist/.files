{
  lib,
  rustPlatform,
  copyDesktopItems,
  makeDesktopItem,
  pkg-config,
  wrapGAppsHook3,
  glib-networking,
  gtk3,
  libayatana-appindicator,
  libsoup_3,
  openssl,
  webkitgtk_4_1,
  xdotool,
  src,
}:
rustPlatform.buildRustPackage {
  pname = "trading-desktop";
  version = (builtins.fromTOML (builtins.readFile "${src}/Cargo.toml")).workspace.package.version;
  inherit src;

  cargoLock.lockFile = "${src}/Cargo.lock";

  nativeBuildInputs = [
    copyDesktopItems
    pkg-config
    wrapGAppsHook3
  ];

  buildInputs = [
    glib-networking
    gtk3
    libayatana-appindicator
    libsoup_3
    openssl
    webkitgtk_4_1
    xdotool
  ];

  cargoBuildFlags = [
    "-p"
    "trading-mobile"
    "--bin"
    "trading-mobile"
    "--features"
    "desktop"
  ];

  cargoTestFlags = [
    "-p"
    "trading-mobile"
    "--features"
    "desktop"
  ];

  postInstall = ''
    mv "$out/bin/trading-mobile" "$out/bin/trading-desktop"
    install -Dm644 rust/trading-mobile/assets/trading.svg \
      "$out/share/icons/hicolor/scalable/apps/uk.co.glottologist.trading.svg"
  '';

  preFixup = ''
    gappsWrapperArgs+=(--set-default WEBKIT_DISABLE_DMABUF_RENDERER 1)
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "uk.co.glottologist.trading";
      desktopName = "Trading";
      genericName = "Trading Control Centre";
      comment = "Calypso trading and research control centre";
      exec = "trading-desktop";
      icon = "uk.co.glottologist.trading";
      startupWMClass = "trading-desktop";
      categories = [
        "Finance"
        "Network"
      ];
    })
  ];

  meta = {
    description = "Linux desktop client for the Calypso trading and research control centre";
    homepage = "https://github.com/glottologist/trading";
    license = lib.licenses.mit;
    mainProgram = "trading-desktop";
    platforms = lib.platforms.linux;
  };
}
