-- (lead, 2026-10-16) HudRedesignCallouts.spec: its two as-drawn arc cases set NoTint = true on their own copy (the live
-- template paints the arc in the shooter's ink since fix6.lua; the as-drawn look stays a switch). Checksum-first.
local spec = game.ServerStorage.Tests.Hud:FindFirstChild("HudRedesignCallouts.spec")
local src = spec.Source
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return #s, h end
local n, h = sum(src)
if n ~= 54561 or h ~= 506272694 then return "HudRedesignCallouts.spec changed since the callouts push: " .. n .. "/" .. h end
local count = 0
local a = [[			local indicator = (root:FindFirstChild("IncomingShot") :: Instance):FindFirstChild("Indicator") :: ImageLabel
			local drawn = indicator.ImageColor3:ToHex()]]
local b = [[			local indicator = (root:FindFirstChild("IncomingShot") :: Instance):FindFirstChild("Indicator") :: ImageLabel
			indicator:SetAttribute("NoTint", true) -- (lead, 2026-10-16) the as-drawn switch (the live arc wears the shooter's ink)
			local drawn = indicator.ImageColor3:ToHex()]]
local out = ""
local pos = 1
while true do
	local i, j = string.find(src, a, pos, true)
	if not i then break end
	out ..= string.sub(src, pos, i - 1) .. b
	pos = j + 1
	count += 1
end
out ..= string.sub(src, pos)
if count ~= 2 then return "expected 2 matches, found " .. count end
local fn, err = loadstring(out)
if not fn then return "COMPILE ERROR " .. tostring(err) end
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function() return out end)
local n2, h2 = sum(spec.Source)
return "HudRedesignCallouts.spec " .. n .. "/" .. h .. " -> " .. n2 .. "/" .. h2
