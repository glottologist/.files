function agp --description "Antigravity (agy) personal profile"
    set -l profile "$HOME/.gemini-personal"
    set -l xdg_config_home "$XDG_CONFIG_HOME"
    if test -z "$xdg_config_home"
        set xdg_config_home "$HOME/.config"
    end
    set -l xdg_target "$xdg_config_home/antigravity"
    set -l xdg_profile "$profile/xdg-config"
    command mkdir -p -m 700 -- "$profile" "$xdg_profile" "$HOME/.gemini" "$xdg_target"; or return
    set -l skill_mounts
    for skill in "$HOME/.gemini/skills"/*
        set -l name (path basename "$skill")
        if test -f "$skill/SKILL.md"; and not test -f "$profile/skills/$name/SKILL.md"
            set -a skill_mounts --ro-bind "$skill" "$HOME/.gemini/skills/$name"
        end
    end
    command bwrap \
        --die-with-parent \
        --dev-bind / / \
        --bind "$profile" "$HOME/.gemini" \
        $skill_mounts \
        --bind "$xdg_profile" "$xdg_target" \
        --setenv DBUS_SESSION_BUS_ADDRESS unix:path=/dev/null \
        -- agy $argv
end
