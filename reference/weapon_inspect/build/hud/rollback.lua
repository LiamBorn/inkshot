--[[
	Weapon inspect build, hud piece (the Inspect pill, the Lobby key): ROLLBACK. 2026-11-10.
	Record: reference/weapon_inspect/build/hud/CHANGES.md

	THE QUICK WAY (no code changes): the switch.
		game.StarterGui.UI.GameplayHUDScreen.Screen.KeyBar:SetAttribute("LastPill", "Lobby")
	From the next join the key row ends in `L Lobby` again and L leaves the match in one press, exactly as before.
	("Inspect" turns the new pill back on.)

	THE FULL WAY: paste this whole file into Studio's execute_luau (Edit mode, no playtest running). It puts back
	  * the four scripts (MatchHud, GameplayHUDNew, Trythis, HudKeycaps) and the six specs this piece edited, from the
	    untouched copies in ServerStorage.WeaponInspect_Rollback_Hud;
	  * the HUD template's KeyBar: InspectBtn removed, LobbyBtn shown again (Visible = true), the LastPill switch and
	    its note cleared;
	and removes the spec this piece added (Hud/InspectPill.spec).
	A script is restored ONLY while its live checksum is still the one this build left. One that differs was edited by
	someone else afterwards: it is left alone and named in the report (it can never be wiped from here). Undo this
	piece's edits in such a script by hand from reference/weapon_inspect/build/hud/edits/*.json: each entry's old_string
	goes back where its new_string is. Any mix of old and new scripts runs: with the template rolled back the HUD shows
	today's row and L takes today's path whichever of the four scripts are old or new.
	The rollback folder itself stays; delete it once the rollback is confirmed.
]]

local function cs(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local ServerStorage = game:GetService("ServerStorage")
local ScriptEditorService = game:GetService("ScriptEditorService")
local folder = ServerStorage:FindFirstChild("WeaponInspect_Rollback_Hud")
assert(folder ~= nil, "ServerStorage.WeaponInspect_Rollback_Hud is missing: nothing to restore from")

local MatchHud = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Tests = ServerStorage.Tests
-- { the untouched copy, the live script, the checksum this build left it with }
local rows = {
	{ "MatchHud_before", MatchHud, 3525177792 },
	{ "GameplayHUDNew_before", MatchHud.Screens.GameplayHUDNew, 3942381390 },
	{ "Trythis_before", MatchHud.Screens.GameplayHUDNew.Trythis, 1152125194 },
	{ "HudKeycaps_before", MatchHud.HudKeycaps, 3343841103 },
	{ "Hud.FinalHud.spec_before", Tests.Hud:FindFirstChild("FinalHud.spec"), 2473840241 },
	{ "Hud.GameplayHUDNew.spec_before", Tests.Hud:FindFirstChild("GameplayHUDNew.spec"), 849927472 },
	{ "Hud.GameplayShowcase.spec_before", Tests.Hud:FindFirstChild("GameplayShowcase.spec"), 2497416874 },
	{ "Hud.HudCues.spec_before", Tests.Hud:FindFirstChild("HudCues.spec"), 1799372597 },
	{ "Hud.HudScreens.spec_before", Tests.Hud:FindFirstChild("HudScreens.spec"), 604645113 },
	{ "MatchEnd.MatchServerLobbyKey.spec_before", Tests.MatchEnd:FindFirstChild("MatchServerLobbyKey.spec"), 2593810245 },
}

local done: { string } = {}
local left: { string } = {}
for _, row in rows do
	local name, target, ours = row[1] :: string, row[2] :: Instance?, row[3] :: number
	local copy = folder:FindFirstChild(name)
	if copy == nil or target == nil then
		table.insert(left, name .. ": " .. (if copy == nil then "its untouched copy is missing" else "the live script is missing"))
		continue
	end
	local old = (copy :: any).Source :: string
	local sum = copy:GetAttribute("Sum")
	if cs(old) ~= sum then
		table.insert(left, name .. ": the untouched copy itself changed (its Sum attribute no longer matches)")
		continue
	end
	local now = cs((target :: any).Source)
	if now == sum then
		table.insert(done, target.Name .. ": already the old version")
	elseif now == ours then
		ScriptEditorService:UpdateSourceAsync(target :: any, function()
			return old
		end)
		if cs((target :: any).Source) == sum then
			table.insert(done, target.Name .. ": restored (" .. tostring(sum) .. ")")
		else
			table.insert(left, target.Name .. ": Studio did not take the old source")
		end
	else
		table.insert(left, string.format("%s: live checksum %d is not this build's %d (edited afterwards): left alone", target.Name, now, ours))
	end
end

-- the template's KeyBar: only what this piece added or changed
local bar = game.StarterGui.UI.GameplayHUDScreen.Screen:FindFirstChild("KeyBar")
if bar ~= nil then
	local inspect = bar:FindFirstChild("InspectBtn")
	if inspect ~= nil then
		inspect:Destroy()
		table.insert(done, "KeyBar.InspectBtn: removed")
	end
	local lobby = bar:FindFirstChild("LobbyBtn")
	if lobby ~= nil and lobby:IsA("GuiObject") then
		lobby.Visible = true
		table.insert(done, "KeyBar.LobbyBtn: Visible = true")
	end
	bar:SetAttribute("LastPill", nil)
	bar:SetAttribute("LastPillNote", nil)
	table.insert(done, "KeyBar: LastPill and LastPillNote cleared")
end

-- the spec this piece added (only while it is still this build's)
local added = Tests.Hud:FindFirstChild("InspectPill.spec")
if added ~= nil then
	if cs((added :: any).Source) == 2461390207 then
		local ok = pcall(function()
			added:Destroy()
		end)
		if not ok then
			-- (Studio would not remove it from here: leave a spec that does nothing)
			ScriptEditorService:UpdateSourceAsync(added :: any, function()
				return "--!strict\n-- Hud/InspectPill: rolled back (reference/weapon_inspect/build/hud/rollback.lua). Delete this script.\nreturn function(_t: any) end\n"
			end)
		end
		table.insert(done, "Hud/InspectPill.spec: " .. (if ok then "removed" else "emptied (delete it by hand)"))
	else
		table.insert(left, "Hud/InspectPill.spec: edited afterwards: left alone. Without the Inspect pill its template case fails and the rest skip: delete it by hand")
	end
end

return (if #left == 0 then "ROLLED BACK." else "ROLLED BACK IN PART: " .. #left .. " left alone.")
	.. "\n" .. table.concat(done, "\n")
	.. (if #left > 0 then "\nLEFT ALONE:\n" .. table.concat(left, "\n") else "")
