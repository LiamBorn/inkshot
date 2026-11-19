--!strict
--[[
	RigAccess — (audit 2026-11-12, shared#47) SERVER ONLY: who may pick R15 (Settings > AVATAR TYPE) beyond the admins
	while AvatarConfig.Rig.R15Access is "Special". Config = AvatarConfig.Rig with SpecialUserIds = this list plus the ids
	in AvatarConfig.Rig.SpecialUserIds (that one replicates to every client). AvatarService builds bodies with it and
	publishes the yes / no player attribute CanPickR15. Until FinalLayout reads that attribute (weapon inspect's file,
	after its sign-off) the Settings row still checks AvatarConfig's list, so ids go there for now; afterwards move them
	here and keep AvatarConfig's list empty.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)

-- Beyond the admins: UserIds allowed to pick R15 that never reach a client (see above for when to use it).
local SPECIAL_USER_IDS: { number } = {}

local ids = table.clone(SPECIAL_USER_IDS)
for _, id in AvatarConfig.Rig.SpecialUserIds do
	if table.find(ids, id) == nil then
		table.insert(ids, id)
	end
end

local config: { [string]: any } = {}
for key, value in (AvatarConfig.Rig :: any) do
	config[key] = value
end
config.SpecialUserIds = table.freeze(ids)

return table.freeze({
	SpecialUserIds = table.freeze(table.clone(SPECIAL_USER_IDS)),
	Config = table.freeze(config),
})
