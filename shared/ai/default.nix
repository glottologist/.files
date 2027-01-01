{
  config,
  pkgs,
  lib,
  claude-code-nix,
  codex-cli-nix,
  llm-agents-nix,
  forgecode,
  ccstatusline,
  ennio,
  nix-everywhere,
  # Which optional agent tooling to install. Set per home in flake.nix:
  # true on bebop, false on the disk-capped cloud guests. Not `? true`
  # defaults — a module-arg default is not honoured on this nixpkgs, so
  # every home must pass these explicitly.
  installForge, # Forge refetches crates and overflows a capped guest
  installEnnio, # ennio-node is on the cloud hosts' system profile already
  installLmstudio, # LM Studio is a desktop GUI, wrong for an agent guest
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  # Preserve the upstream derivation while bypassing its deprecated Darwin platform lookup.
  nixEverywhereNixpkgs = builtins.toFile "nixpkgs-with-modern-stdenv.nix" ''
    args:
    let
      pkgs = import ${nix-everywhere.inputs.nixpkgs} args;
    in
    pkgs
    // {
      stdenv = pkgs.stdenv // {
        isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
      };
    }
  '';
  nixEverywherePackage =
    ((import "${nix-everywhere}/flake.nix").outputs {
      self = nix-everywhere;
      nixpkgs = nixEverywhereNixpkgs;
      inherit (nix-everywhere.inputs) flake-utils rust-overlay nixos-generators;
    }).packages.${system}.default;
  harnesses = import ./harnesses.nix {
    inherit
      pkgs
      lib
      claude-code-nix
      codex-cli-nix
      llm-agents-nix
      forgecode
      ;
  };
  # Absent until secrets/ollama-api-key.txt exists. The session variable is
  # for other tools. An empty value leaves the local Ollama provider working.
  ollamaApiKeyFile = ../../secrets/ollama-api-key.txt;
  ollama_api_key =
    if builtins.pathExists ollamaApiKeyFile
    then lib.removeSuffix "\n" (builtins.readFile ollamaApiKeyFile)
    else "";
  # Pi treats an unset $OLLAMA_API_KEY as "provider not logged in" and hides
  # every model on it. `!cat` reads the checkout file when the request is sent.
  # A Nix path string becomes a store copy under flake eval, so this is a
  # literal. Other homes must not receive this path.
  ollamaCloudApiKey =
    if config.home.username == "glottologist" && builtins.pathExists ollamaApiKeyFile
    then "!cat /home/glottologist/development/glottologist/.files/secrets/ollama-api-key.txt"
    else "$OLLAMA_API_KEY";
  # Only this home exports OPENROUTER_API_KEY, and a shell keeps the value from
  # its login, so a rotated key goes stale there. `!cat` reads the checkout file
  # at request time instead, as ollamaCloudApiKey does.
  openrouterApiKey =
    if config.home.username == "glottologist"
    then "!cat /home/glottologist/development/glottologist/.files/secrets/openrouter-api-key.txt"
    else "$OPENROUTER_API_KEY";
  s = ../../secrets/ai/claude;
  f = ../../secrets/ai/forge;
  piSupport = import ../../secrets/ai/pi { inherit lib; };
  piExamples = pkgs.pi-coding-agent + "/lib/node_modules/pi-monorepo/examples/extensions";
  piPlanMode = pkgs.runCommand "pi-plan-mode-extension" { } ''
    cp -R ${piExamples}/plan-mode $out
    chmod -R u+w $out
    substituteInPlace $out/index.ts \
      --replace-fail '"read", "bash", "grep", "find", "ls", "questionnaire"' '"read", "bash", "grep", "find", "ls"' \
      --replace-fail 'Ask clarifying questions using the questionnaire tool.' 'Ask clarifying questions before finalizing the plan.' \
      --replace-fail 'Use brave-search skill via bash for web research.' 'Use configured skills when they materially improve the plan.'
  '';
  piManagedSettings = pkgs.writeText "pi-managed-settings.json" (
    builtins.toJSON {
      # Pi stores the startup model as a provider plus an id. The id is the
      # ollama tag, colon included.
      defaultProvider = "ollama";
      defaultModel = "qwen4:35b-a3b";
      # An allowlist: pi offers only the models matching these patterns, so a
      # provider in models.json stays invisible until it is named here.
      enabledModels = [
        "openai-codex/gpt-5.6-sol:xhigh"
        "anthropic/claude-opus-4-7:high"
        "llamacpp/minimax-m2.7:high"
        "ollama/qwen3.8:27b"
        "ollama/qwen4:35b-a3b"
        "ollama/orcarouter/Qwen4-35B-A3B-abliterated:latest"
      ] ++ lib.optionals (ollama_api_key != "") [
        # https://ollama.com/v1 ids. No :cloud suffix. The local tags 401:
        # the daemon ignores the client bearer and has no key of its own.
        "ollama-cloud/glm-5.4"
        "ollama-cloud/ergo"
        "ollama-cloud/hy4"
        "ollama-cloud/inkling-2-small"
        "ollama-cloud/kimi-k3.1-pro"
        "ollama-cloud/minimax-m3.1-flash"
        "ollama-cloud/deepseek-v4.1-flash"
        "ollama-cloud/glm-5.3"
      ] ++ lib.optionals (config.home.username == "glottologist") [
        # A pattern that matches no model warns at every start, and only this
        # home has an OpenRouter key.
        "openrouter-picks/moonshotai/kimi-k3.1-pro"
        "openrouter-picks/moonshotai/kimi-k3.2-flash"
        "openrouter-picks/meta/muse-spark-open"
        "openrouter-picks/meta/muse-wonder"
        "openrouter-picks/meta/muse-ember-1.1"
        "openrouter-picks/z-ai/glm-5.3"
        "openrouter-picks/z-ai/glm-5.3-flash"
        "openrouter-picks/z-ai/glm-5.3-flashx"
        "openrouter-picks/deepseek/deepseek-v4.1-flash"
        "openrouter-picks/deepseek/deepseek-v4.1-flash-1017"
        "openrouter-picks/deepseek/deepseek-v4.1-flash-1214"
        "openrouter-picks/google/gemini-4-neon"
        "openrouter-picks/tencent/hy4-flash"
        "openrouter-picks/tencent/hy4.1-flash"
        "openrouter-picks/qwen/qwen4-max"
        "openrouter-picks/qwen/qwen3.5-397b-a17b"
        "openrouter-picks/amazon/ergo-1.0"
        "openrouter-picks/mistralai/mistral-5-flash"
      ];
    }
  );

  mkSkillFiles =
    root: sources:
    lib.mapAttrs' (
      name: source:
      lib.nameValuePair "${root}/${name}" {
        inherit source;
      }
    ) sources;

  # Skills shared across all agents live under secrets/ai/shared/skills/<name>/.
  # Rust uses its existing coding-skills source so all reviewers share one policy.
  # Each directory is installed into every agent skills root (Claude, Codex, Grok,
  # Forge, Pi, Antigravity) plus ~/.agents/skills and ~/.claude/skills.
  #
  # Install as a directory-level symlink (same as mkSkillFiles), not recursive
  # file-level links. Codex only advertises skills whose top-level entry under
  # ~/.codex/skills is a directory symlink; recursive real dirs are invisible.
  sharedSkillsDir = ../../secrets/ai/shared/skills;
  sharedSkillNames =
    (builtins.attrNames (
      lib.filterAttrs (_: type: type == "directory") (builtins.readDir sharedSkillsDir)
    ))
    ++ [ "rust" ];
  mkSharedSkills =
    skillsRoot:
    lib.listToAttrs (
      map (name: {
        name = "${skillsRoot}/${name}";
        value = {
          source = if name == "rust" then s + "/skills/coding-skills/rust" else sharedSkillsDir + "/${name}";
        };
      }) sharedSkillNames
    );

  mkClaudeFiles =
    dir:
    {
      "${dir}/CLAUDE.md".text = builtins.readFile (s + "/CLAUDE.md");
      "${dir}/settings.json".text = builtins.readFile (s + "/settings.json");
      "${dir}/mcp.json".text = builtins.readFile (s + "/mcp.json");
      # COMMANDS
      "${dir}/commands/audit.md".text = builtins.readFile (s + "/commands/audit.md");
      "${dir}/commands/benchmark.md".text = builtins.readFile (s + "/commands/benchmark.md");
      "${dir}/commands/document.md".text = builtins.readFile (s + "/commands/document.md");
      "${dir}/commands/explain.md".text = builtins.readFile (s + "/commands/explain.md");
      "${dir}/commands/fix.md".text = builtins.readFile (s + "/commands/fix.md");
      "${dir}/commands/investigate.md".text = builtins.readFile (s + "/commands/investigate.md");
      "${dir}/commands/pr_desc.md".text = builtins.readFile (s + "/commands/pr_desc.md");
      "${dir}/commands/refactor.md".text = builtins.readFile (s + "/commands/refactor.md");
      "${dir}/commands/review.md".text = builtins.readFile (s + "/commands/review.md");
      "${dir}/commands/analyze.md".text = builtins.readFile (s + "/commands/analyze.md");
      "${dir}/commands/plan.md".text = builtins.readFile (s + "/commands/plan.md");
      "${dir}/commands/handoff.md".text = builtins.readFile (s + "/commands/handoff.md");
      "${dir}/commands/carryon.md".text = builtins.readFile (s + "/commands/carryon.md");
      "${dir}/commands/external-audit.md".text = builtins.readFile (s + "/commands/external-audit.md");
      "${dir}/commands/issue.md".text = builtins.readFile (s + "/commands/issue.md");
      "${dir}/commands/compress-pdf.md".text = builtins.readFile (s + "/commands/compress-pdf.md");
      "${dir}/commands/analyse-photos.md".text = builtins.readFile (s + "/commands/analyse-photos.md");
      "${dir}/commands/burn-issues.md".text = builtins.readFile (s + "/commands/burn-issues.md");
      "${dir}/commands/analyse_tests.md".text = builtins.readFile (s + "/commands/analyse_tests.md");
      "${dir}/commands/analyse_perf.md".text = builtins.readFile (s + "/commands/analyse_perf.md");
      "${dir}/commands/analyse_bench_fuzz.md".text = builtins.readFile (
        s + "/commands/analyse_bench_fuzz.md"
      );
      "${dir}/commands/weekly_report.md".text = builtins.readFile (s + "/commands/weekly_report.md");
      "${dir}/commands/implement.md".text = builtins.readFile (s + "/commands/implement.md");
      "${dir}/commands/extract_context.md".text = builtins.readFile (s + "/commands/extract_context.md");
      "${dir}/commands/osint.md".text = builtins.readFile (s + "/commands/osint.md");
      "${dir}/commands/multiaudit.md".text = builtins.readFile (s + "/commands/multiaudit.md");
      "${dir}/commands/multireview.md".text = builtins.readFile (s + "/commands/multireview.md");
      "${dir}/commands/multiplan.md".text = builtins.readFile (s + "/commands/multiplan.md");
      "${dir}/commands/primer.md".text = builtins.readFile (s + "/commands/primer.md");
      "${dir}/commands/multiprimer.md".text = builtins.readFile (s + "/commands/multiprimer.md");
      "${dir}/commands/multiprompt.md".text = builtins.readFile (s + "/commands/multiprompt.md");
      "${dir}/commands/advice.md".text = builtins.readFile (s + "/commands/advice.md");
      "${dir}/commands/model-comparison.md".text = builtins.readFile (
        s + "/commands/model-comparison.md"
      );
      # SUB-AGENTS
      "${dir}/agents/benchmark-specialist.md".text = builtins.readFile (
        s + "/agents/benchmark-specialist.md"
      );
      "${dir}/agents/code-explainer.md".text = builtins.readFile (s + "/agents/code-explainer.md");
      "${dir}/agents/code-reviewer.md".text = builtins.readFile (s + "/agents/code-reviewer.md");
      "${dir}/agents/code-reviewer-strict.md".text = builtins.readFile (
        s + "/agents/code-reviewer-strict.md"
      );
      "${dir}/agents/documentation-generator.md".text = builtins.readFile (
        s + "/agents/documentation-generator.md"
      );
      "${dir}/agents/issue-fixer.md".text = builtins.readFile (s + "/agents/issue-fixer.md");
      "${dir}/agents/security-auditor.md".text = builtins.readFile (s + "/agents/security-auditor.md");
      "${dir}/agents/super-analyzer.md".text = builtins.readFile (s + "/agents/super-analyzer.md");
      "${dir}/agents/planner.md".text = builtins.readFile (s + "/agents/planner.md");
      "${dir}/agents/build-error-resolver.md".text = builtins.readFile (
        s + "/agents/build-error-resolver.md"
      );
      "${dir}/agents/investigator.md".text = builtins.readFile (s + "/agents/investigator.md");
      "${dir}/agents/test-analyzer.md".text = builtins.readFile (s + "/agents/test-analyzer.md");
      "${dir}/agents/external-auditor.md".text = builtins.readFile (s + "/agents/external-auditor.md");
      # REFERENCES
      "${dir}/references/error-handling.md".text = builtins.readFile (
        s + "/references/error-handling.md"
      );
      "${dir}/references/idioms.md".text = builtins.readFile (s + "/references/idioms.md");
      "${dir}/references/performance.md".text = builtins.readFile (s + "/references/performance.md");
      "${dir}/references/unsafe-audit.md".text = builtins.readFile (s + "/references/unsafe-audit.md");
      "${dir}/references/conductor.md".text = builtins.readFile (s + "/references/conductor.md");
      "${dir}/references/writing-style.md".text = builtins.readFile (s + "/references/writing-style.md");
      "${dir}/references/deep-modules.md".text = builtins.readFile (s + "/references/deep-modules.md");
      # SCRIPTS
      "${dir}/scripts/run_clippy.sh" = {
        source = s + "/scripts/run_clippy.sh";
        executable = true;
      };
      "${dir}/scripts/scan_duplicates.sh" = {
        source = s + "/scripts/scan_duplicates.sh";
        executable = true;
      };
      "${dir}/scripts/detect_test_violations.sh" = {
        source = s + "/scripts/detect_test_violations.sh";
        executable = true;
      };
      "${dir}/scripts/detect_trivial_tests.sh" = {
        source = s + "/scripts/detect_trivial_tests.sh";
        executable = true;
      };
      "${dir}/scripts/analysis_peers.sh" = {
        source = s + "/scripts/analysis_peers.sh";
        executable = true;
      };
      # HOOKS
      "${dir}/hooks/notify.sh" = {
        source = s + "/hooks/notify.sh";
        executable = true;
      };
      # SKILLS
      "${dir}/skills/coding-skills/rust/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/SKILL.md"
      );
      # SKILL REFERENCE FILES (shared principles + per-language deep-dives)
      "${dir}/skills/coding-skills/shared/COMMON.md".text = builtins.readFile (
        s + "/skills/coding-skills/shared/COMMON.md"
      );
      "${dir}/skills/coding-skills/shared/references/security-basics.md".text = builtins.readFile (
        s + "/skills/coding-skills/shared/references/security-basics.md"
      );
      "${dir}/skills/coding-skills/rust/references/architecture.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/architecture.md"
      );
      "${dir}/skills/coding-skills/rust/references/advanced-types.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/advanced-types.md"
      );
      "${dir}/skills/coding-skills/rust/references/arithmetic-safety.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/arithmetic-safety.md"
      );
      "${dir}/skills/coding-skills/rust/references/async.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/async.md"
      );
      "${dir}/skills/coding-skills/rust/references/ffi.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/ffi.md"
      );
      "${dir}/skills/coding-skills/rust/references/macros.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/macros.md"
      );
      "${dir}/skills/coding-skills/rust/references/performance.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/performance.md"
      );
      "${dir}/skills/coding-skills/go/references/concurrency.md".text = builtins.readFile (
        s + "/skills/coding-skills/go/references/concurrency.md"
      );
      "${dir}/skills/coding-skills/go/references/performance.md".text = builtins.readFile (
        s + "/skills/coding-skills/go/references/performance.md"
      );
      "${dir}/skills/coding-skills/haskell/references/advanced-patterns.md".text = builtins.readFile (
        s + "/skills/coding-skills/haskell/references/advanced-patterns.md"
      );
      "${dir}/skills/coding-skills/nix/references/derivations.md".text = builtins.readFile (
        s + "/skills/coding-skills/nix/references/derivations.md"
      );
      "${dir}/skills/coding-skills/ocaml/references/concurrency.md".text = builtins.readFile (
        s + "/skills/coding-skills/ocaml/references/concurrency.md"
      );
      "${dir}/skills/coding-skills/ocaml/references/modules.md".text = builtins.readFile (
        s + "/skills/coding-skills/ocaml/references/modules.md"
      );
      "${dir}/skills/coding-skills/python/references/advanced-patterns.md".text = builtins.readFile (
        s + "/skills/coding-skills/python/references/advanced-patterns.md"
      );
      "${dir}/skills/coding-skills/scala/references/functional.md".text = builtins.readFile (
        s + "/skills/coding-skills/scala/references/functional.md"
      );
      "${dir}/skills/coding-skills/scala/references/type-system.md".text = builtins.readFile (
        s + "/skills/coding-skills/scala/references/type-system.md"
      );
      "${dir}/skills/coding-skills/typescript/references/effect.md".text = builtins.readFile (
        s + "/skills/coding-skills/typescript/references/effect.md"
      );
      "${dir}/skills/coding-skills/typescript/references/ffi.md".text = builtins.readFile (
        s + "/skills/coding-skills/typescript/references/ffi.md"
      );
      "${dir}/skills/coding-skills/typescript/references/refactoring.md".text = builtins.readFile (
        s + "/skills/coding-skills/typescript/references/refactoring.md"
      );
      "${dir}/skills/coding-skills/typescript/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/typescript/SKILL.md"
      );
      "${dir}/skills/coding-skills/python/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/python/SKILL.md"
      );
      "${dir}/skills/coding-skills/haskell/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/haskell/SKILL.md"
      );
      "${dir}/skills/coding-skills/ocaml/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/ocaml/SKILL.md"
      );
      "${dir}/skills/coding-skills/go/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/go/SKILL.md"
      );
      "${dir}/skills/coding-skills/scala/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/scala/SKILL.md"
      );
      "${dir}/skills/coding-skills/nix/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/nix/SKILL.md"
      );
      "${dir}/skills/superplan/SKILL.md".text = builtins.readFile (s + "/skills/superplan/SKILL.md");
      "${dir}/skills/superplan/references/modes.md".text = builtins.readFile (
        s + "/skills/superplan/references/modes.md"
      );
      "${dir}/skills/superplan/references/examples.md".text = builtins.readFile (
        s + "/skills/superplan/references/examples.md"
      );
      "${dir}/skills/superplan/references/codex-review.md".text = builtins.readFile (
        s + "/skills/superplan/references/codex-review.md"
      );
      "${dir}/skills/superplan/scripts/codex-review.sh" = {
        source = s + "/skills/superplan/scripts/codex-review.sh";
        executable = true;
      };
      "${dir}/skills/superplan/scripts/check-clarity-scores.py" = {
        source = s + "/skills/superplan/scripts/check-clarity-scores.py";
        executable = true;
      };
      "${dir}/skills/review-strict/SKILL.md".text = builtins.readFile (
        s + "/skills/review-strict/SKILL.md"
      );
      "${dir}/skills/review-strict/references/report-template.md".text = builtins.readFile (
        s + "/skills/review-strict/references/report-template.md"
      );
      "${dir}/skills/review-strict/references/review-checklists.md".text = builtins.readFile (
        s + "/skills/review-strict/references/review-checklists.md"
      );
      "${dir}/skills/review-strict/references/rust-strict.md".text = builtins.readFile (
        s + "/skills/review-strict/references/rust-strict.md"
      );
      "${dir}/skills/review-strict/references/deep-modules.md".text = builtins.readFile (
        s + "/skills/review-strict/references/deep-modules.md"
      );
      "${dir}/skills/algorithmic-art/SKILL.md".text = builtins.readFile (
        s + "/skills/algorithmic-art/SKILL.md"
      );
      "${dir}/skills/algorithmic-art/LICENSE.txt".text = builtins.readFile (
        s + "/skills/algorithmic-art/LICENSE.txt"
      );
      "${dir}/skills/algorithmic-art/templates/generator_template.js".text = builtins.readFile (
        s + "/skills/algorithmic-art/templates/generator_template.js"
      );
      "${dir}/skills/algorithmic-art/templates/viewer.html".text = builtins.readFile (
        s + "/skills/algorithmic-art/templates/viewer.html"
      );
      "${dir}/skills/conflict-resolver/SKILL.md".text = builtins.readFile (
        s + "/skills/conflict-resolver/SKILL.md"
      );
      "${dir}/skills/conflict-resolver/evals/evals.json".text = builtins.readFile (
        s + "/skills/conflict-resolver/evals/evals.json"
      );
      "${dir}/skills/conflict-resolver/scripts/detect.sh" = {
        source = s + "/skills/conflict-resolver/scripts/detect.sh";
        executable = true;
      };
      "${dir}/skills/conflict-resolver/scripts/resolve.sh" = {
        source = s + "/skills/conflict-resolver/scripts/resolve.sh";
        executable = true;
      };
      "${dir}/skills/conflict-resolver/scripts/resolve-all.sh" = {
        source = s + "/skills/conflict-resolver/scripts/resolve-all.sh";
        executable = true;
      };
      "${dir}/skills/conflict-resolver/scripts/show-conflict.sh" = {
        source = s + "/skills/conflict-resolver/scripts/show-conflict.sh";
        executable = true;
      };
      "${dir}/skills/skill-creator/SKILL.md".text = builtins.readFile (
        s + "/skills/skill-creator/SKILL.md"
      );
      "${dir}/skills/skill-creator/LICENSE.txt".text = builtins.readFile (
        s + "/skills/skill-creator/LICENSE.txt"
      );
      "${dir}/skills/skill-creator/agents/analyzer.md".text = builtins.readFile (
        s + "/skills/skill-creator/agents/analyzer.md"
      );
      "${dir}/skills/skill-creator/agents/comparator.md".text = builtins.readFile (
        s + "/skills/skill-creator/agents/comparator.md"
      );
      "${dir}/skills/skill-creator/agents/grader.md".text = builtins.readFile (
        s + "/skills/skill-creator/agents/grader.md"
      );
      "${dir}/skills/skill-creator/references/schemas.md".text = builtins.readFile (
        s + "/skills/skill-creator/references/schemas.md"
      );
      "${dir}/skills/skill-creator/assets/eval_review.html".text = builtins.readFile (
        s + "/skills/skill-creator/assets/eval_review.html"
      );
      "${dir}/skills/skill-creator/eval-viewer/viewer.html".text = builtins.readFile (
        s + "/skills/skill-creator/eval-viewer/viewer.html"
      );
      "${dir}/skills/skill-creator/eval-viewer/generate_review.py" = {
        source = s + "/skills/skill-creator/eval-viewer/generate_review.py";
        executable = true;
      };
      "${dir}/skills/skill-creator/scripts/__init__.py".text = builtins.readFile (
        s + "/skills/skill-creator/scripts/__init__.py"
      );
      "${dir}/skills/skill-creator/scripts/aggregate_benchmark.py" = {
        source = s + "/skills/skill-creator/scripts/aggregate_benchmark.py";
        executable = true;
      };
      "${dir}/skills/skill-creator/scripts/generate_report.py" = {
        source = s + "/skills/skill-creator/scripts/generate_report.py";
        executable = true;
      };
      "${dir}/skills/skill-creator/scripts/improve_description.py" = {
        source = s + "/skills/skill-creator/scripts/improve_description.py";
        executable = true;
      };
      "${dir}/skills/skill-creator/scripts/package_skill.py" = {
        source = s + "/skills/skill-creator/scripts/package_skill.py";
        executable = true;
      };
      "${dir}/skills/skill-creator/scripts/quick_validate.py" = {
        source = s + "/skills/skill-creator/scripts/quick_validate.py";
        executable = true;
      };
      "${dir}/skills/skill-creator/scripts/run_eval.py" = {
        source = s + "/skills/skill-creator/scripts/run_eval.py";
        executable = true;
      };
      "${dir}/skills/skill-creator/scripts/run_loop.py" = {
        source = s + "/skills/skill-creator/scripts/run_loop.py";
        executable = true;
      };
      "${dir}/skills/skill-creator/scripts/utils.py" = {
        source = s + "/skills/skill-creator/scripts/utils.py";
        executable = true;
      };
      "${dir}/skills/osint-investigator/SKILL.md".text = builtins.readFile (
        s + "/skills/osint-investigator/SKILL.md"
      );
      "${dir}/skills/osint-investigator/references/pivots.md".text = builtins.readFile (
        s + "/skills/osint-investigator/references/pivots.md"
      );
      "${dir}/skills/osint-investigator/references/verification.md".text = builtins.readFile (
        s + "/skills/osint-investigator/references/verification.md"
      );
      "${dir}/skills/osint-investigator/references/tools.md".text = builtins.readFile (
        s + "/skills/osint-investigator/references/tools.md"
      );
      "${dir}/skills/osint-investigator/references/psychoprofile.md".text = builtins.readFile (
        s + "/skills/osint-investigator/references/psychoprofile.md"
      );
      "${dir}/skills/osint-investigator/references/dossier.md".text = builtins.readFile (
        s + "/skills/osint-investigator/references/dossier.md"
      );
      "${dir}/skills/teach/SKILL.md".text = builtins.readFile (s + "/skills/teach/SKILL.md");
      "${dir}/skills/teach/MISSION-FORMAT.md".text = builtins.readFile (
        s + "/skills/teach/MISSION-FORMAT.md"
      );
      "${dir}/skills/teach/RESOURCES-FORMAT.md".text = builtins.readFile (
        s + "/skills/teach/RESOURCES-FORMAT.md"
      );
      "${dir}/skills/teach/LEARNING-RECORD-FORMAT.md".text = builtins.readFile (
        s + "/skills/teach/LEARNING-RECORD-FORMAT.md"
      );
      "${dir}/skills/teach/GLOSSARY-FORMAT.md".text = builtins.readFile (
        s + "/skills/teach/GLOSSARY-FORMAT.md"
      );
      "${dir}/skills/superplan/references/writing-style.md".text = builtins.readFile (
        s + "/skills/superplan/references/writing-style.md"
      );
      "${dir}/skills/review-strict/references/writing-style.md".text = builtins.readFile (
        s + "/skills/review-strict/references/writing-style.md"
      );
      "${dir}/skills/review-strict/scripts/reviewers.sh" = {
        source = s + "/skills/review-strict/scripts/reviewers.sh";
        executable = true;
      };
    }
    // mkSharedSkills "${dir}/skills";

  mkForgeFiles =
    dir:
    {
      "${dir}/AGENTS.md".text = builtins.readFile ../../secrets/ai/AGENTS.md;
      "${dir}/.mcp.json".text = builtins.readFile (s + "/mcp.json");
      # COMMANDS (converted to Forge `name`/`description` front-matter, `{{parameters}}` body)
      "${dir}/commands/audit.md".text = builtins.readFile (f + "/commands/audit.md");
      "${dir}/commands/benchmark.md".text = builtins.readFile (f + "/commands/benchmark.md");
      "${dir}/commands/document.md".text = builtins.readFile (f + "/commands/document.md");
      "${dir}/commands/explain.md".text = builtins.readFile (f + "/commands/explain.md");
      "${dir}/commands/fix.md".text = builtins.readFile (f + "/commands/fix.md");
      "${dir}/commands/investigate.md".text = builtins.readFile (f + "/commands/investigate.md");
      "${dir}/commands/pr_desc.md".text = builtins.readFile (f + "/commands/pr_desc.md");
      "${dir}/commands/refactor.md".text = builtins.readFile (f + "/commands/refactor.md");
      "${dir}/commands/review.md".text = builtins.readFile (f + "/commands/review.md");
      "${dir}/commands/analyze.md".text = builtins.readFile (f + "/commands/analyze.md");
      "${dir}/commands/plan.md".text = builtins.readFile (f + "/commands/plan.md");
      "${dir}/commands/handoff.md".text = builtins.readFile (f + "/commands/handoff.md");
      "${dir}/commands/carryon.md".text = builtins.readFile (f + "/commands/carryon.md");
      "${dir}/commands/external-audit.md".text = builtins.readFile (f + "/commands/external-audit.md");
      "${dir}/commands/issue.md".text = builtins.readFile (f + "/commands/issue.md");
      "${dir}/commands/compress-pdf.md".text = builtins.readFile (f + "/commands/compress-pdf.md");
      "${dir}/commands/analyse-photos.md".text = builtins.readFile (f + "/commands/analyse-photos.md");
      "${dir}/commands/burn-issues.md".text = builtins.readFile (f + "/commands/burn-issues.md");
      "${dir}/commands/analyse_tests.md".text = builtins.readFile (f + "/commands/analyse_tests.md");
      "${dir}/commands/analyse_perf.md".text = builtins.readFile (f + "/commands/analyse_perf.md");
      "${dir}/commands/analyse_bench_fuzz.md".text = builtins.readFile (
        f + "/commands/analyse_bench_fuzz.md"
      );
      "${dir}/commands/weekly_report.md".text = builtins.readFile (f + "/commands/weekly_report.md");
      "${dir}/commands/implement.md".text = builtins.readFile (f + "/commands/implement.md");
      "${dir}/commands/extract_context.md".text = builtins.readFile (f + "/commands/extract_context.md");
      "${dir}/commands/sort_books.md".text = builtins.readFile (f + "/commands/sort_books.md");
      "${dir}/commands/sort_comics.md".text = builtins.readFile (f + "/commands/sort_comics.md");
      "${dir}/commands/sort_recipes.md".text = builtins.readFile (f + "/commands/sort_recipes.md");
      "${dir}/commands/multiaudit.md".text = builtins.readFile (f + "/commands/multiaudit.md");
      "${dir}/commands/multireview.md".text = builtins.readFile (f + "/commands/multireview.md");
      "${dir}/commands/multiplan.md".text = builtins.readFile (f + "/commands/multiplan.md");
      "${dir}/commands/primer.md".text = builtins.readFile (f + "/commands/primer.md");
      "${dir}/commands/multiprimer.md".text = builtins.readFile (f + "/commands/multiprimer.md");
      "${dir}/commands/multiprompt.md".text = builtins.readFile (f + "/commands/multiprompt.md");
      "${dir}/commands/advice.md".text = builtins.readFile (f + "/commands/advice.md");
      "${dir}/commands/model-comparison.md".text = builtins.readFile (
        f + "/commands/model-comparison.md"
      );
      # SUB-AGENTS (converted: id/title/description/tools list/reasoning/user_prompt)
      "${dir}/agents/benchmark-specialist.md".text = builtins.readFile (
        f + "/agents/benchmark-specialist.md"
      );
      "${dir}/agents/code-explainer.md".text = builtins.readFile (f + "/agents/code-explainer.md");
      "${dir}/agents/code-reviewer.md".text = builtins.readFile (f + "/agents/code-reviewer.md");
      "${dir}/agents/code-reviewer-strict.md".text = builtins.readFile (
        f + "/agents/code-reviewer-strict.md"
      );
      "${dir}/agents/documentation-generator.md".text = builtins.readFile (
        f + "/agents/documentation-generator.md"
      );
      "${dir}/agents/issue-fixer.md".text = builtins.readFile (f + "/agents/issue-fixer.md");
      "${dir}/agents/security-auditor.md".text = builtins.readFile (f + "/agents/security-auditor.md");
      "${dir}/agents/super-analyzer.md".text = builtins.readFile (f + "/agents/super-analyzer.md");
      "${dir}/agents/planner.md".text = builtins.readFile (f + "/agents/planner.md");
      "${dir}/agents/build-error-resolver.md".text = builtins.readFile (
        f + "/agents/build-error-resolver.md"
      );
      "${dir}/agents/investigator.md".text = builtins.readFile (f + "/agents/investigator.md");
      "${dir}/agents/test-analyzer.md".text = builtins.readFile (f + "/agents/test-analyzer.md");
      "${dir}/agents/external-auditor.md".text = builtins.readFile (f + "/agents/external-auditor.md");
      # SKILLS (Forge SKILL.md format is identical to Claude's, so reuse the same source files)
      "${dir}/skills/coding-skills/rust/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/SKILL.md"
      );
      # SKILL REFERENCE FILES (shared principles + per-language deep-dives)
      "${dir}/skills/coding-skills/shared/COMMON.md".text = builtins.readFile (
        s + "/skills/coding-skills/shared/COMMON.md"
      );
      "${dir}/skills/coding-skills/shared/references/security-basics.md".text = builtins.readFile (
        s + "/skills/coding-skills/shared/references/security-basics.md"
      );
      "${dir}/skills/coding-skills/rust/references/architecture.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/architecture.md"
      );
      "${dir}/skills/coding-skills/rust/references/advanced-types.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/advanced-types.md"
      );
      "${dir}/skills/coding-skills/rust/references/arithmetic-safety.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/arithmetic-safety.md"
      );
      "${dir}/skills/coding-skills/rust/references/async.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/async.md"
      );
      "${dir}/skills/coding-skills/rust/references/ffi.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/ffi.md"
      );
      "${dir}/skills/coding-skills/rust/references/macros.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/macros.md"
      );
      "${dir}/skills/coding-skills/rust/references/performance.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/performance.md"
      );
      "${dir}/skills/coding-skills/go/references/concurrency.md".text = builtins.readFile (
        s + "/skills/coding-skills/go/references/concurrency.md"
      );
      "${dir}/skills/coding-skills/go/references/performance.md".text = builtins.readFile (
        s + "/skills/coding-skills/go/references/performance.md"
      );
      "${dir}/skills/coding-skills/haskell/references/advanced-patterns.md".text = builtins.readFile (
        s + "/skills/coding-skills/haskell/references/advanced-patterns.md"
      );
      "${dir}/skills/coding-skills/nix/references/derivations.md".text = builtins.readFile (
        s + "/skills/coding-skills/nix/references/derivations.md"
      );
      "${dir}/skills/coding-skills/ocaml/references/concurrency.md".text = builtins.readFile (
        s + "/skills/coding-skills/ocaml/references/concurrency.md"
      );
      "${dir}/skills/coding-skills/ocaml/references/modules.md".text = builtins.readFile (
        s + "/skills/coding-skills/ocaml/references/modules.md"
      );
      "${dir}/skills/coding-skills/python/references/advanced-patterns.md".text = builtins.readFile (
        s + "/skills/coding-skills/python/references/advanced-patterns.md"
      );
      "${dir}/skills/coding-skills/scala/references/functional.md".text = builtins.readFile (
        s + "/skills/coding-skills/scala/references/functional.md"
      );
      "${dir}/skills/coding-skills/scala/references/type-system.md".text = builtins.readFile (
        s + "/skills/coding-skills/scala/references/type-system.md"
      );
      "${dir}/skills/coding-skills/typescript/references/effect.md".text = builtins.readFile (
        s + "/skills/coding-skills/typescript/references/effect.md"
      );
      "${dir}/skills/coding-skills/typescript/references/ffi.md".text = builtins.readFile (
        s + "/skills/coding-skills/typescript/references/ffi.md"
      );
      "${dir}/skills/coding-skills/typescript/references/refactoring.md".text = builtins.readFile (
        s + "/skills/coding-skills/typescript/references/refactoring.md"
      );
      "${dir}/skills/coding-skills/typescript/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/typescript/SKILL.md"
      );
      "${dir}/skills/coding-skills/python/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/python/SKILL.md"
      );
      "${dir}/skills/coding-skills/haskell/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/haskell/SKILL.md"
      );
      "${dir}/skills/coding-skills/ocaml/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/ocaml/SKILL.md"
      );
      "${dir}/skills/coding-skills/go/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/go/SKILL.md"
      );
      "${dir}/skills/coding-skills/scala/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/scala/SKILL.md"
      );
      "${dir}/skills/coding-skills/nix/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/nix/SKILL.md"
      );
      "${dir}/skills/superplan/SKILL.md".text = builtins.readFile (s + "/skills/superplan/SKILL.md");
      "${dir}/skills/superplan/references/modes.md".text = builtins.readFile (
        s + "/skills/superplan/references/modes.md"
      );
      "${dir}/skills/superplan/references/examples.md".text = builtins.readFile (
        s + "/skills/superplan/references/examples.md"
      );
      "${dir}/skills/superplan/references/codex-review.md".text = builtins.readFile (
        s + "/skills/superplan/references/codex-review.md"
      );
      "${dir}/skills/superplan/scripts/codex-review.sh" = {
        text = builtins.readFile (s + "/skills/superplan/scripts/codex-review.sh");
        executable = true;
      };
      "${dir}/skills/superplan/scripts/check-clarity-scores.py" = {
        source = s + "/skills/superplan/scripts/check-clarity-scores.py";
        executable = true;
      };
      "${dir}/skills/review-strict/SKILL.md".text = builtins.readFile (
        s + "/skills/review-strict/SKILL.md"
      );
      "${dir}/skills/review-strict/references/report-template.md".text = builtins.readFile (
        s + "/skills/review-strict/references/report-template.md"
      );
      "${dir}/skills/review-strict/references/review-checklists.md".text = builtins.readFile (
        s + "/skills/review-strict/references/review-checklists.md"
      );
      "${dir}/skills/review-strict/references/rust-strict.md".text = builtins.readFile (
        s + "/skills/review-strict/references/rust-strict.md"
      );
      "${dir}/skills/review-strict/references/deep-modules.md".text = builtins.readFile (
        s + "/skills/review-strict/references/deep-modules.md"
      );
      "${dir}/skills/algorithmic-art/SKILL.md".text = builtins.readFile (
        s + "/skills/algorithmic-art/SKILL.md"
      );
      "${dir}/skills/algorithmic-art/LICENSE.txt".text = builtins.readFile (
        s + "/skills/algorithmic-art/LICENSE.txt"
      );
      "${dir}/skills/algorithmic-art/templates/generator_template.js".text = builtins.readFile (
        s + "/skills/algorithmic-art/templates/generator_template.js"
      );
      "${dir}/skills/algorithmic-art/templates/viewer.html".text = builtins.readFile (
        s + "/skills/algorithmic-art/templates/viewer.html"
      );
      "${dir}/skills/conflict-resolver/SKILL.md".text = builtins.readFile (
        s + "/skills/conflict-resolver/SKILL.md"
      );
      "${dir}/skills/conflict-resolver/evals/evals.json".text = builtins.readFile (
        s + "/skills/conflict-resolver/evals/evals.json"
      );
      "${dir}/skills/conflict-resolver/scripts/detect.sh" = {
        source = s + "/skills/conflict-resolver/scripts/detect.sh";
        executable = true;
      };
      "${dir}/skills/conflict-resolver/scripts/resolve.sh" = {
        source = s + "/skills/conflict-resolver/scripts/resolve.sh";
        executable = true;
      };
      "${dir}/skills/conflict-resolver/scripts/resolve-all.sh" = {
        source = s + "/skills/conflict-resolver/scripts/resolve-all.sh";
        executable = true;
      };
      "${dir}/skills/conflict-resolver/scripts/show-conflict.sh" = {
        source = s + "/skills/conflict-resolver/scripts/show-conflict.sh";
        executable = true;
      };
      "${dir}/skills/skill-creator/SKILL.md".text = builtins.readFile (
        s + "/skills/skill-creator/SKILL.md"
      );
      "${dir}/skills/skill-creator/LICENSE.txt".text = builtins.readFile (
        s + "/skills/skill-creator/LICENSE.txt"
      );
      "${dir}/skills/skill-creator/agents/analyzer.md".text = builtins.readFile (
        s + "/skills/skill-creator/agents/analyzer.md"
      );
      "${dir}/skills/skill-creator/agents/comparator.md".text = builtins.readFile (
        s + "/skills/skill-creator/agents/comparator.md"
      );
      "${dir}/skills/skill-creator/agents/grader.md".text = builtins.readFile (
        s + "/skills/skill-creator/agents/grader.md"
      );
      "${dir}/skills/skill-creator/references/schemas.md".text = builtins.readFile (
        s + "/skills/skill-creator/references/schemas.md"
      );
      "${dir}/skills/superplan/references/writing-style.md".text = builtins.readFile (
        s + "/skills/superplan/references/writing-style.md"
      );
      "${dir}/skills/review-strict/references/writing-style.md".text = builtins.readFile (
        s + "/skills/review-strict/references/writing-style.md"
      );
      "${dir}/skills/review-strict/scripts/reviewers.sh" = {
        source = s + "/skills/review-strict/scripts/reviewers.sh";
        executable = true;
      };
    }
    // mkSharedSkills "${dir}/skills";

  mkPiFiles =
    dir:
    {
      # Pi reads AGENTS.md/CLAUDE.md as context; reuse the shared prompt.
      "${dir}/AGENTS.md".text = builtins.readFile ../../secrets/ai/AGENTS.md;
      # Pi prompt templates use $ARGUMENTS rather than Forge's {{parameters}}.
      "${dir}/prompts/audit.md".text = piSupport.mkPrompt (f + "/commands/audit.md");
      "${dir}/prompts/benchmark.md".text = piSupport.mkPrompt (f + "/commands/benchmark.md");
      "${dir}/prompts/document.md".text = piSupport.mkPrompt (f + "/commands/document.md");
      "${dir}/prompts/explain.md".text = piSupport.mkPrompt (f + "/commands/explain.md");
      "${dir}/prompts/fix.md".text = piSupport.mkPrompt (f + "/commands/fix.md");
      "${dir}/prompts/investigate.md".text = piSupport.mkPrompt (f + "/commands/investigate.md");
      "${dir}/prompts/pr_desc.md".text = piSupport.mkPrompt (f + "/commands/pr_desc.md");
      "${dir}/prompts/refactor.md".text = piSupport.mkPrompt (f + "/commands/refactor.md");
      "${dir}/prompts/review.md".text = piSupport.mkPrompt (f + "/commands/review.md");
      "${dir}/prompts/analyze.md".text = piSupport.mkPrompt (f + "/commands/analyze.md");
      "${dir}/prompts/plan-doc.md".text = piSupport.mkPrompt (f + "/commands/plan.md");
      "${dir}/prompts/handoff.md".text = piSupport.mkPrompt (f + "/commands/handoff.md");
      "${dir}/prompts/carryon.md".text = piSupport.mkPrompt (f + "/commands/carryon.md");
      "${dir}/prompts/external-audit.md".text = piSupport.mkPrompt (f + "/commands/external-audit.md");
      "${dir}/prompts/issue.md".text = piSupport.mkPrompt (f + "/commands/issue.md");
      "${dir}/prompts/compress-pdf.md".text = piSupport.mkPrompt (f + "/commands/compress-pdf.md");
      "${dir}/prompts/analyse-photos.md".text = piSupport.mkPrompt (f + "/commands/analyse-photos.md");
      "${dir}/prompts/burn-issues.md".text = piSupport.mkPrompt (f + "/commands/burn-issues.md");
      "${dir}/prompts/analyse_tests.md".text = piSupport.mkPrompt (f + "/commands/analyse_tests.md");
      "${dir}/prompts/analyse_perf.md".text = piSupport.mkPrompt (f + "/commands/analyse_perf.md");
      "${dir}/prompts/analyse_bench_fuzz.md".text = piSupport.mkPrompt (
        f + "/commands/analyse_bench_fuzz.md"
      );
      "${dir}/prompts/weekly_report.md".text = piSupport.mkPrompt (f + "/commands/weekly_report.md");
      "${dir}/prompts/implement.md".text = piSupport.mkPrompt (f + "/commands/implement.md");
      "${dir}/prompts/extract_context.md".text = piSupport.mkPrompt (f + "/commands/extract_context.md");
      "${dir}/prompts/sort_books.md".text = piSupport.mkPrompt (f + "/commands/sort_books.md");
      "${dir}/prompts/sort_comics.md".text = piSupport.mkPrompt (f + "/commands/sort_comics.md");
      "${dir}/prompts/sort_recipes.md".text = piSupport.mkPrompt (f + "/commands/sort_recipes.md");
      "${dir}/prompts/multiaudit.md".text = piSupport.mkPrompt (f + "/commands/multiaudit.md");
      "${dir}/prompts/multireview.md".text = piSupport.mkPrompt (f + "/commands/multireview.md");
      "${dir}/prompts/multiplan.md".text = piSupport.mkPrompt (f + "/commands/multiplan.md");
      "${dir}/prompts/primer.md".text = piSupport.mkPrompt (f + "/commands/primer.md");
      "${dir}/prompts/multiprimer.md".text = piSupport.mkPrompt (f + "/commands/multiprimer.md");
      "${dir}/prompts/multiprompt.md".text = piSupport.mkPrompt (f + "/commands/multiprompt.md");
      "${dir}/prompts/advice.md".text = piSupport.mkPrompt (f + "/commands/advice.md");
      "${dir}/prompts/model-comparison.md".text = piSupport.mkPrompt (
        f + "/commands/model-comparison.md"
      );
      # These agents are deliberately read-only; bash permits inspection, not fixes.
      "${dir}/agents/planner.md".text = piSupport.mkAgent {
        source = f + "/agents/planner.md";
        name = "planner";
        description = "Create phased implementation plans after inspecting the codebase.";
        tools = [
          "read"
          "grep"
          "find"
          "ls"
        ];
      };
      "${dir}/agents/investigator.md".text = piSupport.mkAgent {
        source = f + "/agents/investigator.md";
        name = "investigator";
        description = "Verify bugs and TODOs against the codebase and report root causes.";
        tools = [
          "read"
          "grep"
          "find"
          "ls"
          "bash"
        ];
      };
      "${dir}/agents/code-reviewer-strict.md".text = piSupport.mkAgent {
        source = f + "/agents/code-reviewer-strict.md";
        name = "code-reviewer-strict";
        description = "Review changed code against strict correctness and maintainability standards.";
        tools = [
          "read"
          "grep"
          "find"
          "ls"
          "bash"
        ];
      };
      "${dir}/agents/security-auditor.md".text = piSupport.mkAgent {
        source = f + "/agents/security-auditor.md";
        name = "security-auditor";
        description = "Audit code for vulnerabilities and provide verified remediation guidance.";
        tools = [
          "read"
          "grep"
          "find"
          "ls"
          "bash"
        ];
      };
      "${dir}/extensions/policy.ts".source = ../../secrets/ai/pi/extensions/policy.ts;
      "${dir}/extensions/notify.ts".source = ../../secrets/ai/pi/extensions/notify.ts;
      # Package-owned examples stay aligned with the installed Pi extension API.
      "${dir}/extensions/plan-mode" = {
        source = piPlanMode;
        recursive = true;
      };
      "${dir}/extensions/subagent" = {
        source = piExamples + "/subagent";
        recursive = true;
      };
      # SKILLS — pi follows the Agent Skills standard, identical to Claude/forge.
      "${dir}/skills/coding-skills/rust/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/SKILL.md"
      );
      # SKILL REFERENCE FILES (shared principles + per-language deep-dives)
      "${dir}/skills/coding-skills/shared/COMMON.md".text = builtins.readFile (
        s + "/skills/coding-skills/shared/COMMON.md"
      );
      "${dir}/skills/coding-skills/shared/references/security-basics.md".text = builtins.readFile (
        s + "/skills/coding-skills/shared/references/security-basics.md"
      );
      "${dir}/skills/coding-skills/rust/references/architecture.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/architecture.md"
      );
      "${dir}/skills/coding-skills/rust/references/advanced-types.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/advanced-types.md"
      );
      "${dir}/skills/coding-skills/rust/references/arithmetic-safety.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/arithmetic-safety.md"
      );
      "${dir}/skills/coding-skills/rust/references/async.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/async.md"
      );
      "${dir}/skills/coding-skills/rust/references/ffi.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/ffi.md"
      );
      "${dir}/skills/coding-skills/rust/references/macros.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/macros.md"
      );
      "${dir}/skills/coding-skills/rust/references/performance.md".text = builtins.readFile (
        s + "/skills/coding-skills/rust/references/performance.md"
      );
      "${dir}/skills/coding-skills/go/references/concurrency.md".text = builtins.readFile (
        s + "/skills/coding-skills/go/references/concurrency.md"
      );
      "${dir}/skills/coding-skills/go/references/performance.md".text = builtins.readFile (
        s + "/skills/coding-skills/go/references/performance.md"
      );
      "${dir}/skills/coding-skills/haskell/references/advanced-patterns.md".text = builtins.readFile (
        s + "/skills/coding-skills/haskell/references/advanced-patterns.md"
      );
      "${dir}/skills/coding-skills/nix/references/derivations.md".text = builtins.readFile (
        s + "/skills/coding-skills/nix/references/derivations.md"
      );
      "${dir}/skills/coding-skills/ocaml/references/concurrency.md".text = builtins.readFile (
        s + "/skills/coding-skills/ocaml/references/concurrency.md"
      );
      "${dir}/skills/coding-skills/ocaml/references/modules.md".text = builtins.readFile (
        s + "/skills/coding-skills/ocaml/references/modules.md"
      );
      "${dir}/skills/coding-skills/python/references/advanced-patterns.md".text = builtins.readFile (
        s + "/skills/coding-skills/python/references/advanced-patterns.md"
      );
      "${dir}/skills/coding-skills/scala/references/functional.md".text = builtins.readFile (
        s + "/skills/coding-skills/scala/references/functional.md"
      );
      "${dir}/skills/coding-skills/scala/references/type-system.md".text = builtins.readFile (
        s + "/skills/coding-skills/scala/references/type-system.md"
      );
      "${dir}/skills/coding-skills/typescript/references/effect.md".text = builtins.readFile (
        s + "/skills/coding-skills/typescript/references/effect.md"
      );
      "${dir}/skills/coding-skills/typescript/references/ffi.md".text = builtins.readFile (
        s + "/skills/coding-skills/typescript/references/ffi.md"
      );
      "${dir}/skills/coding-skills/typescript/references/refactoring.md".text = builtins.readFile (
        s + "/skills/coding-skills/typescript/references/refactoring.md"
      );
      "${dir}/skills/coding-skills/typescript/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/typescript/SKILL.md"
      );
      "${dir}/skills/coding-skills/python/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/python/SKILL.md"
      );
      "${dir}/skills/coding-skills/haskell/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/haskell/SKILL.md"
      );
      "${dir}/skills/coding-skills/ocaml/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/ocaml/SKILL.md"
      );
      "${dir}/skills/coding-skills/go/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/go/SKILL.md"
      );
      "${dir}/skills/coding-skills/scala/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/scala/SKILL.md"
      );
      "${dir}/skills/coding-skills/nix/SKILL.md".text = builtins.readFile (
        s + "/skills/coding-skills/nix/SKILL.md"
      );
      "${dir}/skills/superplan/SKILL.md".text = builtins.readFile (s + "/skills/superplan/SKILL.md");
      "${dir}/skills/superplan/references/modes.md".text = builtins.readFile (
        s + "/skills/superplan/references/modes.md"
      );
      "${dir}/skills/superplan/references/examples.md".text = builtins.readFile (
        s + "/skills/superplan/references/examples.md"
      );
      "${dir}/skills/superplan/references/codex-review.md".text = builtins.readFile (
        s + "/skills/superplan/references/codex-review.md"
      );
      "${dir}/skills/superplan/scripts/codex-review.sh" = {
        text = builtins.readFile (s + "/skills/superplan/scripts/codex-review.sh");
        executable = true;
      };
      "${dir}/skills/superplan/scripts/check-clarity-scores.py" = {
        source = s + "/skills/superplan/scripts/check-clarity-scores.py";
        executable = true;
      };
      "${dir}/skills/review-strict/SKILL.md".text = builtins.readFile (
        s + "/skills/review-strict/SKILL.md"
      );
      "${dir}/skills/review-strict/references/report-template.md".text = builtins.readFile (
        s + "/skills/review-strict/references/report-template.md"
      );
      "${dir}/skills/review-strict/references/review-checklists.md".text = builtins.readFile (
        s + "/skills/review-strict/references/review-checklists.md"
      );
      "${dir}/skills/review-strict/references/rust-strict.md".text = builtins.readFile (
        s + "/skills/review-strict/references/rust-strict.md"
      );
      "${dir}/skills/review-strict/references/deep-modules.md".text = builtins.readFile (
        s + "/skills/review-strict/references/deep-modules.md"
      );
      "${dir}/skills/algorithmic-art/SKILL.md".text = builtins.readFile (
        s + "/skills/algorithmic-art/SKILL.md"
      );
      "${dir}/skills/algorithmic-art/LICENSE.txt".text = builtins.readFile (
        s + "/skills/algorithmic-art/LICENSE.txt"
      );
      "${dir}/skills/algorithmic-art/templates/generator_template.js".text = builtins.readFile (
        s + "/skills/algorithmic-art/templates/generator_template.js"
      );
      "${dir}/skills/algorithmic-art/templates/viewer.html".text = builtins.readFile (
        s + "/skills/algorithmic-art/templates/viewer.html"
      );
      "${dir}/skills/conflict-resolver/SKILL.md".text = builtins.readFile (
        s + "/skills/conflict-resolver/SKILL.md"
      );
      "${dir}/skills/conflict-resolver/evals/evals.json".text = builtins.readFile (
        s + "/skills/conflict-resolver/evals/evals.json"
      );
      "${dir}/skills/conflict-resolver/scripts/detect.sh" = {
        source = s + "/skills/conflict-resolver/scripts/detect.sh";
        executable = true;
      };
      "${dir}/skills/conflict-resolver/scripts/resolve.sh" = {
        source = s + "/skills/conflict-resolver/scripts/resolve.sh";
        executable = true;
      };
      "${dir}/skills/conflict-resolver/scripts/resolve-all.sh" = {
        source = s + "/skills/conflict-resolver/scripts/resolve-all.sh";
        executable = true;
      };
      "${dir}/skills/conflict-resolver/scripts/show-conflict.sh" = {
        source = s + "/skills/conflict-resolver/scripts/show-conflict.sh";
        executable = true;
      };
      "${dir}/skills/skill-creator/SKILL.md".text = builtins.readFile (
        s + "/skills/skill-creator/SKILL.md"
      );
      "${dir}/skills/skill-creator/LICENSE.txt".text = builtins.readFile (
        s + "/skills/skill-creator/LICENSE.txt"
      );
      "${dir}/skills/skill-creator/agents/analyzer.md".text = builtins.readFile (
        s + "/skills/skill-creator/agents/analyzer.md"
      );
      "${dir}/skills/skill-creator/agents/comparator.md".text = builtins.readFile (
        s + "/skills/skill-creator/agents/comparator.md"
      );
      "${dir}/skills/skill-creator/agents/grader.md".text = builtins.readFile (
        s + "/skills/skill-creator/agents/grader.md"
      );
      "${dir}/skills/skill-creator/references/schemas.md".text = builtins.readFile (
        s + "/skills/skill-creator/references/schemas.md"
      );
      "${dir}/skills/teach/SKILL.md".text = builtins.readFile (s + "/skills/teach/SKILL.md");
      "${dir}/skills/teach/MISSION-FORMAT.md".text = builtins.readFile (
        s + "/skills/teach/MISSION-FORMAT.md"
      );
      "${dir}/skills/teach/RESOURCES-FORMAT.md".text = builtins.readFile (
        s + "/skills/teach/RESOURCES-FORMAT.md"
      );
      "${dir}/skills/teach/LEARNING-RECORD-FORMAT.md".text = builtins.readFile (
        s + "/skills/teach/LEARNING-RECORD-FORMAT.md"
      );
      "${dir}/skills/teach/GLOSSARY-FORMAT.md".text = builtins.readFile (
        s + "/skills/teach/GLOSSARY-FORMAT.md"
      );
      "${dir}/skills/superplan/references/writing-style.md".text = builtins.readFile (
        s + "/skills/superplan/references/writing-style.md"
      );
      "${dir}/skills/review-strict/references/writing-style.md".text = builtins.readFile (
        s + "/skills/review-strict/references/writing-style.md"
      );
      "${dir}/skills/review-strict/scripts/reviewers.sh" = {
        source = s + "/skills/review-strict/scripts/reviewers.sh";
        executable = true;
      };
    }
    # Pi discovers coding-skills/rust recursively alongside its ../shared references.
    // builtins.removeAttrs (mkSharedSkills "${dir}/skills") [ "${dir}/skills/rust" ];

  forgeFiles = mkForgeFiles ".forge";
  piFiles = mkPiFiles ".pi/agent";
  codexProfiles = [
    ".codex"
    ".codex-personal"
    ".codex-work"
  ];
  mkCodexFiles =
    dir:
    (import ../../secrets/ai/codex {
      inherit lib mkSkillFiles dir;
    })
    // mkSharedSkills "${dir}/skills";
  codexFiles = lib.foldl lib.recursiveUpdate { } (map mkCodexFiles codexProfiles);
  # Grok profiles mirror the Claude personal/work split: each GROK_HOME gets
  # the same skills and rules, the fish functions gkp/gkw select the profile.
  grokProfiles = [
    ".grok"
    ".grok-personal"
    ".grok-work"
  ];
  mkGrokFiles =
    dir:
    (import ../../secrets/ai/grok {
      inherit mkSkillFiles dir;
    })
    // mkSharedSkills "${dir}/skills";
  grokFiles = lib.foldl lib.recursiveUpdate { } (map mkGrokFiles grokProfiles);
  # Antigravity CLI (agy) has no profile env var and stores its OAuth token in
  # the desktop keyring; each profile gets the same rules and skills, and the
  # fish functions agp/agw bind-mount the profile over ~/.gemini with bwrap
  # and bypass D-Bus so each profile keeps its own file-backed OAuth token.
  geminiSkillRoot = dir: "${dir}/config/skills";
  geminiProfiles = [
    ".gemini"
    ".gemini-personal"
    ".gemini-work"
  ];
  skillsIn =
    directory:
    lib.mapAttrs (name: _: directory + "/${name}") (
      lib.filterAttrs (
        name: type: type == "directory" && builtins.pathExists (directory + "/${name}/SKILL.md")
      ) (builtins.readDir directory)
    );
  codingSkillsDir = s + "/skills/coding-skills";
  # Keep the language bundles together in the store for their ../shared references.
  geminiSkillSources =
    skillsIn ../../secrets/ai/codex/skills
    // skillsIn (s + "/skills")
    // lib.mapAttrs (name: _: "${codingSkillsDir}/${name}") (skillsIn codingSkillsDir)
    // skillsIn sharedSkillsDir;
  mkGeminiFiles =
    dir:
    let
      root = geminiSkillRoot dir;
    in
    mkSkillFiles root geminiSkillSources
    // {
      "${root}/shared".source = "${codingSkillsDir}/shared";
      "${dir}/GEMINI.md".text = builtins.readFile ../../secrets/ai/AGENTS.md;
    };
  geminiFiles = lib.foldl lib.recursiveUpdate { } (map mkGeminiFiles geminiProfiles);
  # agentskills.io standard user path (Codex also scans ~/.agents/skills).
  # Default Claude Code path (~/.claude/skills) in addition to personal/work profiles.
  agentsSkillsFiles = mkSharedSkills ".agents/skills" // mkSharedSkills ".claude/skills";

  #claudeFiles = lib.foldl lib.recursiveUpdate {} (map mkClaudeFiles [".claude" ".claude-personal" ".claude-work"]);
  claudeFiles = lib.foldl lib.recursiveUpdate { } (
    map mkClaudeFiles [
      ".claude-personal"
      ".claude-work"
    ]
  );

  # Context-compression layer (Core + MCP) — installed from the upstream
  # prebuilt wheel; see ./headroom.nix for why source build is avoided.
  headroom = pkgs.python3Packages.callPackage ./headroom.nix { };

  # xAI Grok CLI (Grok Build) — pinned prebuilt static binary, not in nixpkgs;
  # see ./grok-build.nix for the artifact source and update procedure.
  grok-build = harnesses.grok;

  # Moonshot Kimi Code CLI — pinned prebuilt binary, not in nixpkgs;
  # see ./kimi-code.nix for the artifact source and update procedure.
  kimi-code = pkgs.callPackage ./kimi-code.nix { };
in
{
  home = {
    sessionVariables = lib.optionalAttrs (ollama_api_key != "") {
      OLLAMA_API_KEY = ollama_api_key;
    };
    activation = {
      # Remove recursive real skill dirs so home-manager can create directory
      # symlinks (Codex only loads skills whose top-level entry is a symlink).
      # Must run before checkLinkTargets: that phase cmps targets and fails when
      # a real skill dir still occupies a path that the new gen wants as a symlink.
      migrateSkillDirectories = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
        migrate=${../../secrets/ai/codex/migrate-skill-dirs.sh}
        home=${lib.escapeShellArg config.home.homeDirectory}
        shared_names=(${lib.escapeShellArgs sharedSkillNames})
        codex_names=(${
          lib.escapeShellArgs (
            builtins.attrNames (
              lib.filterAttrs (_: type: type == "directory") (builtins.readDir ../../secrets/ai/codex/skills)
            )
          )
        })
        grok_names=(${
          lib.escapeShellArgs [
            "analyse-perf"
            "analyse-tests"
            "analyze"
            "carryon"
            "document"
            "handoff"
            "implement"
            "pr-desc"
            "review-strict"
            "superplan"
            "teach"
            "weekly-report"
          ]
        })

        for root in ${lib.escapeShellArgs codexProfiles}; do
          $DRY_RUN_CMD ${pkgs.bash}/bin/bash "$migrate" "$home/$root/skills" "''${codex_names[@]}" "''${shared_names[@]}"
        done
        for root in ${lib.escapeShellArgs grokProfiles}; do
          $DRY_RUN_CMD ${pkgs.bash}/bin/bash "$migrate" "$home/$root/skills" "''${grok_names[@]}" "''${shared_names[@]}"
        done
        for root in ${lib.escapeShellArgs (map geminiSkillRoot geminiProfiles)}; do
          $DRY_RUN_CMD ${pkgs.bash}/bin/bash "$migrate" "$home/$root" ${lib.escapeShellArgs (builtins.attrNames geminiSkillSources)}
        done
        for root in .agents/skills .claude/skills .claude-personal/skills .claude-work/skills ${lib.optionalString installForge ".forge/skills "}.pi/agent/skills; do
          $DRY_RUN_CMD ${pkgs.bash}/bin/bash "$migrate" "$home/$root" "''${shared_names[@]}"
        done
      '';

      mergePiSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        settings_file=${lib.escapeShellArg "${config.home.homeDirectory}/.pi/agent/settings.json"}
        if [[ -n "''${DRY_RUN:-}" ]]; then
          echo "Would merge managed Pi model cycle into $settings_file"
        else
          settings_dir="$(${pkgs.coreutils}/bin/dirname "$settings_file")"
          ${pkgs.coreutils}/bin/mkdir -p "$settings_dir"
          tmp_file="$(${pkgs.coreutils}/bin/mktemp --tmpdir="$settings_dir" .settings.json.XXXXXX)"
          trap '${pkgs.coreutils}/bin/rm -f "$tmp_file"' EXIT
          if [[ -f "$settings_file" ]]; then
            ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$settings_file" ${piManagedSettings} > "$tmp_file"
          else
            ${pkgs.jq}/bin/jq . ${piManagedSettings} > "$tmp_file"
          fi
          ${pkgs.coreutils}/bin/chmod 600 "$tmp_file"
          ${pkgs.coreutils}/bin/mv "$tmp_file" "$settings_file"
          trap - EXIT
        fi
      '';
    };

    packages =
      (with pkgs; [
        bubblewrap
        (writeShellApplication {
          name = "analyse-photos";
          runtimeInputs = [
            python3
            exiftool
            imagemagick
            tesseract
            zbar
          ];
          text = ''exec python3 -I ${../../secrets/agent-tools/tools/analyse-photos} "$@"'';
        })
        (writeShellApplication {
          name = "compress-pdf";
          runtimeInputs = [ python3 qpdf poppler-utils ];
          text = ''exec python3 -I ${../../secrets/agent-tools/tools/compress-pdf} "$@"'';
        })
        llm
        python3Packages.huggingface-hub # huggingface-cli
        gorilla-cli
        harnesses.claude
        harnesses.codex
        harnesses.pi
        ccstatusline.packages.${system}.default
        nixEverywherePackage
        claude-monitor
        opencode
        headroom
        grok-build
        kimi-code
        harnesses.coderabbit
        llm-agents-nix.packages.${system}.dsh
        llm-agents-nix.packages.${system}.herdr
        llm-agents-nix.packages.${system}.crush
        llm-agents-nix.packages.${system}.copilot-cli
        harnesses.agy
        llm-agents-nix.packages.${system}.voxtype
        llm-agents-nix.packages.${system}.chatgpt
        (lib.lowPrio sox)
      ])
      ++ lib.optionals installForge [
        harnesses.forge
      ]
      ++ lib.optionals installEnnio [
        ennio.packages.${system}.ennio
        # crane's buildPackage runs cargo test in a sandbox with no git or tmux,
        # which the node tests require. Those tests already run on the host.
        (ennio.packages.${system}.ennio-node.overrideAttrs (_: {
          doCheck = false;
        }))
      ]
      ++ lib.optionals installLmstudio [ pkgs.lmstudio ];
    file =
      claudeFiles
      // (lib.optionalAttrs installForge forgeFiles)
      // piFiles
      // codexFiles
      // grokFiles
      // geminiFiles
      // agentsSkillsFiles
      // {
        ".config/opencode/opencode.json".text = builtins.toJSON {
          "$schema" = "https://opencode.ai/config.json";
          provider = {
            anthropic = { };
            openai = { };
            ollama = {
              npm = "@ai-sdk/openai-compatible";
              name = "Ollama (local)";
              options = {
                baseURL = "http://127.0.0.1:11434/v1";
              };
              models = {
                "qwen3.6" = {
                  name = "Qwen 3.6";
                };
                "qwen3.8:27b" = {
                  name = "Qwen 3.8 27B";
                };
                "qwen4:35b-a3b" = {
                  name = "Qwen4 35B A3B";
                };
              };
            };
            colibri = {
              npm = "@ai-sdk/openai-compatible";
              name = "Colibri (local)";
              options = {
                baseURL = "http://127.0.0.1:8000/v1";
              };
              models = {
                "glm-5.2-colibri" = {
                  name = "GLM-5.2 (local)";
                };
              };
            };
          };
          model = "anthropic/claude-sonnet-4-20250514";
        };
        # Pi ships no local provider; custom ones come from this file. The endpoint
        # is the llama-server unit in hosts/common/ai.nix, and `id` must match the
        # --alias it serves under. llama.cpp rejects the `developer` role and
        # `reasoning_effort`; --reasoning-format deepseek returns the model's
        # thinking as `reasoning_content`, which is why `reasoning` is set anyway.
        # contextWindow tracks the unit's -c, not the model's native 196608.
        ".pi/agent/models.json".text = builtins.toJSON {
          providers = {
            llamacpp = {
              baseUrl = "http://127.0.0.1:8080/v1";
              api = "openai-completions";
              apiKey = "llamacpp";
              compat = {
                supportsDeveloperRole = false;
                supportsReasoningEffort = false;
              };
              models = [
                {
                  id = "minimax-m2.7";
                  name = "MiniMax M2.7 (local)";
                  reasoning = true;
                  input = [ "text" ];
                  contextWindow = 32768;
                }
              ];
            };
            # The colibri unit in hosts/common/ai.nix. Its server accepts the
            # `developer` role and `reasoning_effort`, so no compat block;
            # thinking comes back as `reasoning_content`. contextWindow is
            # what the server reports on /v1/models.
            colibri = {
              baseUrl = "http://127.0.0.1:8000/v1";
              api = "openai-completions";
              apiKey = "colibri";
              models = [
                {
                  id = "glm-5.2-colibri";
                  name = "GLM-5.2 (colibri local)";
                  reasoning = true;
                  input = [ "text" ];
                  contextWindow = 131072;
                }
              ];
            };
            # The ollama unit in hosts/common/ai.nix, whose models are declared
            # in its loadModels. `id` is the ollama tag, colon included; pi
            # matches a pattern against model ids before it splits a trailing
            # colon off as a thinking level, so the tag survives intact.
            #
            # Only the two upstream Qwen models include vision projectors.
            # contextWindow tracks OLLAMA_CONTEXT_LENGTH on the unit.
            #
            # Cloud models are the ollama-cloud provider below. The local daemon
            # ignores the client bearer, so a :cloud tag from this provider 401s.
            ollama = {
              baseUrl = "http://127.0.0.1:11434/v1";
              api = "openai-completions";
              apiKey = "ollama";
              models = [
                {
                  id = "qwen3.8:27b";
                  name = "Qwen 3.8 27B (ollama local)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 65536;
                }
                {
                  id = "qwen4:35b-a3b";
                  name = "Qwen4 35B A3B (ollama local)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 65536;
                }
                {
                  id = "orcarouter/Qwen4-35B-A3B-abliterated:latest";
                  name = "Qwen4 35B A3B Abliterated (OrcaRouter, ollama local)";
                  reasoning = true;
                  input = [ "text" ];
                  contextWindow = 65536;
                }
              ];
            };
            # Pi treats OPENROUTER_API_KEY as a login and lists the whole
            # catalog. This home still exports that key for other tools.
            # Point Pi at a variable that is never set so the catalog stays hidden.
            openrouter = {
              apiKey = "$PI_OPENROUTER_DISABLED";
            };
            # The OpenRouter models wanted, without the catalog: a `models`
            # entry under `openrouter` would only add to it. Pi applies its
            # OpenRouter handling (reasoning format, reported cost, session
            # affinity) to any openrouter.ai baseUrl, not only to that id.
            # Ids, windows, inputs and prices are from
            # https://openrouter.ai/api/v1/models. Prices are USD per million
            # tokens.
            "openrouter-picks" = {
              baseUrl = "https://openrouter.ai/api/v1";
              api = "openai-completions";
              apiKey = openrouterApiKey;
              models = [
                {
                  id = "moonshotai/kimi-k3.1-pro";
                  name = "Kimi K3.1 Pro (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 2.0;
                    output = 10.0;
                    cacheRead = 0.2;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "moonshotai/kimi-k3.2-flash";
                  name = "Kimi K3.2 Flash (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 0.3;
                    output = 1.2;
                    cacheRead = 0.006;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "meta/muse-spark-open";
                  name = "Muse Spark Open (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  # The serving provider's 1M, not the listed 1048576.
                  contextWindow = 1000000;
                  cost = {
                    input = 1.25;
                    output = 4.25;
                    cacheRead = 0.15;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "meta/muse-wonder";
                  name = "Muse Wonder (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 4.0;
                    output = 20.0;
                    cacheRead = 0.2;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "meta/muse-ember-1.1";
                  name = "Muse Ember 1.1 (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 0.07;
                    output = 0.35;
                    cacheRead = 0.002;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "z-ai/glm-5.3";
                  name = "GLM-5.3 (OpenRouter)";
                  reasoning = true;
                  input = [ "text" ];
                  contextWindow = 1048576;
                  cost = {
                    input = 0.0699;
                    output = 1.4;
                    cacheRead = 0.0689;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "z-ai/glm-5.3-flash";
                  name = "GLM-5.3 Flash (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 0.042;
                    output = 0.184;
                    cacheRead = 0.041;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "z-ai/glm-5.3-flashx";
                  name = "GLM-5.3 FlashX (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 0.37;
                    output = 1.25;
                    cacheRead = 0.075;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "deepseek/deepseek-v4.1-flash";
                  name = "DeepSeek V4.1 Flash (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 0.0507;
                    output = 0.2028;
                    cacheRead = 0.001014;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "deepseek/deepseek-v4.1-flash-1017";
                  name = "DeepSeek V4.1 Flash 1017 (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 0.15;
                    output = 0.60;
                    cacheRead = 0.003;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "deepseek/deepseek-v4.1-flash-1214";
                  name = "DeepSeek V4.1 Flash 1214 (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 0.034;
                    output = 0.60;
                    cacheRead = 0.0165;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "google/gemini-4-neon";
                  name = "Gemini 4 Neon (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 3.0;
                    output = 15.0;
                    cacheRead = 0.15;
                    cacheWrite = 0.0833333333333333;
                  };
                }
                {
                  id = "tencent/hy4-flash";
                  name = "Hy4 Flash (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 0.035;
                    output = 0.1405;
                    cacheRead = 0.0015;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "tencent/hy4.1-flash";
                  name = "Hy4.1 Flash (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 0.035;
                    output = 0.1405;
                    cacheRead = 0.0015;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "qwen/qwen4-max";
                  name = "Qwen4 Max (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1000000;
                  cost = {
                    input = 1.425;
                    output = 4.275;
                    cacheRead = 0.07125;
                    cacheWrite = 1.78125;
                  };
                }
                {
                  id = "qwen/qwen3.5-397b-a17b";
                  name = "Qwen3.5 397B A17B (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 262144;
                  cost = {
                    input = 0.5;
                    output = 3.6;
                    cacheRead = 0.3;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "amazon/ergo-1.0";
                  name = "Ergo 1.0 (OpenRouter)";
                  reasoning = true;
                  input = [ "text" ];
                  contextWindow = 1048576;
                  maxTokens = 131072;
                  cost = {
                    input = 1.0;
                    output = 3.0;
                    cacheRead = 0.03;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "mistralai/mistral-5-flash";
                  name = "Mistral 5 Flash (OpenRouter)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  maxTokens = 262144;
                  # Pi treats xhigh/max as opt-in. No map → --thinking xhigh
                  # clamps to high and collect discards the report.
                  thinkingLevelMap = {
                    xhigh = "xhigh";
                    max = "max";
                  };
                  cost = {
                    input = 0.084;
                    output = 0.24;
                    cacheRead = 0.01;
                    cacheWrite = 0.0;
                  };
                }
              ];
            };
            # Cloud ids have no :cloud suffix. A :cloud tag through the local
            # ollama provider 401s: the daemon ignores the client bearer.
            "ollama-cloud" = {
              baseUrl = "https://ollama.com/v1";
              api = "openai-completions";
              apiKey = ollamaCloudApiKey;
              models = [
                {
                  id = "glm-5.4";
                  name = "GLM-5.4 (Ollama Cloud)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 1.40;
                    output = 4.40;
                    cacheRead = 0.26;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "ergo";
                  name = "Ergo (Ollama Cloud)";
                  reasoning = true;
                  input = [ "text" ];
                  contextWindow = 1048576;
                  cost = {
                    input = 1.10;
                    output = 3.30;
                    cacheRead = 0.033;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "hy4";
                  name = "Hy4 (Ollama Cloud)";
                  reasoning = true;
                  # Library tag: vision, tools, thinking, cloud. 774B MoE.
                  input = [
                    "text"
                    "image"
                  ];
                  # Published 1M window. Prices are USD per million tokens.
                  contextWindow = 1000000;
                  cost = {
                    input = 0.834;
                    output = 2.501;
                    cacheRead = 0.042;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "inkling-2-small";
                  name = "Inkling 2 Small (Ollama Cloud)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 0.30;
                    output = 1.00;
                    cacheRead = 0.03;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "kimi-k3.1-pro";
                  name = "Kimi K3.1 Pro (Ollama Cloud)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1048576;
                  cost = {
                    input = 2.00;
                    output = 10.00;
                    cacheRead = 0.20;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "minimax-m3.1-flash";
                  name = "MiniMax M3.1 Flash (Ollama Cloud)";
                  reasoning = true;
                  input = [
                    "text"
                    "image"
                  ];
                  contextWindow = 1000000;
                  cost = {
                    input = 0.15;
                    output = 0.60;
                    cacheRead = 0.015;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "deepseek-v4.1-flash";
                  name = "DeepSeek V4.1 Flash (Ollama Cloud)";
                  reasoning = true;
                  # Library tag: vision, tools, thinking, cloud. 763B MoE.
                  input = [
                    "text"
                    "image"
                  ];
                  # Published 1M window. Prices are USD per million tokens at
                  # Ollama's peak rate; off-peak is half of each.
                  contextWindow = 1000000;
                  cost = {
                    input = 0.30;
                    output = 1.20;
                    cacheRead = 0.006;
                    cacheWrite = 0.0;
                  };
                }
                {
                  id = "glm-5.3";
                  name = "GLM-5.3 (Ollama Cloud)";
                  reasoning = true;
                  # Library tag is text-only: tools, thinking, cloud. No vision.
                  input = [ "text" ];
                  # Published 1M window. Prices are USD per million tokens.
                  # Ollama lists input, cached read, and output; no cache-write price.
                  contextWindow = 1000000;
                  cost = {
                    input = 1.40;
                    output = 4.40;
                    cacheRead = 0.26;
                    cacheWrite = 0.0;
                  };
                }
              ];
            };
          };
        };
        # Host-wide agent tool store; see secrets/agent-tools/tool-metadata.md.
        # A whole-directory link, so a new tool needs no entry here — only a
        # `git add` and a rebuild.
        "agent-tools".source = ../../secrets/agent-tools;
        # CODERABBIT PLUGIN CACHE
        ".claude/plugins/cache/claude-plugins-official/coderabbit/1.0.0/.claude-plugin/plugin.json".text =
          builtins.readFile
            (s + "/plugins/coderabbit/plugin.json");
        ".claude/plugins/cache/claude-plugins-official/coderabbit/1.0.0/commands/review.md".text =
          builtins.readFile
            (s + "/plugins/coderabbit/commands/review.md");
        ".claude/plugins/cache/claude-plugins-official/coderabbit/1.0.0/agents/code-reviewer.md".text =
          builtins.readFile
            (s + "/plugins/coderabbit/agents/code-reviewer.md");
        ".claude/plugins/cache/claude-plugins-official/coderabbit/1.0.0/skills/code-review/SKILL.md".text =
          builtins.readFile
            (s + "/plugins/coderabbit/skills/code-review/SKILL.md");
        ".claude/plugins/cache/claude-plugins-official/coderabbit/1.0.0/skills/autofix/SKILL.md".text =
          builtins.readFile
            (s + "/plugins/coderabbit/skills/autofix/SKILL.md");
        ".claude/plugins/cache/claude-plugins-official/coderabbit/1.0.0/skills/autofix/github.md".text =
          builtins.readFile
            (s + "/plugins/coderabbit/skills/autofix/github.md");
      };
  };
}
