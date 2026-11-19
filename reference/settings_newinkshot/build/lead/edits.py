"""The lead's go-live edits (2026-11-19), before/ -> after/, each an exact single-match replacement (the same strings are
sent to Studio with multi_edit). Prints each file's bytes + checksum."""
import json
def cs(b):
    h = 0
    for x in b: h = (h * 31 + x) % 2**32
    return h
E = {}
# 1. the Settings facade: Design "Tabs" -> SettingsTabs; Back forwarded to the Tabs screen; Kind "Tabs"
E["Settings.lua"] = [
("""	Rollback: put the InkShot template back (build/coordinator/rollback.lua); no code change.
]]""",
"""	Rollback: put the InkShot template back (build/coordinator/rollback.lua); no code change.
	(2026-11-19, NewInkShot Settings build; reference/settings_newinkshot/build/lead/CHANGES.md) A template with Design = "Tabs"
	(Figma NewInkShot, five top tabs) is bound by SettingsTabs, required lazily like SettingsFinal; Back goes to it first (an open
	dropdown / palette closes before the screen). Rollback: the Final template back (build/lead/rollback.lua); no code change.
]]"""),
("""		if design == "Final" then
			local final: any = (require :: any)(script.Parent.SettingsFinal)
			return final.new(app, parent, gui, screens)
		end""",
"""		if design == "Final" then
			local final: any = (require :: any)(script.Parent.SettingsFinal)
			return final.new(app, parent, gui, screens)
		end
		if design == "Tabs" then -- (2026-11-19) the NewInkShot Settings (five top tabs)
			local tabs: any = (require :: any)(script.Parent.SettingsTabs)
			return tabs.new(app, parent, gui, screens)
		end"""),
("""		HandleBack = nil,""",
"""		HandleBack = Settings.HandleBack, -- (2026-11-19) only the Tabs design takes it (the others close at once, as before)"""),
("""function Settings.HandleTab(self: Settings, direction: number): boolean""",
"""-- (2026-11-19) Back reaches the Tabs screen first: an open dropdown / palette closes before the screen does. The other designs
-- never had Back forwarded, so for them this stays false and the facade closes the screen as it always did.
function Settings.HandleBack(self: Settings): boolean
	if not self._designer or self.Gui == nil or self.Gui:GetAttribute("Design") ~= "Tabs" then
		return false
	end
	local handle = (self._inner :: any).HandleBack
	return handle ~= nil and handle(self._inner) == true
end

function Settings.HandleTab(self: Settings, direction: number): boolean"""),
("""-- Specs / tools: "Designer", "InkShot" (2026-10-15), "Final" (2026-11-02) or "Classic".
function Settings.Kind(self: Settings): string""",
"""-- Specs / tools: "Designer", "InkShot" (2026-10-15), "Final" (2026-11-02), "Tabs" (2026-11-19) or "Classic".
function Settings.Kind(self: Settings): string
	if self._designer and self.Gui ~= nil and self.Gui:GetAttribute("Design") == "Tabs" then
		return "Tabs"
	end"""),
]
# 2. the menu facade: the settings-only presentation asks the Settings template which backdrop it wants
E["Menus.lua"] = [
("""-- (Chat 33) The settings-only presentation: the SETTINGS screen over a dim, or nothing. The input
-- context, HUD and camera are never touched (LobbyController owns them).
local function settingsOnlyPresentation(open: boolean): Presentation
	return {
		Flow = if open then "Paused" else "Match",
		Screen = if open then "Settings" else nil,
		Backdrop = if open then "Pause" else nil,""",
"""-- (2026-11-19, NewInkShot Settings build) The Settings template may ask for its backdrop: Backdrop = "Clear" (no dim: the
-- screen blurs the world itself, PLAN D18), else the pause dim as before.
local function settingsBackdrop(): any
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	local screen = if playerGui ~= nil then playerGui:FindFirstChild("SettingsScreen") else nil
	return if screen ~= nil and screen:GetAttribute("Backdrop") == "Clear" then "Clear" else "Pause"
end

-- (Chat 33) The settings-only presentation: the SETTINGS screen over a dim, or nothing. The input
-- context, HUD and camera are never touched (LobbyController owns them).
local function settingsOnlyPresentation(open: boolean): Presentation
	return {
		Flow = if open then "Paused" else "Match",
		Screen = if open then "Settings" else nil,
		Backdrop = if open then settingsBackdrop() else nil,"""),
]
# 3. the backdrop: a "Clear" mode (the pause layer stays up to take the clicks, invisible; no blur of its own)
E["Backdrop.lua"] = [
("""<TAB>BlurEffect is added while the lobby menu is up (client-local, runtime only).
]]""".replace("<TAB>", "\t"),
"""<TAB>BlurEffect is added while the lobby menu is up (client-local, runtime only).
<TAB>(2026-11-19, NewInkShot Settings build) "Clear": the pause layer stays up, fully transparent (it still takes the clicks),
<TAB>and no blur of its own: the Tabs Settings screen blurs the world itself (PLAN D18).
]]""".replace("<TAB>", "\t")),
("""export type Mode = "Menu" | "Pause\"""", """export type Mode = "Menu" | "Pause" | "Clear\""""),
("""<TAB>self._pause.Visible = mode == "Pause"
""".replace("<TAB>", "\t"),
"""<TAB>self._pause.Visible = mode == "Pause" or mode == "Clear"
<TAB>self._pause.BackgroundTransparency = if mode == "Clear" then 1 else 0.42
""".replace("<TAB>", "\t")),
]
# 4. the Tabs screen: the lobby HUD hides while it is up (PLAN E2 / D18)
E["SettingsTabs.lua"] = [
("""	self:_bindPad(true)
	self:_blur(true)
	self:_chain()""",
"""	self:_bindPad(true)
	self:_blur(true)
	self:_lobbyHud(false) -- (lead, 2026-11-19) E2: the lobby HUD hides while the screen is up
	self:_chain()"""),
("""		self.Gui.Enabled = false
		self:_releaseAll()
		self._fit.Scale = self._L.Scale""",
"""		self.Gui.Enabled = false
		self:_lobbyHud(true) -- (lead, 2026-11-19) and comes back with the screen gone
		self:_releaseAll()
		self._fit.Scale = self._L.Scale"""),
("""	self:_bindBack(false)
	self:_blur(false)
	for _, c in self._connections do""",
"""	self:_bindBack(false)
	self:_blur(false)
	self:_lobbyHud(true)
	for _, c in self._connections do"""),
("""function SettingsTabs._blur(self: any, on: boolean)""",
"""-- (lead, 2026-11-19) E2 / ★ D18: the lobby HUD (LobbyScreen) hides while this screen is up and comes back when it closes, if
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
end

function SettingsTabs._blur(self: any, on: boolean)"""),
]
out = {}
for f, reps in E.items():
    s = open("before/" + f, encoding="utf-8").read()
    for old, new in reps:
        n = s.count(old)
        assert n == 1, (f, n, old[:60])
        s = s.replace(old, new)
    b = s.encode("utf-8")
    open("after/" + f, "wb").write(b)
    out[f] = (len(b), cs(b))
    print(f, len(b), cs(b))
json.dump({f: [{"old": o, "new": n} for o, n in reps] for f, reps in E.items()}, open("edits.json", "w"))
