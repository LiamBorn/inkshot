--!strict
-- own-textures: switch ON = the game's own swirl / speck / teardrop images (ShotVfxConfig attribute OwnTextures = true; no code change). Edit.
local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function once(s: string, old: string, new: string): string
	local i, j = string.find(s, old, 1, true)
	assert(i ~= nil and j ~= nil, "anchor missing: " .. string.sub(old, 1, 60))
	assert(string.find(s, old, j + 1, true) == nil, "anchor matches twice: " .. string.sub(old, 1, 60))
	return string.sub(s, 1, i - 1) .. new .. string.sub(s, j + 1)
end
local SES = game:GetService("ScriptEditorService")
local target = game:GetService("ReplicatedStorage").Shared.Config.ShotVfxConfig
local live = target.Source
local h = sum(live)
assert(h == 141511969, "switch_on: ShotVfxConfig is " .. h .. ", expected 141511969 (the attribute switch; re-read first)")
target:SetAttribute("OwnTextures", true)
return "switch_on: ShotVfxConfig attribute OwnTextures = " .. tostring(target:GetAttribute("OwnTextures")) .. " (applies from the next client start / Play)"
