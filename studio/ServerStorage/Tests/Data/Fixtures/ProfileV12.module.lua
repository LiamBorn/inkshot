--!strict
--[[
	Golden schema v12 profile (2026-10-15, InkShot Settings build: key rebinding; Data/Migrations v11 -> v12,
	reference/settings_inkshot/build/rebind/CHANGES.md): the golden v11 profile (Fixtures/ProfileV11, every v11 field in
	use) plus the v12 field in use: Reload rebound to T, Squid without its spare (RightShift), the Score-Board on Caps Lock
	and the Lobby row with no key. Returns a fresh table.
	Owner: InkShot Settings build, session settings-rebind, 2026-10-15.
]]

local ProfileV11 = require(script.Parent.ProfileV11)

return function(): { [string]: any }
	local data = ProfileV11()
	data.SchemaVersion = 12
	data.KeyBinds = { Reload = { "T" }, Squid = { "LeftShift" }, Leaderboard = { "CapsLock" }, Lobby = {} }
	return data
end
