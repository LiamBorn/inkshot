--!strict
-- Hud/HudScreens — the match HUD presenters on DETACHED, script-free copies of the authored designer
-- screens (StarterGui.UI in Edit, ReplicatedStorage.UITemplates in a playtest; the place is only read),
-- driven by a Store with fake data: the top-10 kill bar (slot-10 rule, the viewer's yellow number),
-- scores / timer / mode + goal, the kill feed, ammo text, health, loadout slots and hidden hints; combat
-- text; the stage map (Teleporting: map name, mode, key bar per device; Group 311 in Drafts: teammates); the
-- results rows with leavers; the map vote.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local V1 = require(script.Parent.Parent.Parent.DevTools.HudV1Template) -- (2026-10-14, GameplayNew) the V1 HUD these checks were written for

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local AbilityBar = require(MatchHudFolder.Screens.AbilityBar)
local Catalog = require(Controllers.UIController.Catalog)
local KeyHints = require(MatchHudFolder.KeyHints)
local CombatTextScreen = require(MatchHudFolder.Screens.CombatTextScreen)
local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen)
local FeedLook = require(MatchHudFolder.Screens.GameplayScreen.FeedLook) -- (2026-10-16, GameplayHUDNew D25)
local MapVotingScreen = require(MatchHudFolder.Screens.MapVotingScreen)
local ResultsScreen = require(MatchHudFolder.Screens.ResultsScreen)
local StageMapScreen = require(MatchHudFolder.Screens.StageMapScreen)
local Store = require(MatchHudFolder.Store)
local WeaponIcon = require(MatchHudFolder.WeaponIcon)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local InkSplat = require(StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat)

local ATTR = Keys.CombatantAttributes
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")

local function template(name: string): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local found = if folder ~= nil then V1(folder:FindFirstChild(name)) else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

local function copy(name: string, host: Instance): ScreenGui?
	local source = template(name)
	return if source ~= nil then ScreenCloner.CloneScreen(source, host) else nil
end

-- 16 participants (8 v 8); the viewer is id 1 with `localKills` kills.
local function world(localKills: number): Store.Store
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
		[ATTR.HP] = 128,
		[ATTR.MaxHP] = 200,
		[ATTR.Ink] = 62,
		[ATTR.MaxInk] = 100,
		[ATTR.ActiveSlot] = 2,
		[ATTR.Ammo] = 9,
		[ATTR.MagSize] = 12,
		[ATTR.WeaponPrimary] = "InkAK",
		[ATTR.WeaponSecondary] = "InkPistol",
		[ATTR.WeaponUtility] = "InkGrenade",
		[ATTR.SpecialCharge] = 0.5,
	} :: { [string]: any } do
		store:ApplyAttribute(1, name, value)
	end
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({
		MatchId = "m1",
		Phase = "Playing",
		ModeId = "TeamDeathmatch",
		MapId = "TidewaterPlaza",
		MatchEndsAt = now + 125.4,
		Overtime = false,
		Data = { ScoreLimit = 500 },
	})
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 345 }, { Id = 2, Score = 290 } }, Combatants = {} })
	return store
end

local function frame(now: number?): GameplayScreen.FrameInfo
	return {
		Dt = 1 / 60,
		Now = now or 1,
		ServerNow = Workspace:GetServerTimeNow(),
		Device = "KeyboardMouse",
		Camera = Workspace.CurrentCamera,
	}
end

return function(t: TestKit.Context)
	t.describe("GameplayScreen", function()
		t.it("ranks the top ten with avatars and puts the viewer at #16 in slot 10, in yellow", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			t.expect(gui).never.toBeNil()
			if gui == nil then
				return
			end
			local store = world(0)
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			local view = screen:Inspect()
			t.expect(#view.Bar).toBe(10)
			t.expect(view.Bar[1].Rank).toBe("#1")
			t.expect(view.Bar[1].Kills).toBe("28") -- id 2: 30 - 2
			t.expect(view.Bar[1].Id).toBe(2)
			t.expect(view.Bar[2].Avatar).toBe("rbxthumb://type=AvatarHeadShot&id=156&w=150&h=150")
			t.expect(view.Bar[9].Rank).toBe("#9")
			t.expect(view.Bar[10].Rank).toBe("#16")
			t.expect(view.Bar[10].Id).toBe(1)
			t.expect(view.Bar[10].Local).toBe(true)
			t.expect(view.Bar[1].Local).toBe(false)
			t.expect(view.LocalRank).toBe(16)
			-- the viewer climbs into the top ten: a normal slot
			store:ApplyAttribute(1, ATTR.Kills, 40)
			screen:Step(frame(2))
			local after = screen:Inspect()
			t.expect(after.Bar[1].Id).toBe(1)
			t.expect(after.Bar[1].Local).toBe(true)
			t.expect(after.Bar[10].Rank).toBe("#10")
			screen:Destroy()
			host:Destroy()
		end)

		t.it("puts the kill bar's faces and the slots' guns straight on their blob (no well fill or outline)", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			t.expect(gui).never.toBeNil()
			if gui == nil then
				return
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world(0) })
			screen:Step(frame(1))
			local wells: { GuiObject } = {}
			for _, d in gui:GetDescendants() do
				local parent = d.Parent
				local inRoster = parent ~= nil and parent.Parent ~= nil and parent.Parent.Name == "Roster"
				local inSlot = parent ~= nil and string.match(parent.Name, "^Item%dBtn$") ~= nil
				if d.Name == "Well" and d:IsA("GuiObject") and (inRoster or inSlot) then
					table.insert(wells, d)
				end
			end
			t.expect(#wells >= 13).toBe(true) -- ten kill-bar slots + three weapon slots
			for _, well in wells do
				t.expect(well.BackgroundTransparency).toBe(1)
				local stroke = well:FindFirstChildOfClass("UIStroke")
				t.expect(stroke == nil or stroke.Enabled == false).toBe(true)
			end
			screen:Destroy()
			host:Destroy()
		end)

		t.it("shows mode, goal, scores (viewer's team left), the timer, ammo, health, slots and hints", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local store = world(3)
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			local view = screen:Inspect()
			t.expect(view.Mode).toBe("TEAM DEATHMATCH")
			t.expect(view.Goal).toBe("FIRST TO 500!") -- (Group 356) the designer's goal label is in capitals
			t.expect(view.Left.Team).toBe(1)
			t.expect(view.Left.Score).toBe("345")
			t.expect(view.Right.Score).toBe("290")
			t.expect(view.Timer).toBe("2:06")
			-- (2026-10-07, user request) the live screen shows no ammo count (AmmoCount = false): the ink bar does
			t.expect(gui:GetAttribute("AmmoCount")).toBe(false)
			t.expect(view.Ammo).toBeNil()
			local counted = copy("GameplayHUDScreen", host)
			if counted ~= nil then
				counted:SetAttribute("AmmoCount", true)
				local withCount = GameplayScreen.new({ Gui = counted, Store = store })
				withCount:Step(frame(1))
				local perRound = GameplayScreen.inkPerRound("InkPistol")
				t.expect(withCount:Inspect().Ammo).toBe(if perRound ~= nil then string.format("9 | %d", math.floor(62 / perRound + 1e-6)) else "9")
				withCount:Destroy()
			end
			t.expect(view.Hp).toBe("128")
			t.expect(view.HpFill).toBeCloseTo(0.64, 1e-6)
			t.expect(view.Items).toEqual({ "InkAK", "InkPistol", "InkGrenade" })
			t.expect(view.ActiveSlot).toBe(2)
			t.expect(view.Hints["Controls.EmoteKey"]).toBe("(hidden)")
			t.expect(view.Hints["Actions.ScoreboardKey"]).toBe("(hidden)")
			-- (2026-10-08, GameplayPolishing2.0) the key bar replaces the old hint row (Reload R): Grenade G, Leaderboard TAB
			t.expect(view.Hints["Actions.ReloadKey"]).toBe("(hidden)")
			t.expect(view.Hints["KeyBar.GrenadeShortcut.GrenadeKey"]).toBe("G")
			t.expect(view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"]).toBe("TAB")
			t.expect(view.Hints["Controls.SettingsKey"]).toBe("K")
			-- (2026-10-10, gun inspect) "Inspect [V]" under Settings, where Inspect has a key (hidden before it is bound)
			t.expect(view.Hints["Controls.InspectKey"]).toBe(if KeyHints.isBound("Inspect") then "V" else "(hidden)")
			-- the viewer on team 2: their team moves left
			store:ApplyAttribute(1, ATTR.TeamId, 2)
			screen:Step(frame(2))
			t.expect(screen:Inspect().Left.Score).toBe("290")
			-- touch: no key hints
			local touch = frame(3)
			touch.Device = "Touch"
			screen:Step(touch)
			t.expect(screen:Inspect().Hints["Actions.ReloadKey"]).toBe("(hidden)")
			t.expect(screen:Inspect().Hints["KeyBar.GrenadeShortcut.GrenadeKey"]).toBe("(hidden)")
			t.expect(screen:Inspect().Hints["Controls.InspectKey"]).toBe("(hidden)") -- (2026-10-10, gun inspect)
			screen:Destroy()
			host:Destroy()
		end)

		-- (2026-10-10, gun inspect; reference/gun_inspect/PLAN.md §5.1) The template's Inspect row moved into the Slide
		-- row's slot, right under Settings (1080 p: Settings 502-548, Inspect 562-608, the weapon plate from 657); it
		-- shows where Inspect has a key (V; the d-pad's down on a pad; not on touch, not under the open map). When the
		-- local player's inspect starts, its key cap bumps x1.1 and straight back in 0.19 s (Ui.bump, the score pop).
		t.it("(2026-10-10, gun inspect) shows Inspect right under Settings and bumps its key cap when an inspect starts", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: any
			local controls = root.Controls
			local row = controls.InspectKey :: Frame
			-- the template: the Slide row's height, the same x, the import's place kept in PrevPosition
			t.expect(row.Position.Y.Scale).toBeCloseTo((controls.SlideKey :: Frame).Position.Y.Scale, 1e-6)
			t.expect(row.Position.X.Scale).toBeCloseTo(0.535714269, 1e-6)
			t.expect(row:GetAttribute("PrevPosition")).toBe(tostring(UDim2.new(0.535714269, 0, 0.898230076, 0)))
			-- in 1080 p design px: 14 px under Settings, its key cap in the K column, clear of the weapon plate
			local function rectOf(path: string): Rect
				local node: Instance = root
				local min, size = Vector2.zero, Vector2.new(1920, 1080)
				for part in string.gmatch(path, "[^%.]+") do
					local g = node:FindFirstChild(part) :: GuiObject
					local s = Vector2.new(g.Size.X.Scale * size.X + g.Size.X.Offset, g.Size.Y.Scale * size.Y + g.Size.Y.Offset)
					local c = min + Vector2.new(g.Position.X.Scale * size.X + g.Position.X.Offset, g.Position.Y.Scale * size.Y + g.Position.Y.Offset)
					min = c - s * g.AnchorPoint
					size = s
					node = g
				end
				return Rect.new(min, min + size)
			end
			local settingsRect, inspectRect = rectOf("Controls.SettingsKey"), rectOf("Controls.InspectKey")
			t.expect(inspectRect.Min.Y - settingsRect.Max.Y).toBeCloseTo(14, 0.5)
			t.expect(inspectRect.Height).toBeCloseTo(settingsRect.Height, 0.5)
			t.expect(rectOf("Controls.InspectKey.Keycap").Max.X).toBeCloseTo(rectOf("Controls.SettingsKey.Keycap").Max.X, 0.5)
			if root:FindFirstChild("WeaponPanel") ~= nil then
				t.expect(inspectRect.Max.Y < rectOf("WeaponPanel").Min.Y - 40).toBe(true)
			end
			-- the screen: hidden until the first frame knows the device, then shown where Inspect has a key
			local store = world(3)
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			t.expect(row.Visible).toBe(false)
			screen:Step(frame(1))
			local bound = KeyHints.isBound("Inspect")
			t.expect(row.Visible).toBe(bound)
			t.expect(screen:Inspect().Hints["Controls.InspectKey"]).toBe(if bound then "V" else "(hidden)")
			t.expect((controls.EmoteKey :: Frame).Visible).toBe(false) -- still not in the game
			t.expect((controls.SlideKey :: Frame).Visible).toBe(false)
			-- the bump on the key cap's HudPop scale (TweenService must run: Studio pauses it while not drawing)
			UiFx.Configure({ ReducedMotion = false })
			local probe = Instance.new("NumberValue")
			TweenService:Create(probe, TweenInfo.new(0.03, Enum.EasingStyle.Linear), { Value = 1 }):Play()
			task.wait(0.12)
			local tweensRun = probe.Value > 0.5
			probe:Destroy()
			t.expect(screen:Inspect().InspectBumps).toBe(0)
			screen:SetInspecting(true)
			local pop = (row :: any).Keycap:FindFirstChild("HudPop") :: UIScale
			t.expect(pop ~= nil and pop:IsA("UIScale")).toBe(true)
			t.expect(screen:Inspect().Inspecting).toBe(true)
			t.expect(screen:Inspect().InspectBumps).toBe(1)
			screen:SetInspecting(true) -- the same start reported twice: one bump
			t.expect(screen:Inspect().InspectBumps).toBe(1)
			if tweensRun then
				local peak, started = 1, os.clock()
				while os.clock() - started < GameplayScreen.InspectBumpTime + 0.15 do
					peak = math.max(peak, pop.Scale)
					task.wait()
				end
				t.expect(if peak > 1.04 and peak <= GameplayScreen.InspectBump + 1e-3 then "bumped" else "peak " .. peak).toBe("bumped")
				t.expect(pop.Scale).toBeCloseTo(1, 1e-3)
			end
			screen:SetInspecting(false) -- an end: no bump
			t.expect(screen:Inspect().Inspecting).toBe(false)
			t.expect(screen:Inspect().InspectBumps).toBe(1)
			screen:SetInspecting(true) -- the next start bumps again
			t.expect(screen:Inspect().InspectBumps).toBe(2)
			-- reduced motion: no motion
			UiFx.Configure({ ReducedMotion = true })
			screen:SetInspecting(false)
			screen:SetInspecting(true)
			t.expect(pop.Scale).toBe(1)
			UiFx.ResetConfiguration()
			-- touch: no row (MobileController's INSPECT button); a pad: the pad's key; the open map hides the column
			local touch = frame(2)
			touch.Device = "Touch"
			screen:Step(touch)
			t.expect(screen:Inspect().Hints["Controls.InspectKey"]).toBe("(hidden)")
			local pad = frame(3)
			pad.Device = "Gamepad"
			screen:Step(pad)
			local padKey = KeyHints.text("Inspect", "Gamepad")
			t.expect(screen:Inspect().Hints["Controls.InspectKey"]).toBe(if padKey ~= "" then padKey else "(hidden)")
			screen:Step(frame(4))
			screen:SetMapOpen(true)
			t.expect(screen:Inspect().Hints["Controls.InspectKey"]).toBe("(hidden)")
			screen:SetMapOpen(false)
			t.expect(screen:Inspect().Hints["Controls.InspectKey"]).toBe(if bound then "V" else "(hidden)")
			screen:Destroy()
			host:Destroy()
		end)

		-- (2026-10-11, user request: "Right above the Settings button on the right of the screen make a Lobby button") The
		-- template's Lobby row (a copy of the Settings row) sits in the Emote row's slot, 14 px above Settings (1080 p:
		-- Lobby 442-488, Settings 502-548), its key cap in the K column, clear of a full kill feed. It shows on keyboards
		-- only ("Lobby [L]": no free pad button; touch has no key hints), not under the open map; :SetLobby writes its
		-- label (Text + Shadow) and colour (Busy white, Refused red); its Hit button covers the row for clicks.
		-- (2026-10-11, user request: "should be instant once u pressed") one press leaves: no "Leave?" (Armed) any more.
		t.it("(2026-10-11) shows Lobby [L] right above Settings on keyboards and writes the row's state", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: any
			local controls = root.Controls
			local row = controls:FindFirstChild("LobbyKey") :: Frame
			t.expect(row ~= nil and row:IsA("Frame")).toBe(true)
			t.expect(row.Position.Y.Scale).toBeCloseTo((controls.EmoteKey :: Frame).Position.Y.Scale, 1e-6)
			t.expect(row.Position.X.Scale).toBeCloseTo((controls.SettingsKey :: Frame).Position.X.Scale, 1e-6)
			local function rectOf(path: string): Rect
				local node: Instance = root
				local min, size = Vector2.zero, Vector2.new(1920, 1080)
				for part in string.gmatch(path, "[^%.]+") do
					local g = node:FindFirstChild(part) :: GuiObject
					local s = Vector2.new(g.Size.X.Scale * size.X + g.Size.X.Offset, g.Size.Y.Scale * size.Y + g.Size.Y.Offset)
					local c = min + Vector2.new(g.Position.X.Scale * size.X + g.Position.X.Offset, g.Position.Y.Scale * size.Y + g.Position.Y.Offset)
					min = c - s * g.AnchorPoint
					size = s
					node = g
				end
				return Rect.new(min, min + size)
			end
			local settingsRect, lobbyRect = rectOf("Controls.SettingsKey"), rectOf("Controls.LobbyKey")
			t.expect(settingsRect.Min.Y - lobbyRect.Max.Y).toBeCloseTo(14, 0.5)
			t.expect(lobbyRect.Height).toBeCloseTo(settingsRect.Height, 0.5)
			t.expect(rectOf("Controls.LobbyKey.Keycap").Max.X).toBeCloseTo(rectOf("Controls.SettingsKey.Keycap").Max.X, 0.5)
			local first, second = rectOf("KillFeed.Kill1"), rectOf("KillFeed.Kill2")
			t.expect(first.Max.Y + 4 * (second.Min.Y - first.Min.Y) < lobbyRect.Min.Y).toBe(true)
			local hit = row:FindFirstChild("Hit")
			t.expect(hit ~= nil and hit:IsA("GuiButton")).toBe(true)
			t.expect((hit :: GuiObject).Size).toBe(UDim2.fromScale(1, 1))
			t.expect((hit :: GuiObject).BackgroundTransparency).toBe(1)
			-- the screen: hidden until the first frame knows the device, then "Lobby [L]" on a keyboard
			local store = world(3)
			local screen = GameplayScreen.new({ Gui = gui, Store = store, Lobby = function() end })
			t.expect(row.Visible).toBe(false)
			screen:Step(frame(1))
			t.expect(row.Visible).toBe(true)
			t.expect(screen:Inspect().Hints["Controls.LobbyKey"]).toBe("L")
			local text = (row :: any).Label.Text :: TextLabel
			local shadow = (row :: any).Label.Shadow :: TextLabel
			t.expect(text.Text).toBe("Lobby")
			screen:SetLobby("Leaving...", "Busy")
			t.expect(text.Text).toBe("Leaving...")
			t.expect(shadow.Text).toBe("Leaving...")
			t.expect(text.TextColor3).toBe(Color3.new(1, 1, 1))
			t.expect(screen:Inspect().Lobby).toEqual({ Text = "Leaving...", Tone = "Busy" })
			screen:SetLobby("In combat", "Refused")
			t.expect(text.Text).toBe("In combat")
			t.expect(text.TextColor3).toBe(Color3.fromRGB(238, 42, 70))
			screen:SetLobby("Lobby", "Idle")
			t.expect(text.Text).toBe("Lobby")
			t.expect(text.TextColor3).toBe(Color3.new(1, 1, 1))
			-- a pad and touch: no row; the open map hides the column
			local pad = frame(2)
			pad.Device = "Gamepad"
			screen:Step(pad)
			t.expect(screen:Inspect().Hints["Controls.LobbyKey"]).toBe("(hidden)")
			local touch = frame(3)
			touch.Device = "Touch"
			screen:Step(touch)
			t.expect(screen:Inspect().Hints["Controls.LobbyKey"]).toBe("(hidden)")
			screen:Step(frame(4))
			t.expect(screen:Inspect().Hints["Controls.LobbyKey"]).toBe("L")
			screen:SetMapOpen(true)
			t.expect(screen:Inspect().Hints["Controls.LobbyKey"]).toBe("(hidden)")
			screen:SetMapOpen(false)
			t.expect(screen:Inspect().Hints["Controls.LobbyKey"]).toBe("L")
			screen:Destroy()
			host:Destroy()
		end)

		-- (2026-10-05) a point pops the scoring team's whole score box: ×1.1 and straight back (the user's reference video)
		t.it("(2026-10-09) a point punches the team's whole score box with ink bursting behind it, not the other team's", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			InkSplat.Configure({ Tier = function(): string
				return "High"
			end })
			local root = gui:FindFirstChild("Screen") :: any
			local bar = root.Top.TopBar
			local tilt = bar.LimeScore.Rotation
			local store = world(3)
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			t.expect(bar.LimeScore:FindFirstChild("HudPop")).toBeNil() -- the first scores are written without a punch
			store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 346 }, { Id = 2, Score = 290 } }, Combatants = {} })
			screen:Step(frame(2))
			t.expect(screen:Inspect().Left.Score).toBe("346")
			local pop = bar.LimeScore:FindFirstChild("HudPop") :: UIScale
			t.expect(pop ~= nil and pop:IsA("UIScale")).toBe(true)
			t.expect(bar.MagentaScore:FindFirstChild("HudPop")).toBeNil() -- the other team's box stays still
			-- the punch peaks at ScorePunch 0.06 plan s in (x4), the ink bursts behind in the team's colour
			screen:Step(frame(2 + InkSplat.scaled(0.06)))
			t.expect(pop.Scale).toBeCloseTo(GameplayScreen.ScorePunch, 1e-3)
			local burst = bar.LimeScore:FindFirstChild("InkBurst") :: ImageLabel
			t.expect(burst).never.toBeNil()
			t.expect(burst.Visible).toBe(true)
			t.expect(burst.ImageColor3).toBe(LIME)
			t.expect(burst.ZIndex < (bar.LimeScore.Blob :: GuiObject).ZIndex).toBe(true) -- behind the splat art
			local stamp = bar.LimeScore.Score:FindFirstChild("HudStamp") :: UIScale
			t.expect(stamp ~= nil and math.abs(stamp.Scale - 1) > 0.01).toBe(true) -- the number stamps (here past its hit)
			local droplets = 0
			for _, child in (root:FindFirstChild("InkFx") :: Frame):GetChildren() do
				if child:IsA("Frame") and child.Visible then
					droplets += 1
				end
			end
			t.expect(droplets).toBe(GameplayScreen.ScoreDroplets)
			-- at rest again, and still
			screen:Step(frame(2 + InkSplat.burstEnd() + 0.05))
			screen:Step(frame(2 + InkSplat.burstEnd() + 0.1))
			t.expect(pop.Scale).toBe(1)
			t.expect(burst.Visible).toBe(false)
			t.expect(stamp.Scale).toBe(1)
			t.expect(bar.LimeScore.Rotation).toBe(tilt) -- no wiggle
			-- reduced motion: no punch
			UiFx.Configure({ ReducedMotion = true })
			store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 347 }, { Id = 2, Score = 290 } }, Combatants = {} })
			screen:Step(frame(5))
			screen:Step(frame(5 + InkSplat.scaled(0.06)))
			t.expect(pop.Scale).toBe(1)
			InkSplat.Configure({ Tier = nil })
			UiFx.ResetConfiguration()
			screen:Destroy()
			host:Destroy()
		end)

		-- (Group 356) white splat art painted in team inks at runtime; the glosses stay white
		t.it("paints the score splats, their droplets and the kill-bar cards in team inks, never the glosses", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world(3) })
			screen:Step(frame(1))
			-- the middle of the paint (UiFx's light-to-dark shade of the ink), nil when unpainted
			local function paintOf(image: Instance?): Color3?
				local gradient = if image ~= nil then image:FindFirstChildOfClass("UIGradient") else nil
				if gradient == nil then
					return nil
				end
				local keys = gradient.Color.Keypoints
				return keys[1].Value:Lerp(keys[#keys].Value, 0.5)
			end
			local function isInk(color: Color3?, ink: Color3, other: Color3): boolean
				if color == nil then
					return false
				end
				local function distance(a: Color3, b: Color3): number
					return (Vector3.new(a.R, a.G, a.B) - Vector3.new(b.R, b.G, b.B)).Magnitude
				end
				return distance(color, ink) < distance(color, other)
			end
			local root = gui:FindFirstChild("Screen") :: any
			local bar = root.Top.TopBar
			-- the viewer is on team 1 (lime): lime left, magenta right
			t.expect(isInk(paintOf(bar.LimeScore.Blob), LIME, MAGENTA)).toBe(true)
			t.expect(isInk(paintOf(bar.LimeScore.Drip1), LIME, MAGENTA)).toBe(true)
			t.expect(isInk(paintOf(bar.MagentaScore.Blob), MAGENTA, LIME)).toBe(true)
			t.expect(isInk(paintOf(bar.MagentaScore.Drip4), MAGENTA, LIME)).toBe(true)
			t.expect(paintOf(bar.LimeScore.Gloss)).toBeNil()
			-- the kill bar: ranks 1-9 are ids 2-10 (even = magenta), slot 10 is the viewer (lime)
			local cards: { GuiObject } = {}
			for _, card in root.Top.Roster:GetChildren() do
				if card:IsA("GuiObject") and card.Visible then
					table.insert(cards, card)
				end
			end
			table.sort(cards, function(a, b)
				return a.Position.X.Scale < b.Position.X.Scale
			end)
			t.expect(#cards).toBe(10)
			for slot, card in cards do
				local lime = slot == 10 or slot % 2 == 0
				local paint = paintOf(card:FindFirstChild("Blob"))
				t.expect(isInk(paint, if lime then LIME else MAGENTA, if lime then MAGENTA else LIME)).toBe(true)
				t.expect(paintOf(card:FindFirstChild("Gloss"))).toBeNil()
			end
			screen:Destroy()
			host:Destroy()
		end)

		t.it("(2026-10-09) nothing wiggles: a kill punches its player's card, a point its box, both stay straight", function()
			-- (the 2026-10-08 wiggle stays for MotionStyle = "Goo": a kick swings wide, then dies away)
			local peak = 0
			for i = 0, 30 do
				peak = math.max(peak, math.abs(GameplayScreen.wiggleAngle(0, 0, i * 0.01, 0)))
			end
			t.expect(peak > GameplayScreen.WiggleKick * 0.5).toBe(true)
			t.expect(GameplayScreen.wiggleAngle(0, 0, GameplayScreen.WiggleKickTime + 0.01, 0)).toBe(0)
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local root = gui:FindFirstChild("Screen") :: any
			local boxes = { root.Top.TopBar.LimeScore, root.Top.TopBar.MagentaScore }
			local base: { [GuiObject]: number } = {}
			for _, box in boxes do
				base[box] = box.Rotation
			end
			for _, item in root.Top.Roster:GetDescendants() do
				if item:IsA("GuiObject") then
					base[item] = item.Rotation
				end
			end
			local store = world(3)
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			local cards: { GuiObject } = {}
			for _, item in root.Top.Roster:GetDescendants() do
				if item:IsA("UIScale") and item.Name == "HudCard" then
					table.insert(cards, item.Parent :: GuiObject)
				end
			end
			t.expect(#cards).toBe(10)
			-- the viewer (id 1, slot 10) splats someone: their card punches, nothing turns
			store:ApplyAttribute(1, ATTR.Kills, 4)
			screen:Step(frame(1.5))
			screen:Step(frame(1.5 + InkSplat.scaled(0.06)))
			local punched = 0
			for _, card in cards do
				local scale = card:FindFirstChild("HudCard") :: UIScale
				if scale.Scale > 1.15 then -- (a new card's pop never goes past ~1.05)
					punched += 1
				end
				t.expect(math.abs(card.Rotation - (base[card] or 0)) <= 1e-6).toBe(true)
			end
			t.expect(punched).toBe(1)
			-- the viewer's team scores: its box punches, both boxes stay straight
			store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 346 }, { Id = 2, Score = 290 } }, Combatants = {} })
			screen:Step(frame(3))
			screen:Step(frame(3 + InkSplat.scaled(0.06)))
			for _, box in boxes do
				t.expect(math.abs(box.Rotation - base[box]) <= 1e-6).toBe(true)
			end
			UiFx.ResetConfiguration()
			screen:Destroy()
			host:Destroy()
		end)

		t.it("(2026-10-08) draws the weapon bar's guns as white sketches: the selected one white, the others faded", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local store = world(3) -- slots InkAK, InkPistol, InkGrenade; slot 2 active
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			local root = gui:FindFirstChild("Screen") :: any
			local checked = 0
			for slot, weaponId in { "InkAK", "InkPistol", "InkGrenade" } do
				if not WeaponIcon.HasModel(weaponId) then
					continue
				end
				local view = root.Loadout["Item" .. slot .. "Btn"]:FindFirstChild("WeaponView", true) :: ViewportFrame?
				t.expect(view).never.toBeNil()
				if view == nil then
					continue
				end
				checked += 1
				-- a flat white silhouette: white parts, no textures, lit by white ambient light only
				t.expect(view.Ambient).toBe(Color3.new(1, 1, 1))
				t.expect(view.LightColor).toBe(Color3.new(0, 0, 0))
				-- a faint dark copy behind it, so a white gun reads on a white wall
				local shadow = view.Parent and (view.Parent :: Instance):FindFirstChild("WeaponShadow") :: ViewportFrame?
				t.expect(shadow).never.toBeNil()
				if shadow ~= nil then
					t.expect(shadow.ImageColor3).toBe(Color3.new(0, 0, 0))
					t.expect(shadow.ZIndex).toBeLessThan(view.ZIndex)
					t.expect(shadow.ImageTransparency > view.ImageTransparency).toBe(true)
				end
				for _, item in view:GetDescendants() do
					if item:IsA("BasePart") then
						t.expect(item.Color).toBe(Color3.new(1, 1, 1))
					end
					t.expect(item:IsA("SurfaceAppearance") or item:IsA("Decal") or item:IsA("Texture")).toBe(false)
				end
				if slot == 2 then
					t.expect(view.ImageColor3).toBe(Color3.new(1, 1, 1))
					t.expect(view.ImageTransparency).toBe(0)
				elseif gui:GetAttribute("Redesign") == true then
					-- (2026-10-11, HUD redesign R3c) the others white at 62 %, so they read on any floor
					t.expect(view.ImageTransparency).toBeCloseTo(0.38, 1e-3)
					t.expect(view.ImageColor3).toBe(Color3.new(1, 1, 1))
				else
					t.expect(view.ImageTransparency).toBeCloseTo(0.35, 1e-6)
					t.expect(view.ImageColor3.R < 0.9).toBe(true)
				end
			end
			t.expect(checked >= 2).toBe(true)
			screen:Destroy()
			host:Destroy()
		end)

		-- (Group 356) centre-anchored fills keep their bottom / left edge; (2026-10-07, user request) the killstreak meter
		-- is gone: the ability slots show the special's charge
		t.it("has no killstreak meter; the ink and health fills keep their edges", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local store = world(3) -- SpecialCharge 0.5, HP 128 / 200, ink 62 / 100
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			local view = screen:Inspect()
			t.expect(view.KillstreakText).toBeNil()
			local root = gui:FindFirstChild("Screen") :: any
			t.expect(root:FindFirstChild("Killstreak")).toBeNil()
			local function bottom(fill: GuiObject): number
				return fill.Position.Y.Scale + fill.Size.Y.Scale * (1 - fill.AnchorPoint.Y)
			end
			local function left(fill: GuiObject): number
				return fill.Position.X.Scale - fill.Size.X.Scale * fill.AnchorPoint.X
			end
			-- (2026-10-07) a gun with a magazine: the gauge shows its rounds (9 / 12), not the ink tank
			t.expect(root.Crosshair.InkTank.Fill.Size.Y.Scale).toBeCloseTo(9 / 12, 1e-6)
			t.expect(bottom(root.Crosshair.InkTank.Fill)).toBeCloseTo(1, 1e-6)
			-- (2026-10-12, crosshair redesign) a rig screen's horizontal gauge shows the same share (the old fill above is
			-- still written, hidden)
			local rig = (view :: any).Crosshair
			if rig ~= nil then
				t.expect(rig.Gauge.Fraction).toBeCloseTo(9 / 12, 0.01)
			end
			t.expect(root.HealthBar.Fill.Size.X.Scale).toBeCloseTo(0.64, 1e-6)
			t.expect(left(root.HealthBar.Fill)).toBeCloseTo(0, 1e-6)
			store:ApplyAttribute(1, ATTR.SpecialReady, true)
			local ready = frame(2)
			ready.Dt = 1 -- the bar's smoothing settles in one step
			screen:Step(ready)
			t.expect(screen:Inspect().KillstreakText).toBeNil()
			-- the slots' key caps: 1-3 on keyboard, none on touch
			t.expect(root.Loadout.Item2Btn.Keycap.Key.Text).toBe("2")
			local touch = frame(3)
			touch.Device = "Touch"
			screen:Step(touch)
			t.expect(root.Loadout.Item2Btn.Keycap.Visible).toBe(false)
			t.expect(screen:Inspect().KillstreakText).toBeNil()
			-- the slot column becomes a row at the bottom centre on touch, and a column again on PC
			local loadout = root.Loadout
			local items = { loadout.Item1Btn, loadout.Item2Btn, loadout.Item3Btn }
			t.expect(loadout:FindFirstChildOfClass("UIAspectRatioConstraint").AspectRatio > 1).toBe(true)
			t.expect(items[1].Position.Y.Scale).toBeCloseTo(items[3].Position.Y.Scale, 1e-6)
			t.expect(items[1].Position.X.Scale < items[2].Position.X.Scale and items[2].Position.X.Scale < items[3].Position.X.Scale).toBe(true)
			screen:Step(frame(4))
			t.expect(loadout:FindFirstChildOfClass("UIAspectRatioConstraint").AspectRatio < 1).toBe(true)
			t.expect(items[1].Position.X.Scale).toBeCloseTo(items[3].Position.X.Scale, 1e-6)
			t.expect(items[1].Position.Y.Scale < items[3].Position.Y.Scale).toBe(true)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("lists eliminations newest first (no headshot marks), and drops old ones", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local store = world(3)
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			for index = 1, 7 do
				screen:OnElimination({
					VictimId = 2 + index,
					KillerId = 1,
					AssistIds = {},
					SourceKind = "Weapon",
					WeaponId = "InkSniper",
					Position = Vector3.zero,
					ServerTime = index,
					Headshot = index == 7,
				}, 1)
			end
			screen:Step(frame(1.5))
			local feed = screen:Inspect().Feed
			local cap = if gui:GetAttribute("Redesign") == true then 4 else 5 -- (2026-10-11, HUD redesign R5) 4 rows
			t.expect(#feed).toBe(cap)
			t.expect(feed[cap]).toBe("P1 > InkSniper > P9") -- a head-zone splat looks like any other
			for _, descendant in gui:GetDescendants() do
				t.expect(descendant.Name).never.toBe("HeadshotMark")
			end
			screen:Step(frame(10)) -- past the lifetime
			t.expect(#screen:Inspect().Feed).toBe(0)
			screen:Destroy()
			host:Destroy()
		end)

		-- Chat 42: the user's live-session rows — an empty killer side with no icon (a sea death nobody
		-- caused), killer rows with no icon (specials) — and a killer the client never saw.
		t.it("draws every row complete: cause + skull, special pictograms, models, names from the event", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local store = world(3)
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			local base = { AssistIds = {}, Position = Vector3.zero, ServerTime = 1 }
			local function eliminate(fields: { [string]: any })
				local payload: { [string]: any } = table.clone(base)
				for key, value in fields do
					payload[key] = value
				end
				screen:OnElimination(payload :: any, 1)
			end
			eliminate({ VictimId = 5, SourceKind = "Environment", VictimName = "Liam" }) -- nobody to credit
			eliminate({ VictimId = 6, KillerId = 3, SourceKind = "Special", SpecialId = "TidalSlam", WeaponId = "InkAK" })
			eliminate({ VictimId = 8, KillerId = 3, SourceKind = "Special", SpecialId = "InkTempest" })
			eliminate({ VictimId = 10, KillerId = 99, KillerName = "cartermvp", SourceKind = "Bomb", SubWeaponId = "InkGrenade" })
			eliminate({ VictimId = 12, KillerId = 3, SourceKind = "Environment" }) -- credited sea death
			screen:Step(frame(1.5))
			local feed = screen:Inspect().Feed
			local expected = {
				"The sea > [Skull] > Liam",
				"P3 > [TidalSlam] > P6",
				"P3 > [InkTempest] > P8",
				"cartermvp > InkGrenade > P10",
				"P3 > [Skull] > P12",
			}
			if gui:GetAttribute("Redesign") == true then
				table.remove(expected, 1) -- (2026-10-11, HUD redesign R5) the feed keeps 4 rows: the oldest drops
			end
			t.expect(feed).toEqual(expected)
			-- the rows on screen: a name on the killer side, the weapon slot showing a model or a pictogram
			local rows = 0
			local feedFrame = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("KillFeed") :: Instance
			for _, row in feedFrame:GetChildren() do
				if row:IsA("GuiObject") and row.Visible and string.sub(row.Name, 1, 4) == "Line" then
					rows += 1
					local killerText = (row :: any).Killer.Text.Text
					t.expect(killerText ~= "").toBe(true)
					local weapon = row:FindFirstChild("Weapon") :: GuiObject
					t.expect(weapon.Visible).toBe(true)
					local view = weapon:FindFirstChild("WeaponView")
					local pictogram = weapon:FindFirstChild("Pictogram") :: GuiObject
					local showsModel = view ~= nil and (view :: GuiObject).Visible
					t.expect(showsModel or pictogram.Visible).toBe(true)
					t.expect(showsModel and pictogram.Visible).toBe(false)
					-- a square holder whatever icon it was rebuilt to, the icon drawn in white with dark holes
					t.expect(pictogram:FindFirstChildOfClass("UIAspectRatioConstraint")).never.toBeNil()
					local icon = pictogram:FindFirstChild("Icon")
					t.expect(icon).never.toBeNil()
					if pictogram.Visible and icon ~= nil then
						local name = tostring(icon:GetAttribute("IconName"))
						t.expect(table.find({ "Skull", "TidalSlam", "InkTempest" }, name)).never.toBeNil()
						for _, part in icon:GetChildren() do
							if part:IsA("Frame") and part:GetAttribute("IconRole") == "bg" and part.BackgroundTransparency < 1 then
								t.expect(part.BackgroundColor3.R < 0.3).toBe(true) -- a hole, not a white blob
							end
						end
					end
				end
			end
			t.expect(rows).toBe(#expected)
			screen:Destroy()
			host:Destroy()
		end)

		-- (2026-10-08, user request) Figma GameplayPolishing2.0 is the live feed: the design's pills, the gun drawn as on
		-- the weapon bar (its white sketch), killer and victim in their full team inks, the three centred as one group.
		t.it("(2026-10-08) draws GameplayPolishing2.0 feed pills: names in team ink around the gun's white sketch", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local feedFrame = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("KillFeed") :: Instance
			local template = feedFrame:FindFirstChild("Kill1") :: GuiObject
			t.expect(template:GetAttribute("FeedStyle")).toBe("Polishing2")
			local store = world(3)
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			-- (2026-10-16, D25) a teammate's splats (P3): the dark pill (the viewer's own are gold, see below)
			for index = 1, 2 do
				screen:OnElimination({
					VictimId = 2 * index,
					KillerId = 3,
					AssistIds = {},
					SourceKind = "Weapon",
					WeaponId = "InkAK",
					Position = Vector3.zero,
					ServerTime = index,
					Headshot = false,
				}, 1)
			end
			screen:Step(frame(1.5))
			t.expect(screen:Inspect().Feed).toEqual({ "P3 > InkAK > P2", "P3 > InkAK > P4" })
			t.expect(screen:Inspect().FeedLooks).toEqual({ "Normal", "Normal" })
			local rows: { GuiObject } = {}
			for _, row in feedFrame:GetChildren() do
				if row:IsA("GuiObject") and row.Visible and string.sub(row.Name, 1, 4) == "Line" then
					table.insert(rows, row)
				end
			end
			t.expect(#rows).toBe(2)
			for _, row in rows do
				local any = row :: any
				-- both names in their team's ink (the victim no longer greyed)
				t.expect(any.Killer.Text.TextColor3).toBe(LIME:Lerp(Color3.new(1, 1, 1), 0.25))
				t.expect(any.Victim.Text.TextColor3).toBe(MAGENTA:Lerp(Color3.new(1, 1, 1), 0.25))
				-- (2026-10-16, D25) not the viewer's: the white edge at 50 % (the yellow outline is gone)
				t.expect(any.Outline:FindFirstChildOfClass("UIStroke").Color).toBe(Color3.new(1, 1, 1))
				t.expect(any.Outline:FindFirstChildOfClass("UIStroke").Transparency).toBeCloseTo(0.5, 1e-3)
				local view = (row:FindFirstChild("Weapon") :: Instance):FindFirstChild("WeaponView") :: ViewportFrame?
				t.expect(view).never.toBeNil()
				if view ~= nil then
					t.expect(view.Ambient).toBe(Color3.new(1, 1, 1)) -- the sketch's flat white
					t.expect(view.LightColor).toBe(Color3.new(0, 0, 0))
				end
				-- killer | gun | victim, left to right, in the pill
				local killer, weapon, victim = any.Killer :: GuiObject, any.Weapon :: GuiObject, any.Victim :: GuiObject
				t.expect(killer.Position.X.Scale + killer.Size.X.Scale / 2 <= weapon.Position.X.Scale - weapon.Size.X.Scale / 2 + 1e-6).toBe(true)
				t.expect(weapon.Position.X.Scale + weapon.Size.X.Scale / 2 <= victim.Position.X.Scale - victim.Size.X.Scale / 2 + 1e-6).toBe(true)
			end
			-- the rows stack down from the template row's own (centre-anchored) place, one Kill1 -> Kill2 step apart
			-- (2026-10-08: the pills glide there on the screen's springs, stepped with its frames)
			local step = (feedFrame:FindFirstChild("Kill2") :: GuiObject).Position.Y.Scale - template.Position.Y.Scale
			for index = 1, 60 do
				screen:Step(frame(1.5 + index / 60))
			end
			table.sort(rows, function(a, b)
				return a.Position.Y.Scale < b.Position.Y.Scale
			end)
			t.expect(rows[1].Position.Y.Scale).toBeCloseTo(template.Position.Y.Scale, 1e-6)
			t.expect(rows[2].Position.Y.Scale).toBeCloseTo(template.Position.Y.Scale + step, 1e-4)
			for _, row in rows do
				t.expect(row.Position.X.Scale).toBeCloseTo(template.Position.X.Scale, 1e-4) -- slid in
			end
			t.expect(rows[1].AnchorPoint).toBe(Vector2.new(0.5, 0.5))
			screen:Destroy()
			host:Destroy()
		end)

		-- (2026-10-09, user request: "Make the text smaller in the health bar, and when the health bar goes down please
		-- make the colors look a bit better")
		t.it("(2026-10-09) keeps the HP number inside the health bar and the health colours vivid all the way down", function()
			-- green when full, red when nearly gone; every blend saturated and the hue moving steadily green -> red
			local full, empty = GameplayScreen.healthColor(1), GameplayScreen.healthColor(0)
			t.expect(full.G > full.R).toBe(true)
			t.expect(empty.R > 0.8 and empty.G < 0.25).toBe(true)
			local previous: number? = nil
			for index = 0, 40 do
				local hue, saturation, value = GameplayScreen.healthColor(index / 40):ToHSV()
				if hue > 0.8 then
					hue -= 1 -- the reds just below 360 degrees
				end
				t.expect(saturation > 0.5).toBe(true)
				t.expect(value > 0.85).toBe(true)
				if previous ~= nil then
					t.expect(hue >= previous - 1e-6).toBe(true)
				end
				previous = hue
			end
			-- the orange part is a clean orange (hue 20-40 degrees), not a salmon
			local orangeHue = GameplayScreen.healthColor(0.4):ToHSV()
			t.expect(orangeHue * 360 > 20 and orangeHue * 360 < 40).toBe(true)
			-- the low-health glow only brightens it a little (the old one washed it 25-50 % toward white: pink)
			t.expect(GameplayScreen.HealthPulse * 2 <= 0.2).toBe(true)
			local _, glowSaturation = GameplayScreen.healthColor(0.25):Lerp(Color3.new(1, 1, 1), GameplayScreen.HealthPulse * 2):ToHSV()
			t.expect(glowSaturation > 0.5).toBe(true)
			-- the HP number: a box inside the bar (it was 1.15 x the bar's height)
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world(3) })
			screen:Step(frame(1))
			local root = gui:FindFirstChild("Screen") :: any
			local bar = root:FindFirstChild("HealthBar") or root.Loadout:FindFirstChild("HealthBar")
			local number = bar:FindFirstChild("Value") :: GuiObject
			t.expect(number ~= nil).toBe(true)
			t.expect(number.Size.Y.Scale <= 0.9).toBe(true)
			t.expect(number.Size.X.Scale <= 0.14).toBe(true)
			t.expect(number.Position.X.Scale <= 1 and number.Position.X.Scale - number.Size.X.Scale >= 0.8).toBe(true)
			-- (2026-10-10, user request) a little bigger than 0.11 x 0.72; plain see-through digits: no outline, no shadow
			t.expect(number.Size.Y.Scale > 0.72 and number.Size.X.Scale > 0.11).toBe(true)
			local digits = number:FindFirstChild("Text") :: TextLabel
			t.expect(digits ~= nil).toBe(true)
			t.expect(digits.TextTransparency).toBeCloseTo(GameplayScreen.HealthTextTransparency, 1e-6)
			t.expect(GameplayScreen.HealthTextTransparency > 0.1 and GameplayScreen.HealthTextTransparency < 0.5).toBe(true)
			for _, label in number:GetChildren() do
				if label:IsA("TextLabel") then
					for _, stroke in label:GetChildren() do
						if stroke:IsA("UIStroke") then
							t.expect(stroke.Enabled).toBe(false)
						end
					end
					if label.Name == "Shadow" then
						t.expect(label.Visible).toBe(false)
					end
				end
			end
			screen:Destroy()
			host:Destroy()
		end)

		-- (2026-10-08, user request: "Make the kill feed pills slide in smoother")
		t.it("(2026-10-08) slides a new pill in from rest past the screen's edge, without a bounce; the others glide down", function()
			-- the spring: from rest (no first-frame jump), never past its place, settled in about half a second
			local x, v = 1.1, 0
			local path: { number } = {}
			for _ = 1, 60 do
				x, v = GameplayScreen.feedSpring(x, v, 0, 14, 1 / 60)
				table.insert(path, x)
			end
			t.expect(1.1 - path[1] < 0.04).toBe(true)
			for index = 2, #path do
				t.expect(path[index] <= path[index - 1] + 1e-12).toBe(true)
				t.expect(path[index] >= -1e-9).toBe(true)
			end
			t.expect(path[30] < 0.012).toBe(true)
			-- exact for any frame time: one 0.2 s step lands where twelve 1/60 s steps do
			local a = GameplayScreen.feedSpring(1.1, 0, 0, 14, 0.2)
			local b, bv = 1.1, 0
			for _ = 1, 12 do
				b, bv = GameplayScreen.feedSpring(b, bv, 0, 14, 1 / 60)
			end
			t.expect(a).toBeCloseTo(b, 1e-9)
			-- on the template
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local feedFrame = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("KillFeed") :: Instance
			local template = feedFrame:FindFirstChild("Kill1") :: GuiObject
			local step = (feedFrame:FindFirstChild("Kill2") :: GuiObject).Position.Y.Scale - template.Position.Y.Scale
			local screen = GameplayScreen.new({ Gui = gui, Store = world(3) })
			local function kill(victim: number)
				screen:OnElimination({
					VictimId = victim,
					KillerId = 1,
					AssistIds = {},
					SourceKind = "Weapon",
					WeaponId = "InkAK",
					Position = Vector3.zero,
					ServerTime = victim,
					Headshot = false,
				}, 1)
			end
			kill(2)
			local first: GuiObject? = nil
			for _, child in feedFrame:GetChildren() do
				if child:IsA("GuiObject") and child.Visible and string.sub(child.Name, 1, 4) == "Line" then
					first = child
				end
			end
			t.expect(first ~= nil).toBe(true)
			local row = first :: GuiObject
			-- it starts past the screen's edge (a feed width to the right) and glides in, never past its place
			t.expect(row.Position.X.Scale > template.Position.X.Scale + 1).toBe(true)
			local previous = row.Position.X.Scale
			for index = 1, 45 do
				screen:Step(frame(1.5 + index / 60))
				t.expect(row.Position.X.Scale <= previous + 1e-9).toBe(true)
				t.expect(row.Position.X.Scale >= template.Position.X.Scale - 1e-9).toBe(true)
				previous = row.Position.X.Scale
			end
			t.expect(row.Position.X.Scale).toBeCloseTo(template.Position.X.Scale, 1e-3)
			-- a second kill: the first pill glides down a slot over several frames (no jump)
			kill(4)
			screen:Step(frame(2.5))
			local y = row.Position.Y.Scale
			t.expect(y > template.Position.Y.Scale + 1e-6 and y < template.Position.Y.Scale + step * 0.5).toBe(true)
			for index = 1, 60 do
				screen:Step(frame(2.5 + index / 60))
			end
			t.expect(row.Position.Y.Scale).toBeCloseTo(template.Position.Y.Scale + step, 1e-4)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("(2026-10-08) centres a pill's killer, gun and victim as one group; long names share the room", function()
			-- short names keep their widths; the group stays centred (a wider killer moves it left by half as much)
			local left, killer, victim = GameplayScreen.feedGroup(0.1, 0.3, 0.17)
			t.expect(killer).toBe(0.1)
			t.expect(victim).toBe(0.3)
			local wider = GameplayScreen.feedGroup(0.2, 0.3, 0.17)
			t.expect(wider).toBeCloseTo(left - 0.05, 1e-9)
			-- a long victim: the short killer keeps its width, the victim gets the rest, inside the pill's straight part
			local left2, killer2, victim2 = GameplayScreen.feedGroup(0.1, 0.9, 0.17)
			t.expect(killer2).toBe(0.1)
			t.expect(victim2 < 0.9).toBe(true)
			t.expect(1 - 2 * left2 <= 0.92 + 1e-9).toBe(true) -- the group's width, clear of the pill's round ends
			-- two long names: half each, the same room
			local left3, killer3, victim3 = GameplayScreen.feedGroup(0.6, 0.7, 0.17)
			t.expect(killer3).toBeCloseTo(victim3, 1e-9)
			t.expect(killer3 + victim3).toBeCloseTo(killer2 + victim2, 1e-9)
			t.expect(left3).toBeCloseTo(left2, 1e-9)
		end)

		-- (2026-10-16, user request: GameplayHUDNew D25) the viewer's splat is a gold pill, the viewer splatted a red one (both
		-- pop x1.08); every other row, teammates' included, keeps the dark pill; Screen.KillFeed FeedColors = false brings
		-- back the yellow outline on the viewer's rows.
		t.it("(2026-10-16) the viewer's splat is a gold pill, the viewer splatted a red one; every other row the dark pill", function()
			-- pure: who a row is about, and the pop
			t.expect(FeedLook.kindOf({ KillerId = 1, HasKiller = true, VictimId = 2 }, 1)).toBe("Mine")
			t.expect(FeedLook.kindOf({ KillerId = 2, HasKiller = true, VictimId = 1 }, 1)).toBe("Died")
			t.expect(FeedLook.kindOf({ HasKiller = false, VictimId = 1 }, 1)).toBe("Died") -- the sea
			t.expect(FeedLook.kindOf({ KillerId = 3, HasKiller = true, VictimId = 2 }, 1)).toBe("Normal") -- a teammate's splat
			t.expect(FeedLook.kindOf({ KillerId = 2, HasKiller = true, VictimId = 3 }, 1)).toBe("Normal") -- a teammate splatted
			t.expect(FeedLook.kindOf({ KillerId = 1, HasKiller = true, VictimId = 2 }, 1, false)).toBe("Off")
			local peak = 0
			for index = 0, 60 do
				peak = math.max(peak, FeedLook.pop(index / 100, "Mine"))
			end
			t.expect(peak).toBeCloseTo(1.08, 1e-3)
			t.expect(FeedLook.pop(0.1, "Mine")).toBe(1) -- not before the slide settles
			t.expect(FeedLook.pop(0.6, "Died")).toBe(1)
			t.expect(FeedLook.pop(0.26, "Normal")).toBe(1)
			t.expect(FeedLook.pop(0.26, "Mine", true)).toBe(1) -- reduced motion
			-- on the template
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local feedFrame = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("KillFeed") :: Instance
			local templateGradient = ((feedFrame:FindFirstChild("Kill1") :: Instance):FindFirstChildOfClass("UIGradient")) :: UIGradient
			local screen = GameplayScreen.new({ Gui = gui, Store = world(3) })
			local function splat(killer: number?, victim: number)
				screen:OnElimination({
					VictimId = victim,
					KillerId = killer,
					AssistIds = {},
					SourceKind = if killer ~= nil then "Weapon" else "Environment",
					WeaponId = if killer ~= nil then "InkAK" else nil,
					Position = Vector3.zero,
					ServerTime = 1,
					Headshot = false,
				} :: any, 1)
			end
			splat(1, 2) -- the viewer's splat
			splat(2, 1) -- the viewer splatted
			splat(3, 4) -- a teammate's splat
			screen:Step(frame(1.25))
			t.expect(screen:Inspect().FeedLooks).toEqual({ "Mine", "Died", "Normal" })
			local rows: { [string]: any } = {}
			for _, row in feedFrame:GetChildren() do
				if row:IsA("GuiObject") and row.Visible and string.sub(row.Name, 1, 4) == "Line" then
					rows[(row :: any).Killer.Text.Text] = row
				end
			end
			local gold, red, dark = rows.P1, rows.P2, rows.P3
			t.expect(gold ~= nil and red ~= nil and dark ~= nil).toBe(true)
			if gold == nil or red == nil or dark == nil then
				return
			end
			local Looks = FeedLook.Looks :: any
			local function stops(row: any): (Color3, Color3, number)
				local gradient = row:FindFirstChildOfClass("UIGradient")
				local keys = gradient.Color.Keypoints
				return keys[1].Value, keys[#keys].Value, gradient.Transparency.Keypoints[1].Value
			end
			-- gold: #ffe36b -> #ffb31a, opaque, dark names with no outline or shadow copy, a #fff6c4 edge, a gold glow, popping
			local top, bottom, opacity = stops(gold)
			t.expect(top).toBe(Looks.Mine.Top)
			t.expect(bottom).toBe(Looks.Mine.Bottom)
			t.expect(opacity).toBeCloseTo(0, 1e-6)
			for _, side in { gold.Killer, gold.Victim } do
				t.expect(side.Text.TextColor3).toBe(Looks.Mine.Names)
				t.expect(side.Text:FindFirstChildOfClass("UIStroke").Enabled).toBe(false)
				t.expect(side.Shadow.Visible).toBe(false)
			end
			local goldEdge = gold.Outline:FindFirstChildOfClass("UIStroke")
			t.expect(goldEdge.Color).toBe(Looks.Mine.Edge)
			t.expect(goldEdge.Transparency).toBeCloseTo(0, 1e-6)
			local goldGlow = gold:FindFirstChildOfClass("UIShadow") :: any
			if goldGlow ~= nil then
				t.expect(goldGlow.Color).toBe(Looks.Mine.Glow)
				t.expect(goldGlow:GetAttribute("BaseBlur")).toBe(FeedLook.GlowBlur)
			end
			t.expect(gold.FeedPop.Scale > 1.03).toBe(true) -- 0.25 s in
			local view = gold.Weapon:FindFirstChild("WeaponView") :: ViewportFrame?
			if view ~= nil then
				t.expect(view.ImageColor3).toBe(Looks.Mine.Icon) -- the gun's sketch dark on gold
			end
			-- red: #ff5d67 -> #d41f35, white names keep their outline, a #ffd2d6 edge, popping
			top, bottom = stops(red)
			t.expect(top).toBe(Looks.Died.Top)
			t.expect(bottom).toBe(Looks.Died.Bottom)
			t.expect(red.Killer.Text.TextColor3).toBe(Color3.new(1, 1, 1))
			t.expect(red.Victim.Text.TextColor3).toBe(Color3.new(1, 1, 1))
			t.expect(red.Killer.Text:FindFirstChildOfClass("UIStroke").Enabled).toBe(true)
			t.expect(red.Outline:FindFirstChildOfClass("UIStroke").Color).toBe(Looks.Died.Edge)
			t.expect(red.FeedPop.Scale > 1.03).toBe(true)
			-- a teammate's splat: the template's dark pill, names in team inks, a white 50 % edge, no pop
			top, bottom, opacity = stops(dark)
			t.expect(top).toBe(templateGradient.Color.Keypoints[1].Value)
			t.expect(opacity).toBeCloseTo(templateGradient.Transparency.Keypoints[1].Value, 1e-6)
			t.expect(dark.Killer.Text.TextColor3).toBe(LIME:Lerp(Color3.new(1, 1, 1), 0.25))
			t.expect(dark.Outline:FindFirstChildOfClass("UIStroke").Transparency).toBeCloseTo(0.5, 1e-3)
			t.expect(dark.FeedPop.Scale).toBe(1)
			-- the pops settle
			for index = 1, 30 do
				screen:Step(frame(1.25 + index / 60))
			end
			t.expect(gold.FeedPop.Scale).toBe(1)
			t.expect(red.FeedPop.Scale).toBe(1)
			-- a new round: the rows slide out; reused for teammates' splats they are dark pills again
			screen:Reset()
			for index = 1, 90 do
				screen:Step(frame(2 + index / 60))
			end
			for victim = 4, 8, 2 do
				splat(3, victim)
			end
			screen:Step(frame(3.6))
			t.expect(screen:Inspect().FeedLooks).toEqual({ "Normal", "Normal", "Normal" })
			for _, row in feedFrame:GetChildren() do
				if row:IsA("GuiObject") and row.Visible and string.sub(row.Name, 1, 4) == "Line" then
					local any = row :: any
					t.expect((stops(any))).toBe(templateGradient.Color.Keypoints[1].Value)
					t.expect(any.Killer.Text:FindFirstChildOfClass("UIStroke").Enabled).toBe(true)
					t.expect(any.Killer.Shadow.Visible).toBe(true)
					local glow = row:FindFirstChildOfClass("UIShadow") :: any
					if goldGlow ~= nil and glow ~= nil then
						t.expect(glow.Color).toBe(Color3.new(0, 0, 0)) -- the template's dark drop shadow
					end
				end
			end
			screen:Destroy()
			-- FeedColors = false: the 2026-10-08 look, the viewer's rows outlined yellow
			local other = copy("GameplayHUDScreen", host) :: ScreenGui
			local otherFeed = (other:FindFirstChild("Screen") :: Instance):FindFirstChild("KillFeed") :: Instance
			otherFeed:SetAttribute("FeedColors", false)
			local before = GameplayScreen.new({ Gui = other, Store = world(3) })
			before:OnElimination({
				VictimId = 2,
				KillerId = 1,
				AssistIds = {},
				SourceKind = "Weapon",
				WeaponId = "InkAK",
				Position = Vector3.zero,
				ServerTime = 1,
				Headshot = false,
			}, 1)
			before:Step(frame(1.25))
			t.expect(before:Inspect().FeedLooks).toEqual({ "Off" })
			for _, row in otherFeed:GetChildren() do
				if row:IsA("GuiObject") and row.Visible and string.sub(row.Name, 1, 4) == "Line" then
					local any = row :: any
					t.expect(any.Outline:FindFirstChildOfClass("UIStroke").Color).toBe(Color3.fromRGB(255, 226, 64))
					t.expect((stops(any))).toBe(templateGradient.Color.Keypoints[1].Value)
					t.expect(any.Killer.Text.TextColor3).toBe(LIME:Lerp(Color3.new(1, 1, 1), 0.25))
					t.expect(any.FeedPop.Scale).toBe(1)
				end
			end
			before:Destroy()
			host:Destroy()
		end)

		-- (2026-10-16, GameplayHUDNew §7) that layout's feed keeps 5 pills, each for 8 s; other layouts keep theirs.
		t.it("(2026-10-16) on a GameplayHUDNew layout the feed keeps 5 pills for 8 s; other layouts keep theirs", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local function fill(screen: GameplayScreen.GameplayScreen)
				for index = 1, 6 do
					screen:OnElimination({
						VictimId = 2 * index,
						KillerId = 3,
						AssistIds = {},
						SourceKind = "Weapon",
						WeaponId = "InkAK",
						Position = Vector3.zero,
						ServerTime = index,
						Headshot = false,
					}, 1)
				end
			end
			gui:SetAttribute("Layout", GameplayScreen.HudNewLayout)
			local screen = GameplayScreen.new({ Gui = gui, Store = world(3) })
			fill(screen)
			screen:Step(frame(1.1))
			t.expect(#screen:Inspect().Feed).toBe(5)
			screen:Step(frame(8.9)) -- 7.9 s on
			t.expect(#screen:Inspect().Feed).toBe(5)
			screen:Step(frame(9.05)) -- 8.05 s
			t.expect(#screen:Inspect().Feed).toBe(0)
			screen:Destroy()
			-- without the layout: 4 rows on a Redesign screen (else FeedModel's 5), FeedModel's 6 s
			local other = copy("GameplayHUDScreen", host) :: ScreenGui
			other:SetAttribute("Layout", nil)
			local before = GameplayScreen.new({ Gui = other, Store = world(3) })
			fill(before)
			before:Step(frame(1.1))
			t.expect(#before:Inspect().Feed).toBe(if other:GetAttribute("Redesign") == true then GameplayScreen.RedesignFeedRows else 5)
			before:Step(frame(7.05))
			t.expect(#before:Inspect().Feed).toBe(0)
			before:Destroy()
			host:Destroy()
		end)

		-- (2026-10-08, user requests) GameplayPolishing2.0's dark plate lists every gun, as the user's reference image:
		-- each slot's sketch with its key on the right; the gun in hand white at full size, the plate behind it and its
		-- name underneath (the game's font); the others faded and smaller. The Grenade / Leaderboard bar under it.
		-- PC / console; touch keeps the tappable slot row.
		t.it("(2026-10-08) lists every gun on the plate: the one in hand white with the plate and its name, the others faded", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			-- the slide needs TweenService running: Studio's Edit mode pauses it while its view is not drawn
			local probe = Instance.new("NumberValue")
			TweenService:Create(probe, TweenInfo.new(0.03, Enum.EasingStyle.Linear), { Value = 1 }):Play()
			task.wait(0.12)
			local tweensRun = probe.Value > 0.5
			probe:Destroy()
			local root = gui:FindFirstChild("Screen") :: any
			local list = root.WeaponPanel
			local store = world(3) -- InkAK / InkPistol / InkGrenade, slot 2 (InkPistol) in hand
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			local view = screen:Inspect()
			local panel = view.Panel
			t.expect(panel).never.toBeNil()
			if panel == nil then
				return
			end
			t.expect(panel.Slots).toEqual({ "InkAK", "InkPistol", "InkGrenade" })
			t.expect(panel.Keys).toEqual({ "1", "2", "3" })
			t.expect(panel.Active).toBe(2)
			t.expect(panel.Weapon).toBe("InkPistol")
			t.expect(panel.Name).toBe(Catalog.weapon("InkPistol").Name)
			t.expect(panel.Name ~= "").toBe(true)
			t.expect(panel.Shown).toBe(true)
			t.expect(view.LoadoutShown).toBe(false) -- the plate's list replaces the slot column
			-- the plate and the name sit on the gun in hand; the name in the game's font
			t.expect(list.Highlight.Position).toBe(list.Slot2.Position)
			t.expect(list.Highlight.GunName.Text.FontFace.Family).toBe("rbxasset://fonts/families/FredokaOne.json")
			t.expect(list.Highlight.GunName.Shadow.Text).toBe(panel.Name)
			-- the gun in hand white at full size, the others faded (the weapon bar's idle look) and smaller
			local function look(index: number): (ViewportFrame?, number)
				local slot = list["Slot" .. index]
				return slot.Gun:FindFirstChild("WeaponView") :: ViewportFrame?, slot.Gun.SlotScale.Scale
			end
			for index, weaponId in { "InkAK", "InkPistol", "InkGrenade" } do
				if not WeaponIcon.HasModel(weaponId) then
					continue
				end
				local gun, scale = look(index)
				t.expect(gun).never.toBeNil()
				if gun ~= nil then
					t.expect(gun.Ambient).toBe(Color3.new(1, 1, 1)) -- the sketch
					t.expect(gun.LightColor).toBe(Color3.new(0, 0, 0))
					if index == 2 then
						t.expect(gun.ImageColor3).toBe(Color3.new(1, 1, 1))
						t.expect(gun.ImageTransparency).toBe(0)
						t.expect(scale).toBe(1)
					else
						t.expect(gun.ImageTransparency > 0.2).toBe(true)
						-- (2026-10-11, HUD redesign R3c) white at 62 % on the redesign, the grey idle look before
						t.expect(gun.ImageColor3 ~= Color3.new(1, 1, 1)).toBe(gui:GetAttribute("Redesign") ~= true)
						t.expect(scale < 1).toBe(true)
					end
				end
			end
			t.expect(view.Hints["KeyBar.GrenadeShortcut.GrenadeKey"]).toBe(KeyHints.text("SubWeapon", "KeyboardMouse"))
			t.expect(view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"]).toBe("TAB")
			-- another gun in hand: the plate slides to it, the name pops, the guns swap looks
			store:ApplyAttribute(1, ATTR.ActiveSlot, 1)
			screen:Step(frame(2))
			view = screen:Inspect()
			t.expect((view.Panel :: any).Active).toBe(1)
			t.expect((view.Panel :: any).Weapon).toBe("InkAK")
			t.expect((view.Panel :: any).Name).toBe(Catalog.weapon("InkAK").Name)
			if WeaponIcon.HasModel("InkAK") then
				t.expect((look(1) :: ViewportFrame).ImageTransparency).toBe(0)
			end
			if WeaponIcon.HasModel("InkPistol") then
				t.expect((look(2) :: ViewportFrame).ImageTransparency > 0.2).toBe(true)
			end
			if gui:GetAttribute("Redesign") == true then
				-- (2026-10-11, HUD redesign) the name stamps down from x1.3 instead of popping up from x0.8
				t.expect(list.Highlight.GunName.PanelPop.Scale >= 1).toBe(true)
			else
				t.expect(list.Highlight.GunName.PanelPop.Scale < 1).toBe(true)
			end
			if tweensRun then
				task.wait(0.4)
				t.expect(list.Highlight.Position.Y.Scale).toBeCloseTo(list.Slot1.Position.Y.Scale, 1e-3)
				local _, inHand = look(1)
				local _, idle = look(2)
				t.expect(inHand).toBeCloseTo(1, 1e-3)
				t.expect(idle < 1).toBe(true)
			end
			-- the map open on PC: the bar steps aside, the plate stays (as the slot column did)
			screen:SetMapOpen(true)
			t.expect(root.KeyBar.Visible).toBe(false)
			t.expect(root.WeaponPanel.Visible).toBe(true)
			screen:SetMapOpen(false)
			t.expect(root.KeyBar.Visible).toBe(true)
			-- touch: the tappable slot row, no plate, no bar
			local touch = frame(3)
			touch.Device = "Touch"
			screen:Step(touch)
			view = screen:Inspect()
			t.expect((view.Panel :: any).Shown).toBe(false)
			t.expect(view.LoadoutShown).toBe(true)
			t.expect(view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"]).toBe("(hidden)")
			-- a pad: the pad's keys (a slot without a pad key shows none)
			local pad = frame(4)
			pad.Device = "Gamepad"
			screen:Step(pad)
			view = screen:Inspect()
			t.expect(view.LoadoutShown).toBe(false)
			-- (2026-10-10) the leaderboard is keyboard only for now: no shortcut on a pad (VIEW holds the map)
			t.expect(view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"]).toBe("(hidden)")
			t.expect(view.Hints["KeyBar.GrenadeShortcut.GrenadeKey"]).toBe(KeyHints.text("SubWeapon", "Gamepad"))
			for index = 1, 3 do
				local key = KeyHints.text("Slot" .. index, "Gamepad")
				t.expect((view.Panel :: any).Keys[index]).toBe(if key ~= "" then key else "(hidden)")
			end
			-- an empty slot is left out
			store:ApplyAttribute(1, ATTR.WeaponUtility, "")
			screen:Step(frame(5))
			t.expect((screen:Inspect().Panel :: any).Slots[3]).toBe("(hidden)")
			UiFx.ResetConfiguration()
			screen:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("CombatTextScreen", function()
		-- (2026-10-11) a failed expectation ends a test before its own UiFx.ResetConfiguration(): reset after each one
		t.afterEach(function()
			UiFx.ResetConfiguration()
		end)

		-- (2026-10-11, the points feed's ink-splat motion; reference/points_feed_motion/PLAN.md §3) a frame of the feed at
		-- `now`: KeyboardMouse unless `device`; `zoomed` = the viewer aims (E2)
		local function feedFrame(now: number, device: string?, zoomed: boolean?): CombatTextScreen.FrameInfo
			return {
				Dt = 1 / 60,
				Now = now,
				Camera = Workspace.CurrentCamera,
				Device = device or "KeyboardMouse",
				Zoomed = zoomed == true,
			}
		end

		-- (2026-10-11) a TextLabel, or the "Text" label of a designer text frame (Frame { Shadow, Text })
		local function textOf(node: Instance?): TextLabel?
			if node == nil then
				return nil
			end
			if node:IsA("TextLabel") then
				return node
			end
			local text = node:FindFirstChild("Text")
			return if text ~= nil and text:IsA("TextLabel") then text else nil
		end

		-- (2026-10-11) the feed's list rows on screen, top first. The module draws the list with a pool (BonusRow1,
		-- BonusRow2 and its runtime copies FeedRow3 / FeedRow4), each moved to its slot, so a row is found by what it
		-- shows and where: { Label = its label's text, Y = its Position.Y.Scale, Row = the row }
		local function listRows(feed: Instance): { { Label: string, Y: number, Row: GuiObject } }
			local list: { { Label: string, Y: number, Row: GuiObject } } = {}
			for _, name in { "BonusRow1", "BonusRow2", "FeedRow3", "FeedRow4" } do
				local row = feed:FindFirstChild(name)
				if row ~= nil and row:IsA("GuiObject") and row.Visible then
					local text = textOf(row:FindFirstChild("Label"))
					table.insert(list, { Label = if text ~= nil then text.Text else "", Y = row.Position.Y.Scale, Row = row })
				end
			end
			table.sort(list, function(a, b): boolean
				return a.Y < b.Y
			end)
			return list
		end

		-- (2026-10-07) the live template is Figma "Gameplay Polishing" 538:2173 (DamageNumbers + PointsFeed)
		t.it("(Gameplay Polishing) one number per enemy that adds up: white body hits, gold head hits, red on the splat", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			local screen = CombatTextScreen.new(gui)
			local camera = Workspace.CurrentCamera
			screen:OnHit(7, 30, "Body", Vector3.new(0, 5, 0), false, false, 1)
			screen:OnHit(7, 24, "Body", Vector3.new(0, 5, 0), false, false, 1.1)
			t.expect(screen:Inspect().Numbers).toEqual({ "54:White" })
			screen:OnHit(7, 60, "Head", Vector3.new(0, 6, 0), false, false, 1.2)
			t.expect(screen:Inspect().Numbers).toEqual({ "114:Gold" })
			screen:OnHit(9, 40, "Body", nil, false, false, 1.25) -- another enemy: its own number
			screen:OnHit(9, 10, nil, nil, true, false, 1.26) -- blocked (spawn protection): nothing
			screen:OnHit(7, 89, "Body", Vector3.new(0, 5, 0), false, true, 1.3) -- the hit that splats
			local view = screen:Inspect()
			t.expect(view.Hits).toBe(5)
			t.expect(view.Numbers).toEqual({ "203:Red", "40:White" })
			screen:Step({ Dt = 1 / 60, Now = 1.4, Camera = camera })
			-- the red number holds (KillHold); the white one fades NumberHold s after its last hit
			screen:Step({ Dt = 1 / 60, Now = 2.0, Camera = camera })
			t.expect(screen:Inspect().ActiveNumbers).toBe(2)
			screen:Step({ Dt = 1 / 60, Now = 2.6, Camera = camera })
			t.expect(screen:Inspect().ActiveNumbers).toBe(0)
			-- a new hit on the splatted enemy's id later starts a new number
			screen:OnHit(7, 12, "Body", nil, false, false, 3)
			t.expect(screen:Inspect().Numbers).toEqual({ "12:White" })
			host:Destroy()
		end)

		t.it("(Gameplay Polishing) the points feed: the splat's coins, its bonus lines and the count-up to the total", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			local screen = CombatTextScreen.new(gui)
			local camera = Workspace.CurrentCamera
			local rates = KillRewards.rates(nil)
			local streak = ProgressionConfig.KillBonuses.DominatingStreak
			local reward = KillRewards.forSplat(true, streak, nil) -- a head-hit finish that makes the streak Dominating
			screen:OnKill(4, "P4", reward, 1)
			screen:OnKill(4, "P4", reward, 1.1) -- the same splat reported twice: once
			local view = screen:Inspect()
			t.expect(view.Kills).toBe(1)
			t.expect(view.FeedShown).toBe(true)
			t.expect(view.FeedLabel).toBe("Eliminated P4")
			t.expect(view.FeedPoints).toBe("+" .. rates.PerSplat .. "p")
			t.expect(view.FeedBonus).toEqual({ "+" .. rates.PerHeadshot .. "p Headshot", "+" .. rates.PerDominating .. "p Dominating!" })
			screen:Step({ Dt = 1 / 60, Now = 2.5, Camera = camera })
			t.expect(screen:Inspect().FeedPoints).toBe("+" .. reward.Total .. "p")
			screen:Step({ Dt = 1 / 60, Now = 5, Camera = camera })
			t.expect(screen:Inspect().FeedShown).toBe(false)
			-- a plain splat: just its line
			screen:OnKill(5, "P5", KillRewards.forSplat(false, 1, nil), 6)
			t.expect(screen:Inspect().FeedBonus).toEqual({})
			t.expect(screen:Inspect().FeedLabel).toBe("Eliminated P5")
			host:Destroy()
		end)

		-- (2026-10-08, user request: coins for "Assisting")
		-- (2026-10-11, points feed motion: PLAN.md §3.2) an assist while a splat shows no longer starts the feed over:
		-- "+3p Assisting" slides in on top of the rows (they move down a slot), the line keeps the splat's name and the
		-- number counts on to the running total. With the feed hidden an assist still shows on the kill line, no rows.
		t.it("the points feed shows an assist's coins as '+Np Assisting': on top of a showing splat's rows, else on the kill line", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local screen = CombatTextScreen.new(gui)
			local feed = (gui:FindFirstChild("Screen") :: any).PointsFeed
			local topY, nextY = feed.BonusRow1.Position.Y.Scale, feed.BonusRow2.Position.Y.Scale -- the list's two slots
			local function leftOf(row: any): number -- a row's left edge (feed widths)
				return row.Position.X.Scale - row.Size.X.Scale * row.AnchorPoint.X
			end
			local topLeft, nextLeft = leftOf(feed.BonusRow1), leftOf(feed.BonusRow2)
			local rates = KillRewards.rates(nil)
			local kill = KillRewards.forSplat(true, 1, nil) -- a splat with a bonus row first
			local reward = KillRewards.forAssist(nil)
			screen:OnKill(4, "P4", kill, 1)
			screen:OnAssist(6, reward, 2)
			screen:OnAssist(6, reward, 2.1) -- the same assist reported twice: once
			local view = screen:Inspect()
			t.expect(view.Assists).toBe(1)
			t.expect(view.FeedShown).toBe(true)
			t.expect(view.FeedLabel).toBe("Eliminated P4") -- the line keeps the splat's name
			t.expect(view.FeedBonus).toEqual({ "+" .. rates.PerAssist .. "p Assisting", "+" .. rates.PerHeadshot .. "p Headshot" })
			t.expect(view.FeedTotal).toBe(kill.Total + reward.Total)
			t.expect(view.FeedRunning).toBe(kill.Total + reward.Total)
			-- settled: the number at the running total, "Assisting" in the top slot, the Headshot row one slot down
			screen:Step(feedFrame(2 + CombatTextScreen.FeedComboCount + 0.05))
			t.expect(screen:Inspect().FeedPoints).toBe("+" .. (kill.Total + reward.Total) .. "p")
			local rows = listRows(feed)
			t.expect(#rows).toBe(2)
			if #rows == 2 then
				t.expect(rows[1].Label).toBe(KillRewards.Labels.Assist)
				t.expect(rows[1].Y).toBeCloseTo(topY, 1e-3)
				t.expect(leftOf(rows[1].Row)).toBeCloseTo(topLeft, 1e-3)
				t.expect(rows[2].Label).toBe(KillRewards.Labels.Headshot)
				t.expect(rows[2].Y).toBeCloseTo(nextY, 1e-3)
				t.expect(leftOf(rows[2].Row)).toBeCloseTo(nextLeft, 1e-3) -- moved down a slot: on the list's left edge
			end
			-- the hold counts from the assist (the latest event)
			screen:Step(feedFrame(2 + CombatTextScreen.FeedSplatHold + 0.4))
			t.expect(screen:Inspect().FeedShown).toBe(false)
			-- with the feed hidden: "+Np Assisting" on the kill line, no bonus rows, nothing to count up
			screen:OnAssist(8, reward, 5)
			view = screen:Inspect()
			t.expect(view.Assists).toBe(2)
			t.expect(view.FeedShown).toBe(true)
			t.expect(view.FeedLabel).toBe("Assisting")
			t.expect(view.FeedPoints).toBe("+" .. reward.Total .. "p")
			t.expect(view.FeedBonus).toEqual({})
			t.expect(view.FeedTotal).toBe(reward.Total)
			screen:Step(feedFrame(6))
			t.expect(screen:Inspect().FeedPoints).toBe("+" .. reward.Total .. "p")
			-- a splat while it shows takes the line (a combo: the coins add up)
			local plain = KillRewards.forSplat(false, 1, nil)
			screen:OnKill(7, "P7", plain, 6.5)
			t.expect(screen:Inspect().FeedLabel).toBe("Eliminated P7")
			t.expect(screen:Inspect().FeedRunning).toBe(reward.Total + plain.Total)
			UiFx.ResetConfiguration()
			host:Destroy()
		end)

		-- (2026-10-08, the user's reference video 3) the line decodes left to right (no slam), the number flashes
		-- yellow, the bonus rows pop in one after another, the number counts up from the start
		t.it("(2026-10-08) brings the points feed in like the reference: decoding line, yellow flash, rows one by one", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local screen = CombatTextScreen.new(gui)
			local camera = Workspace.CurrentCamera
			local feed = (gui:FindFirstChild("Screen") :: any).PointsFeed
			local label = feed.KillRow.Line.Label
			local streak = ProgressionConfig.KillBonuses.DominatingStreak
			local reward = KillRewards.forSplat(true, streak, nil) -- two bonus rows
			local name = "Eliminated P4"
			screen:OnKill(4, "P4", reward, 1)
			local function at(time: number)
				screen:Step({ Dt = 1 / 60, Now = 1 + time, Camera = camera })
			end
			-- no slam: the line stays its own size
			t.expect(feed.KillRow.Line:FindFirstChild("FeedSlam")).toBeNil()
			-- halfway through the decode: some letters white, a few dark ones ahead, the rest not drawn; the whole
			-- text is laid out (the label's text is the full line)
			at(CombatTextScreen.FeedReveal / 2)
			local shown = screen:Inspect().FeedReveal
			t.expect(shown > 0 and shown < utf8.len(name)).toBe(true)
			t.expect(label.Text.RichText).toBe(true)
			t.expect(string.find(label.Text.Text, '<font color="#', 1, true) ~= nil).toBe(true)
			t.expect(label.Shadow.Text).toBe(name)
			t.expect(label.Shadow.MaxVisibleGraphemes).toBe(shown)
			-- the number flashes yellow first, then goes back to its colour
			at(0.01)
			local flash = feed.KillRow.Line.Points.Text.TextColor3
			t.expect(flash.R > 0.9 and flash.G > 0.8 and flash.B < 0.5).toBe(true)
			-- the first bonus row pops in at FeedRowStart, the second FeedRowGap later
			local rows = { feed.BonusRow1, feed.BonusRow2 }
			at(CombatTextScreen.FeedRowStart - 0.01)
			t.expect(rows[1].Label.Text.TextTransparency).toBeCloseTo(1, 1e-3)
			at(CombatTextScreen.FeedRowStart + 0.05)
			t.expect(rows[1].Label.Text.TextTransparency < 0.5).toBe(true)
			at(CombatTextScreen.FeedRowStart + CombatTextScreen.FeedRowGap + 0.002)
			t.expect(rows[2].Label.Text.TextTransparency > 0.5).toBe(true)
			-- the number counts up from the start: past the splat's coins before the decode ends
			at(CombatTextScreen.FeedReveal)
			local partly = tonumber(string.match(screen:Inspect().FeedPoints, "%d+")) :: number
			t.expect(partly > reward.Splat).toBe(true)
			-- all decoded and counted
			at(CombatTextScreen.FeedCount + 0.1)
			local view = screen:Inspect()
			t.expect(view.FeedReveal).toBe(-1)
			t.expect(label.Text.Text).toBe(name)
			t.expect(view.FeedPoints).toBe("+" .. reward.Total .. "p")
			t.expect(feed.KillRow.Line.Points.Text.TextColor3).toBe(Color3.new(1, 1, 1))
			for _, row in rows do
				t.expect(row.Label.Text.MaxVisibleGraphemes).toBe(-1)
				t.expect(row.Label.Text.TextTransparency).toBeCloseTo(0, 1e-3)
			end
			-- reduced motion: everything at once
			UiFx.Configure({ ReducedMotion = true })
			screen:OnKill(5, "P5", reward, 10)
			screen:Step({ Dt = 1 / 60, Now = 10, Camera = camera })
			t.expect(screen:Inspect().FeedReveal).toBe(-1)
			t.expect(screen:Inspect().FeedPoints).toBe("+" .. reward.Total .. "p")
			UiFx.ResetConfiguration()
			host:Destroy()
		end)

		-- (2026-10-08, user request: the "+Np" bar must not clip any other frame or button)
		-- (2026-10-11, points feed motion: PLAN.md §4) the feed moved below the crosshair line at 0.72x: also clear of the
		-- Lobby / Emote rows, the ammo slot, the incoming-shot arrow and the crosshair line itself; the touch layout keeps
		-- the old spot (TouchPosition)
		t.it("(2026-10-08) keeps the points feed clear of the HUD's parts, even with a long name", function()
			local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local combat = if folder ~= nil then folder:FindFirstChild("CombatTextScreen") else nil
			local hud = if folder ~= nil then V1(folder:FindFirstChild("GameplayHUDScreen")) else nil
			if combat == nil or hud == nil then
				t.fail("no CombatTextScreen / GameplayHUDScreen template")
				return
			end
			-- a part's rect in design pixels (both screens are 1920 x 1080 designs)
			local function rectOf(screen: Instance, path: string): Rect?
				local node: Instance? = screen:FindFirstChild("Screen")
				local min, size = Vector2.zero, Vector2.new(1920, 1080)
				for part in string.gmatch(path, "[^%.]+") do
					node = if node ~= nil then node:FindFirstChild(part) else nil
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
			local feedRect = rectOf(combat, "PointsFeed") :: Rect
			local feedNode = (combat:FindFirstChild("Screen") :: Instance):FindFirstChild("PointsFeed") :: Instance
			local function limitOf(row: string): number
				local node = feedNode:FindFirstChild(row)
				local own = if node ~= nil then node:GetAttribute("MaxRight") else nil
				return own or feedNode:GetAttribute("MaxRight") or CombatTextScreen.FeedMaxRight
			end
			local maxRight = limitOf("KillRow")
			-- a full kill feed (5 pills, the Kill1 -> Kill2 step apart)
			local kill1 = rectOf(hud, "KillFeed.Kill1") :: Rect
			local kill2 = rectOf(hud, "KillFeed.Kill2") :: Rect
			local feed5 = Rect.new(kill1.Min, Vector2.new(kill1.Max.X, kill1.Max.Y + 4 * (kill2.Min.Y - kill1.Min.Y)))
			local others: { [string]: Rect? } = {
				KillFeed = feed5,
				Settings = rectOf(hud, "Controls.SettingsKey"),
				Inspect = rectOf(hud, "Controls.InspectKey"), -- (2026-10-10, gun inspect) the row under Settings
				Crosshair = rectOf(hud, "Crosshair"),
				WeaponPanel = rectOf(hud, "WeaponPanel"),
				KeyBar = rectOf(hud, "KeyBar"),
				Abilities = rectOf(hud, "Abilities"),
				TopBar = rectOf(hud, "Top.TopBar"),
				Roster = rectOf(hud, "Top.Roster"),
				Minimap = rectOf(hud, "Minimap"),
				-- (2026-10-11) the parts around the new spot (each only where the HUD has it)
				Lobby = rectOf(hud, "Controls.LobbyKey"),
				Emote = rectOf(hud, "Controls.EmoteKey"),
				AmmoSlot = rectOf(hud, "Crosshair.AmmoSlot"),
				IncomingShot = rectOf(hud, "IncomingShot"),
				-- (2026-10-11) the crosshair line out to x 1440, where a tracked enemy stands (PLAN.md §4.1); then the user
				-- moved the feed up to mid-height, right of x 1290 ("away from the middle"): the line stays clear to x 1280
				CrosshairLine = Rect.new(Vector2.new(960, 500), Vector2.new(1280, 580)),
			}
			-- each row as far right as its label may grow (MaxRight feed widths from the feed's left edge)
			for _, row in { "KillRow", "BonusRow1", "BonusRow2" } do
				local rect = rectOf(combat, "PointsFeed." .. row)
				if rect == nil then
					continue
				end
				local r = rect :: Rect
				local reach = Rect.new(Vector2.new(math.min(r.Min.X, feedRect.Min.X), r.Min.Y), Vector2.new(feedRect.Min.X + feedRect.Width * limitOf(row), r.Max.Y))
				t.expect(reach.Max.X < 1920).toBe(true)
				for name, other in others do
					if other ~= nil then
						local o = other :: Rect
						local overlap = reach.Min.X < o.Max.X and o.Min.X < reach.Max.X and reach.Min.Y < o.Max.Y and o.Min.Y < reach.Max.Y
						t.expect(if overlap then row .. " x " .. name else "clear").toBe("clear")
					end
				end
			end
			-- (2026-10-11) the touch layout keeps the old spot: TouchPosition's top-left (with the feed's own size) at
			-- (1079, 490)
			local touch = feedNode:GetAttribute("TouchPosition")
			t.expect(typeof(touch)).toBe("UDim2")
			if typeof(touch) == "UDim2" then
				local g = feedNode :: GuiObject
				local size = Vector2.new(g.Size.X.Scale * 1920 + g.Size.X.Offset, g.Size.Y.Scale * 1080 + g.Size.Y.Offset)
				local anchor = Vector2.new(touch.X.Scale * 1920 + touch.X.Offset, touch.Y.Scale * 1080 + touch.Y.Offset)
				t.expect(anchor - size * g.AnchorPoint).toBeCloseTo(Vector2.new(1079, 490), 1)
			end
			-- a very long name: the label stops at MaxRight (its text scales down)
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui ~= nil then
				local screen = CombatTextScreen.new(gui)
				screen:OnKill(4, string.rep("W", 40), KillRewards.forSplat(false, 1, nil), 1)
				screen:Step({ Dt = 1 / 60, Now = 2, Camera = Workspace.CurrentCamera })
				local copyRect = rectOf(gui, "PointsFeed.KillRow.Line.Label") :: Rect
				t.expect(copyRect.Max.X <= feedRect.Min.X + feedRect.Width * maxRight + 0.5).toBe(true)
				host:Destroy()
			end
		end)

		-- (2026-10-11, points feed motion: PLAN.md §3.2, D2) a splat while the feed shows keeps it going: the newest name,
		-- the number counts on from what it shows to a running total, the old rows slide out; the hold restarts
		t.it("(2026-10-11) a second splat while the feed shows is a combo: no restart, the newest name, a running total", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local screen = CombatTextScreen.new(gui)
			local feed = (gui:FindFirstChild("Screen") :: any).PointsFeed
			local head = KillRewards.forSplat(true, 1, nil) -- a head-hit finish: one bonus row (Headshot)
			local plain = KillRewards.forSplat(false, 1, nil) -- just the splat
			local running = head.Total + plain.Total
			screen:OnKill(4, "P4", head, 1)
			local hidden = 0
			for index = 0, 59 do
				screen:Step(feedFrame(1 + index / 60))
				if not screen:Inspect().FeedShown then
					hidden += 1
				end
			end
			t.expect(hidden).toBe(0)
			t.expect(screen:Inspect().FeedPoints).toBe("+" .. head.Total .. "p")
			screen:OnKill(5, "P5", plain, 2)
			-- no restart: still shown, the number where it was (a fresh feed would write the splat's own coins)
			t.expect(screen:Inspect().FeedShown).toBe(true)
			t.expect(screen:Inspect().FeedPoints).toBe("+" .. head.Total .. "p")
			screen:Step(feedFrame(2 + 1 / 60))
			local view = screen:Inspect()
			t.expect(view.FeedShown).toBe(true)
			t.expect(view.FeedPhase).toBe("Combo")
			t.expect(view.FeedLabel).toBe("Eliminated P5")
			t.expect(view.FeedRunning).toBe(running)
			t.expect(view.FeedTotal).toBe(running)
			t.expect(view.FeedBonus).toEqual({}) -- the Headshot row is sliding out; a plain splat brings none
			t.expect(view.Kills).toBe(2)
			-- the number counts on from the first total ...
			screen:Step(feedFrame(2 + 0.2))
			local mid = tonumber(string.match(screen:Inspect().FeedPoints, "%d+")) :: number
			t.expect(mid > head.Total and mid <= running).toBe(true)
			t.expect(feed.BonusRow1.Visible).toBe(false) -- the Headshot row has slid out
			-- ... to the running total
			screen:Step(feedFrame(2 + CombatTextScreen.FeedComboCount + 0.05))
			t.expect(screen:Inspect().FeedPoints).toBe("+" .. running .. "p")
			-- the hold counts from the latest splat
			screen:Step(feedFrame(2 + CombatTextScreen.FeedSplatHold - 0.05))
			t.expect(screen:Inspect().FeedShown).toBe(true)
			t.expect(screen:Inspect().FeedPhase).toBe("Hold")
			screen:Step(feedFrame(2 + CombatTextScreen.FeedSplatHold + 0.4))
			t.expect(screen:Inspect().FeedShown).toBe(false)
			t.expect(screen:Inspect().FeedPhase).toBe("Hidden")
			UiFx.ResetConfiguration()
			host:Destroy()
		end)

		-- (2026-10-11, PLAN.md §3.2) the list holds two rows: an assist on a splat with two bonus rows slides
		-- "Assisting" in on top, moves Headshot down a slot and pushes Dominating! (past the second slot) out
		t.it("(2026-10-11) an assist pushes a showing splat's second bonus row out of the list", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local screen = CombatTextScreen.new(gui)
			local feed = (gui:FindFirstChild("Screen") :: any).PointsFeed
			local topY, nextY = feed.BonusRow1.Position.Y.Scale, feed.BonusRow2.Position.Y.Scale -- the list's two slots
			local rates = KillRewards.rates(nil)
			local kill = KillRewards.forSplat(true, ProgressionConfig.KillBonuses.DominatingStreak, nil) -- Headshot + Dominating!
			local reward = KillRewards.forAssist(nil)
			screen:OnKill(4, "P4", kill, 1)
			screen:Step(feedFrame(1.5))
			t.expect(#listRows(feed)).toBe(2)
			screen:OnAssist(6, reward, 2)
			t.expect(screen:Inspect().FeedBonus).toEqual({ "+" .. rates.PerAssist .. "p Assisting", "+" .. rates.PerHeadshot .. "p Headshot" })
			t.expect(screen:Inspect().FeedRunning).toBe(kill.Total + reward.Total)
			screen:Step(feedFrame(2.5))
			local rows = listRows(feed)
			t.expect(#rows).toBe(2)
			if #rows == 2 then
				t.expect(rows[1].Label).toBe(KillRewards.Labels.Assist)
				t.expect(rows[1].Y).toBeCloseTo(topY, 1e-3)
				t.expect(rows[2].Label).toBe(KillRewards.Labels.Headshot)
				t.expect(rows[2].Y).toBeCloseTo(nextY, 1e-3)
			end
			t.expect(feed.BonusRow2.Visible).toBe(false) -- Dominating!'s row has slid out
			UiFx.ResetConfiguration()
			host:Destroy()
		end)

		-- (2026-10-11, PLAN.md §3.1, D6) FeedDimAt s after the latest event the splash dims to FeedDim (over FeedDimFor);
		-- the text stays at full strength; a new event brings the splash back
		t.it("(2026-10-11) dims the splash while the feed holds; the text stays; a combo brings it back", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local screen = CombatTextScreen.new(gui)
			local killRow = (gui:FindFirstChild("Screen") :: any).PointsFeed.KillRow
			local plain = KillRewards.forSplat(false, 1, nil)
			screen:OnKill(4, "P4", plain, 1)
			screen:Step(feedFrame(1.5))
			t.expect(screen:Inspect().FeedDim).toBeCloseTo(1, 1e-6)
			t.expect(killRow.Art.Visible).toBe(true) -- no ink given: the authored splash
			t.expect(killRow.Art.ImageTransparency).toBeCloseTo(0, 1e-3)
			local dimmed = 1 + CombatTextScreen.FeedDimAt + CombatTextScreen.FeedDimFor + 0.05
			screen:Step(feedFrame(dimmed))
			t.expect(screen:Inspect().FeedDim).toBeCloseTo(CombatTextScreen.FeedDim, 1e-3)
			t.expect(killRow.Art.ImageTransparency).toBeCloseTo(1 - CombatTextScreen.FeedDim, 1e-3)
			t.expect(killRow.Line.Label.Text.TextTransparency).toBeCloseTo(0, 1e-3)
			-- a combo: back to full strength
			screen:OnKill(5, "P5", plain, dimmed)
			screen:Step(feedFrame(dimmed + 0.1))
			t.expect(screen:Inspect().FeedDim).toBeCloseTo(1, 1e-6)
			t.expect(killRow.Art.ImageTransparency).toBeCloseTo(0, 1e-3)
			UiFx.ResetConfiguration()
			host:Destroy()
		end)

		-- (2026-10-11, PLAN.md §2 problem 1, §3.1) the splash shoots out to the right: a UIGradient (FeedWipe, made by
		-- CombatTextScreen.new) uncovers it while it keeps its width; the 2026-10-08 motion squeezed it instead (8 % of
		-- its width at the start, 61 % at 0.05 s)
		t.it("(2026-10-11) uncovers the splash with a wipe instead of squeezing it", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local screen = CombatTextScreen.new(gui)
			local art = (gui:FindFirstChild("Screen") :: any).PointsFeed.KillRow.Art
			local wipe = art:FindFirstChild("FeedWipe")
			if wipe == nil or not wipe:IsA("UIGradient") then
				UiFx.ResetConfiguration()
				host:Destroy()
				t.fail("PointsFeed.KillRow.Art has no FeedWipe UIGradient")
				return
			end
			t.expect(wipe.Enabled).toBe(false) -- off until a splat
			screen:OnKill(4, "P4", KillRewards.forSplat(false, 1, nil), 1)
			screen:Step(feedFrame(1 + 0.05))
			t.expect(art.Visible).toBe(true)
			t.expect(wipe.Enabled).toBe(true)
			t.expect(wipe.Offset.X > -0.5 and wipe.Offset.X < 0.5).toBe(true) -- part of it uncovered
			local early = art.Size.X.Scale
			screen:Step(feedFrame(1.5))
			local late = art.Size.X.Scale
			t.expect(math.abs(early / late - 1) < 0.06).toBe(true) -- its width while it shoots out: about its own
			t.expect(wipe.Enabled).toBe(false)
			UiFx.ResetConfiguration()
			host:Destroy()
		end)

		-- (2026-10-11, PLAN.md §3.3) FeedSplatHold s after the latest event the rows slide out bottom first (0.04 s
		-- apart), then the kill line's text fades and the splash dries; then the feed hides
		t.it("(2026-10-11) leaves bottom row first, then the kill line", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local screen = CombatTextScreen.new(gui)
			local feed = (gui:FindFirstChild("Screen") :: any).PointsFeed
			local line = feed.KillRow.Line.Label.Text
			local reward = KillRewards.forSplat(true, ProgressionConfig.KillBonuses.DominatingStreak, nil) -- two bonus rows
			screen:OnKill(4, "P4", reward, 1)
			screen:Step(feedFrame(2))
			local rows = listRows(feed)
			local top = if rows[1] ~= nil then textOf(rows[1].Row:FindFirstChild("Label")) else nil
			local bottom = if rows[2] ~= nil then textOf(rows[2].Row:FindFirstChild("Label")) else nil
			if #rows ~= 2 or top == nil or bottom == nil then
				UiFx.ResetConfiguration()
				host:Destroy()
				t.fail("expected two bonus rows with labels on screen, found " .. #rows)
				return
			end
			local exit = 1 + CombatTextScreen.FeedSplatHold
			-- the rows go first; the kill line waits for them
			screen:Step(feedFrame(exit + 0.05))
			t.expect(screen:Inspect().FeedPhase).toBe("Out")
			t.expect(line.TextTransparency < 0.1).toBe(true)
			-- the bottom row started first: further gone than the top one
			screen:Step(feedFrame(exit + 0.1))
			t.expect(bottom.TextTransparency > top.TextTransparency).toBe(true)
			screen:Step(feedFrame(exit + 0.4))
			t.expect(screen:Inspect().FeedShown).toBe(false)
			UiFx.ResetConfiguration()
			host:Destroy()
		end)

		-- (2026-10-11, PLAN.md §5 E1) the splash in the victim's ink: KillRow.Ink (a white splash) and its Shine, tinted;
		-- without an ink, the authored orange Art
		t.it("(2026-10-11) E1: paints the splash in the victim's ink when OnKill gets one", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local screen = CombatTextScreen.new(gui)
			local killRow = (gui:FindFirstChild("Screen") :: any).PointsFeed.KillRow
			local plain = KillRewards.forSplat(false, 1, nil)
			local blue = Color3.fromRGB(47, 111, 255)
			local ink = killRow:FindFirstChild("Ink")
			if ink == nil or not ink:IsA("ImageLabel") then
				-- without the white splash the feed keeps the authored Art, untinted
				screen:OnKill(4, "P4", plain, 1, blue)
				t.expect(killRow.Art.Visible).toBe(true)
				t.expect(screen:Inspect().FeedTinted).toBe(false)
				UiFx.ResetConfiguration()
				host:Destroy()
				t.fail("PointsFeed.KillRow has no Ink ImageLabel (E1's white splash): the tinted half was skipped")
				return
			end
			t.expect(ink.Visible).toBe(false) -- hidden until a splat brings an ink
			screen:OnKill(4, "P4", plain, 1, blue)
			screen:Step(feedFrame(1.5))
			local view = screen:Inspect()
			t.expect(ink.Visible).toBe(true)
			t.expect(ink.ImageColor3:ToHex()).toBe(blue:ToHex())
			t.expect(killRow.Art.Visible).toBe(false)
			t.expect(view.FeedTinted).toBe(true)
			t.expect(view.FeedInk).toBe(blue:ToHex())
			local shine = killRow:FindFirstChild("Shine")
			if shine ~= nil and shine:IsA("ImageLabel") then
				t.expect(shine.Visible).toBe(true)
			end
			-- the feed leaves; a later splat without an ink: the authored Art again
			screen:Step(feedFrame(1 + CombatTextScreen.FeedSplatHold + 0.4))
			t.expect(screen:Inspect().FeedShown).toBe(false)
			screen:OnKill(5, "P5", plain, 4)
			screen:Step(feedFrame(4.5))
			t.expect(killRow.Art.Visible).toBe(true)
			t.expect(ink.Visible).toBe(false)
			t.expect(screen:Inspect().FeedTinted).toBe(false)
			t.expect(screen:Inspect().FeedInk).toBeNil()
			UiFx.ResetConfiguration()
			host:Destroy()
		end)

		-- (2026-10-11, PLAN.md §5 E2) while the viewer aims (frame.Zoomed) the feed dims to FeedZoomAlpha; back after
		t.it("(2026-10-11) E2: dims the feed while the viewer aims", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local screen = CombatTextScreen.new(gui)
			local killRow = (gui:FindFirstChild("Screen") :: any).PointsFeed.KillRow
			local label = killRow.Line.Label.Text
			screen:OnKill(4, "P4", KillRewards.forSplat(false, 1, nil), 1)
			screen:Step(feedFrame(1))
			t.expect(screen:Inspect().FeedZoom).toBe(1)
			for index = 1, 30 do -- 0.5 s of frames, aiming
				screen:Step(feedFrame(1 + index / 60, nil, true))
			end
			t.expect(screen:Inspect().FeedZoom).toBeCloseTo(CombatTextScreen.FeedZoomAlpha, 1e-6)
			t.expect(label.TextTransparency).toBeCloseTo(1 - CombatTextScreen.FeedZoomAlpha, 1e-3)
			t.expect(killRow.Art.ImageTransparency).toBeCloseTo(1 - CombatTextScreen.FeedZoomAlpha, 1e-3) -- not dimmed yet
			for index = 1, 30 do -- 0.5 s more, not aiming
				screen:Step(feedFrame(1.5 + index / 60, nil, false))
			end
			t.expect(screen:Inspect().FeedZoom).toBe(1)
			t.expect(label.TextTransparency).toBeCloseTo(0, 1e-3)
			UiFx.ResetConfiguration()
			host:Destroy()
		end)

		-- (2026-10-11, PLAN.md §5 E3) a name longer than 16 letters (FeedNameMax) ends in "…", so the line keeps its
		-- text size instead of scaling a long name down
		t.it("(2026-10-11) E3: cuts names longer than 16 letters with an ellipsis", function()
			local letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
			local sixteen = string.sub(letters, 1, 16)
			t.expect(CombatTextScreen.cutName(string.sub(letters, 1, 20))).toBe(sixteen .. "\u{2026}")
			t.expect(CombatTextScreen.cutName(sixteen)).toBe(sixteen)
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			local screen = CombatTextScreen.new(gui)
			screen:OnKill(4, letters, KillRewards.forSplat(false, 1, nil), 1)
			t.expect(screen:Inspect().FeedLabel).toBe("Eliminated " .. sixteen .. "\u{2026}")
			host:Destroy()
		end)

		-- (2026-10-11, PLAN.md §4.3) the touch layout keeps the feed at its old spot (its TouchPosition attribute): the PC
		-- spot would land on the grenade button on phones
		t.it("(2026-10-11) moves the feed to its TouchPosition in the touch layout, and back", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			local screen = CombatTextScreen.new(gui)
			local feed = (gui:FindFirstChild("Screen") :: any).PointsFeed
			local home = feed.Position
			local touch = feed:GetAttribute("TouchPosition")
			if typeof(touch) ~= "UDim2" then
				host:Destroy()
				t.fail("PointsFeed has no TouchPosition attribute (a UDim2)")
				return
			end
			screen:OnKill(4, "P4", KillRewards.forSplat(false, 1, nil), 1)
			screen:Step(feedFrame(1.1, "Touch"))
			t.expect(feed.Position).toBe(touch)
			t.expect(screen:Inspect().FeedTouch).toBe(true)
			screen:Step(feedFrame(1.2, "KeyboardMouse"))
			t.expect(feed.Position).toBe(home)
			t.expect(screen:Inspect().FeedTouch).toBe(false)
			screen:Step(feedFrame(1.3, "Gamepad")) -- a controller: the PC spot too
			t.expect(feed.Position).toBe(home)
			host:Destroy()
		end)

		-- (2026-10-11, PLAN.md §3.4) reduced motion: no slides, stamps or droplets; a combo swaps at once with the number
		-- set, and the exit is a 0.12 s fade
		t.it("(2026-10-11) with reduced motion a combo sets the number at once and the feed fades out quickly", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = true })
			local screen = CombatTextScreen.new(gui)
			local label = (gui:FindFirstChild("Screen") :: any).PointsFeed.KillRow.Line.Label.Text
			local head = KillRewards.forSplat(true, 1, nil)
			local plain = KillRewards.forSplat(false, 1, nil)
			screen:OnKill(4, "P4", head, 1)
			screen:Step(feedFrame(1))
			t.expect(screen:Inspect().FeedPoints).toBe("+" .. head.Total .. "p")
			screen:OnKill(5, "P5", plain, 1.5)
			screen:Step(feedFrame(1.5))
			local view = screen:Inspect()
			t.expect(view.FeedPoints).toBe("+" .. (head.Total + plain.Total) .. "p")
			t.expect(view.FeedReveal).toBe(-1)
			t.expect(view.FeedLabel).toBe("Eliminated P5")
			t.expect(view.FeedDroplets).toBe(0)
			-- the exit: a plain fade (half gone 0.06 s in), hidden once its 0.12 s are over
			local exit = 1.5 + CombatTextScreen.FeedSplatHold
			screen:Step(feedFrame(exit + 0.06))
			t.expect(screen:Inspect().FeedShown).toBe(true)
			t.expect(label.TextTransparency).toBeCloseTo(0.5, 0.02)
			screen:Step(feedFrame(exit + 0.15))
			t.expect(screen:Inspect().FeedShown).toBe(false)
			UiFx.ResetConfiguration()
			host:Destroy()
		end)

		-- (2026-10-11, PLAN.md D9) the rollback: PointsFeed's Motion attribute "Classic" brings back the 2026-10-08
		-- motion, where a new splat starts the feed over
		t.it("(2026-10-11) PointsFeed's Motion 'Classic' brings back the 2026-10-08 motion: a new splat restarts it", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local screen = CombatTextScreen.new(gui)
			local feed = (gui:FindFirstChild("Screen") :: any).PointsFeed
			feed:SetAttribute("Motion", "Classic")
			local head = KillRewards.forSplat(true, 1, nil)
			local plain = KillRewards.forSplat(false, 1, nil)
			screen:OnKill(4, "P4", head, 1)
			local view = screen:Inspect()
			t.expect(view.FeedMotion).toBe("Classic")
			t.expect(view.FeedPhase).toBe("Classic")
			t.expect(view.FeedTotal).toBe(head.Total)
			screen:Step(feedFrame(1.5))
			screen:OnKill(5, "P5", plain, 2)
			view = screen:Inspect()
			t.expect(view.FeedMotion).toBe("Classic")
			t.expect(view.FeedLabel).toBe("Eliminated P5")
			t.expect(view.FeedTotal).toBe(plain.Total) -- started over: not head.Total + plain.Total
			t.expect(view.FeedRunning).toBeNil()
			t.expect(view.FeedPoints).toBe("+" .. plain.Splat .. "p")
			screen:Step(feedFrame(2 + CombatTextScreen.FeedHold + CombatTextScreen.FeedFade + 0.1))
			t.expect(screen:Inspect().FeedShown).toBe(false)
			UiFx.ResetConfiguration()
			host:Destroy()
		end)
	end)

	t.describe("AbilityBar", function()
		-- (2026-10-07, Gameplay Polishing 538:2173; the user's choices: slot 1 = the special, keys unchanged, locked
		-- SpecialConfig.Lock.Seconds at spawn and after each use; later the same day: the user's icons on all three
		-- slots, and 2-3 count down after each spawn too)
		t.it("(Gameplay Polishing) all slots count down after a spawn; slot 1 = the special: then its charge, then ready", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local bar = AbilityBar.new(gui)
			t.expect(bar).never.toBeNil()
			if bar == nil then
				host:Destroy()
				return
			end
			local frame: any = {
				Now = 0,
				ServerNow = 100,
				Device = "KeyboardMouse",
				Visible = true,
				SpecialKey = "F",
				Alive = true,
				SpecialId = "TidalSlam",
				SpecialReady = false,
				SpecialCharge = 0.25,
				SpecialLockedUntil = 103.2,
			}
			bar:Step(frame)
			local slots = bar:Inspect().Slots
			t.expect(#slots).toBe(3)
			for index = 1, 3 do
				-- the spawn's lock: every slot counts down, its icon greyed, no padlock
				t.expect(slots[index].State).toBe("Locked")
				t.expect(slots[index].Seconds).toBe(4)
				t.expect(slots[index].Fill).toBe(math.floor(3.2 / SpecialConfig.Lock.Seconds * 100 + 0.5) / 100)
				t.expect(slots[index].Icon ~= nil and slots[index].Icon ~= "").toBe(true)
				t.expect(slots[index].IconWhite).toBe(false)
				t.expect(slots[index].Lock).toBe(false)
			end
			-- the user's icons: the rain cloud on slot 1, the splash on 2 and 3
			t.expect(slots[2].Icon).toBe(slots[3].Icon)
			t.expect(slots[1].Icon ~= slots[2].Icon).toBe(true)
			t.expect(slots[1].Key).toBe("F")
			t.expect(slots[1].KeyShown).toBe(true)
			t.expect(slots[2].KeyShown).toBe(false)
			t.expect(slots[3].KeyShown).toBe(false)
			-- the lock is over: slot 1 shades the gauge's uncharged part, 2-3 look ready
			frame.ServerNow = 104
			bar:Step(frame)
			slots = bar:Inspect().Slots
			t.expect(slots[1].State).toBe("Charging")
			t.expect(slots[1].Seconds).toBeNil()
			t.expect(slots[1].Fill).toBe(0.75)
			t.expect(slots[1].IconWhite).toBe(false)
			for index = 2, 3 do
				t.expect(slots[index].State).toBe("Ready")
				t.expect(slots[index].Fill).toBe(0)
				t.expect(slots[index].Seconds).toBeNil()
				t.expect(slots[index].IconWhite).toBe(true)
			end
			-- full: ready, no shade
			frame.SpecialReady = true
			frame.SpecialCharge = 1
			bar:Step(frame)
			slots = bar:Inspect().Slots
			t.expect(slots[1].State).toBe("Ready")
			t.expect(slots[1].Fill).toBe(0)
			t.expect(slots[1].IconWhite).toBe(true)
			-- the special used: slot 1 locks again, 2-3 stay ready
			frame.SpecialReady = false
			frame.SpecialCharge = 0
			frame.SpecialLockedUntil = 108
			frame.ServerNow = 104.5
			bar:Step(frame)
			slots = bar:Inspect().Slots
			t.expect(slots[1].State).toBe("Locked")
			t.expect(slots[1].Seconds).toBe(4)
			t.expect(slots[2].State).toBe("Ready")
			-- splatted (hidden with the HUD), then the next spawn's lock: all three count down again
			frame.Alive = false
			frame.Visible = false
			frame.ServerNow = 110
			bar:Step(frame)
			t.expect(bar:Inspect().Visible).toBe(false)
			frame.Alive = true
			frame.Visible = true
			frame.ServerNow = 111 -- the old lock may still be the record's for a frame: 2-3 wait for the new one
			bar:Step(frame)
			t.expect(bar:Inspect().Slots[2].State).toBe("Ready")
			frame.SpecialLockedUntil = 116
			frame.ServerNow = 112
			bar:Step(frame)
			slots = bar:Inspect().Slots
			for index = 1, 3 do
				t.expect(slots[index].State).toBe("Locked")
				t.expect(slots[index].Seconds).toBe(4)
			end
			-- touch: no key cap
			frame.SpecialKey = ""
			bar:Step(frame)
			t.expect(bar:Inspect().Slots[1].KeyShown).toBe(false)
			host:Destroy()
		end)
	end)

	t.describe("StageMapScreen", function()
		-- (2026-10-06) the live template is Figma "Teleporting": the map name, the mode and the key bar (the pins are
		-- MapController's markers on the stage itself)
		-- (2026-10-16) the live template is the InkShot design (Figma InkShot › Teleporting 994:3551,
		-- reference/teleport_inkshot/build/CHANGES.md): no key bar (the keys are on the markers), an X well with the badge of
		-- the key that closes the map, the version line, and the entrance motion
		t.it("InkShot: shows the map name, the mode, the X badge per device and the version line", function()
			local host = Instance.new("Folder")
			local gui = copy("StageMapScreen", host)
			if gui == nil then
				t.fail("no StageMapScreen template")
				return
			end
			local store = world(3)
			local screen = StageMapScreen.new(gui, store)
			screen:Step({ Now = 1, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" })
			local view = screen:Inspect()
			t.expect(view.Design).toBe("TeleportingInkShot")
			t.expect(view.MapName).toBe("Tidewater Plaza")
			t.expect(view.Description).toBe("Team Deathmatch")
			t.expect(view.ExamplesShown).toBe(false)
			t.expect(view.Close).toBe(true)
			t.expect(view.Badge).toBe(GameplayScreen.mapKeyText("KeyboardMouse"))
			t.expect(string.sub(view.Version, 1, 1)).toBe("v")
			t.expect(gui:FindFirstChild("SuperJumpBar", true) == nil).toBe(true)
			screen:Step({ Now = 1.02, ServerNow = Workspace:GetServerTimeNow(), Device = "Gamepad" })
			t.expect(screen:Inspect().Badge).toBe(GameplayScreen.mapKeyText("Gamepad"))
			screen:Step({ Now = 1.04, ServerNow = Workspace:GetServerTimeNow(), Device = "Touch" })
			t.expect(screen:Inspect().Badge).toBe("")
			-- splatted: the description counts down to the respawn
			store:ApplyAttribute(1, ATTR.Alive, false)
			store:ApplyAttribute(1, ATTR.RespawnAt, Workspace:GetServerTimeNow() + 3.5)
			screen:Step({ Now = 1.06, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" })
			t.expect(screen:Inspect().Description).toBe("Respawn in 4")
			store:ApplyAttribute(1, ATTR.Alive, true)
			screen:Step({ Now = 1.08, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" })
			t.expect(screen:Inspect().Description).toBe("Team Deathmatch")
			host:Destroy()
		end)

		t.it("InkShot: the title stamps in, the X pops, and hovering the X tilts it with an ink rim", function()
			local host = Instance.new("Folder")
			local gui = copy("StageMapScreen", host)
			if gui == nil then
				t.fail("no StageMapScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local title = root:FindFirstChild("MapName") :: GuiObject
			local close = root:FindFirstChild("Close") :: GuiObject
			local authored = title.Rotation
			local screen = StageMapScreen.new(gui, world(3))
			local function step(now: number)
				screen:Step({ Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" })
			end
			local titlePose = title:FindFirstChild("Pose") :: UIScale
			local closePose = close:FindFirstChild("Pose") :: UIScale
			step(10) -- the first frame of an open
			t.expect(math.abs(titlePose.Scale - InkSplat.Presets.Stamp.From) < 1e-6).toBe(true)
			t.expect(closePose.Scale < 1e-3).toBe(true) -- a UIScale keeps 1e-7 for 0
			for i = 1, 120 do
				step(10 + i / 60)
			end
			t.expect(math.abs(titlePose.Scale - 1) < 1e-3).toBe(true)
			t.expect(math.abs(title.Rotation - authored) < 0.05).toBe(true)
			t.expect(math.abs(closePose.Scale - 1) < 1e-3).toBe(true)
			;(screen :: any)._hovered = true
			for i = 121, 180 do
				step(10 + i / 60)
			end
			t.expect(screen:Inspect().CloseHover > 0.99).toBe(true)
			t.expect(math.abs(close.Rotation + 8) < 0.1).toBe(true)
			t.expect((close:FindFirstChild("Rim") :: Frame).BackgroundTransparency < 0.01).toBe(true)
			t.expect((close:FindFirstChild("Drip1") :: Frame).Size.Y.Scale > 0.4).toBe(true)
			-- the map was closed for a while: the next frame replays the entrance
			step(20)
			t.expect(math.abs(titlePose.Scale - InkSplat.Presets.Stamp.From) < 1e-6).toBe(true)
			t.expect(StageMapScreen.pressScale(0)).toBe(1)
			t.expect(math.abs(StageMapScreen.pressScale(0.05) - 0.93) < 1e-6).toBe(true)
			t.expect(math.abs(StageMapScreen.pressScale(0.12) - 1.06) < 1e-6).toBe(true)
			t.expect(StageMapScreen.pressScale(0.3)).toBe(1)
			t.expect(StageMapScreen.closeBadge("Touch", "M")).toBe("")
			t.expect(StageMapScreen.closeBadge("KeyboardMouse", "M")).toBe("M")
			host:Destroy()
		end)

		-- (2026-10-16) the Teleporting design (Figma 493:875), parked in Drafts as the rollback, keeps its key bar
		t.it("Teleporting (Drafts): shows the map name, the mode and how to use the map on each device", function()
			local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
			local source = if drafts ~= nil then drafts:FindFirstChild("StageMapScreen_Teleporting") else nil
			if source == nil or not source:IsA("ScreenGui") then
				return -- the backup was removed from the place
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(source, host)
			if gui == nil then
				t.fail("no StageMapScreen_Teleporting template")
				return
			end
			local store = world(3)
			local screen = StageMapScreen.new(gui, store)
			screen:Step({ Now = 1, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" })
			local view = screen:Inspect()
			t.expect(view.Design).toBe("Teleporting")
			t.expect(view.MapName).toBe("Tidewater Plaza")
			t.expect(view.Description).toBe("Team Deathmatch")
			-- the authored example markers and the empty weapons area stay hidden
			t.expect(view.ExamplesShown).toBe(false)
			local mapKey = GameplayScreen.mapKeyText("KeyboardMouse")
			-- (2026-10-11, user request) the map pins every teammate: seven here, so one cap names keys 1-7; the base is on 0
			t.expect(view.Bar).toBe("[1-7] Super Jump to a teammate [0] Base · Point + click a pin · [" .. mapKey .. "] Release")
			t.expect(view.BarSegments).toBe(9)
			t.expect(view.BarScale > 0.5 and view.BarScale <= 1).toBe(true)
			-- the key caps and labels are the designer's, cloned into the pill
			local keys = gui:FindFirstChild("Keys", true) :: Instance
			local segment = keys:FindFirstChild("Segment1") :: Instance
			t.expect(segment ~= nil and segment:FindFirstChild("Keycap") ~= nil).toBe(true)
			screen:Step({ Now = 2, ServerNow = Workspace:GetServerTimeNow(), Device = "Gamepad" })
			view = screen:Inspect()
			t.expect(string.find(view.Bar, "Super Jump to a teammate", 1, true) ~= nil).toBe(true)
			t.expect(string.find(view.Bar, "Right stick +", 1, true) ~= nil).toBe(true)
			t.expect(string.find(view.Bar, "[" .. GameplayScreen.mapKeyText("Gamepad") .. "] Release", 1, true) ~= nil).toBe(true)
			screen:Step({ Now = 3, ServerNow = Workspace:GetServerTimeNow(), Device = "Touch" })
			view = screen:Inspect()
			t.expect(view.Bar).toBe("Tap a teammate or Base to Super Jump · Tap MAP to close")
			t.expect(view.BarSegments).toBe(3)
			-- splatted: the teammate keys plan the respawn's Super Jump (the base can't be planned), and (2026-10-07) the
			-- description counts down to the respawn (the death screen steps aside while the map is open)
			store:ApplyAttribute(1, ATTR.Alive, false)
			store:ApplyAttribute(1, ATTR.RespawnAt, Workspace:GetServerTimeNow() + 3.5)
			screen:Step({ Now = 4, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" })
			view = screen:Inspect()
			t.expect(view.Bar).toBe("[1-7] Plan your Super Jump for the respawn · Point + click a pin · [" .. mapKey .. "] Release")
			t.expect(view.Description).toBe("Respawn in 4")
			t.expect(StageMapScreen.respawnLine(0.2)).toBe("Respawn in 1")
			t.expect(StageMapScreen.respawnLine(0)).toBe("Respawning...")
			t.expect(StageMapScreen.respawnLine(-2)).toBe("Respawning...")
			-- back alive: the mode again
			store:ApplyAttribute(1, ATTR.Alive, true)
			screen:Step({ Now = 5, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" })
			t.expect(screen:Inspect().Description).toBe("Team Deathmatch")
			host:Destroy()
		end)

		t.it("keeps the title and the bar on screen with a long map name", function()
			local host = Instance.new("Folder")
			local gui = copy("StageMapScreen", host)
			if gui == nil then
				t.fail("no StageMapScreen template")
				return
			end
			local store = world(3)
			store:SetMatchAttribute(Keys.MatchAttributes.MapId, "ExtraordinarilyLongHarbourPromenade")
			local screen = StageMapScreen.new(gui, store)
			screen:Step({ Now = 1, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" })
			local view = screen:Inspect()
			t.expect(view.MapName).toBe("Extraordinarily Long Harbour Promenade")
			t.expect(view.TitleScale < 1).toBe(true)
			-- the title frame (design px) stays inside the left half and below the top edge
			local title = gui:FindFirstChild("MapName", true) :: GuiObject
			local right = (title.Position.X.Scale + title.Size.X.Scale / 2) * 1920
			local top = (title.Position.Y.Scale - title.Size.Y.Scale / 2) * 1080
			t.expect(right <= 960).toBe(true)
			t.expect(top >= 0).toBe(true)
			host:Destroy()
		end)

		t.it("still lists the teammates on the Group 311 design (kept in Drafts)", function()
			local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
			local source = if drafts ~= nil then drafts:FindFirstChild("StageMapScreen_Group311") else nil
			if source == nil or not source:IsA("ScreenGui") then
				return -- the backup was removed from the place
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(source, host)
			local store = world(3)
			local screen = StageMapScreen.new(gui, store)
			screen:Step({ Now = 1, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" })
			local view = screen:Inspect()
			t.expect(view.Design).toBe("Group311")
			t.expect(view.MapName).toBe("TIDEWATER PLAZA")
			t.expect(#view.Rows).toBe(4)
			t.expect(view.Rows[1]).toBe("P3 | P5")
			t.expect(view.Rows[4]).toBe("P15 | ")
			-- (Chat 41) the designer's Special stays hidden: it covered the map's bottom centre (the YOU pin)
			-- and repeated the HUD's special button, which stays on screen with the map open
			t.expect(view.SpecialShown).toBe(false)
			host:Destroy()
		end)
	end)

	t.describe("ResultsScreen", function()
		t.it("shows both teams with leavers, the viewer and the MVP, compressed past five rows", function()
			local host = Instance.new("Folder")
			local gui = copy("ResultsScreen", host)
			if gui == nil then
				t.fail("no ResultsScreen template")
				return
			end
			local store = world(3)
			local rows: { any } = {}
			for id = 1, 16 do
				table.insert(rows, {
					CombatantId = id,
					TeamId = if id % 2 == 1 then 1 else 2,
					Score = 30 - id,
					Kills = 30 - id,
					Deaths = 2,
					Assists = 1,
					TurfPoints = 0,
					Medals = if id == 2 then { "MVP" } else {},
					Left = id == 16,
				})
			end
			store.Results = ({
				MatchId = "m1",
				ModeId = "TeamDeathmatch",
				MapId = "TidewaterPlaza",
				DurationPlayed = 600,
				Winner = { Kind = "Team", TeamId = 2, Reason = "Score limit" },
				Teams = { { TeamId = 1, Score = 461 }, { TeamId = 2, Score = 500 } },
				Combatants = rows,
			} :: any)
			store.Reward = { Xp = 340, Currency = 60, Lines = {}, LeveledUp = false }
			local lobby = 0
			local screen = ResultsScreen.new(gui, store, function()
				lobby += 1
			end)
			screen:Step()
			local view = screen:Inspect()
			t.expect(view.Title).toBe("DEFEAT")
			t.expect(view.Left.Name).toBe("LIME")
			t.expect(view.Left.Score).toBe("461")
			t.expect(#view.Left.Rows).toBe(8)
			t.expect(#view.Right.Rows).toBe(8)
			t.expect(view.Right.Rows[1]).toBe("P2 28/1/2 28 [MVP]")
			t.expect(view.Right.Rows[8]).toBe("P16 14/1/2 14 [LEFT]")
			local mine = ""
			for _, row in view.Left.Rows do
				if string.find(row, "[YOU]", 1, true) ~= nil then
					mine = row
				end
			end
			t.expect(mine).toBe("P1 29/1/2 29 [YOU]")
			t.expect(view.Xp).toBe("+340 XP   +60 COINS")
			local buttons = screen:GetButtons()
			t.expect(#buttons).toBe(1)
			screen:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("MapVotingScreen", function()
		t.it("shows the options with counts and the viewer's vote, sends a vote, then reveals", function()
			local host = Instance.new("Folder")
			local gui = copy("MapVotingScreen", host)
			if gui == nil then
				t.fail("no MapVotingScreen template")
				return
			end
			local store = world(3)
			local now = Workspace:GetServerTimeNow()
			local vote = {
				Options = {
					{ MapId = "A", DisplayName = "Alpha Bay", Votes = 2, Voters = { 101, 102 } },
					{ MapId = "B", DisplayName = "Beta Docks", Votes = 1, Voters = { 103 } },
				},
				EndsAt = now + 7.5,
				MyVote = "B",
			}
			store:OnRotation({ Phase = "Voting", MapId = "X", ModeId = "TeamDeathmatch", Deployed = false, Vote = vote }, 0)
			local sent: { string } = {}
			local screen = MapVotingScreen.new(gui, store, function(mapId: string)
				table.insert(sent, mapId)
			end, function() end)
			-- (2026-10-22, Map Voting build, mv-screen) the InkShot vote (V2: live after the swap) or the Group 333 binder
			-- (V1, the rollback); a map-only option's Id is its MapId, so both list "A=2" / "B=1 (mine)"
			local v2 = screen:Inspect().Design == "V2"
			screen:Step({ Now = 1, ServerNow = now })
			local view = screen:Inspect()
			t.expect(view.Phase).toBe("Open")
			t.expect(view.Total).toBe(3)
			t.expect(view.Options).toEqual({ "A=2", "B=1 (mine)" })
			if v2 then
				t.expect(view.BarFrac > 0 and view.BarFrac < 1).toBe(true) -- the bar is the timer (D12)
			else
				t.expect(view.Countdown).toBe("8s")
			end
			local first = screen:GetDefaultSelection()
			t.expect(first ~= nil).toBe(true)
			if v2 then
				(screen :: any):_press(1)
			else
				screen:_pick((screen :: any)._slots[1])
			end
			t.expect(sent).toEqual({ "A" })
			screen:Step({ Now = 1.1, ServerNow = now })
			t.expect(screen:Inspect().MyVote).toBe("A") -- shown at once, before the server confirms
			vote.WinnerMapId = "A"
			vote.EndsAt = now - 1
			store:OnRotation({ Phase = "Loading", MapId = "X", ModeId = "TeamDeathmatch", Deployed = false, Vote = vote }, 0)
			screen:Step({ Now = 2, ServerNow = now })
			if v2 then
				screen:Step({ Now = 2.2, ServerNow = now }) -- a clear winner shows 0.15 s after the lock (R3)
			end
			local revealed = screen:Inspect()
			t.expect(revealed.Phase).toBe("Revealed")
			t.expect(revealed.Winner).toBe("A")
			screen:Destroy()
			host:Destroy()
		end)
	end)
end
