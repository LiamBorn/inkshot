--!nocheck
--[[
	spec_check.lua — runs the HUD specs' template checks against detached copies of BOTH the live
	GameplayHUDScreen and the redesign draft (Edit mode, read only; modules through FreshRequire; nothing is
	parented into the place: the copies live in a parentless Folder and are destroyed).

	1. Geometry, exactly as the specs measure it (design px at 1920 x 1080, Scale + Offset + AnchorPoint):
	   HudPolish "lays the new parts out clear ..." (shown x hud overlaps, the key-cap column, the 5-row feed),
	   HudScreens Inspect / Lobby rows (14 px gaps, heights, cap column, clear of the weapon plate / feed).
	2. The binder: GameplayScreen on a copy (HudScreens.spec's world(3)), KeyboardMouse / Touch / Gamepad hints,
	   the Lobby row's SetLobby, the roster, AbilityBar.
	3. TouchLayout.spec's inputs: HudGeometry.bounds of the mode label and of every part that may show on touch
	   (a copy stepped on "Touch"), at the spec's 21 viewports: the draft's bounds must not grow past the live's.
	4. The coordinator's extra: the Inspect row's full bounds (pill included) vs the weapon plate's drawn box.

		local check = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8871/spec_check.lua"))()
		print(check())
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local F = loadstring(game:GetService("ServerStorage").DevTools.FreshRequire.Source)()
local loader = F.new()
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Keys = loader:Require(ReplicatedStorage.Shared.Types.Keys)
local GameplayScreen = loader:Require(Controllers.UIController.MatchHud.Screens.GameplayScreen)
local AbilityBar = loader:Require(Controllers.UIController.MatchHud.Screens.AbilityBar)
local Store = loader:Require(Controllers.UIController.MatchHud.Store)
local KeyHints = loader:Require(Controllers.UIController.MatchHud.KeyHints)
local ScreenCloner = loader:Require(Controllers.UiScreens.ScreenCloner)
local HudGeometry = loader:Require(Controllers.MobileController.HudGeometry)

local ATTR = Keys.CombatantAttributes
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")

local VIEWPORTS = {
	Vector2.new(844, 390), Vector2.new(667, 375), Vector2.new(932, 430), Vector2.new(896, 414), Vector2.new(800, 360),
	Vector2.new(915, 412), Vector2.new(740, 360), Vector2.new(640, 360), Vector2.new(1024, 768), Vector2.new(1180, 820),
	Vector2.new(1366, 1024), Vector2.new(1280, 800), Vector2.new(962, 601), Vector2.new(1920, 1080), Vector2.new(390, 844),
	Vector2.new(375, 667), Vector2.new(768, 1024), Vector2.new(1280, 720), Vector2.new(2560, 1080), Vector2.new(1131, 770),
	Vector2.new(1435, 770),
}
local TOUCH_HUD_PARTS = {
	"KillFeed", "Toast", "ToastSlot", "ModeLabel", "Crosshair", "Loadout", "HealthBar", "Countdown", "Callout",
	"SpecialPrompt", "KillBanner", "Abilities",
}

-- HudScreens.spec's world(3)
local function world(localKills: number)
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 16 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, if id == 1 then localKills else 30 - id)
		store:ApplyAttribute(id, ATTR.Deaths, 2)
	end
	store:ApplyAttribute(3, ATTR.AvatarUserId, 156)
	store:ApplyAttribute(4, ATTR.Alive, false)
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for name, value in {
		[ATTR.HP] = 128, [ATTR.MaxHP] = 200, [ATTR.Ink] = 62, [ATTR.MaxInk] = 100, [ATTR.ActiveSlot] = 2,
		[ATTR.Ammo] = 9, [ATTR.MagSize] = 12, [ATTR.WeaponPrimary] = "InkAK", [ATTR.WeaponSecondary] = "InkPistol",
		[ATTR.WeaponUtility] = "InkGrenade", [ATTR.SpecialCharge] = 0.5,
	} do
		store:ApplyAttribute(1, name, value)
	end
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now + 125.4, Overtime = false, Data = { ScoreLimit = 500 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 345 }, { Id = 2, Score = 290 } }, Combatants = {} })
	return store
end

local function frame(now: number, device: string?)
	return { Dt = 1 / 60, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = device or "KeyboardMouse", Camera = Workspace.CurrentCamera }
end

-- the specs' rectOf: design px at 1920 x 1080 (no aspect constraints: at 16:9 every section has its design aspect)
local function specRect(screen: Instance, path: string): Rect?
	local node: Instance? = screen
	local min, size = Vector2.zero, Vector2.new(1920, 1080)
	for name in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(name) else nil
		if node == nil or not node:IsA("GuiObject") then
			return nil
		end
		local g = node :: GuiObject
		local s = Vector2.new(g.Size.X.Scale * size.X + g.Size.X.Offset, g.Size.Y.Scale * size.Y + g.Size.Y.Offset)
		local c = min + Vector2.new(g.Position.X.Scale * size.X + g.Position.X.Offset, g.Position.Y.Scale * size.Y + g.Position.Y.Offset)
		min = c - s * g.AnchorPoint
		size = s
	end
	return Rect.new(min, min + size)
end

local function overlaps(a: Rect, b: Rect): boolean
	return a.Min.X < b.Max.X and b.Min.X < a.Max.X and a.Min.Y < b.Max.Y and b.Min.Y < a.Max.Y
end

local function fr(r: Rect?): string
	if r == nil then
		return "nil"
	end
	return string.format("%.1f..%.1f x %.1f..%.1f", r.Min.X, r.Max.X, r.Min.Y, r.Max.Y)
end

local function geometry(gui: ScreenGui, lines: { string })
	local screen = gui:FindFirstChild("Screen") :: Instance
	local function rect(path: string): Rect
		return specRect(screen, path) :: Rect
	end
	local fails = {}
	local function expect(label: string, ok: boolean, detail: string?)
		if not ok then
			table.insert(fails, label .. (if detail then " (" .. detail .. ")" else ""))
		end
	end
	-- HudPolish "lays the new parts out clear of the HUD and of each other on a 1920 x 1080 screen"
	local shown = { "KillBanner", "Callout", "SpecialPrompt", "Minimap" }
	local hud = { "Crosshair.Reticle", "Crosshair.InkTank", "Loadout", "HealthBar", "KillFeed", "ModeLabel", "Top.TopBar", "Top.Roster", "Top.GoalLabel", "Controls", "WeaponPanel", "KeyBar" }
	for _, name in shown do
		for _, other in hud do
			local a, b = specRect(screen, name), specRect(screen, other)
			if a and b then
				expect("HudPolish clear: " .. name .. " x " .. other, not overlaps(a, b))
			end
		end
	end
	local column = rect("Controls.SettingsKey.Keycap").Max.X
	for _, path in { "Loadout.Item1Btn.Keycap", "Loadout.Item2Btn.Keycap", "Loadout.Item3Btn.Keycap" } do
		local x = rect(path).Max.X
		expect("HudPolish L834-837 cap column: " .. path .. ".Max.X ~ SettingsKey.Keycap.Max.X (0.5)", math.abs(x - column) <= 0.5, string.format("%.1f vs %.1f", x, column))
	end
	local first, second = rect("KillFeed.Kill1"), rect("KillFeed.Kill2")
	local fifth = first.Max.Y + 4 * (second.Min.Y - first.Min.Y)
	expect("HudPolish L844 5-row feed above Settings", fifth < rect("Controls.SettingsKey").Min.Y)
	-- HudScreens Inspect row (L237-264)
	local settingsRect, inspectRect = rect("Controls.SettingsKey"), rect("Controls.InspectKey")
	expect("HudScreens L258 Inspect 14 px under Settings", math.abs(inspectRect.Min.Y - settingsRect.Max.Y - 14) <= 0.5)
	expect("HudScreens L259 Inspect height", math.abs(inspectRect.Height - settingsRect.Height) <= 0.5)
	expect("HudScreens L261 Inspect cap column", math.abs(rect("Controls.InspectKey.Keycap").Max.X - rect("Controls.SettingsKey.Keycap").Max.X) <= 0.5)
	expect("HudScreens L263 Inspect clear of WeaponPanel", inspectRect.Max.Y < rect("WeaponPanel").Min.Y - 40)
	-- HudScreens Lobby row (L340-366)
	local lobbyRect = rect("Controls.LobbyKey")
	expect("HudScreens L360 Lobby 14 px above Settings", math.abs(settingsRect.Min.Y - lobbyRect.Max.Y - 14) <= 0.5)
	expect("HudScreens L361 Lobby height", math.abs(lobbyRect.Height - settingsRect.Height) <= 0.5)
	expect("HudScreens L363 Lobby cap column", math.abs(rect("Controls.LobbyKey.Keycap").Max.X - rect("Controls.SettingsKey.Keycap").Max.X) <= 0.5)
	expect("HudScreens L365 5-row feed above Lobby", first.Max.Y + 4 * (second.Min.Y - first.Min.Y) < lobbyRect.Min.Y)
	local hit = (screen :: any).Controls.LobbyKey:FindFirstChild("Hit")
	expect("HudScreens L367-369 Lobby Hit (1,1), transparent", hit ~= nil and hit.Size == UDim2.fromScale(1, 1) and hit.BackgroundTransparency == 1)
	-- the coordinator's check: the Inspect row's drawn parts (pill included) vs the weapon plate's drawn box
	local plate = rect("WeaponPanel.Highlight.Plate")
	local c = (plate.Min + plate.Max) / 2
	local drawnPlate = Rect.new(c - Vector2.new(plate.Height, plate.Width) / 2, c + Vector2.new(plate.Height, plate.Width) / 2) -- turned -90
	for _, part in { "Controls.InspectKey", "Controls.InspectKey.Pill", "Controls.InspectKey.Label", "Controls.InspectKey.Keycap" } do
		local r = specRect(screen, part)
		if r ~= nil then
			expect("Inspect " .. part .. " clear of the plate's drawn box " .. fr(drawnPlate), not overlaps(r, drawnPlate), fr(r))
		end
	end
	table.insert(lines, string.format("  geometry: %d failures%s", #fails, if #fails > 0 then ":\n    - " .. table.concat(fails, "\n    - ") else ""))
	table.insert(lines, "  inspect pill " .. fr(specRect(screen, "Controls.InspectKey.Pill")) .. " | plate drawn " .. fr(drawnPlate) .. " | WeaponPanel " .. fr(rect("WeaponPanel")))
end

local function binder(source: ScreenGui, lines: { string })
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	local store = world(3)
	local screen = GameplayScreen.new({ Gui = gui, Store = store, Lobby = function() end })
	screen:Step(frame(1))
	local view = screen:Inspect()
	local root = gui:FindFirstChild("Screen") :: any
	local cards = 0
	for _, card in root.Top.Roster:GetChildren() do
		if card:IsA("GuiObject") and card.Visible then
			cards += 1
		end
	end
	local rings = 0
	for _, d in gui:GetDescendants() do
		if (d.Name == "YouRing" or d.Name == "YouRingEdge") and d:IsA("GuiObject") and d.Visible then
			rings += 1
		end
	end
	table.insert(lines, string.format(
		"  binder (KeyboardMouse): Settings=%s Lobby=%s Inspect=%s (bound=%s) Emote=%s Grenade=%s Board=%s | Mode=%s Goal=%s | cards=%d bar=%d | visible rings=%d",
		tostring(view.Hints["Controls.SettingsKey"]), tostring(view.Hints["Controls.LobbyKey"]), tostring(view.Hints["Controls.InspectKey"]),
		tostring(KeyHints.isBound("Inspect")), tostring(view.Hints["Controls.EmoteKey"]), tostring(view.Hints["KeyBar.GrenadeShortcut.GrenadeKey"]),
		tostring(view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"]), tostring(view.Mode), tostring(view.Goal), cards, #view.Bar, rings
	))
	screen:SetLobby("In combat", "Refused")
	local text = root.Controls.LobbyKey.Label.Text
	local shadow = root.Controls.LobbyKey.Label.Shadow
	table.insert(lines, string.format("  SetLobby: text=%q shadow=%q colour=%s", text.Text, shadow.Text, tostring(text.TextColor3)))
	screen:SetLobby("Lobby", "Idle")
	screen:Step(frame(2, "Touch"))
	local touch = screen:Inspect()
	table.insert(lines, string.format(
		"  binder (Touch): Settings=%s Lobby=%s Inspect=%s | Controls.Visible=%s Abilities.Size=%s (TouchSize %s)",
		tostring(touch.Hints["Controls.SettingsKey"]), tostring(touch.Hints["Controls.LobbyKey"]), tostring(touch.Hints["Controls.InspectKey"]),
		tostring(root.Controls.Visible), tostring(root.Abilities.Size), tostring(root.Abilities:GetAttribute("TouchSize"))
	))
	screen:Step(frame(3, "KeyboardMouse"))
	table.insert(lines, "  binder (back on PC): Abilities.Size=" .. tostring(root.Abilities.Size) .. " Position=" .. tostring(root.Abilities.Position))
	local bar = AbilityBar.new(gui)
	if bar ~= nil then
		bar:Step({ Now = 0, ServerNow = 100, Device = "KeyboardMouse", Visible = true, SpecialKey = "F", Alive = true, SpecialId = "TidalSlam", SpecialReady = false, SpecialCharge = 0.25, SpecialLockedUntil = 103.2 })
		local slots = bar:Inspect().Slots
		table.insert(lines, string.format("  AbilityBar: %d slots, slot1 %s %s", #slots, tostring(slots[1].State), tostring(slots[1].Seconds)))
		if bar.Destroy then
			bar:Destroy()
		end
	else
		table.insert(lines, "  AbilityBar: nil")
	end
	screen:Destroy()
	host:Destroy()
end

local function touchBounds(source: ScreenGui): { [string]: { [string]: Rect } }
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	local screen = GameplayScreen.new({ Gui = gui, Store = Store.new() })
	screen:Step({ Dt = 1 / 60, Now = 1, ServerNow = Workspace:GetServerTimeNow(), Device = "Touch", Camera = Workspace.CurrentCamera })
	local root = gui:FindFirstChild("Screen") :: Instance
	local parts: { [string]: GuiObject } = {}
	for _, name in TOUCH_HUD_PARTS do
		local part = root:FindFirstChild(name)
		if part ~= nil and part:IsA("GuiObject") then
			parts[name] = part
		end
	end
	for _, child in (root:FindFirstChild("Top") :: Instance):GetChildren() do
		if child:IsA("GuiObject") then
			parts["Top." .. child.Name] = child
		end
	end
	local card = root:FindFirstChild("Minimap") :: GuiObject
	local result = {}
	for _, size in VIEWPORTS do
		local key = string.format("%dx%d", size.X, size.Y)
		result[key] = {}
		for name, part in parts do
			result[key][name] = HudGeometry.bounds(part, size)
		end
		local p, s = HudGeometry.solve(card, size)
		result[key]["(map card)"] = Rect.new(p, p + s)
	end
	screen:Destroy()
	host:Destroy()
	-- the mode label, as withModeLabel measures it (a copy driven by GameplayScreen, not stepped)
	local host2 = Instance.new("Folder")
	local gui2 = ScreenCloner.CloneScreen(source, host2)
	local screen2 = GameplayScreen.new({ Gui = gui2, Store = Store.new() })
	local label = gui2:FindFirstChild("ModeLabel", true) :: GuiObject
	for _, size in VIEWPORTS do
		local key = string.format("%dx%d", size.X, size.Y)
		result[key]["(mode label, withModeLabel)"] = HudGeometry.bounds(label, size)
	end
	screen2:Destroy()
	host2:Destroy()
	return result
end

return function()
	local ui = StarterGui:FindFirstChild("UI") :: Instance
	local live = ui:FindFirstChild("GameplayHUDScreen") :: ScreenGui
	local draft = (ui:FindFirstChild("Drafts") :: Instance):FindFirstChild("GameplayHUDScreen_Redesign") :: ScreenGui
	assert(live ~= nil and draft ~= nil, "live or draft missing")
	local lines = {}
	for _, pair in { { "LIVE", live }, { "DRAFT", draft } } do
		table.insert(lines, pair[1] .. ":")
		local ok, problem = pcall(geometry, pair[2], lines)
		if not ok then
			table.insert(lines, "  geometry ERROR " .. tostring(problem))
		end
		ok, problem = pcall(binder, pair[2], lines)
		if not ok then
			table.insert(lines, "  binder ERROR " .. tostring(problem))
		end
	end
	-- TouchLayout inputs: the draft's bounds never grow past the live's
	local okL, liveB = pcall(touchBounds, live)
	local okD, draftB = pcall(touchBounds, draft)
	if not (okL and okD) then
		table.insert(lines, "touch bounds ERROR " .. tostring(if okL then draftB else liveB))
	else
		local grown, shrunk, same = {}, 0, 0
		for key, parts in liveB do
			for name, a in parts do
				local b = draftB[key][name]
				if a ~= nil and b ~= nil then
					local d = math.max(a.Min.X - b.Min.X, a.Min.Y - b.Min.Y, b.Max.X - a.Max.X, b.Max.Y - a.Max.Y)
					if d > 0.01 then
						table.insert(grown, string.format("%s %s: live %s draft %s", key, name, fr(a), fr(b)))
					elseif math.max(math.abs(a.Min.X - b.Min.X), math.abs(a.Min.Y - b.Min.Y), math.abs(a.Max.X - b.Max.X), math.abs(a.Max.Y - b.Max.Y)) > 0.01 then
						shrunk += 1
					else
						same += 1
					end
				end
			end
		end
		table.insert(lines, string.format("TouchLayout inputs (%d viewports): %d bounds identical, %d smaller in the draft, %d GROWN%s", #VIEWPORTS, same, shrunk, #grown, if #grown > 0 then ":\n  - " .. table.concat(grown, "\n  - ") else ""))
	end
	return table.concat(lines, "\n")
end
