-- ▗▄▄▄▖▗▖  ▗▖▗▖  ▗▖
-- ▐▌   ▐▛▚▖▐▌▐▌  ▐▌
-- ▐▛▀▀▘▐▌ ▝▜▌▐▌  ▐▌
-- ▐▙▄▄▖▐▌  ▐▌ ▝▚▞▘

-- See https://wiki.hypr.land/Configuring/Environment-variables/

hl.env("XCURSOR_SIZE", "24")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("HYPRCURSOR_SIZE", "24")

-- Multi-GPU (optional): uncomment and adjust card indices only if you need to pin a specific DRM device
-- hl.env("AQ_DRM_DEVICES", "/dev/dri/card1:/dev/dri/card0")

-- Wayland
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")

-- Themes
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("QT_LOGGING_RULES", "kf.config.core.warning=false;qt.qpa.*=false")
