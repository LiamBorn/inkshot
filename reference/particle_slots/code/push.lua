-- Pushes code/new/* (served by server.py on 8841) into the WIP place, Edit mode, via execute_luau.
-- Aborts before writing anything if a Studio source is not the expected "before" (a sync or another
-- session changed it) or a download does not match the local checksum. Every new source must compile.
local HttpService = game:GetService("HttpService")
local ScriptEditorService = game:GetService("ScriptEditorService")

local function cs(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local fx = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController
local items = {
	{ inst = fx.Particles, file = "Particles.lua", before = 3043119821, after = 4062046764 },
	{ inst = game.ServerStorage.Tests.AudioFX["FxUnits.spec"], file = "FxUnits.spec.lua", before = 504447852, after = 3901049167 },
	{ inst = fx, file = "FXController.lua", before = 2098274399, after = 266023736 },
}

local fetched = {}
for _, item in items do
	local current = cs(item.inst.Source)
	if current ~= item.before then
		return "ABORT: " .. item.file .. " is " .. current .. " in Studio, expected " .. item.before
	end
	local body = HttpService:GetAsync("http://127.0.0.1:8841/" .. item.file)
	if cs(body) ~= item.after then
		return "ABORT: download of " .. item.file .. " is " .. cs(body) .. ", expected " .. item.after
	end
	local fn, err = loadstring(body)
	if fn == nil then
		return "ABORT: " .. item.file .. " does not compile: " .. tostring(err)
	end
	fetched[item.file] = body
end

local out = {}
for _, item in items do
	ScriptEditorService:UpdateSourceAsync(item.inst, function()
		return fetched[item.file]
	end)
	table.insert(out, item.file .. " -> " .. cs(item.inst.Source))
end
return table.concat(out, "\n")
