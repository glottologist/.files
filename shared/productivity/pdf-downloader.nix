# pdf-downloader — CLI for listing and downloading books from supported sites.
# Source is pinned by the `pdf-downloader` flake input (repo name: pdf-dowloader).
{
  lib,
  rustPlatform,
  makeBinaryWrapper,
  pkg-config,
  rustfmt,
  aws-lc,
  xorg-server,
  src,
}:
rustPlatform.buildRustPackage {
  pname = "pdf-downloader";
  version = "0.1.0";

  inherit src;

  cargoLock.lockFile = "${src}/Cargo.lock";

  nativeBuildInputs = [
    makeBinaryWrapper
    pkg-config
    rustfmt
  ];
  buildInputs = [ aws-lc ];

  # These 6 tests spawn a real Chrome process, unavailable in the Nix sandbox.
  checkFlags = [
    "--skip=sites::oceanofpdf::download::tests::extract_form_uses_the_first_fetching_resource_form"
    "--skip=sites::oceanofpdf::download::tests::wait_predicate_stays_pending_without_a_form"
    "--skip=sites::oceanofpdf::extract::tests::empty_fixture_classifies_as_empty"
    "--skip=sites::oceanofpdf::extract::tests::garbage_page_classifies_as_unrecognized"
    "--skip=sites::oceanofpdf::extract::tests::genre_fixture_yields_two_rows_and_page_two_next"
    "--skip=sites::oceanofpdf::extract::tests::hits_fixture_yields_seven_rows_with_authors_and_genres"
  ];

  # Ensure Xvfb is on PATH when DISPLAY is unset without shadowing the user's
  # Chrome/Chromium binary.
  postInstall = ''
    wrapProgram "$out/bin/pdf-downloader" \
      --suffix PATH : "${lib.makeBinPath [ xorg-server ]}"
  '';

  meta = {
    description = "CLI for listing and downloading books from supported sites";
    homepage = "https://github.com/glottologist/pdf-dowloader";
    mainProgram = "pdf-downloader";
    platforms = lib.platforms.linux;
  };
}
