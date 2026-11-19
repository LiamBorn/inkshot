-- shared#46 (Low): the seen-mark maximum was a copy of SettingsConfig's LastSeenUpdate.Max
return "ReplicatedStorage.Shared.UpdateLogModel", 1654937146, {
{ [==[local MAX_UPDATE = 1000000 -- = SettingsConfig.Fields.LastSeenUpdate.Max]==], [==[-- (audit 2026-11-12, shared#46) the seen mark's ceiling is SettingsConfig's (it was a copy: 1000000)
local MAX_UPDATE = (require(script.Parent.Config.SettingsConfig) :: any).Fields.LastSeenUpdate.Max :: number]==] },
}
