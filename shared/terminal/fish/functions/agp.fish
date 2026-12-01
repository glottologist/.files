function agp --description "Antigravity (agy) personal profile"
    set -l profile "$HOME/.gemini-personal"
    set -l xdg_config_home "$XDG_CONFIG_HOME"
    if test -z "$xdg_config_home"
        set xdg_config_home "$HOME/.config"
    end
    set -l xdg_target "$xdg_config_home/antigravity"
    set -l xdg_profile "$profile/xdg-config"
    command mkdir -p -m 700 -- "$profile" "$xdg_profile" "$HOME/.gemini" "$xdg_target"; or return
    command bwrap \
        --die-with-parent \
        --dev-bind / / \
        --bind "$profile" "$HOME/.gemini" \
        --bind "$xdg_profile" "$xdg_target" \
        --setenv DBUS_SESSION_BUS_ADDRESS unix:path=/dev/null \
        -- agy $argv
end
