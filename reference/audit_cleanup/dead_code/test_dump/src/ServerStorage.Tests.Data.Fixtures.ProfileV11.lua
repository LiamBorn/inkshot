--!strict
--[[
	Golden schema v11 profile (2026-10-14, Equip frame v2; Data/Migrations v10 -> v11, reference/equip_frame_v2/PLAN.md
	D7 A): the golden v10 profile (Fixtures/ProfileV10, every v10 field in use) plus the v11 field in use: loadout 2
	rolls its Primary at every spawn (Random = { Primary = true }; its stored Primary is the fallback). Returns a fresh
	table.
	Owner: Equip frame v2 build, 2026-10-14.
]]

local ProfileV10 = require(script.Parent.ProfileV10)

return function(): { [string]: any }
	local data = ProfileV10()
	data.SchemaVersion = 11
	data.Loadouts[2].Random = { Primary = true }
	return data
end
