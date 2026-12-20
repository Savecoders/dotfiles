-- ▗▖  ▗▖▗▖  ▗▖▗▄▄▄▖▗▄▄▄ ▗▄▄▄▖  ▗▄▖
-- ▐▛▚▖▐▌▐▌  ▐▌  █  ▐▌  █  █  ▐▌ ▐▌
-- ▐▌ ▝▜▌▐▌  ▐▌  █  ▐▌  █  █  ▐▛▀▜▌
-- ▐▌  ▐▌ ▝▚▞▘ ▗▄█▄▖▐▙▄▄▀▗▄█▄▖▐▌ ▐▌

-- Please See https://wiki.hyprland.org/Nvidia/
-- Auto-detect NVIDIA driver so AMD/Intel-only machines stay unaffected.

local function has_nvidia()
	local f = io.open("/proc/driver/nvidia/version", "r")
	if f then
		f:close()
		return true
	end
	local m = io.open("/sys/module/nvidia/version", "r")
	if m then
		m:close()
		return true
	end
	return false
end

if has_nvidia() then
	hl.env("LIBVA_DRIVER_NAME", "nvidia")
	hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
	hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
	hl.env("NVD_BACKEND", "direct")
end
