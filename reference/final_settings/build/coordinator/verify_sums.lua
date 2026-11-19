-- Lead check (2026-11-02): bytes + checksum ((h*31+byte) mod 2^32) of every FinalSettings script in Studio,
-- after the touch-header (fs-screen), FitLine (fs-rows) and D17 FPS-pill (fs-systems) pushes. Read-only.
local NAMES = {
	SettingsFinal = true, FinalLayout = true, FinalRows = true, SettingsInk = true, SettingsMotion = true, StandIn = true,
	DisplaySettingsController = true, FpsCounter = true, UiScaler = true, Shadows = true,
	["SettingsFinal.spec"] = true, ["FinalRows.spec"] = true, ["SettingsInk.spec"] = true, ["FpsCounter.spec"] = true,
}
local function sum(src: string): (number, number)
	local h = 0
	for i = 1, #src do
		h = (h * 31 + string.byte(src, i)) % 4294967296
	end
	return #src, h
end
local out = {}
for _, root in { game:GetService("StarterPlayer"), game:GetService("ServerStorage"), game:GetService("ReplicatedStorage") } do
	for _, d in root:GetDescendants() do
		if d:IsA("LuaSourceContainer") and NAMES[d.Name] then
			local n, h = sum((d :: any).Source)
			table.insert(out, string.format("%-26s %7d %10d  %s", d.Name, n, h, d:GetFullName()))
		end
	end
end
table.sort(out)
return table.concat(out, "\n")
