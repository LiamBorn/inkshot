--!strict
-- own-textures rollback (round 8, audit shared#41): ShotVfxConfig back to before the switch (all or none), its "OwnTextures" attribute cleared, Audit/Gameplay OwnTextures.spec removed. Edit, under .studio_lock.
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
if h == 4040209759 then
	return "rollback: already done (" .. h .. ")"
end
local FROM_FINAL = {
	{ [=[
local SPLAT_FLIPBOOK = "rbxassetid://92734552606620"
-- (round 8, 2026-11-14, audit shared #41) the swirl ring, the specks and the teardrops below were other creators'
-- images. The game has its OWN replacements, original art drawn for it with the same frame layout, size, fade and
-- grey (reference/own_textures). The switch is this ModuleScript's attribute "OwnTextures", read once at require:
-- unset / false = the other creators' images (the look until the user picks), true = the game's own (from the next
-- client start).
local OWN_TEXTURES = script:GetAttribute("OwnTextures") == true
local PACK_TEXTURES = {
	Swirl = "rbxassetid://125371106485273", -- 4x4 swirl ring "Meh32" (purpl3_dev)
	Specs = "rbxassetid://13332328212", -- 4x4 spinning disc "3d coin" (PrimeVoxel)
	Drop = "rbxassetid://8271975883", -- teardrop "ShardDrop" (Yuruzuu)
}
local OWN_IMAGES = {
	Swirl = "rbxassetid://95788227612519", -- 4x4 swirling ink ring that breaks up (own_textures/art/ink_swirl.png)
	Specs = "rbxassetid://137879478941844", -- 4x4 spinning ink disc (ink_glint.png; the specks show frame 1)
	Drop = "rbxassetid://105343743930105", -- teardrop (ink_drop.png)
}
local TEXTURES = if OWN_TEXTURES then OWN_IMAGES else PACK_TEXTURES
local SWIRL_FLIPBOOK = TEXTURES.Swirl
local SPECS_FLIPBOOK = TEXTURES.Specs
local SHARD_DROP = TEXTURES.Drop
]=], [=[
local SPLAT_FLIPBOOK = "rbxassetid://92734552606620"
local SWIRL_FLIPBOOK = "rbxassetid://125371106485273" -- 4x4 swirl ring "Meh32" (purpl3_dev)
local SPECS_FLIPBOOK = "rbxassetid://13332328212" -- 4x4 spinning disc "3d coin" (PrimeVoxel)
local SHARD_DROP = "rbxassetid://8271975883" -- teardrop "ShardDrop" (Yuruzuu)
]=] },
	{ [=[

	-- (round 8, audit shared #41) the images that draw the swirl ring, the specks and the teardrops (the "OwnTextures"
	-- attribute, see the top of this file): Pack = the other creators' images, Own = the game's own replacements.
	OwnTextures = { Enabled = OWN_TEXTURES, Pack = PACK_TEXTURES, Own = OWN_IMAGES },

]=], [=[

]=] },
}
local FROM_STEP1 = {
	{ [=[
local SPLAT_FLIPBOOK = "rbxassetid://92734552606620"
-- (round 8, 2026-11-14, audit shared #41) the swirl ring, the specks and the teardrops below were other creators'
-- images. The game has its OWN replacements, original art drawn for it with the same frame layout, size, fade and
-- grey (reference/own_textures). OWN_TEXTURES false = the other creators' images (the look until the user picks),
-- true = the game's own.
local OWN_TEXTURES = false
local PACK_TEXTURES = {
	Swirl = "rbxassetid://125371106485273", -- 4x4 swirl ring "Meh32" (purpl3_dev)
	Specs = "rbxassetid://13332328212", -- 4x4 spinning disc "3d coin" (PrimeVoxel)
	Drop = "rbxassetid://8271975883", -- teardrop "ShardDrop" (Yuruzuu)
}
local OWN_IMAGES = {
	Swirl = "rbxassetid://95788227612519", -- 4x4 swirling ink ring that breaks up (own_textures/art/ink_swirl.png)
	Specs = "rbxassetid://137879478941844", -- 4x4 spinning ink disc (ink_glint.png; the specks show frame 1)
	Drop = "rbxassetid://105343743930105", -- teardrop (ink_drop.png)
}
local TEXTURES = if OWN_TEXTURES then OWN_IMAGES else PACK_TEXTURES
local SWIRL_FLIPBOOK = TEXTURES.Swirl
local SPECS_FLIPBOOK = TEXTURES.Specs
local SHARD_DROP = TEXTURES.Drop
]=], [=[
local SPLAT_FLIPBOOK = "rbxassetid://92734552606620"
local SWIRL_FLIPBOOK = "rbxassetid://125371106485273" -- 4x4 swirl ring "Meh32" (purpl3_dev)
local SPECS_FLIPBOOK = "rbxassetid://13332328212" -- 4x4 spinning disc "3d coin" (PrimeVoxel)
local SHARD_DROP = "rbxassetid://8271975883" -- teardrop "ShardDrop" (Yuruzuu)
]=] },
	{ [=[

	-- (round 8, audit shared #41) the images that draw the swirl ring, the specks and the teardrops (OWN_TEXTURES at
	-- the top of this file): Pack = the other creators' images, Own = the game's own replacements.
	OwnTextures = { Enabled = OWN_TEXTURES, Pack = PACK_TEXTURES, Own = OWN_IMAGES },

]=], [=[

]=] },
}
local chosen
if h == 141511969 then
	chosen = FROM_FINAL
elseif h == 4160305808 or h == 2847674243 then
	if h == 2847674243 then
		live = once(live, "local OWN_TEXTURES = true\n", "local OWN_TEXTURES = false\n")
	end
	chosen = FROM_STEP1
else
	error("rollback: ShotVfxConfig is " .. h .. ", none of 141511969 / 4160305808 / 2847674243 (re-read first)")
end
local out = live
for _, pair in chosen do
	out = once(out, pair[1], pair[2])
end
assert(sum(out) == 4040209759, "rollback: result " .. sum(out) .. " ~= 4040209759")
local fn, err = loadstring(out)
assert(fn ~= nil, "rollback: does not compile: " .. tostring(err))
SES:UpdateSourceAsync(target, function()
	return out
end)
assert(sum(target.Source) == 4040209759, "rollback: write did not land")
target:SetAttribute("OwnTextures", nil)
local tests = game:GetService("ServerStorage"):FindFirstChild("Tests")
local audit = tests and tests:FindFirstChild("Audit")
local folder = audit and audit:FindFirstChild("Gameplay")
local specScript = folder and folder:FindFirstChild("OwnTextures.spec")
if specScript ~= nil then
	-- the spec pins the switch: it goes with it (as the audit sessions' rollbacks remove theirs)
	assert(sum((specScript :: any).Source) == 2338088044, "OwnTextures.spec changed since the push: look before removing it")
	specScript:Destroy()
end
return "rollback: ShotVfxConfig -> " .. sum(target.Source) .. " (" .. #target.Source .. " B), attribute cleared, spec removed"
