-- User-specific autostart and monitor overrides.
-- Default wildcard rule works on any monitor/GPU out of the box;
-- customize per-output rules or ICC profiles here if needed.

hl.monitor({
	output = "",
	mode = "preferred",
	position = "auto",
	scale = 1,
})

-- Example per-monitor override:
-- hl.monitor({
-- 	output = "eDP-1",
-- 	mode = "1920x1080@60",
-- 	position = "0x0",
-- 	scale = 1,
-- })
