-- ▗▖  ▗▖▗▖  ▗▖▗▄▄▄▖▗▄▄▄ ▗▄▄▄▖  ▗▄▖
-- ▐▛▚▖▐▌▐▌  ▐▌  █  ▐▌  █  █  ▐▌ ▐▌
-- ▐▌ ▝▜▌▐▌  ▐▌  █  ▐▌  █  █  ▐▛▀▜▌
-- ▐▌  ▐▌ ▝▚▞▘ ▗▄█▄▖▐▙▄▄▀▗▄█▄▖▐▌ ▐▌

-- Hardware-agnostic Multi-GPU & NVIDIA configuration for Hyprland.
-- See https://wiki.hyprland.org/Nvidia/ and https://wiki.hyprland.org/Configuring/Multi-GPU/
--
-- Dynamically resolves /dev/dri/cardN at every startup via /sys/class/drm
-- (never uses /dev/dri/by-path/pci-XXXX:XX:XX.X-card because AQ_DRM_DEVICES
-- splits on ':' and PCI addresses contain colons):
--   * Single-GPU host: leaves AQ_DRM_DEVICES untouched.
--   * Multi-GPU host with any external display connected to a discrete GPU:
--     sets that discrete GPU first in AQ_DRM_DEVICES to avoid double PCIe blit
--     copies on external monitors.
--   * Multi-GPU host without external displays on a discrete GPU (portable mode):
--     keeps the integrated/boot GPU first for battery life and avoids forcing
--     global NVIDIA GLX/VA-API on desktop applications.
-- Respects an existing AQ_DRM_DEVICES environment variable if already set.

local function read_file(path)
	local f = io.open(path, "r")
	if not f then
		return nil
	end
	local content = f:read("*a")
	f:close()
	return content
end

local function trim(s)
	return (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function list_dir(dir)
	local quoted = "'" .. dir:gsub("'", "'\\''") .. "'"
	local pipe = io.popen("ls -1 " .. quoted .. " 2>/dev/null")
	if not pipe then
		return {}
	end
	local entries = {}
	for line in pipe:lines() do
		if line ~= "" then
			entries[#entries + 1] = line
		end
	end
	pipe:close()
	return entries
end

local function is_internal_connector(name)
	return name:match("^eDP%-") ~= nil or name:match("^LVDS%-") ~= nil or name:match("^DSI%-") ~= nil
end

local function scan_drm(sysfs_drm)
	sysfs_drm = sysfs_drm or "/sys/class/drm"

	local entries = list_dir(sysfs_drm)
	local cards_by_name = {}
	local cards = {}

	for _, entry in ipairs(entries) do
		local card_num = entry:match("^card(%d+)$")
		if card_num then
			local uevent = read_file(sysfs_drm .. "/" .. entry .. "/device/uevent")
			if uevent then
				local driver = uevent:match("DRIVER=([^\r\n]+)")
				local pci_slot = uevent:match("PCI_SLOT_NAME=([^\r\n]+)")
				if driver and pci_slot and driver ~= "simpledrm" and driver ~= "vkms" and driver ~= "evdi" then
					local boot_vga = trim(read_file(sysfs_drm .. "/" .. entry .. "/device/boot_vga")) == "1"
					local is_igpu = (driver == "i915" or driver == "xe") or (driver == "amdgpu" and boot_vga)
					local is_dgpu = (driver == "nvidia") or (not is_igpu and not boot_vga)
					local card = {
						name = entry,
						num = tonumber(card_num) or 99,
						driver = driver,
						pci_slot = pci_slot,
						boot_vga = boot_vga,
						is_igpu = is_igpu,
						is_dgpu = is_dgpu,
						-- Always use colon-free /dev/dri/cardN resolved dynamically at boot
						-- because Aquamarine splits AQ_DRM_DEVICES on ':'.
						device_node = "/dev/dri/" .. entry,
						has_connected = false,
						has_external = false,
					}
					cards_by_name[entry] = card
					cards[#cards + 1] = card
				end
			end
		end
	end

	for _, entry in ipairs(entries) do
		local card_name, conn_name = entry:match("^(card%d+)%-([^/]+)$")
		local card = card_name and cards_by_name[card_name]
		if card and conn_name then
			local status = trim(read_file(sysfs_drm .. "/" .. entry .. "/status"))
			if status == "connected" then
				card.has_connected = true
				if not is_internal_connector(conn_name) then
					card.has_external = true
				end
			end
		end
	end

	table.sort(cards, function(a, b)
		return a.num < b.num
	end)
	return cards
end

local function select_gpu_env(cards, existing_aq_drm)
	local env = {}
	if #cards == 0 then
		return env
	end

	local primary = cards[1]
	if #cards == 1 then
		if primary.driver == "nvidia" then
			env.LIBVA_DRIVER_NAME = "nvidia"
			env.__GLX_VENDOR_LIBRARY_NAME = "nvidia"
			env.ELECTRON_OZONE_PLATFORM_HINT = "auto"
			env.NVD_BACKEND = "direct"
		end
		return env
	end

	-- Multi-GPU ordering:
	-- Promote any discrete GPU driving an external display to primary; otherwise keep boot/iGPU primary.
	local external_dgpus, other_dgpus, igpus = {}, {}, {}
	for _, card in ipairs(cards) do
		if card.is_dgpu then
			if card.has_external then
				external_dgpus[#external_dgpus + 1] = card
			else
				other_dgpus[#other_dgpus + 1] = card
			end
		else
			igpus[#igpus + 1] = card
		end
	end

	local ordered = {}
	local function append_all(list)
		for _, item in ipairs(list) do
			ordered[#ordered + 1] = item
		end
	end

	if #external_dgpus > 0 then
		append_all(external_dgpus)
		append_all(igpus)
		append_all(other_dgpus)
	else
		append_all(igpus)
		append_all(other_dgpus)
	end

	primary = ordered[1] or cards[1]

	if not existing_aq_drm or existing_aq_drm == "" then
		local paths = {}
		for _, card in ipairs(ordered) do
			if not card.device_node:find(":", 1, true) then
				paths[#paths + 1] = card.device_node
			end
		end
		if #paths > 0 then
			env.AQ_DRM_DEVICES = table.concat(paths, ":")
		end
	end

	-- Apply global NVIDIA GLX/VA-API env vars only when NVIDIA is the primary compositor GPU.
	-- In portable iGPU-primary mode, desktop apps stay on the iGPU while Vulkan/PRIME games
	-- still select the discrete NVIDIA GPU cleanly without draining battery or VRAM.
	if primary.driver == "nvidia" then
		env.LIBVA_DRIVER_NAME = "nvidia"
		env.__GLX_VENDOR_LIBRARY_NAME = "nvidia"
		env.ELECTRON_OZONE_PLATFORM_HINT = "auto"
		env.NVD_BACKEND = "direct"
	end

	return env, primary
end

if hl and hl.env then
	local ok, cards = pcall(scan_drm)
	if ok and cards then
		local env = select_gpu_env(cards, os.getenv("AQ_DRM_DEVICES"))
		for key, value in pairs(env) do
			hl.env(key, value)
		end
	end
end

return {
	scan_drm = scan_drm,
	select_gpu_env = select_gpu_env,
}
