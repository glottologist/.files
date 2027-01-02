{
  description = "Dotfiles configurations for multiple machines NixOS and Home-Manager configurations";

  nixConfig.extra-experimental-features = "nix-command flakes";

  inputs = {
    nvf.url = "github:notashelf/nvf";
    stylix.url = "github:danth/stylix/release-26.11";
    nixpkgs.url = "github:glottologist/nixpkgs/release-26.11";
    nvim-flake.url = "github:glottologist/nvim-flake";
    neovim-flake.url = "github:glottologist/neovim-flake";
    certora-prover-flake.url = "github:glottologist/certora-prover-flake";
    home-manager = {
      url = "github:glottologist/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    claude-code-nix.url = "github:sadjow/claude-code-nix";
    codex-cli-nix.url = "github:sadjow/codex-cli-nix";
    gemini-cli-nix.url = "github:sadjow/gemini-cli-nix";
    llm-agents-nix.url = "github:numtide/llm-agents.nix";
    # Forge's own nixpkgs (March 2026) still fetches crates from
    # crates.io/api, which returns 403. 26.05 uses static.crates.io.
    forgecode = {
      url = "github:tailcallhq/forgecode/7261cdb5e039218a371ea8dd376b55ac2e22e109";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    nix = {
      url = "github:nixos/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agenix.url = "github:ryantm/agenix";

    # Chimera is a GPD Pocket 3, whose rotated DSI panel, Iris Xe drivers and
    # audio DSP quirk are all handled upstream by nixos-hardware's
    # gpd/pocket-3 module.
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hyprland.url = "github:hyprwm/Hyprland";
    caelestia-shell = {
      url = "github:caelestia-dots/shell";
      # Quickshell needs packages newer than the release-26.05 fork carries.
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    # Raw Lua Hyprland config vendored by shared/wm/caelestia; not a flake.
    caelestia-dots = {
      url = "github:caelestia-dots/caelestia";
      flake = false;
    };
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    ennio = {
      url = "github:glottologist/ennio";
      inputs.rust-overlay.follows = "rust-overlay";
    };
    nix-everywhere = {
      url = "github:glottologist/nix-everywhere";
      inputs.rust-overlay.follows = "rust-overlay";
    };
    ccstatusline.url = "github:glottologist/ccstatusline-flake";
    foundry = {
      url = "github:shazow/foundry.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      # Latest Zen needs ffmpeg_9; 26.05 only has through ffmpeg_8.
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    colibri = {
      url = "github:JustVugg/colibri/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    brickborrow-watch.url = "github:glottologist/brickborrow-watch";
    shopix = {
      url = "github:glottologist/shopix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    folio = {
      url = "github:Quireware/folio";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    wisecrow = {
      url = "github:glottologist/wisecrow";
      flake = false;
    };
    trading = {
      url = "github:glottologist/trading";
      flake = false;
    };
    pdf-downloader = {
      url = "github:glottologist/pdf-dowloader";
      flake = false;
    };
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      stylix,
      caelestia-shell,
      caelestia-dots,
      nvim-flake,
      neovim-flake,
      certora-prover-flake,
      claude-code-nix,
      codex-cli-nix,
      gemini-cli-nix,
      llm-agents-nix,
      forgecode,
      ennio,
      nix-everywhere,
      ccstatusline,
      ...
    }@inputs:
    let
      system = "x86_64-linux";
      pkgs-unstable = import inputs.nixpkgs-unstable {
        inherit system;
        config = {
          allowUnfree = true;
          android_sdk.accept_license = true;
          permittedInsecurePackages = [
            "electron-12.2.3"
            "electron-13.6.9"
            "libgit2-0.27.10"
            "libsoup-2.74.3"
            "python3.13-youtube-dl-2021.12.17"
            "qtwebengine-5.15.19"
            "googleearth-pro-7.3.7.1155"
            "python3.12-vllm-0.11.2"
            "python3.12-pypdf2-3.0.1"
            "pnpm-10.29.2"
            "ventoy-1.1.12"
          ];
        };
      };
      pkgs = import nixpkgs {
        inherit system;
        config = {
          allowUnfree = true;
          android_sdk.accept_license = true;
          permittedInsecurePackages = [
            "electron-12.2.3"
            "electron-13.6.9"
            "libgit2-0.27.10"
            "libsoup-2.74.3"
            "python3.13-youtube-dl-2021.12.17"
            "qtwebengine-5.15.19"
            "googleearth-pro-7.3.7.1155"
            "python3.12-vllm-0.11.2"
            "python3.12-pypdf2-3.0.1"
            "pnpm-10.29.2"
            "ventoy-1.1.18"
            "tmate-unstable-2022-08-07"
            "electron-39.8.10"
            "keybase-gui-6.6.3"
            "dsniff-2.4b1"
          ];
        };
        overlays = [
          (final: prev: {
            inherit (pkgs-unstable)
              # release-26.05 throws on `brave` (2026-11-03): no committer
              # left to land security updates. Unstable still builds it.
              brave
              # release-26.11 pins 3.14.30819 whose upstream tarball 404s.
              devin-desktop
              meshcore-cli
              ollama
              ollama-cuda
              ollama-vulkan
              pi-coding-agent
              ;
            # Unstable opts out of telemetry by default (T3CODE_TELEMETRY_ENABLED=false);
            # disable the bundled codex wrapper so --prefix PATH does not shadow
            # Home Manager's codex-cli-nix binary.
            t3code = pkgs-unstable.t3code.override { enableCodex = false; };
            # Upstream prebuilt ROCm release; nixos-unstable is still on 0.40.19
            # while qwen4:35b-a3b requires >= 0.40.21.
            ollama-rocm = final.callPackage ./shared/ai/ollama-rocm.nix { };
            colibri = inputs.colibri.packages.${system}.default;
            brickborrow-watch = inputs.brickborrow-watch.packages.${system}.default;
            shopix = inputs.shopix.packages.${system}.default;
            folio = inputs.folio.packages.${system}.default;
            wisecrow-desktop = pkgs-unstable.callPackage ./shared/productivity/wisecrow-desktop.nix {
              src = inputs.wisecrow;
            };
            trading-desktop = pkgs-unstable.callPackage ./shared/productivity/trading-desktop.nix {
              src = inputs.trading;
            };
            rex = inputs.rex.packages.${system}.rex;
            codexbar = final.callPackage ./shared/wm/waybar/codexbar-cli.nix { };
            # NymVPN is not in nixpkgs; pkgs.nym is the mixnet tooling, which
            # is a different thing. See shared/network/nym-vpn-core.nix.
            nym-vpn-core = final.callPackage ./shared/network/nym-vpn-core.nix { };
            decepticon = final.callPackage ./shared/security/decepticon.nix { };
            pdf-downloader = final.callPackage ./shared/productivity/pdf-downloader.nix {
              src = inputs.pdf-downloader;
            };
            omnixy-desktop = final.callPackage ./shared/wm/omnixy/package.nix { };
            gtk-meshtastic-client = final.callPackage ./shared/communication/gtk-meshtastic-client.nix { };
            # Sandbox: tests/test_robotstxt.py hits OSError on http://e/somefile.html.
            # pkgs.dosage.doCheck can read false while pytestCheckHook still runs.
            dosage = prev.dosage.overridePythonAttrs (_: {
              doCheck = false;
            });
            # GParted escalates through pkexec, which keeps only DISPLAY, so
            # root always lands on XWayland, where Hyprland shows its menus as
            # empty slivers. The non-root half of the launcher passes the
            # session's Wayland socket name as the first argument; the root
            # half turns it into an absolute path under the caller's runtime
            # directory and selects GDK's Wayland backend. The stock polkit
            # action still matches, since pkexec runs the same script path.
            gparted = prev.gparted.overrideAttrs (old: {
              postPatch =
                (old.postPatch or "")
                + ''
                  substituteInPlace gparted.in \
                    --replace-fail 'BASE_CMD="@libexecdir@/gpartedbin $*"' ${prev.lib.escapeShellArg ''
                      if test "x`id -u`" = "x0" && test -n "$PKEXEC_UID"; then
                      	case "$1" in
                      	--wayland-display=*)
                      		WAYLAND_DISPLAY="''${1#--wayland-display=}"
                      		shift
                      		case "$WAYLAND_DISPLAY" in
                      		/*) ;;
                      		*) WAYLAND_DISPLAY="/run/user/$PKEXEC_UID/$WAYLAND_DISPLAY" ;;
                      		esac
                      		GDK_BACKEND=wayland
                      		export WAYLAND_DISPLAY GDK_BACKEND
                      		;;
                      	esac
                      fi
                      BASE_CMD="@libexecdir@/gpartedbin $*"''} \
                    --replace-fail "@gksuprog@ '@bindir@/gparted' \"\$@\"" ${prev.lib.escapeShellArg ''
                      if test -n "$WAYLAND_DISPLAY"; then
                      		@gksuprog@ '@bindir@/gparted' "--wayland-display=$WAYLAND_DISPLAY" "$@"
                      	else
                      		@gksuprog@ '@bindir@/gparted' "$@"
                      	fi''}
                '';
            });
            # Sandbox: test_invalid_command argparse quotes choice names on 3.13.
            commitizen = prev.commitizen.overridePythonAttrs (_: {
              doCheck = false;
            });
          })
          (_: _: {
            zen-browser = inputs.zen-browser.packages.${system}.default;
          })
          # Kali "large" tools that nixpkgs does not carry, packaged in-repo.
          (import ./shared/pentesting/packages/overlay.nix)
          (_: prev: {
            pythonPackagesExtensions = (prev.pythonPackagesExtensions or [ ]) ++ [
              (_: pyprev: {
                jupyter-server = pyprev.jupyter-server.overridePythonAttrs (_: {
                  doCheck = false;
                });
                commitizen = pyprev.commitizen.overridePythonAttrs (_: {
                  doCheck = false;
                });
                # 26.11 NumPy 2.5/Qt regression in test_arrayToQPath (8/1071 tests fail).
                pyqtgraph = pyprev.pyqtgraph.overridePythonAttrs (_: {
                  doCheck = false;
                });
                # wapiti-arsenic only imports packaging.version; its <26 cap
                # is conservative and rejects the compatible pinned 26.1.
                "wapiti-arsenic" = pyprev."wapiti-arsenic".overridePythonAttrs (old: {
                  pythonRelaxDeps = (old.pythonRelaxDeps or [ ]) ++ [ "packaging" ];
                });
                # vLLM dep: upstream pins starlette<1.0.0 but 26.05 ships 1.1.0.
                # The cap is a conservative upper bound — relax it so the
                # runtime-deps check passes.
                prometheus-fastapi-instrumentator =
                  pyprev.prometheus-fastapi-instrumentator.overridePythonAttrs
                    (old: {
                      pythonRelaxDeps = (old.pythonRelaxDeps or [ ]) ++ [ "starlette" ];
                    });
              })
            ];
          })
        ];
      };
      nixosSystem = inputs.nixpkgs.lib.nixosSystem;
      homeManagerConfig = inputs.home-manager.lib.homeManagerConfiguration;
    in
    {
      homeConfigurations = {
        "glottologist" = homeManagerConfig {
          inherit pkgs;
          extraSpecialArgs = {
            username = "glottologist";
          };
          modules = [
            {
              _module.args = {
                inherit
                  certora-prover-flake
                  nvim-flake
                  neovim-flake
                  claude-code-nix
                  codex-cli-nix
                  gemini-cli-nix
                  llm-agents-nix
                  forgecode
                  ennio
                  nix-everywhere
                  ccstatusline
                  caelestia-dots
                  caelestia-shell
                  ;
                installForge = true;
                installEnnio = true;
                installLmstudio = true;
              };
            }
            stylix.homeModules.stylix
            caelestia-shell.homeManagerModules.default
            inputs.rex.homeManagerModules.default
            ./homes/glottologist
          ];
        };
        "jason" = homeManagerConfig {
          inherit pkgs;
          extraSpecialArgs = {
            username = "jason";
          };
          modules = [
            {
              _module.args = {
                inherit
                  certora-prover-flake
                  nvim-flake
                  neovim-flake
                  claude-code-nix
                  codex-cli-nix
                  gemini-cli-nix
                  llm-agents-nix
                  forgecode
                  ennio
                  nix-everywhere
                  ccstatusline
                  caelestia-dots
                  caelestia-shell
                  ;
                installForge = true;
                installEnnio = true;
                installLmstudio = true;
              };
            }
            stylix.homeModules.stylix
            caelestia-shell.homeManagerModules.default
            ./homes/jason
          ];
        };

        # Chimera's profile. Stylix is needed because shared/wm/stylix.nix is
        # imported; Caelestia is not, because only the classic and Omnixy
        # Hyprland profiles are taken.
        "jrt" = homeManagerConfig {
          inherit pkgs;
          extraSpecialArgs = {
            username = "jrt";
          };
          modules = [
            {
              _module.args = {
                inherit
                  certora-prover-flake
                  nvim-flake
                  neovim-flake
                  claude-code-nix
                  codex-cli-nix
                  gemini-cli-nix
                  llm-agents-nix
                  forgecode
                  ennio
                  nix-everywhere
                  ccstatusline
                  caelestia-dots
                  caelestia-shell
                  ;
                installForge = true;
                installEnnio = true;
                installLmstudio = true;
              };
            }
            stylix.homeModules.stylix
            ./homes/jrt
          ];
        };

        # Reduced profile for the Hetzner agent hosts. No Stylix or Caelestia:
        # only shared/wm consumes them, and it is not imported here.
        "jason-cloud" = homeManagerConfig {
          inherit pkgs;
          extraSpecialArgs = {
            username = "jason";
          };
          modules = [
            {
              _module.args = {
                inherit
                  certora-prover-flake
                  nvim-flake
                  neovim-flake
                  claude-code-nix
                  codex-cli-nix
                  gemini-cli-nix
                  llm-agents-nix
                  forgecode
                  ennio
                  nix-everywhere
                  ccstatusline
                  caelestia-dots
                  caelestia-shell
                  ;
                installForge = true;
                installEnnio = false;
                installLmstudio = false;
              };
            }
            ./homes/jason-cloud
          ];
        };
      };

      nixosConfigurations = {
        "bebop" = nixosSystem {
          inherit pkgs;
          inherit system;
          specialArgs = {
            username = "glottologist";
          };
          modules = [
            stylix.nixosModules.stylix
            inputs.shopix.nixosModules.default
            ./hosts/bebop/configuration.nix
          ];
        };

        # GPD Pocket 3. The hardware module is upstream's. Disko is absent
        # because the machine was switched in place over a stock install and
        # keeps that installer's plaintext layout; hosts/chimera/filesystem.nix
        # declares it, and hosts/chimera/disko.nix remains as the encrypted
        # layout a future bare-metal reinstall would take.
        "chimera" = nixosSystem {
          inherit pkgs;
          inherit system;
          specialArgs = {
            username = "jrt";
          };
          modules = [
            inputs.nixos-hardware.nixosModules.gpd-pocket-3
            stylix.nixosModules.stylix
            ./hosts/chimera/configuration.nix
          ];
        };

        # Hetzner Cloud agent desktops. No Stylix: they import none of the
        # shared/wm modules that consume it.
        "reliant" = nixosSystem {
          inherit pkgs;
          inherit system;
          specialArgs = {
            username = "jason";
            inherit (inputs) ennio;
            inherit
              claude-code-nix
              codex-cli-nix
              llm-agents-nix
              forgecode
              ;
          };
          modules = [
            inputs.disko.nixosModules.disko
            ./hosts/reliant/configuration.nix
          ];
        };

        "defiant" = nixosSystem {
          inherit pkgs;
          inherit system;
          specialArgs = {
            username = "jason";
            inherit (inputs) ennio;
            inherit
              claude-code-nix
              codex-cli-nix
              llm-agents-nix
              forgecode
              ;
          };
          modules = [
            inputs.disko.nixosModules.disko
            ./hosts/defiant/configuration.nix
          ];
        };
      };
    };
}
