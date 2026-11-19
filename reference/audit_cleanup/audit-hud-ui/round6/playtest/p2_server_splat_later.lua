-- Server (playtest 2): in 6 s, a weapon splat with QuitCombatLock 5 (the lead's case); retries while Blocked
local SSS = game:GetService("ServerScriptService")
SSS:SetAttribute("AuditSplat", "scheduled")
local s = Instance.new("Script")
s.Name = "AuditSplatLater"
s.Archivable = false
s.Source = [==[
local SSS = game:GetService("ServerScriptService")
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local DamageService = require(SSS.Server.Services.DamageService)
task.wait(6)
local player = Players:GetPlayers()[1]
local me = player:GetAttribute("CombatantId")
local mine = RS.Combatants:FindFirstChild(tostring(me))
local myTeam = mine:GetAttribute("TeamId")
local enemy = nil
for _, rec in RS.Combatants:GetChildren() do
	if rec:GetAttribute("TeamId") ~= myTeam and rec:GetAttribute("Alive") == true then
		enemy = tonumber(rec.Name)
		break
	end
end
local blocked = 0
for i = 1, 30 do
	RS:SetAttribute("QuitCombatLock", 5)
	local hp = tonumber(mine:GetAttribute("HP")) or 200
	local ok, r = pcall(function()
		return DamageService:ApplyDamage({ VictimId = me, AttackerId = enemy, Amount = math.ceil(hp) + 60, SourceKind = "Weapon", WeaponId = "InkShotgun" })
	end)
	if type(r) == "table" and r.Blocked then
		blocked += 1
	end
	if mine:GetAttribute("Alive") ~= true then
		break
	end
	task.wait(0.15)
end
SSS:SetAttribute("AuditSplat", string.format("alive=%s at %.2f blocked=%d lock=%s readyAt=%s respawnAt=%s", tostring(mine:GetAttribute("Alive")), workspace:GetServerTimeNow(), blocked, tostring(RS:GetAttribute("QuitCombatLock")), tostring(mine:GetAttribute("RespawnReadyAt")), tostring(mine:GetAttribute("RespawnAt"))))
script:Destroy()
]==]
s.Parent = SSS
return "splat in 6 s"
