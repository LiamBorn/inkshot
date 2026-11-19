--!strict
-- Hud/HudScreens — the match HUD presenters on DETACHED, script-free copies of the authored designer
-- screens (StarterGui.UI in Edit, ReplicatedStorage.UITemplates in a playtest; the place is only read),
-- driven by a Store with fake data: the top-10 kill bar (slot-10 rule, the viewer's yellow number),
-- scores / timer / mode + goal, the kill feed, ammo text, health, loadout slots and hidden hints; combat
-- text; the stage map (Teleporting: map name, mode, key bar per device; Group 311 in Drafts: teammates); the
-- results rows with leavers; the map vote.
-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked V1 HUD is gone: the GameplayScreen checks run on
-- the live template (Final); the ones that only drew V1 parts (top-10 kill bar, score boxes, key column, weapon plate,
-- health bar, pill feed) and the V1 AbilityBar went with it.
-- (2026-10-29, old HUD cleanup stage 8a: build/cleanup/strip/stage8a/NOTES.md) the pill feed's code went too: its pure
-- case (feedGroup) is out, and the feed case runs on a KillFeed without FeedStyle (the strip feed now, 5 rows for 8 s).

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

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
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
	local found = if folder ~= nil then folder:FindFirstChild(name) else nil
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
		-- (2026-10-16, GameplayHUDNew §7) that layout's feed keeps 5 pills, each for 8 s; other layouts keep theirs.
		-- (2026-10-29, old HUD cleanup stage 8a) the pills went: every KillFeed is the strip feed (5 rows, each for 8 s),
		-- with FeedStyle = "Strip" or without it; Kill1 / Kill2 stay hidden and no pill rows (Line1 ...) are made
		t.it("(2026-10-29) a KillFeed without FeedStyle gets the strip feed: 5 rows for 8 s, no pills", function()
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
			local feed = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("KillFeed") :: GuiObject
			feed:SetAttribute("FeedStyle", nil) -- (2026-10-29) as the pill templates had it
			-- (2026-11-18, FinalV5 D7) the template's Rows (FinalV5: 4), else the strip feed's 5
			local rowsAttr = feed:GetAttribute("Rows")
			local rows = if type(rowsAttr) == "number" then rowsAttr else 5
			local screen = GameplayScreen.new({ Gui = gui, Store = world(3) })
			fill(screen)
			screen:Step(frame(1.1))
			t.expect(#screen:Inspect().Feed).toBe(rows)
			-- (2026-10-29) the strip feed draws them: no Line1 .. clones of Kill1; Kill1 / Kill2 hidden
			t.expect(screen:Inspect().StripFeed ~= nil).toBe(true)
			t.expect(feed:FindFirstChild("Line1")).toBeNil()
			for _, name in { "Kill1", "Kill2" } do
				local pill = feed:FindFirstChild(name)
				t.expect(pill == nil or not (pill :: GuiObject).Visible).toBe(true)
			end
			screen:Step(frame(8.9)) -- 7.9 s on
			t.expect(#screen:Inspect().Feed).toBe(rows)
			screen:Step(frame(9.05)) -- 8.05 s
			t.expect(#screen:Inspect().Feed).toBe(0)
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
			-- (2026-10-28) the 2026-10-07 look is the Classic one now (the template's Look = "Ink": the reference video 2)
			local numbersHolder = gui:FindFirstChild("DamageNumbers", true)
			if numbersHolder ~= nil then
				numbersHolder:SetAttribute("Look", "Classic")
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
			t.expect(screen:Inspect().Shards).toBe(0) -- (2026-10-28) the Classic look throws no shards
			host:Destroy()
		end)

		-- (2026-10-28, reference/hit_kill_fx: the user's reference video 2) the Ink look: DamageNumbers.InkHit + Spike, Look = "Ink"
		local function inkScreen(): (CombatTextScreen.CombatTextScreen?, Instance?, Instance)
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			local holder = if gui ~= nil then gui:FindFirstChild("DamageNumbers", true) else nil
			if gui == nil or holder == nil or holder:FindFirstChild("InkHit") == nil or holder:FindFirstChild("Spike") == nil then
				return nil, nil, host
			end
			holder:SetAttribute("Look", "Ink") -- (2026-11-06) the template's Look is "Pop" now: these cases pick Ink
			return CombatTextScreen.new(gui), holder, host
		end
		-- a point straight ahead of the camera: on screen
		local function ahead(): Vector3
			local camera = Workspace.CurrentCamera
			return camera.CFrame.Position + camera.CFrame.LookVector * 30
		end

		t.it("(2026-10-28) Ink look: every hit red (InkHit), one counting number per enemy, ink shards out of the hit: 3 / 4 / 5", function()
			local screen, holder, host = inkScreen()
			if screen == nil or holder == nil then
				t.fail("the template has no DamageNumbers.InkHit / Spike")
				host:Destroy()
				return
			end
			t.expect(holder:GetAttribute("Look")).toBe("Ink")
			local camera = Workspace.CurrentCamera
			t.expect(screen:Inspect().Look).toBe("Ink")
			t.expect(screen:Inspect().Spike).toBe(true)
			screen:OnHit(7, 30, "Body", ahead(), false, false, 1)
			local view = screen:Inspect()
			t.expect(view.Numbers).toEqual({ "30:Ink" })
			t.expect(view.Shards).toBe(3)
			t.expect(view.ShardLast).toBe("Body")
			screen:OnHit(7, 24, "Head", ahead(), false, false, 1.1)
			view = screen:Inspect()
			t.expect(view.Numbers).toEqual({ "54:Ink" }) -- the same number, still red
			t.expect(view.Shards).toBe(7)
			t.expect(view.ShardLast).toBe("Head")
			screen:Step({ Dt = 1 / 60, Now = 1.4, Camera = camera })
			t.expect(screen:Inspect().Shards).toBe(0) -- each lives 0.2 / 0.24 s
			screen:OnHit(9, 40, "Body", nil, false, false, 1.45) -- another enemy: its own number
			screen:OnHit(9, 10, nil, nil, true, false, 1.46) -- blocked (spawn protection): nothing, no shards
			t.expect(screen:Inspect().Shards).toBe(3)
			screen:OnHit(7, 89, "Body", ahead(), false, true, 1.5) -- the splat
			view = screen:Inspect()
			t.expect(view.Hits).toBe(4)
			t.expect(view.Numbers).toEqual({ "143:Ink", "40:Ink" })
			t.expect(view.Shards).toBe(8)
			t.expect(view.ShardLast).toBe("Kill")
			host:Destroy()
		end)

		t.it("(2026-10-28) Ink look: the splatted enemy's number holds, shrinks to 60 %, lingers, then fades; Look = Classic: no shards", function()
			local screen, holder, host = inkScreen()
			if screen == nil or holder == nil then
				t.fail("the template has no DamageNumbers.InkHit / Spike")
				host:Destroy()
				return
			end
			local camera = Workspace.CurrentCamera
			local function at(now: number)
				screen:Step({ Dt = 1 / 60, Now = now, Camera = camera })
			end
			screen:OnHit(7, 120, "Head", ahead(), false, true, 1) -- one shot that splats
			at(1.25) -- popped in, punched, settled; still holding
			local view = screen:Inspect()
			t.expect(view.ActiveNumbers).toBe(1)
			t.expect(view.NumberScales[1]).toBeCloseTo(1, 0.01)
			at(1.5) -- 0.15 s after the hold: shrunk to 60 %
			t.expect(screen:Inspect().NumberScales[1]).toBeCloseTo(CombatTextScreen.InkKillSmall, 0.01)
			at(1.85) -- lingering small
			t.expect(screen:Inspect().ActiveNumbers).toBe(1)
			at(2.12) -- hold 0.35 + shrink 0.1 + linger 0.45 + fade 0.15 = gone by 2.05
			t.expect(screen:Inspect().ActiveNumbers).toBe(0)
			-- the switch: Classic brings back the white / gold / red numbers, no shards
			holder:SetAttribute("Look", "Classic")
			screen:OnHit(8, 30, "Body", ahead(), false, false, 3)
			view = screen:Inspect()
			t.expect(view.Look).toBe("Classic")
			t.expect(view.Numbers).toEqual({ "30:White" })
			t.expect(view.Shards).toBe(0)
			host:Destroy()
		end)

		-- (2026-10-28, second pass; the user: "Instead of it showing 20, 20, 20 it'll show 20, 40, 60") hits further apart
		-- than the old 1 s hold keep one running total for InkHold s (and through its fade); after that a hit starts over
		t.it("(2026-10-28) Ink look: slow hits keep one running total (20, 40, 60); InkHold after the last hit it starts over", function()
			local screen, holder, host = inkScreen()
			if screen == nil or holder == nil then
				t.fail("the template has no DamageNumbers.InkHit / Spike")
				host:Destroy()
				return
			end
			local camera = Workspace.CurrentCamera
			local function at(now: number)
				screen:Step({ Dt = 1 / 60, Now = now, Camera = camera })
			end
			local hold, fadeFor = CombatTextScreen.InkHold, CombatTextScreen.NumberFade
			t.expect(hold > 1.4).toBe(true) -- longer than the slowest gun's time between shots (the RPG's 1.4 s)
			screen:OnHit(7, 20, "Body", ahead(), false, false, 1)
			t.expect(screen:Inspect().Numbers).toEqual({ "20:Ink" })
			at(2.4) -- 1.4 s on: past the old 1 s hold, still counting
			t.expect(screen:Inspect().ActiveNumbers).toBe(1)
			screen:OnHit(7, 20, "Body", ahead(), false, false, 2.5)
			t.expect(screen:Inspect().Numbers).toEqual({ "40:Ink" })
			at(3.9)
			screen:OnHit(7, 20, "Body", ahead(), false, false, 4)
			local view = screen:Inspect()
			t.expect(view.Numbers).toEqual({ "60:Ink" })
			t.expect(view.ActiveNumbers).toBe(1)
			-- a hit while it fades still adds on
			local fading = 4 + hold + fadeFor * 0.5
			at(fading)
			t.expect(screen:Inspect().ActiveNumbers).toBe(1)
			screen:OnHit(7, 20, "Body", ahead(), false, false, fading)
			t.expect(screen:Inspect().Numbers).toEqual({ "80:Ink" })
			-- InkHold and the fade without a hit: gone, and the next hit starts over
			at(fading + hold + fadeFor + 0.05)
			t.expect(screen:Inspect().ActiveNumbers).toBe(0)
			screen:OnHit(7, 20, "Body", ahead(), false, false, fading + hold + fadeFor + 0.1)
			t.expect(screen:Inspect().Numbers).toEqual({ "20:Ink" })
			host:Destroy()
		end)

		-- (2026-10-28, second pass; the user: "have it play on the right or left on the players shoulder (See Video)")
		t.it("(2026-10-28) Ink look: the number sits beside the enemy's shoulder, left or right (Side); shards from the chest", function()
			local camera = Workspace.CurrentCamera
			local view = camera.ViewportSize
			if view.X < 200 or view.Y < 200 then
				t.fail("Studio isn't drawing (camera viewport " .. tostring(view) .. ")")
				return
			end
			local chest = ahead()
			local across = camera.CFrame.RightVector
			across = Vector3.new(across.X, 0, across.Z).Unit
			local line = chest + Vector3.new(0, CombatTextScreen.ShoulderLift, 0)
			local function project(world: Vector3): Vector2
				local p = camera:WorldToViewportPoint(world)
				return Vector2.new(p.X, p.Y) - CombatTextScreen.guiInset() -- shoulderPlace's space (no inset in Edit)
			end
			local leftShoulder = project(line - across * CombatTextScreen.ShoulderOut)
			local rightShoulder = project(line + across * CombatTextScreen.ShoulderOut)
			t.expect(leftShoulder.X < rightShoulder.X).toBe(true)
			t.expect(leftShoulder.Y < project(chest).Y).toBe(true) -- the shoulders sit above the chest
			local width = 80
			local gap = CombatTextScreen.InkGap
			-- Left (the reference): the number's right edge just left of the screen-left shoulder, on its line
			local centre, side = CombatTextScreen.shoulderPlace(camera, chest, "Left", width, 1)
			t.expect(side).toBe("Left")
			t.expect((centre :: Vector2).X + width / 2).toBeCloseTo(leftShoulder.X - gap, 0.01)
			t.expect((centre :: Vector2).Y).toBeCloseTo(leftShoulder.Y, 0.01)
			-- Right: its left edge just right of the other shoulder
			centre, side = CombatTextScreen.shoulderPlace(camera, chest, "Right", width, 1)
			t.expect(side).toBe("Right")
			t.expect((centre :: Vector2).X - width / 2).toBeCloseTo(rightShoulder.X + gap, 0.01)
			-- an enemy at the screen's left edge takes its right shoulder; at the right edge, its left one
			local leftRay = camera:ViewportPointToRay(20, view.Y / 2)
			centre, side = CombatTextScreen.shoulderPlace(camera, leftRay.Origin + leftRay.Direction * 30, "Left", width, 1)
			t.expect(side).toBe("Right")
			t.expect((centre :: Vector2).X - width / 2 >= 0).toBe(true)
			local rightRay = camera:ViewportPointToRay(view.X - 20, view.Y / 2)
			centre, side = CombatTextScreen.shoulderPlace(camera, rightRay.Origin + rightRay.Direction * 30, "Right", width, 1)
			t.expect(side).toBe("Left")
			t.expect((centre :: Vector2).X + width / 2 <= view.X).toBe(true)
			-- behind the camera: nowhere
			centre = CombatTextScreen.shoulderPlace(camera, camera.CFrame.Position - camera.CFrame.LookVector * 30, "Left", width, 1)
			t.expect(centre).toBeNil()
			-- the screen: the template's side, DamageNumbers' Side, and where the shards burst
			local screen, holder, host = inkScreen()
			if screen == nil or holder == nil then
				t.fail("the template has no DamageNumbers.InkHit / Spike")
				host:Destroy()
				return
			end
			t.expect(holder:GetAttribute("Side")).toBe("Left")
			screen:SetLocate(function(id: number): Vector3?
				return if id == 7 then chest else nil
			end)
			local feet = chest - Vector3.new(0, 3.5, 0) -- CombatFeedback's Position: the victim's feet
			screen:OnHit(7, 20, "Body", feet, false, false, 1)
			t.expect(screen:Inspect().ShardFrom).toBe("Chest")
			screen:Step({ Dt = 1 / 60, Now = 1.05, Camera = camera })
			t.expect(screen:Inspect().NumberSides).toEqual({ "Left" })
			-- (live check) the digits hug the shoulder: right-aligned beside the screen-left one, left-aligned on the right
			local function alignment(): string
				local frame = holder:FindFirstChild("Number1")
				local label = if frame ~= nil then frame:FindFirstChildWhichIsA("TextLabel", true) else nil
				return if label ~= nil then label.TextXAlignment.Name else "none"
			end
			t.expect(alignment()).toBe("Right")
			holder:SetAttribute("Side", "Right")
			screen:Step({ Dt = 1 / 60, Now = 1.1, Camera = camera })
			t.expect(screen:Inspect().NumberSides).toEqual({ "Right" })
			t.expect(alignment()).toBe("Left")
			screen:OnHit(7, 30, "Head", feet, false, false, 1.2)
			t.expect(screen:Inspect().ShardFrom).toBe("Head")
			screen:OnHit(9, 30, "Body", feet, false, false, 1.3) -- no live position: the hit point, as before
			t.expect(screen:Inspect().ShardFrom).toBe("Hit")
			host:Destroy()
		end)

		-- (2026-10-28, live check) AbsolutePosition leaves out the top bar's inset (0, 58 in Play; Edit has none), so the
		-- spot comes in the holder's px: with a 58 px top bar it sits exactly 58 px higher than the viewport point
		t.it("(2026-10-28, live check) Ink look: the shoulder spot takes the top-bar inset off (the holder's px)", function()
			local camera = Workspace.CurrentCamera
			local view = camera.ViewportSize
			if view.X < 200 or view.Y < 200 then
				t.fail("Studio isn't drawing (camera viewport " .. tostring(view) .. ")")
				return
			end
			local chest = ahead()
			local real = CombatTextScreen.guiInset()
			local plain = CombatTextScreen.shoulderPlace(camera, chest, "Left", 80, 1)
			local was = CombatTextScreen.guiInset
			CombatTextScreen.guiInset = function(): Vector2
				return Vector2.new(0, 58)
			end
			local ok, topBar = pcall(CombatTextScreen.shoulderPlace, camera, chest, "Left", 80, 1)
			CombatTextScreen.guiInset = was
			t.expect(ok).toBe(true)
			t.expect(plain ~= nil and topBar ~= nil).toBe(true)
			t.expect((topBar :: Vector2).X).toBeCloseTo((plain :: Vector2).X + real.X, 0.01)
			t.expect((topBar :: Vector2).Y).toBeCloseTo((plain :: Vector2).Y + real.Y - 58, 0.01)
		end)

		-- (2026-10-28, live check) a frozen live check drew the splat's number beside the bot after it had respawned across
		-- the map: once splatted, the number keeps the chest from the splatting hit
		t.it("(2026-10-28, live check) Ink look: the splat's number stays where the splat landed, wherever the puppet goes", function()
			local screen, holder, host = inkScreen()
			if screen == nil or holder == nil then
				t.fail("the template has no DamageNumbers.InkHit / Spike")
				host:Destroy()
				return
			end
			local camera = Workspace.CurrentCamera
			local chest = ahead()
			screen:SetLocate(function(id: number): Vector3?
				return if id == 7 then chest else nil
			end)
			screen:OnHit(7, 20, "Body", chest, false, false, 1)
			screen:Step({ Dt = 1 / 60, Now = 1.05, Camera = camera })
			screen:OnHit(7, 30, "Head", chest, false, true, 1.1) -- the splat
			screen:Step({ Dt = 1 / 60, Now = 1.3, Camera = camera }) -- past the pop and the punch, before the shrink
			local frame = holder:FindFirstChild("Number1") :: GuiObject
			t.expect(frame.Visible).toBe(true)
			local before = frame.Position
			chest = chest + camera.CFrame.RightVector * 40 -- the bot respawns far off to the side
			screen:Step({ Dt = 1 / 60, Now = 1.35, Camera = camera })
			t.expect(frame.Visible).toBe(true)
			t.expect(frame.Position.X.Offset).toBeCloseTo(before.X.Offset, 0.01)
			t.expect(frame.Position.Y.Offset).toBeCloseTo(before.Y.Offset, 0.01)
			t.expect(screen:Inspect().Numbers).toEqual({ "50:Ink" })
			host:Destroy()
		end)

		-- (2026-11-06, reference/damage_numbers: the user's reference video 4) the Pop look, the template's default now
		local function popScreen(): (CombatTextScreen.CombatTextScreen?, GuiObject?, Instance)
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			local holder = if gui ~= nil then gui:FindFirstChild("DamageNumbers", true) else nil
			if gui == nil or holder == nil or not holder:IsA("GuiObject") then
				return nil, nil, host
			end
			(holder :: GuiObject):SetAttribute("Stack", false) -- (2026-11-06) these cases check the running total
			return CombatTextScreen.new(gui), holder :: GuiObject, host
		end

		t.it("(2026-11-06) Pop look: one running total per enemy at once, white body / yellow head / red elimination, Fredoka", function()
			local screen, holder, host = popScreen()
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			t.expect(holder:GetAttribute("Look")).toBe("Pop")
			t.expect(screen:Inspect().Look).toBe("Pop")
			local pop = CombatTextScreen.Pop
			t.expect(pop.White:ToHex()).toBe("e5e5e5")
			t.expect(pop.Gold:ToHex()).toBe("fdc02a")
			local camera = Workspace.CurrentCamera
			screen:OnHit(7, 12, "Body", ahead(), false, false, 1)
			t.expect(screen:Inspect().Numbers).toEqual({ "12:PopWhite" })
			screen:OnHit(7, 12, "Body", ahead(), false, false, 1.3) -- the new total at once (no count-up)
			t.expect(screen:Inspect().Numbers).toEqual({ "24:PopWhite" })
			screen:OnHit(7, 30, "Head", ahead(), false, false, 1.6)
			t.expect(screen:Inspect().Numbers).toEqual({ "54:PopGold" })
			screen:OnHit(9, 40, "Body", nil, false, false, 1.65) -- another enemy: its own number
			screen:OnHit(9, 10, nil, nil, true, false, 1.66) -- blocked (spawn protection): nothing
			screen:OnHit(7, 89, "Body", ahead(), false, true, 1.7) -- the elimination
			local view = screen:Inspect()
			t.expect(view.Hits).toBe(5)
			t.expect(view.Numbers).toEqual({ "143:PopRed", "40:PopWhite" })
			t.expect(view.Shards).toBe(0)
			screen:Step({ Dt = 1 / 60, Now = 1.75, Camera = camera })
			local frame = holder:FindFirstChild("Number1") :: GuiObject
			local label = frame:FindFirstChild("Text") :: TextLabel
			t.expect(label.Text).toBe("143")
			t.expect(label.FontFace.Family).toBe("rbxasset://fonts/families/FredokaOne.json")
			t.expect(label.TextColor3:ToHex()).toBe(pop.Red:ToHex())
			-- the rollbacks
			holder:SetAttribute("Look", "Ink")
			t.expect(screen:Inspect().Look).toBe("Ink")
			holder:SetAttribute("Look", "Classic")
			t.expect(screen:Inspect().Look).toBe("Classic")
			host:Destroy()
		end)

		t.it("(2026-11-06) Pop look: pops x1.2 (later hits x1.15) and settles, holds 2.4 s after the last hit, fades 0.3 s rising", function()
			local screen, holder, host = popScreen()
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			local camera = Workspace.CurrentCamera
			local pop = CombatTextScreen.Pop
			local function at(now: number)
				screen:Step({ Dt = 1 / 60, Now = now, Camera = camera })
			end
			screen:OnHit(7, 12, "Body", ahead(), false, false, 1)
			at(1.04)
			t.expect(screen:Inspect().NumberScales[1]).toBeCloseTo(pop.First, 1e-3)
			at(1 + pop.PopHold + pop.PopSettle + 0.01)
			t.expect(screen:Inspect().NumberScales[1]).toBeCloseTo(1, 1e-3)
			screen:OnHit(7, 12, "Body", ahead(), false, false, 1.5)
			at(1.52)
			t.expect(screen:Inspect().NumberScales[1]).toBeCloseTo(pop.Hit, 1e-3)
			local frame = holder:FindFirstChild("Number1") :: GuiObject
			local label = frame:FindFirstChild("Text") :: TextLabel
			at(1.5 + pop.Hold - 0.05) -- still held
			t.expect(label.TextTransparency).toBeCloseTo(0, 1e-3)
			local y = frame.Position.Y.Offset
			at(1.5 + pop.Hold + pop.Fade / 2) -- half faded, rising
			t.expect(label.TextTransparency).toBeCloseTo(0.5, 0.02)
			if not UiFx.IsReducedMotion() then
				t.expect(frame.Position.Y.Offset < y).toBe(true)
			end
			t.expect(screen:Inspect().ActiveNumbers).toBe(1)
			at(1.5 + pop.Hold + pop.Fade + 0.01)
			t.expect(screen:Inspect().ActiveNumbers).toBe(0)
			-- the next hit starts a new number
			screen:OnHit(7, 20, "Body", ahead(), false, false, 5)
			t.expect(screen:Inspect().Numbers).toEqual({ "20:PopWhite" })
			host:Destroy()
		end)

		t.it("(2026-11-06) Pop look: sized in the world (a stud tall at the enemy, half as tall twice as far), above-right of its head", function()
			local camera = Workspace.CurrentCamera
			local view = camera.ViewportSize
			if view.X < 200 or view.Y < 200 then
				t.fail("Studio isn't drawing (camera viewport " .. tostring(view) .. ")")
				return
			end
			local screen, holder, host = popScreen()
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			local pop = CombatTextScreen.Pop
			local look = camera.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z).Unit
			local eye = camera.CFrame.Position
			local near, far = eye + flat * 20 - Vector3.new(0, 2, 0), eye + flat * 40 - Vector3.new(0, 2, 0)
			screen:SetLocate(function(id: number): Vector3?
				return if id == 7 then near elseif id == 8 then far else nil
			end)
			screen:OnHit(7, 10, "Body", near, false, false, 1)
			screen:OnHit(8, 10, "Body", far, false, false, 1)
			screen:Step({ Dt = 1 / 60, Now = 1.3, Camera = camera })
			local digits = screen:Inspect().PopDigits
			t.expect(#digits).toBe(2)
			-- (2026-11-07, the user: "Make the text a little bit bigger", then "still a little small ... match the same size" as
			-- the video: 26-31 px far, ~38 mid, 74 at most at 1080p)
			t.expect(pop.DigitStuds).toBe(1.5)
			t.expect(pop.MinDigit).toBe(30)
			t.expect(pop.MaxDigit).toBe(74)
			-- a stud tall: the camera's px per stud at the number's depth (px at 1080p, the screen's own height)
			local k = math.max((holder.Parent :: GuiObject).AbsoluteSize.Y, 1) / 1080
			-- (2026-11-07) the spot: just above the enemy's shoulder (Place "Shoulder")
			t.expect(pop.Place).toBe("Shoulder")
			local anchor = near + Vector3.new(0, CombatTextScreen.ShoulderLift + pop.ShoulderGap, 0)
			local depth = camera:WorldToViewportPoint(anchor).Z
			local perStud = view.Y / (2 * depth * math.tan(math.rad(camera.FieldOfView) / 2))
			t.expect(digits[1]).toBeCloseTo(math.clamp(pop.DigitStuds * perStud, pop.MinDigit * k, pop.MaxDigit * k) / k, 1)
			local farDepth = camera:WorldToViewportPoint(far + Vector3.new(0, CombatTextScreen.ShoulderLift + pop.ShoulderGap, 0)).Z
			local farPerStud = view.Y / (2 * farDepth * math.tan(math.rad(camera.FieldOfView) / 2))
			t.expect(digits[2]).toBeCloseTo(math.clamp(pop.DigitStuds * farPerStud, pop.MinDigit * k, pop.MaxDigit * k) / k, 1)
			t.expect(digits[2] <= digits[1]).toBe(true) -- smaller further off
			-- above the head, to its right on screen
			local head = camera:WorldToViewportPoint(near + Vector3.new(0, CombatTextScreen.HeadCentre, 0))
			local frame = holder:FindFirstChild("Number1") :: GuiObject
			local centre = Vector2.new(frame.Position.X.Offset, frame.Position.Y.Offset) + holder.AbsolutePosition + CombatTextScreen.guiInset()
			t.expect(centre.X > head.X).toBe(true)
			t.expect(centre.Y < head.Y).toBe(true)
			-- (2026-11-07) right above the shoulder: its bottom over the shoulder's top, its left edge clear of the head's middle
			local shoulderTop = camera:WorldToViewportPoint(near + Vector3.new(0, CombatTextScreen.ShoulderLift, 0))
			local digitPx = digits[1] * k
			t.expect(centre.Y + digitPx * 0.5 < shoulderTop.Y + 2).toBe(true)
			t.expect(centre.Y + digitPx * 0.5 > shoulderTop.Y - digitPx * 0.6).toBe(true) -- sitting on it, not floating high
			host:Destroy()
		end)

		t.it("(2026-11-06) Pop look: follows the enemy, then stays where it was eliminated", function()
			local screen, holder, host = popScreen()
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			local camera = Workspace.CurrentCamera
			local chest = ahead()
			screen:SetLocate(function(id: number): Vector3?
				return if id == 7 then chest else nil
			end)
			screen:OnHit(7, 20, "Body", chest, false, false, 1)
			screen:Step({ Dt = 1 / 60, Now = 1.05, Camera = camera })
			local frame = holder:FindFirstChild("Number1") :: GuiObject
			local x0 = frame.Position.X.Offset
			chest = chest + camera.CFrame.RightVector * 2 -- the enemy moves: its number follows
			screen:Step({ Dt = 1 / 60, Now = 1.1, Camera = camera })
			t.expect(frame.Position.X.Offset > x0).toBe(true)
			screen:OnHit(7, 30, "Head", chest, false, true, 1.2) -- eliminated
			screen:Step({ Dt = 1 / 60, Now = 1.25, Camera = camera })
			local before = frame.Position
			chest = chest + camera.CFrame.RightVector * 40 -- the puppet flies off / respawns
			screen:Step({ Dt = 1 / 60, Now = 1.3, Camera = camera })
			t.expect(frame.Visible).toBe(true)
			t.expect(frame.Position.X.Offset).toBeCloseTo(before.X.Offset, 0.01)
			t.expect(frame.Position.Y.Offset).toBeCloseTo(before.Y.Offset, 0.01)
			t.expect(screen:Inspect().Numbers).toEqual({ "50:PopRed" })
			host:Destroy()
		end)

		-- (2026-11-06, the user's Fortnite images: "have the damage stack on top of one another") the stacked Pop look, the default
		local function stackScreen(): (CombatTextScreen.CombatTextScreen?, GuiObject?, Instance)
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			local holder = if gui ~= nil then gui:FindFirstChild("DamageNumbers", true) else nil
			if gui == nil or holder == nil or not holder:IsA("GuiObject") then
				return nil, nil, host
			end
			return CombatTextScreen.new(gui), holder :: GuiObject, host
		end

		t.it("(2026-11-06) Pop stacks: every hit its own number, the newest at the bottom, the older ones up the diagonal, tilted", function()
			local screen, holder, host = stackScreen()
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			local pop = CombatTextScreen.Pop
			t.expect(pop.Stack).toBe(true)
			t.expect(holder:GetAttribute("Stack")).toBeNil() -- the template takes the default
			t.expect(screen:Inspect().Stacked).toBe(true)
			local camera = Workspace.CurrentCamera
			local function at(now: number)
				screen:Step({ Dt = 1 / 60, Now = now, Camera = camera })
			end
			screen:OnHit(7, 35, "Body", ahead(), false, false, 1)
			screen:OnHit(7, 35, "Body", ahead(), false, false, 1.1)
			screen:OnHit(7, 35, "Head", ahead(), false, false, 1.2)
			at(1.21)
			local view = screen:Inspect()
			t.expect(view.Numbers).toEqual({ "35:PopWhite", "35:PopWhite", "35:PopGold" })
			t.expect(view.PopSlots).toEqual({ "35:White@2", "35:White@1", "35:Gold@0" })
			t.expect(view.Shards).toBe(0)
			at(1.5) -- slid into place
			local oldest = holder:FindFirstChild("Number1") :: GuiObject
			local newest = holder:FindFirstChild("Number3") :: GuiObject
			t.expect(oldest.Rotation).toBe(pop.Tilt)
			t.expect(newest.Rotation).toBe(pop.Tilt)
			t.expect(oldest.Position.Y.Offset < newest.Position.Y.Offset).toBe(true) -- older = higher
			t.expect(oldest.Position.X.Offset > newest.Position.X.Offset).toBe(true) -- and to the right (the diagonal)
			-- one timer for the stack: all stay Hold after the latest hit, then go together
			at(1.2 + pop.Hold - 0.05)
			t.expect(screen:Inspect().ActiveNumbers).toBe(3)
			at(1.2 + pop.Hold + pop.Fade + 0.01)
			t.expect(screen:Inspect().ActiveNumbers).toBe(0)
			-- the switch: Stack = false brings back one running total
			holder:SetAttribute("Stack", false)
			screen:OnHit(8, 12, "Body", ahead(), false, false, 10)
			screen:OnHit(8, 12, "Body", ahead(), false, false, 10.1)
			t.expect(screen:Inspect().Numbers).toEqual({ "24:PopWhite" })
			host:Destroy()
		end)

		t.it("(2026-11-06) Pop stacks: StackMax at most (the oldest fades out), one stack per enemy, the elimination red and pinned", function()
			local screen, holder, host = stackScreen()
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			local pop = CombatTextScreen.Pop
			local camera = Workspace.CurrentCamera
			local chest = ahead()
			screen:SetLocate(function(id: number): Vector3?
				return if id == 7 then chest else nil
			end)
			local t0 = 1
			for i = 1, pop.StackMax + 1 do
				screen:OnHit(7, 10 + i, "Body", chest, false, false, t0 + i * 0.1)
			end
			local last = t0 + (pop.StackMax + 1) * 0.1
			screen:Step({ Dt = 1 / 60, Now = last + pop.DropFade + 0.02, Camera = camera })
			local view = screen:Inspect()
			t.expect(view.ActiveNumbers).toBe(pop.StackMax) -- the first one (11) faded out
			t.expect(table.find(view.Numbers, "11:PopWhite")).toBeNil()
			-- another enemy: a stack of its own
			screen:OnHit(9, 40, "Body", nil, false, false, last + 0.2)
			screen:Step({ Dt = 1 / 60, Now = last + 0.25, Camera = camera })
			t.expect(table.find(screen:Inspect().PopSlots, "40:White@0")).never.toBeNil()
			-- the elimination: its own number red at the bottom; the whole stack stays where the enemy fell
			screen:OnHit(7, 50, "Head", chest, false, true, last + 0.3)
			screen:Step({ Dt = 1 / 60, Now = last + 0.5, Camera = camera })
			view = screen:Inspect()
			t.expect(table.find(view.PopSlots, "50:Red@0")).never.toBeNil()
			screen:Step({ Dt = 1 / 60, Now = last + 0.6, Camera = camera }) -- the older ones slid up a slot
			local frames: { [string]: Vector2 } = {}
			for _, child in holder:GetChildren() do
				if child:IsA("GuiObject") and child.Visible and string.sub(child.Name, 1, 6) == "Number" then
					frames[child.Name] = Vector2.new(child.Position.X.Offset, child.Position.Y.Offset)
				end
			end
			chest = chest + camera.CFrame.RightVector * 40 -- the puppet flies off / respawns
			screen:Step({ Dt = 1 / 60, Now = last + 0.65, Camera = camera })
			local moved = 0
			for name, before in frames do
				local child = holder:FindFirstChild(name) :: GuiObject
				if (Vector2.new(child.Position.X.Offset, child.Position.Y.Offset) - before).Magnitude > 0.5 then
					moved += 1
				end
			end
			t.expect(moved).toBe(0)
			host:Destroy()
		end)

		t.it("(2026-11-07) Pop stacks: 3 at most per enemy; hits within MergeWindow (a shotgun's pellets) add into one number", function()
			local screen, holder, host = stackScreen()
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			local pop = CombatTextScreen.Pop
			t.expect(pop.StackMax).toBe(3) -- the user: "limited to 3 or 4"
			local camera = Workspace.CurrentCamera
			-- a blast: 5 pellets in one frame, one of them a headshot -> one yellow number
			for i = 1, 5 do
				screen:OnHit(7, 8, if i == 2 then "Head" else "Body", ahead(), false, false, 1 + i * 0.005)
			end
			t.expect(screen:Inspect().Numbers).toEqual({ "40:PopGold" })
			-- held fire: a number per shot, never more than 3 on screen
			for i = 1, 8 do
				screen:OnHit(7, 12, "Body", ahead(), false, false, 1.2 + i * 0.12)
				screen:Step({ Dt = 1 / 60, Now = 1.2 + i * 0.12 + pop.DropFade + 0.01, Camera = camera })
				t.expect(screen:Inspect().ActiveNumbers <= pop.StackMax).toBe(true)
			end
			t.expect(screen:Inspect().ActiveNumbers).toBe(pop.StackMax)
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
			local hud = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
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
				Inspect = rectOf(hud, "KeyBar.InspectBtn"), -- (2026-11-10, weapon inspect) the key row's Inspect pill (it was Controls.InspectKey)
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
