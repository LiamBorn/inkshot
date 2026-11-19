-- FFA on Testing Map, live probe (2026-11-07). Paste into a temporary non-Archivable server Script during a playtest
-- (runtime scripts share the live service tables). It forces the next lobby-rotation round to FreeForAll on
-- TestingMap, then logs every completed spawn: where it landed (nearest free-for-all point), how long SpawnProtected
-- lasted and whether an attack ended it. Results go to ServerStorage attribute FfaProbe (JSON).
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local Services = game:GetService("ServerScriptService").Server.Services
local RotationService = require(Services.RotationService)
local RespawnService = require(Services.RespawnService)
local CharacterService = require(Services.CharacterService)
local WeaponService = require(Services.WeaponService)

local log = { Spawns = {}, Shots = 0, Errors = {} }
local function save()
	ServerStorage:SetAttribute("FfaProbe", HttpService:JSONEncode(log))
end

local function points(): { Vector3 }
	local map = workspace:FindFirstChild("ActiveMap")
	local spawns = map and map:FindFirstChild("Spawns")
	local folder = spawns and spawns:FindFirstChild("FreeForAll")
	local list = {}
	if folder then
		for _, p in folder:GetChildren() do
			if p:IsA("BasePart") then
				table.insert(list, p.Position + Vector3.new(0, p.Size.Y / 2, 0))
			end
		end
	end
	return list
end

RespawnService.Respawned:Connect(function(combatant)
	local id = combatant.Id
	local root = CharacterService:GetRootPart(id)
	local pos = root and root.Position or nil
	local nearest, best = nil, math.huge
	if pos then
		for i, top in points() do
			local d = (Vector3.new(top.X, 0, top.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
			if d < best then
				nearest, best = i, d
			end
		end
	end
	local entry = {
		Id = id,
		Player = combatant.Player ~= nil,
		At = os.clock(),
		Flat = math.floor(best * 10) / 10,
		Point = nearest,
		Y = pos and math.floor(pos.Y * 10) / 10 or nil,
		Protected = CharacterService:HasModifier(id, "SpawnProtected"),
	}
	table.insert(log.Spawns, entry)
	task.spawn(function()
		local t0 = os.clock()
		while CharacterService:HasModifier(id, "SpawnProtected") and os.clock() - t0 < 6 do
			task.wait(0.05)
		end
		entry.ProtectedFor = math.floor((os.clock() - t0) * 100) / 100
		save()
	end)
	save()
end)
WeaponService.ShotResolved:Connect(function()
	log.Shots += 1
end)

local ok, problem = pcall(function()
	local setOk, setWhy = RotationService:SetNextRound("TestingMap", "FreeForAll")
	local startOk, startWhy = RotationService:StartNextRound()
	log.Set = { setOk, setWhy }
	log.Start = { startOk, startWhy }
end)
if not ok then
	table.insert(log.Errors, tostring(problem))
end
save()
