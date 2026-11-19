-- own-textures push 4 (round 8 follow-up, run 04:48-04:49Z): the splat's own image becomes the reworked goo look.
-- ShotVfxConfig 2406282696 -> 3802055315: OWN_IMAGES.Splat 95095001933723 (bubble look, superseded) -> 96352458267527.
-- (the exact block that ran, without its image probe)
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local SES = game:GetService("ScriptEditorService")
local target = game:GetService("ReplicatedStorage").Shared.Config.ShotVfxConfig
local live = target.Source
local h = sum(live)
if h ~= 3802055315 then
	assert(h == 2406282696, "push4: ShotVfxConfig is " .. h .. ", expected 2406282696")
	local old = '\tSplat = "rbxassetid://95095001933723", -- 4x4 glossy toon ink splash (own_textures/art/ink_splat.png)\n'
	local new = '\tSplat = "rbxassetid://96352458267527", -- 4x4 glossy toon ink splash (own_textures/art/ink_splat.png)\n'
	local i, j = string.find(live, old, 1, true)
	assert(i ~= nil and j ~= nil and string.find(live, old, j + 1, true) == nil, "push4: anchor not unique")
	local out = string.sub(live, 1, i - 1) .. new .. string.sub(live, j + 1)
	assert(sum(out) == 3802055315, "push4: result " .. sum(out))
	assert(loadstring(out) ~= nil, "push4: does not compile")
	SES:UpdateSourceAsync(target, function() return out end)
	assert(sum(target.Source) == 3802055315, "push4: write did not land")
end
return "push4: ShotVfxConfig " .. h .. " -> " .. sum(target.Source)
