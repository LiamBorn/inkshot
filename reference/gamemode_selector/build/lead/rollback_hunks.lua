-- rollback_hunks.lua (Gamemode Selector build, lead): puts back the lead's hunks in existing scripts.
-- Gated on each script's after-checksum; all or none. Run BEFORE audit-lobby-ui's rollback.lua (it gates on the
-- before-checksums of LobbyController / GamemodesController / MatchmakingController). DRY = true only checks.
local DRY = false
local SES = game:GetService("ScriptEditorService")
local function cs(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function at(path) local o: Instance = game for part in string.gmatch(path, "[^%.]+") do o = o:FindFirstChild(part) :: Instance assert(o ~= nil, "missing " .. path) end return o :: any end
local entries = {
	{ path = [=[StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController]=], after = 1998940116, before = 481068313, edits = {
		{ from = [=[	local okCall, result = pcall((pass :: any)[method], pass, ...)
	return if okCall then result else nil
end

--[[
	(2026-11-13, Gamemode Selector build; reference/gamemode_selector/build/CONTRACT.md §6) GamemodesController's calls:
	"HandleBack" (B / Backspace on the selector: its close plays, then it goes Back itself; true = handled). nil when
	GamemodesController or the method is missing (the Minimal / InkShot binders answer false: go Back now).
]]
function LobbyController.GamemodesCall(method: string, ...: any): any
	local module = script.Parent:FindFirstChild("GamemodesController")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, gm = pcall(require, module)
	if not ok or type(gm) ~= "table" or type((gm :: any)[method]) ~= "function" then
		return nil
	end
	local okCall, result = pcall((gm :: any)[method], gm, ...)
	return if okCall then result else nil
end
]=], to = [=[	local okCall, result = pcall((pass :: any)[method], pass, ...)
	return if okCall then result else nil
end
]=] },
		{ from = [=[		if shownScreen == Keys.UiScreens.PassScreen and LobbyController.PassCall("HandleBack") == true then
			return true
		end
		-- (2026-11-13, Gamemode Selector) B / Backspace on the selector: its close (M7, the fly-in E7 while a search runs or
		-- a match was found) plays, then it goes Back itself (true = handled); the Minimal / InkShot binders have none
		if shownScreen == Keys.UiScreens.GamemodesScreen and LobbyController.GamemodesCall("HandleBack") == true then
			return true
		end
		dispatch({ Kind = "Back" })
]=], to = [=[		if shownScreen == Keys.UiScreens.PassScreen and LobbyController.PassCall("HandleBack") == true then
			return true
		end
		dispatch({ Kind = "Back" })
]=] },
	} },
	{ path = [=[StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController]=], after = 3192859517, before = 2344598069, edits = {
		{ from = [=[		warnOnce("Back", "LobbyController:Back failed: " .. tostring(result))
	end
	return env.Hide()
end

-- (2026-11-13, Gamemode Selector; reference/gamemode_selector/build/CONTRACT.md §6) B / Backspace (LobbyController's
-- Back asks first, GamemodesCall) and G5's found close: a binder with HandleBack plays its close (M7, E7) and calls
-- actions.Back itself at its lobby moment (true = handled); without one (Minimal, InkShot): false = Back now.
function GamemodesController:HandleBack(): boolean
	if binder == nil or not shown or type(binder.HandleBack) ~= "function" then
		return false
	end
	return call("HandleBack") == true
end
]=], to = [=[		warnOnce("Back", "LobbyController:Back failed: " .. tostring(result))
	end
	return env.Hide()
end
]=] },
		{ from = [=[	if foundAt ~= nil and t >= foundAt then
		foundBackAt = nil
		note("found:back")
		-- (2026-11-13, Gamemode Selector) a binder with HandleBack plays its close first (M7 + the fly-in E7, G5) and goes
		-- Back itself; the others: Back now
		if not GamemodesController:HandleBack() then
			GamemodesController:Back()
		end
	end
]=], to = [=[	if foundAt ~= nil and t >= foundAt then
		foundBackAt = nil
		note("found:back")
		GamemodesController:Back()
	end
]=] },
		{ from = [=[local function binderModule(gui: ScreenGui?): any
	-- (2026-11-13, Gamemode Selector build; reference/gamemode_selector/build/lead/CHANGES.md) the Figma GamemodeSelector
	-- (gui Version = "GamemodeSelector") binds the child GamemodesSelector; a selector module that fails to load falls
	-- through to the binders below. The rollback is the template swap (rollback.lua), not this line
	if gui ~= nil and gui:GetAttribute("Version") == "GamemodeSelector" then
		local selector = lazy("GamemodesSelector", function(): Instance?
			return script:FindFirstChild("GamemodesSelector")
		end)
		if selector ~= nil then
			return selector
		end
	end
	if gui ~= nil and useMinimal(gui) then
]=], to = [=[local function binderModule(gui: ScreenGui?): any
	if gui ~= nil and useMinimal(gui) then
]=] },
	} },
	{ path = [=[StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController]=], after = 3272771336, before = 4242150175, edits = {
		{ from = [=[			-- (2026-11-13, Gamemode Selector E7) not while that screen plays its close (gui Leaving = true): the bar lands now
			if gui ~= nil and gui.Enabled and UiScreens:IsShown(name) and gui:GetAttribute("ShowsSearch") == true
				and gui:GetAttribute("Leaving") ~= true then
]=], to = [=[			if gui ~= nil and gui.Enabled and UiScreens:IsShown(name) and gui:GetAttribute("ShowsSearch") == true then
]=] },
		{ from = [=[			-- (2026-11-13, Gamemode Selector E7) a screen playing its close under the landing bar (gui attribute Leaving =
			-- true, set by its binder) no longer counts as a menu up: the bar lands at rest, not docked
			if gui ~= nil and gui.Enabled and UiScreens:IsShown(name) and gui:GetAttribute("Leaving") ~= true then
				return true
			end
]=], to = [=[			if gui ~= nil and gui.Enabled and UiScreens:IsShown(name) then
				return true
			end
]=] },
	} },
	{ path = [=[StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyFlow]=], after = 1317661359, before = 3072827172, edits = {
		{ from = [=[		if top(state) == screen then
			return false
		end
		-- (2026-11-13, Gamemode Selector D22) Party over the Gamemodes screen: Back returns to it
		if screen == "Party" and top(state) == "Gamemodes" and LobbyFlow.PartyOverGamemodes == true then
			table.insert(state.Stack, "Party")
			return true
		end
		backToLobby(state)
		table.insert(state.Stack, screen :: string)
		return true
]=], to = [=[		if top(state) == screen then
			return false
		end
		backToLobby(state)
		table.insert(state.Stack, screen :: string)
		return true
]=] },
		{ from = [=[LobbyFlow.PullLobbyIntoRoundEnd = false
-- (2026-11-13, Gamemode Selector build D22; reference/gamemode_selector/build/lead/CHANGES.md) the party screen opened
-- from the Gamemodes screen (its "+" or a party square) stacks over it, so Back returns to Gamemodes; false = the
-- rollback (Party always opens one level above the lobby, Back lands on the lobby)
LobbyFlow.PartyOverGamemodes = true
]=], to = [=[LobbyFlow.PullLobbyIntoRoundEnd = false
]=] },
	} },
}
local plan = {}
for _, e in ipairs(entries) do
	local inst = at(e.path)
	local src = inst.Source
	assert(cs(src) == e.after, e.path .. " is not at its after-checksum " .. e.after .. " (live " .. cs(src) .. "): refusing all")
	for _, ed in ipairs(e.edits) do
		local i, j = string.find(src, ed.from, 1, true)
		assert(i ~= nil and string.find(src, ed.from, j + 1, true) == nil, e.path .. ": a reverse anchor is missing or not unique")
		src = string.sub(src, 1, i - 1) .. ed.to .. string.sub(src, j + 1)
	end
	assert(cs(src) == e.before, e.path .. ": the reverted source is not the before-checksum")
	table.insert(plan, { inst = inst, src = src, path = e.path, before = e.before })
end
if DRY then return "DRY ok: " .. #plan .. " scripts would go back" end
for _, p in ipairs(plan) do
	local src = p.src
	SES:UpdateSourceAsync(p.inst, function() return src end)
	assert(cs(p.inst.Source) == p.before, p.path .. " did not land")
end
return "rolled back " .. #plan .. " scripts"
