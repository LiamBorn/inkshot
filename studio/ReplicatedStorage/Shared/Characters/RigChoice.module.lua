--!strict
--[[
	RigChoice — which body (R6 or R15) a combatant wears (2026-11-08, user request; reference/avatar_r6).

	Pure rules over AvatarConfig.Rig, shared by the server (AvatarService builds the template) and the client
	(FinalLayout hides the Settings row from players who may not pick R15). The server's answer is the one that counts.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)

export type Rig = "R6" | "R15"

local RIG = AvatarConfig.Rig

local RigChoice = {}

function RigChoice.isEnabled(): boolean
	return RIG.Enabled == true
end

-- Whether this player may pick R15 in Settings. `config`: specs only (default AvatarConfig.Rig).
function RigChoice.canPickR15(userId: number, isAdmin: boolean, config: any?): boolean
	local rig = config or RIG
	if rig.Enabled ~= true then
		return false
	end
	if rig.R15Access == "Everyone" then
		return true
	end
	return isAdmin or table.find(rig.SpecialUserIds, userId) ~= nil
end

-- The body a player wears for their AvatarRig setting (nil while their profile is not loaded).
function RigChoice.forPlayer(setting: any, userId: number, isAdmin: boolean, config: any?): Rig
	local rig = config or RIG
	if rig.Enabled ~= true then
		return "R15"
	end
	if setting == "R15" and RigChoice.canPickR15(userId, isAdmin, rig) then
		return "R15"
	end
	return "R6"
end

-- The body of bots and the Default template.
function RigChoice.forBots(): Rig
	if RIG.Enabled ~= true then
		return "R15"
	end
	return if RIG.Bots == "R15" then "R15" else "R6"
end

return table.freeze(RigChoice)
