-- Temporary server Script (non-Archivable) for the admin-code-review playtest. Results go to script attributes.
local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local S = game:GetService("ServerScriptService").Server.Services
local AdminService = require(S.AdminService)
local RespawnService = require(S.RespawnService)
local RotationService = require(S.RotationService)
local CharacterService = require(S.CharacterService)
local WeaponService = require(S.WeaponService)
local MovementValidationService = require(S.MovementValidationService)
local PowerEffects = require(S.AdminService.PowerEffects)

local log = {}
local t0 = os.clock()
local function note(s)
	table.insert(log, string.format("%.2f %s", os.clock() - t0, s))
	script:SetAttribute("Log", Http:JSONEncode(log))
end
local function trace(): string
	return (string.gsub(debug.traceback("", 3), "\n", " | "))
end

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
while player:GetAttribute("IsAdmin") ~= true do
	task.wait(0.2)
end
local function id(): number?
	return player:GetAttribute("CombatantId")
end
local function snap(tag: string)
	local cid = id()
	local loadout = cid and WeaponService:GetLoadout(cid)
	note(string.format(
		"%s: Deployed=%s IsDeployed=%s id=%s state=%s held=%s weapon=%s AdminWeapon=%s exempt=%s",
		tag,
		tostring(player:GetAttribute("Deployed")),
		tostring(RotationService:IsDeployed(player)),
		tostring(cid),
		tostring(cid and CharacterService:GetState(cid)),
		tostring(cid and RespawnService:IsHeld(cid)),
		tostring(loadout and loadout.WeaponId),
		tostring(player:GetAttribute("AdminWeapon")),
		tostring(cid and MovementValidationService:IsExempt(cid))
	))
end
local function run(name: string, args: { any })
	local r = AdminService:Dispatch(player, name, args)
	note(string.format("%s %s -> %s %s", name, Http:JSONEncode(args), tostring(r.Ok), tostring(r.Text)))
end

RotationService.DeployedChanged:Connect(function(p, d)
	if p == player then
		note("DeployedChanged " .. tostring(d) .. " " .. trace())
	end
end)
local originalSetHeld = RespawnService.SetHeld
RespawnService.SetHeld = function(self, cid, held)
	if cid == id() then
		note("SetHeld " .. tostring(held) .. " " .. trace())
	end
	return originalSetHeld(self, cid, held)
end
RespawnService.Respawned:Connect(function(c)
	if c.Player == player then
		note("Respawned id=" .. tostring(c.Id))
	end
end)

local live = PowerEffects.Live()
note("PowerEffects live=" .. tostring(live ~= nil) .. " started=" .. tostring(live and live:Inspect().Started))
note("InkSniper implemented=" .. tostring(WeaponService:IsImplemented("InkSniper")))
for _ = 1, 240 do -- a joinable round (up to 60 s)
	local phase = game.ReplicatedStorage:GetAttribute("MatchPhase")
	if phase == "Intro" or phase == "Playing" or phase == "FinalPhase" then
		break
	end
	task.wait(0.25)
end
note("phase " .. tostring(game.ReplicatedStorage:GetAttribute("MatchPhase")))
snap("start")
run("weapon", { "me", "InkSniper" }) -- lobby: one life
run("respawn", { "me" }) -- #1: the deploy
for _ = 1, 60 do
	task.wait(0.25)
	if player:GetAttribute("Deployed") == true then
		break
	end
end
task.wait(3)
snap("after respawn #1 (deploy)")
run("speed", { "me", 0.5 })
task.wait(0.3)
snap("speed 0.5")
run("speed", { "me", 2 })
task.wait(0.3)
snap("speed 2")
run("speed", { "me", 1 })
task.wait(0.3)
snap("speed 1")
run("respawn", { "me" }) -- #2
task.wait(3)
snap("after respawn #2")
run("respawn", { "me" }) -- #3
task.wait(3)
snap("after respawn #3")
-- the movement session went back to the lobby between its respawns: Lobby [L] = MatchService:LeaveMatch
local MatchService = require(S.MatchService)
local left, why = MatchService:LeaveMatch(player, MatchService:GetMatchId())
note("LeaveMatch -> " .. tostring(left) .. " " .. tostring(why))
task.wait(3)
snap("after Lobby L")
run("respawn", { "me" }) -- #4: deploy again
for _ = 1, 60 do
	task.wait(0.25)
	if player:GetAttribute("Deployed") == true then
		break
	end
end
task.wait(3)
snap("after respawn #4 (re-deploy)")
run("respawn", { "me" }) -- #5: in the round
task.wait(3)
snap("after respawn #5")
run("freezebots", { "on" })
task.wait(0.2)
local released = if live then live:PlayerLeft(player) else nil
note("PlayerLeft(sole admin) released=" .. Http:JSONEncode(released or {}) .. " BotsFrozen=" .. tostring(game.ReplicatedStorage:GetAttribute("BotsFrozen")))
script:SetAttribute("Done", true)
