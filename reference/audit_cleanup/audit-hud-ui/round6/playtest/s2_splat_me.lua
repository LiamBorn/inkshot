-- Server: a temp non-Archivable Script (live module instances): freeze the bots, then splat the player with an enemy
-- bot's weapon hit (SourceKind Weapon: the leave lock applies); result in ServerScriptService attribute AuditSplat
local SSS = game:GetService("ServerScriptService")
SSS:SetAttribute("AuditSplat", "running")
local s = Instance.new("Script")
s.Name = "AuditSplatMe"
s.Archivable = false
s.Source = [==[
local SSS = game:GetService("ServerScriptService")
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Services = SSS.Server.Services
local out = {}
local okB, BotService = pcall(require, Services.BotService)
if okB then
	local ok = pcall(function() BotService:SetFrozen(true) end)
	table.insert(out, "frozen " .. tostring(ok))
end
local DamageService = require(Services.DamageService)
local player = Players:GetPlayers()[1]
local me = player:GetAttribute("CombatantId")
local folder = RS:FindFirstChild("Combatants")
local mine = folder:FindFirstChild(tostring(me))
local myTeam = mine:GetAttribute("TeamId")
local enemy = nil
for _, rec in folder:GetChildren() do
	if rec:GetAttribute("TeamId") ~= myTeam and rec:GetAttribute("Alive") == true then
		enemy = tonumber(rec.Name)
		break
	end
end
table.insert(out, "me " .. tostring(me) .. " enemy " .. tostring(enemy))
for i = 1, 50 do
	if mine:GetAttribute("Alive") ~= true then
		break
	end
	local hp = tonumber(mine:GetAttribute("HP")) or 200
	local ok, r = pcall(function()
		return DamageService:ApplyDamage({ VictimId = me, AttackerId = enemy, Amount = math.ceil(hp) + 60, SourceKind = "Weapon", WeaponId = "InkShotgun" })
	end)
	if i == 1 or mine:GetAttribute("Alive") ~= true then
		table.insert(out, "try " .. i .. " " .. tostring(ok) .. " " .. tostring(r))
	end
	task.wait(0.2)
end
table.insert(out, string.format("alive=%s diedAt(server)=%.2f respawnReadyAt=%s respawnAt=%s lockAttr=%s", tostring(mine:GetAttribute("Alive")), workspace:GetServerTimeNow(), tostring(mine:GetAttribute("RespawnReadyAt")), tostring(mine:GetAttribute("RespawnAt")), tostring(RS:GetAttribute("QuitCombatLock"))))
SSS:SetAttribute("AuditSplat", table.concat(out, " | "))
script:Destroy()
]==]
s.Parent = SSS
return "splat script started"
