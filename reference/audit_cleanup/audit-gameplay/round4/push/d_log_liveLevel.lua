-- audit-gameplay Round 4 (shared#34): Log's live level switch. Outside Studio the starting level is the module's
-- "LiveLevel" attribute; unset (today) = "Info", so nothing changes until the user sets "Warn" for launch.
-- Checksum-gated through DevTools.AgEdit (BEFORE filled in from the live read).
local DRY = true
local PATH = "ReplicatedStorage.Shared.Utilities.Log"
local BEFORE = 3397393290
local HUNKS = {
	{
		[==[<T>  output (tests, tooling). State is per Luau VM (server and client are independent).
]]]==],
		[==[<T>  output (tests, tooling). State is per Luau VM (server and client are independent).
<T>* (audit 2026-11-13, shared#34) Outside Studio the starting level is this module's LiveLevel attribute ("Debug",
<T>  "Info", "Warn", "Error" or "Off"; unset = "Info", as before): set "Warn" for launch to keep Info lines out of live
<T>  servers' and players' consoles. Studio always starts at "Info". Log.liveLevel(attribute, isStudio) is the rule.
]]]==],
	},
	{
		[==[local function rankOf(level: any): number?
<T>return if type(level) == "string" then RANK[level] else nil
end
]==],
		[==[local function rankOf(level: any): number?
<T>return if type(level) == "string" then RANK[level] else nil
end

-- (audit 2026-11-13, shared#34) The level a VM starts at: "Info" in Studio; outside it the LiveLevel attribute when it
-- names a level, else "Info".
function Log.liveLevel(attribute: any, isStudio: boolean): Level
<T>if isStudio or rankOf(attribute) == nil then
<T><T>return DEFAULT_LEVEL
<T>end
<T>return attribute :: Level
end

local startRank = RANK[Log.liveLevel(script:GetAttribute("LiveLevel"), game:GetService("RunService"):IsStudio())]
globalRank = startRank
]==],
	},
	{
		[==[<T>globalRank = RANK[DEFAULT_LEVEL]
<T>table.clear(tagRanks)]==],
		[==[<T>globalRank = startRank -- (audit 2026-11-13, shared#34) "Info", or the live switch's level outside Studio
<T>table.clear(tagRanks)]==],
	},
}
return loadstring(game.ServerStorage.DevTools.AgEdit.Value)()(PATH, BEFORE, HUNKS, { Raw = true, DryRun = DRY })
