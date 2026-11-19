-- motion v2 polish, fix round 1: Studio Edit-mode driver (served from localhost, loadstring'd by execute_luau).
-- D.check() -> live + work checksums and compile checks; D.modules(source) -> Before (live), After, MapCursor, MAP, Flight
local Http = game:GetService("HttpService")
local BASE = "http://127.0.0.1:8869/polish/fix1/"
local D = {}

local function checksum(s: string): string
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return #s .. " / " .. h
end
D.checksum = checksum

local function folder()
	return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController
end

local function spec()
	return game.ServerStorage.Tests.SuperJump.Map["MapDiorama.spec"]
end

function D.fetch(path: string): string
	return Http:GetAsync(BASE .. path)
end

function D.check(): string
	local out = {}
	table.insert(out, "live MapController " .. checksum(folder().Source))
	table.insert(out, "live MapCamera " .. checksum(folder().MapCamera.Source))
	table.insert(out, "live MapCursor " .. checksum(folder().MapCursor.Source))
	table.insert(out, "live spec " .. checksum(spec().Source))
	for _, name in { "work/MapCamera.lua", "work/MapController.lua", "work/MapDiorama.spec.lua" } do
		local source = D.fetch(name)
		local fn, err = loadstring(source)
		table.insert(out, name .. " " .. checksum(source) .. (if fn then " compiles" else " COMPILE ERROR " .. tostring(err)))
	end
	return table.concat(out, "\n")
end

-- a MapCamera module from source, with `script` attributes (LookTuning / LookStyle) for the rollbacks
function D.load(source: string, attrs: { [string]: any }?): any
	local fn, err = loadstring(source)
	if not fn then
		error(err)
	end
	local values = attrs or {}
	local stub = {
		GetAttribute = function(_, name: string): any
			return values[name]
		end,
	}
	setfenv(fn, setmetatable({ script = stub }, { __index = getfenv() }))
	return fn()
end

function D.modules(): (any, any, any, any, any)
	local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
	local fr = F.new()
	local Before = fr:Require(folder().MapCamera)
	local MapCursor = fr:Require(folder().MapCursor)
	local MAP = fr:Require(game.ReplicatedStorage.Shared.Config.PlayerConfig).SuperJump.Map
	local Flight = fr:Require(game.ReplicatedStorage.Shared.Config.CameraConfig).Flight
	local After = D.load(D.fetch("work/MapCamera.lua"))
	return Before, After, MapCursor, MAP, Flight
end

function D.measure(): any
	return loadstring(D.fetch("sim/measure_fix.lua"))()
end

return D
