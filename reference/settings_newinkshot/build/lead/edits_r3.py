"""Round 3 (2026-11-19 08:05 EST, found in the live playtest): in a match the match HUD (GameplayHUDScreen 8, CombatTextScreen 9)
showed through the window's see-through panels and around it (two status lines overlapping, the placement medal behind the tabs).
The old opaque FinalSettings covered it. The guarded hide now takes the match HUD too while Settings is up in a match (the HUD screens' top-level frames hide; they always come back on close: UiScreens / MatchHud keep Enabled); the lobby HUD the same way. Switch: SettingsTabsMotion.HideMatchHud
(nil / true = hide, false = leave it)."""
import json
def cs(b):
    h = 0
    for x in b: h = (h * 31 + x) % 2**32
    return h
OLD = """-- (lead, 2026-11-19) E2 / ★ D18: the lobby HUD (LobbyScreen) hides while this screen is up and comes back when it closes, if
-- the player is still in the lobby and nobody showed it meanwhile (the lobby flow owns it: a screen it shows again is left alone)
function SettingsTabs._lobbyHud(self: any, show: boolean)
	local player = Players.LocalPlayer
	if not show then
		local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
		local lobby = if playerGui ~= nil then playerGui:FindFirstChild("LobbyScreen") else nil
		if self._lobbyHidden ~= nil or lobby == nil or not lobby:IsA("ScreenGui") or not lobby.Enabled then
			return
		end
		local held: any = { Gui = lobby, Ours = true }
		lobby.Enabled = false
		held.Conn = lobby:GetPropertyChangedSignal("Enabled"):Connect(function()
			if lobby.Enabled then
				held.Ours = false -- shown again by its owner: theirs now
			end
		end)
		self._lobbyHidden = held
		return
	end
	local held = self._lobbyHidden
	self._lobbyHidden = nil
	if held == nil then
		return
	end
	held.Conn:Disconnect()
	local lobby = held.Gui
	if held.Ours and lobby.Parent ~= nil and not lobby.Enabled and (player == nil or player:GetAttribute("Deployed") ~= true) then
		lobby.Enabled = true
	end
end"""
NEW = """-- (lead, 2026-11-19) E2 / ★ D18: the HUD under this screen hides while it is up: the lobby HUD (LobbyScreen) in the lobby and,
-- since the live playtest, the match HUD (GameplayHUDScreen, CombatTextScreen) in a match, which showed through the see-through
-- panels (switch SettingsTabsMotion.HideMatchHud = false leaves it). Only each screen's top-level frames are hidden (their owners,
-- UiScreens / the lobby flow / MatchHud, keep ScreenGui.Enabled), and they always come back when this screen closes.
local HUD_SCREENS = { Lobby = { "LobbyScreen" }, Match = { "GameplayHUDScreen", "CombatTextScreen" } }
function SettingsTabs._lobbyHud(self: any, show: boolean)
	local player = Players.LocalPlayer
	if not show then
		local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
		if self._lobbyHidden ~= nil or playerGui == nil then
			return
		end
		local inMatch = player ~= nil and player:GetAttribute("Deployed") == true
		if inMatch and self.M.HideMatchHud == false then
			return
		end
		local hidden = {}
		for _, name in HUD_SCREENS[if inMatch then "Match" else "Lobby"] do
			local gui = playerGui:FindFirstChild(name)
			if gui ~= nil and gui:IsA("ScreenGui") then
				for _, child in gui:GetChildren() do
					if child:IsA("GuiObject") and child.Visible then
						child.Visible = false
						table.insert(hidden, child)
					end
				end
			end
		end
		self._lobbyHidden = hidden
		return
	end
	local hidden = self._lobbyHidden
	self._lobbyHidden = nil
	if hidden == nil then
		return
	end
	for _, child in hidden do
		if child.Parent ~= nil and not child.Visible then
			child.Visible = true
		end
	end
end"""
s = open("lead/before/SettingsTabs_r3.lua", encoding="utf-8").read()
assert s.count(OLD) == 1
s = s.replace(OLD, NEW)
b = s.encode("utf-8"); open("lead/after/SettingsTabs_r3.lua", "wb").write(b); print("SettingsTabs_r3", len(b), cs(b))
json.dump([{"old_string": OLD, "new_string": NEW}], open("lead/edits_r3.json", "w"), ensure_ascii=False)
