# Decepticon — autonomous red-team agent launcher and Compose stack assets.
#
# Upstream ships a Go launcher (`clients/launcher`) that orchestrates the
# containerised stack (LiteLLM, PostgreSQL, Neo4j, Skillogy, LangGraph,
# sandbox, and on-demand specialist workloads) from `~/.decepticon`.
#
# Because the Nix store binary is read-only and cannot self-update, upgrades
# happen by bumping `version`, `src.hash`, and `vendorHash` here. On launch,
# the wrapper seeds or refreshes the version-pinned stack files in
# `$DECEPTICON_HOME` without touching `.env` or `workspace/`.
{
  lib,
  buildGoModule,
  fetchFromGitHub,
  bash,
  coreutils,
  gnugrep,
}:
buildGoModule rec {
  pname = "decepticon";
  version = "2.2.2";

  src = fetchFromGitHub {
    owner = "BitterSecurity";
    repo = "Decepticon";
    tag = "v${version}";
    hash = "sha256-xxhg2HnDvWeg8dgu1bfxYDnG0DBoZumBxNQ3fVBA2Xs=";
  };

  modRoot = "clients/launcher";
  subPackages = ["."];
  vendorHash = "sha256-br2DGIZRmMCkJn/Hkz6YcUkBS+/nzeg4e9VWtBJbrVs=";

  env.CGO_ENABLED = 0;

  ldflags = [
    "-s"
    "-w"
    "-X github.com/BitterSecurity/Decepticon/clients/launcher/cmd.version=${version}"
  ];

  # Launcher unit tests probe host container runtimes and network endpoints.
  doCheck = false;

  postInstall = ''
    mkdir -p "$out/libexec" "$out/share/decepticon/config" "$out/share/decepticon/containers/postgres-init"
    mv "$out/bin/launcher" "$out/libexec/decepticon"

    install -Dm644 ../../docker-compose.yml "$out/share/decepticon/docker-compose.yml"
    install -Dm644 ../../.env.example "$out/share/decepticon/.env.example"
    install -Dm644 ../../config/litellm.yaml "$out/share/decepticon/config/litellm.yaml"
    install -Dm644 ../../containers/postgres-init/01-create-web-db.sql \
      "$out/share/decepticon/containers/postgres-init/01-create-web-db.sql"
    install -Dm755 ../../containers/postgres-init/02-bloodhound-db.sh \
      "$out/share/decepticon/containers/postgres-init/02-bloodhound-db.sh"

    cat > "$out/bin/decepticon" <<EOF
    #!${bash}/bin/bash
    set -euo pipefail

    share="$out/share/decepticon"
    home="\''${DECEPTICON_HOME:-\$HOME/.decepticon}"
    pkg_version="${version}"

    if [[ -w "\$home" || ( ! -e "\$home" && -w "\$(${coreutils}/bin/dirname "\$home")" ) ]]; then
      current_version=""
      if [[ -f "\$home/.version" ]]; then
        current_version="\$(${coreutils}/bin/tr -d '[:space:]' < "\$home/.version")"
      fi

      if [[ "\$current_version" != "\$pkg_version" \
         || ! -f "\$home/docker-compose.yml" \
         || ! -f "\$home/config/litellm.yaml" \
         || ! -f "\$home/containers/postgres-init/01-create-web-db.sql" ]]; then
        ${coreutils}/bin/mkdir -p "\$home/config" "\$home/workspace" "\$home/containers/postgres-init"
        ${coreutils}/bin/install -Dm644 "\$share/docker-compose.yml" "\$home/docker-compose.yml"
        ${coreutils}/bin/install -Dm644 "\$share/.env.example" "\$home/.env.example"
        ${coreutils}/bin/install -Dm644 "\$share/config/litellm.yaml" "\$home/config/litellm.yaml"
        ${coreutils}/bin/install -Dm644 "\$share/containers/postgres-init/01-create-web-db.sql" \
          "\$home/containers/postgres-init/01-create-web-db.sql"
        ${coreutils}/bin/install -Dm755 "\$share/containers/postgres-init/02-bloodhound-db.sh" \
          "\$home/containers/postgres-init/02-bloodhound-db.sh"
        printf '%s\n' "\$pkg_version" > "\$home/.version"
      fi
    fi

    if [[ -z "\''${DECEPTICON_CONTAINER_RUNTIME:-}" ]] \
       && command -v podman >/dev/null 2>&1 \
       && ( ! command -v docker >/dev/null 2>&1 || docker --version 2>/dev/null | ${gnugrep}/bin/grep -qi podman ); then
      export DECEPTICON_CONTAINER_RUNTIME=podman
    fi

    exec "$out/libexec/decepticon" "\$@"
    EOF
    chmod +x "$out/bin/decepticon"
  '';

  meta = {
    description = "Autonomous red-team agent launcher and container stack";
    homepage = "https://github.com/BitterSecurity/Decepticon";
    license = lib.licenses.asl20;
    platforms = lib.platforms.linux;
    mainProgram = "decepticon";
  };
}
