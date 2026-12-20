--  ▗▄▖ ▗▖ ▗▖▗▄▄▄▖▗▄▖  ▗▄▄▖▗▄▄▄▖▗▄▖ ▗▄▄▖▗▄▄▄▖
-- ▐▌ ▐▌▐▌ ▐▌  █ ▐▌ ▐▌▐▌     █ ▐▌ ▐▌▐▌ ▐▌ █
-- ▐▛▀▜▌▐▌ ▐▌  █ ▐▌ ▐▌ ▝▀▚▖  █ ▐▛▀▜▌▐▛▀▚▖ █
-- ▐▌ ▐▌▝▚▄▞▘  █ ▝▚▄▞▘▗▄▄▞▘  █ ▐▌ ▐▌▐▌ ▐▌ █

-- See https://wiki.hypr.land/Configuring/Monitors/

-- Autostart necessary processes (guarded against duplicate launches on systemd/NixOS hosts)
hl.on("hyprland.start", function()
	-- Vicinae (skip if already running or enabled/active via systemd user unit)
	hl.exec_cmd("sh -c 'if ! pgrep -x vicinae >/dev/null 2>&1 && ! (command -v systemctl >/dev/null 2>&1 && (systemctl --user is-active --quiet vicinae.service 2>/dev/null || systemctl --user is-enabled --quiet vicinae.service 2>/dev/null)); then vicinae server & fi'")

	-- Wallpaper Daemon (awww / swww)
	hl.exec_cmd("sh -c 'if ! pgrep -x awww-daemon >/dev/null 2>&1 && ! pgrep -x swww-daemon >/dev/null 2>&1; then (awww-daemon || swww-daemon) & fi'")
	hl.exec_cmd("sh -c 'sleep 0.5 && if command -v awww >/dev/null 2>&1; then (awww restore || (if [ -f ~/.current.wall ]; then awww img ~/.current.wall; fi)); elif command -v swww >/dev/null 2>&1 && [ -f ~/.current.wall ]; then swww img ~/.current.wall; fi' &")

	-- Quickshell Desktop Shell (skip if already running or enabled/active via systemd user unit)
	hl.exec_cmd("sh -c 'if ! pgrep -x qs >/dev/null 2>&1 && ! pgrep -x quickshell >/dev/null 2>&1 && ! (command -v systemctl >/dev/null 2>&1 && (systemctl --user is-active --quiet quickshell.service 2>/dev/null || systemctl --user is-enabled --quiet quickshell.service 2>/dev/null)); then env MALLOC_CONF=\"thp:never,narenas:4,dirty_decay_ms:2000,muzzy_decay_ms:2000\" QSG_USE_SIMPLE_ANIMATION_DRIVER=1 QT_WAYLAND_DISABLE_WINDOWDECORATION=1 qs & fi'")
end)
