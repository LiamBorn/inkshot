--!strict
-- own-textures push 2 (round 8, audit shared#41): the switch becomes ShotVfxConfig's attribute "OwnTextures" (audit-gameplay's pattern; unset = off = today). Edit, under .studio_lock.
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
if h == 141511969 then
	return "push2: already done (" .. h .. ")"
end
assert(h == 4160305808, "push2: ShotVfxConfig is " .. h .. ", expected 4160305808 (re-read first)")
local out = live
out = once(out, [=[
-- images. The game has its OWN replacements, original art drawn for it with the same frame layout, size, fade and
-- grey (reference/own_textures). OWN_TEXTURES false = the other creators' images (the look until the user picks),
-- true = the game's own.
local OWN_TEXTURES = false
]=], [=[
-- images. The game has its OWN replacements, original art drawn for it with the same frame layout, size, fade and
-- grey (reference/own_textures). The switch is this ModuleScript's attribute "OwnTextures", read once at require:
-- unset / false = the other creators' images (the look until the user picks), true = the game's own (from the next
-- client start).
local OWN_TEXTURES = script:GetAttribute("OwnTextures") == true
]=])
out = once(out, [=[

	-- (round 8, audit shared #41) the images that draw the swirl ring, the specks and the teardrops (OWN_TEXTURES at
	-- the top of this file): Pack = the other creators' images, Own = the game's own replacements.
]=], [=[

	-- (round 8, audit shared #41) the images that draw the swirl ring, the specks and the teardrops (the "OwnTextures"
	-- attribute, see the top of this file): Pack = the other creators' images, Own = the game's own replacements.
]=])
assert(sum(out) == 141511969, "push2: result " .. sum(out) .. " ~= 141511969")
local fn, err = loadstring(out)
assert(fn ~= nil, "push2: does not compile: " .. tostring(err))
SES:UpdateSourceAsync(target, function()
	return out
end)
assert(sum(target.Source) == 141511969, "push2: write did not land")
return "push2: ShotVfxConfig 4160305808 -> " .. sum(target.Source) .. " (" .. #target.Source .. " B), attribute OwnTextures = " .. tostring(target:GetAttribute("OwnTextures"))
