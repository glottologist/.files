# Ollama ROCm from upstream's prebuilt Linux release tarballs.
#
# Upstream splits x86_64 Linux ROCm across two archives: the base tarball
# carries `bin/ollama`, CPU/Vulkan ggml backends, and llama.cpp runners, while
# the `-rocm` tarball overlays `lib/ollama/rocm_v7_2/` with self-contained
# ROCm 7.2 libraries and Tensile kernels (including gfx1150/gfx1151).
#
# Bumping `version` means updating both SRI hashes from upstream's
# `sha256sum.txt` release asset.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeBinaryWrapper,
  addDriverRunpath,
  zstd,
  vulkan-loader,
  libdrm,
  elfutils,
  numactl,
  zlib,
}:
let
  version = "0.40.22";

  baseSrc = fetchurl {
    url = "https://github.com/ollama/ollama/releases/download/v${version}/ollama-linux-amd64.tar.zst";
    hash = "sha256-YUX/Q/9SOK1f9N3sJx9Fq4fm8Gjda+jCiLlUF+eMS8I=";
  };

  rocmSrc = fetchurl {
    url = "https://github.com/ollama/ollama/releases/download/v${version}/ollama-linux-amd64-rocm.tar.zst";
    hash = "sha256-TQViaYj0y2LQ5QdvZ8h2D0rG53/82lOMrha88SGaYF8=";
  };
in
stdenv.mkDerivation {
  pname = "ollama-rocm";
  inherit version;

  dontUnpack = true;
  dontBuild = true;
  # Stripping prebuilt ROCm libraries can corrupt embedded GPU fatbin sections.
  dontStrip = true;

  nativeBuildInputs = [
    autoPatchelfHook
    makeBinaryWrapper
    zstd
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    vulkan-loader
    libdrm
    elfutils
    numactl
    zlib
  ];

  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    tar --zstd -xf ${baseSrc} --exclude='lib/ollama/cuda_*' -C "$out"
    tar --zstd -xf ${rocmSrc} -C "$out"
    runHook postInstall
  '';

  postFixup = ''
    wrapProgram "$out/bin/ollama" \
      --suffix LD_LIBRARY_PATH : "${addDriverRunpath.driverLink}/lib"
  '';

  meta = {
    description = "Get up and running with large language models locally (upstream ROCm binary release)";
    homepage = "https://github.com/ollama/ollama";
    changelog = "https://github.com/ollama/ollama/releases/tag/v${version}";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "ollama";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
