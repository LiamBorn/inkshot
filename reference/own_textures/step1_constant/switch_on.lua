--!strict
-- own-textures: switch ON = the game's own swirl / speck / teardrop images (ShotVfxConfig OWN_TEXTURES = true). Edit, under .studio_lock.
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
local FROM, TO = 4160305808, 2847674243
local live = target.Source
local h = sum(live)
if h == TO then
	return "switch_on: already done (" .. h .. ")"
end
assert(h == FROM, "switch_on: ShotVfxConfig is " .. h .. ", expected " .. FROM .. " (someone changed it: re-read first)")
local out = live
out = once(out, [=[
local OWN_TEXTURES = false
]=], [=[
local OWN_TEXTURES = true
]=])
assert(sum(out) == TO, "switch_on: result " .. sum(out) .. " ~= " .. TO)
local fn, err = loadstring(out)
assert(fn ~= nil, "switch_on: does not compile: " .. tostring(err))
SES:UpdateSourceAsync(target, function()
	return out
end)
assert(sum(target.Source) == TO, "switch_on: write did not land")

return "switch_on: ShotVfxConfig " .. FROM .. " -> " .. sum(target.Source) .. " (" .. #target.Source .. " B)"
