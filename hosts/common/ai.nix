{
  config,
  lib,
  pkgs,
  ...
}:
let
  openWebui = config.services.open-webui;
  openNotebookEnvFile = "/home/glottologist/development/glottologist/.files/secrets/open-notebook.env";
  ollamaEmbeddingModels = [ "nomic-embed-text" ];
  ollamaCloudModels = builtins.filter (lib.hasSuffix ":cloud") config.services.ollama.loadModels;
  ollamaLocalModels = builtins.filter (
    model: !lib.hasSuffix ":cloud" model && !builtins.elem model ollamaEmbeddingModels
  ) config.services.ollama.loadModels;
in
{
  services.ollama = {
    enable = true;
    package = pkgs.ollama-rocm;
    host = "127.0.0.1";
    port = 11434;
    # qwen3.8:27b is local weights: 16.8 GB of model plus a 931 MB vision
    # projector. The :cloud tags are Ollama Cloud manifests only (no local
    # weights); pull registers the tag. kimi-k3.1-pro is 2.8T parameters,
    # glm-5.3 is 753B, deepseek-v4.1-flash is 763B, hy4 is 774B. Only bebop
    # imports this file.
    #
    # qwen4:35b-a3b includes a vision projector. The 33 GB OrcaRouter
    # variant is text-only.
    loadModels = [
      "qwen3.8:27b"
      "qwen4:35b-a3b"
      "orcarouter/Qwen4-35B-A3B-abliterated:latest"
      "nomic-embed-text"
      "kimi-k3.1-pro:cloud"
      "glm-5.3:cloud"
      "deepseek-v4.1-flash:cloud"
      "hy4:cloud"
    ];
  };
  # Ollama serves 4096 tokens unless told otherwise, which is too small to be
  # useful for qwen3.8:27b. 65536 costs roughly 4 GiB of KV cache: the hybrid
  # architecture puts a full attention layer every fourth block, so only 16 of
  # the 65 blocks hold a cache, at 4 KV heads and 256-wide keys and values.
  # Against 16.8 GB of weights that is ~21 GB of the 93 GiB shared with the APU.
  # qwen4:35b-a3b has the same one-in-four layout but only 11 of its 41 blocks
  # hold a cache, at 2 KV heads, so 65536 costs it at most ~1.4 GiB in f16:
  # ~38 GB with its 37 GB of weights.
  systemd.services.ollama.serviceConfig = {
    Environment = [
      "OLLAMA_HOST=0.0.0.0:11434"
      "OLLAMA_CONTEXT_LENGTH=65536"
      # Bebop's Radeon 890M (gfx1150) shares the 93 GiB unified RAM; Ollama
      # skips integrated GPUs unless explicitly enabled.
      "OLLAMA_IGPU_ENABLE=1"
    ];
  };

  # MiniMax M2.7 (230B-A10B MoE) as an OpenAI-compatible endpoint for pi.
  # Ollama's only tag for this model is :cloud, a passthrough to Ollama Cloud
  # rather than local weights, so the GGUF comes from Hugging Face instead.
  #
  # UD-Q2_K_XL is 70.1 GiB across three shards against 93 GiB of RAM, which is
  # what caps the context at 32768 rather than the model's native 196608.
  # nixpkgs builds llama-cpp with the CPU and BLAS backends only, so there is no
  # -ngl to set; the 10B active parameters are what keep this tractable.
  systemd.services.llama-server = {
    description = "llama.cpp OpenAI-compatible server (MiniMax M2.7, CPU)";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      DynamicUser = true;
      StateDirectory = "llama-server";
      Environment = [ "LLAMA_CACHE=/var/lib/llama-server" ];
      ExecStart = lib.concatStringsSep " " [
        "${pkgs.llama-cpp}/bin/llama-server"
        "-hf unsloth/MiniMax-M2.7-GGUF:UD-Q2_K_XL"
        "--alias minimax-m2.7"
        "--host 127.0.0.1"
        "--port 8080"
        "-c 32768"
        # One slot rather than the auto-chosen four: this is a single-user
        # endpoint, and each slot holds its own 32768-token KV cache.
        "-np 1"
        # Release the compute buffers after five idle minutes; the next request
        # wakes the server rather than paying the 70 GiB load again.
        "--sleep-idle-seconds 300"
        "--jinja"
        "--reasoning-format deepseek"
      ];
      # First activation downloads 70 GiB before the socket opens.
      TimeoutStartSec = "infinity";
      Restart = "on-failure";
      RestartSec = 10;
    };
  };

  # Colibrì serves GLM-5.2 (744B MoE) as an OpenAI-compatible endpoint by
  # streaming experts from disk, needing ~25 GiB of RAM. The weights are a
  # one-time offline conversion, not a download the unit can do itself:
  #   mkdir -p /var/lib/colibri && coli convert --model /var/lib/colibri/glm52_i4
  # Until that directory exists the ConditionPathExists leaves the unit
  # skipped rather than crash-looping on a missing model.
  systemd.services.colibri = {
    description = "Colibri OpenAI-compatible server (GLM-5.2)";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];
    unitConfig.ConditionPathExists = "/var/lib/colibri/glm52_i4";
    serviceConfig = {
      DynamicUser = true;
      StateDirectory = "colibri";
      ExecStart = lib.concatStringsSep " " [
        "${pkgs.colibri}/bin/coli"
        "serve"
        "--model /var/lib/colibri/glm52_i4"
        "--host 127.0.0.1"
        "--port 8000"
      ];
      # First start mmaps and verifies the expert shards before the socket
      # opens.
      TimeoutStartSec = "infinity";
      Restart = "on-failure";
      RestartSec = 10;
    };
  };

  services.open-webui = {
    enable = true;
    port = 8888;
    host = "127.0.0.1";
    environment = {
      ANONYMIZED_TELEMETRY = "False";
      DO_NOT_TRACK = "True";
      SCARF_NO_ANALYTICS = "True";
      HOME = openWebui.stateDir;
      # Nix owns provider settings, including after an existing database is reused.
      ENABLE_PERSISTENT_CONFIG = "False";
      DEFAULT_MODELS = "qwen3.8:27b";
      OLLAMA_BASE_URL = "http://127.0.0.1:11434";
      OLLAMA_API_CONFIGS = builtins.toJSON {
        "0".model_ids = ollamaLocalModels;
      };
      # As in Pi, cloud requests bypass the unauthenticated local daemon.
      OPENAI_API_BASE_URLS = "https://ollama.com/v1";
      OPENAI_API_CONFIGS = builtins.toJSON {
        "0".model_ids = map (lib.removeSuffix ":cloud") ollamaCloudModels;
      };
    };
  };
  systemd.services.open-webui = {
    after = [ "ollama.service" ];
    wants = [ "ollama.service" ];
    serviceConfig = {
      LoadCredential = [
        "ollama-api-key:/home/glottologist/development/glottologist/.files/secrets/ollama-api-key.txt"
      ];
      ExecStart = lib.mkForce (
        pkgs.writeShellScript "open-webui-start" ''
          set -eu
          OPENAI_API_KEYS="$(${pkgs.coreutils}/bin/cat "$CREDENTIALS_DIRECTORY/ollama-api-key")"
          if [ -z "$OPENAI_API_KEYS" ]; then
            echo "Ollama Cloud API key is empty" >&2
            exit 1
          fi
          export OPENAI_API_KEYS
          exec ${lib.getExe openWebui.package} serve \
            --host ${lib.escapeShellArg openWebui.host} \
            --port ${toString openWebui.port}
        ''
      );
    };
  };

  networking.firewall.interfaces."podman+".allowedTCPPorts = [ 11434 ];

  systemd.tmpfiles.rules = [
    "d /var/lib/open-notebook 0750 root root -"
    "d /var/lib/open-notebook/data 0750 root root -"
    "d /var/lib/open-notebook/surreal 0750 root root -"
  ];

  virtualisation.oci-containers.containers = {
    open-notebook-surrealdb = {
      image = "docker.io/surrealdb/surrealdb:v2";
      # Required for root-owned bind mounts on Linux (matches upstream compose).
      user = "root";
      cmd = [
        "start"
        "--log"
        "info"
        "rocksdb:/mydata/mydatabase.db"
      ];
      environment = {
        SURREAL_EXPERIMENTAL_GRAPHQL = "true";
      };
      environmentFiles = [ openNotebookEnvFile ];
      volumes = [ "/var/lib/open-notebook/surreal:/mydata" ];
    };

    open-notebook = {
      image = "docker.io/lfnovo/open_notebook:v1-latest";
      dependsOn = [ "open-notebook-surrealdb" ];
      ports = [
        "127.0.0.1:8502:8502"
        "127.0.0.1:5055:5055"
      ];
      environment = {
        SURREAL_URL = "ws://open-notebook-surrealdb:8000/rpc";
        SURREAL_NAMESPACE = "open_notebook";
        SURREAL_DATABASE = "open_notebook";
        # Sequential worker prevents concurrent LLM/embedding calls from thrashing the iGPU.
        OPEN_NOTEBOOK_WORKER_MAX_TASKS = "1";
        OPEN_NOTEBOOK_MAX_UPLOAD_SIZE_MB = "500";
        TZ = config.time.timeZone;
      };
      environmentFiles = [ openNotebookEnvFile ];
      volumes = [ "/var/lib/open-notebook/data:/app/data" ];
      extraOptions = [ "--add-host=host.docker.internal:host-gateway" ];
    };
  };

  systemd.services.podman-open-notebook = {
    after = [ "ollama.service" ];
    wants = [ "ollama.service" ];
  };

  # CPU build from nixpkgs (VLLM_TARGET_DEVICE=cpu); ROCm on Strix Point is
  # not yet supported and would need a torch-rocm overlay + gfx115x targets.
  #
  # Disabled 2026-06-25: nixpkgs 26.05 pairs vllm 0.16.0 with torch 2.11.0,
  # whose CPU kernels no longer expose at::cpu::L2_cache_size, so the build
  # fails upstream. Re-enable once nixpkgs resynchronises vllm and torch.
  #
  # systemd.services.vllm = {
  #   description = "vLLM OpenAI-compatible server (CPU)";
  #   after = ["network-online.target"];
  #   wants = ["network-online.target"];
  #   wantedBy = ["multi-user.target"];
  #   serviceConfig = {
  #     DynamicUser = true;
  #     StateDirectory = "vllm";
  #     Environment = "HF_HOME=/var/lib/vllm";
  #     ExecStart = "${pkgs.vllm}/bin/vllm serve Qwen/Qwen2.5-0.5B-Instruct --host 127.0.0.1 --port 8000 --served-model-name qwen2.5-0.5b --enforce-eager";
  #     Restart = "on-failure";
  #     RestartSec = 10;
  #   };
  # };
}
