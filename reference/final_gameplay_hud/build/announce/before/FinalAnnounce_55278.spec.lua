--!strict
-- Hud/FinalAnnounce (2026-10-21, FinalGameplayHUD build, announce piece; reference/final_gameplay_hud/build/announce/
-- CHANGES.md, PLAN.md §7): GameplayHUDNew.Final.Announce on a FAKE Screen tree (a bare ScreenGui > Screen, no template:
-- the module builds Screen.Announce itself) with a fake Store and MatchHud's KillFeats: the lines' words and colours
-- (D9 / D30), the fit on the bar, the calm plate motion (Goo.PlatePop at 2.2, the wiggle, the dry-away), the queue
-- (flags > your streak > other streaks = a new 1st, the 0.8 s cut, 3 waiting, 5 s life), streaks for every player
-- (the Store's Streak field or KillFeats), "took 1st" (6 s apart, not in the first 20 s), the CTF flag lines, the
-- ability banner (lane B: rarity ring + gradient, key cap, a newer one cuts in), GooFx = false, the shared spot's
-- attributes. Then HudCallouts on a detached copy of the live GameplayHUDScreen marked Design = "Final": no special
-- pill, notifications in the call-out, no team call-out, no streak banner, the banner / ring / call-out sharing the spot
-- with the plate; and the same copy without "Final" behaving as before. A fake clock steps every frame and only
-- properties are read back, so nothing here needs Studio drawing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local Controllers = Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local Final = MatchHudFolder.Screens.GameplayHUDNew.Final
local Announce = require(Final.Announce)
local Goo = require(Final.Goo)
local HudCallouts = require(MatchHudFolder.Screens.HudCallouts)
local KillFeats = require(MatchHudFolder.Models.KillFeats)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local Transitions = require(Controllers.UiScreens.Transitions) -- (the HUD screen's show / hide fades)
local UiFx = require(Client.UI.UiFx)

local LIME = Color3.fromHex("#a6f01a")
local PINK = Color3.fromHex("#e02cd8")
local GOLD_HEX = Goo.Gold:ToHex()
local POP = Goo.Presets.PlatePop

type Fake = { [string]: any }

-- A Store with the methods Announce reads (Participants, Name, TeamName, TeamColor, InkColor, LocalTeam, Get, Player,
-- Match); entries have no Streak field unless a test gives them one.
local function fakeStore(): Fake
	local store: Fake = {
		Combatants = {},
		Player = { CombatantId = 1 },
		Match = { MatchId = "M1", Phase = "Playing", ModeId = "CaptureTheFlag" },
		Teams = { [1] = { Name = "Lime", Color = LIME }, [2] = { Name = "Pink", Color = PINK } },
	}
	function store.Get(self: Fake, id: number?): any
		return if id ~= nil then self.Combatants[id] else nil
	end
	function store.Participants(self: Fake): { any }
		local list = {}
		for _, entry in self.Combatants do
			if entry.Present and entry.TeamId > 0 then
				table.insert(list, entry)
			end
		end
		table.sort(list, function(a, b)
			return a.Id < b.Id
		end)
		return list
	end
	function store.Name(self: Fake, id: number?): string
		local entry = if id ~= nil then self.Combatants[id] else nil
		return if entry ~= nil then entry.Name else "Player " .. tostring(id)
	end
	function store.TeamName(self: Fake, teamId: number): string
		local team = self.Teams[teamId]
		return if team ~= nil then team.Name else "Team " .. tostring(teamId)
	end
	function store.TeamColor(self: Fake, teamId: number): Color3
		local team = self.Teams[teamId]
		return if team ~= nil then team.Color else Color3.new(1, 1, 1)
	end
	function store.InkColor(self: Fake, id: number?): Color3
		local entry = if id ~= nil then self.Combatants[id] else nil
		return if entry ~= nil then self:TeamColor(entry.TeamId) else Color3.new(1, 1, 1)
	end
	function store.LocalTeam(self: Fake): number
		local entry = self.Combatants[self.Player.CombatantId]
		return if entry ~= nil then entry.TeamId else 0
	end
	return store
end

local function add(store: Fake, id: number, name: string, team: number, kills: number?, deaths: number?)
	store.Combatants[id] = { Id = id, Name = name, TeamId = team, Present = true, Kills = kills or 0, Deaths = deaths or 0, Assists = 0 }
end

-- the frame: you (1, Lime), a teammate (2), two of Pink (3, 4)
local function roster(store: Fake)
	add(store, 1, "LiamBorn", 1, 0, 0)
	add(store, 2, "Ottolu12", 1, 0, 0)
	add(store, 3, "Eva_cookie24", 2, 0, 0)
	add(store, 4, "bot_jeams", 2, 0, 0)
end

-- A bare ScreenGui > Screen (+ an Abilities frame with the X slot's icon attribute), under a Folder.
local function fakeScreen(): (Folder, ScreenGui, Frame)
	local host = Instance.new("Folder")
	local gui = Instance.new("ScreenGui")
	gui.Name = "GameplayHUDScreen"
	gui:SetAttribute("Layout", "GameplayHUDNew")
	gui:SetAttribute("Design", "Final")
	gui.Parent = host
	local screen = Instance.new("Frame")
	screen.Name = "Screen"
	screen.Size = UDim2.fromScale(1, 1)
	screen.Parent = gui
	local abilities = Instance.new("Frame")
	abilities.Name = "Abilities"
	abilities:SetAttribute("Icon_TidalSlam", "rbxassetid://77976707559129")
	abilities.Parent = screen
	return host, gui, screen
end

local function frame(now: number, device: string?): any
	return { Now = now, Dt = 1 / 60, ServerNow = now, Device = device or "KeyboardMouse" }
end

local VISIBLE = { Visible = true, MapOpen = false }

-- The words of a RichText string (its tags dropped).
local function plainOf(text: string): string
	return (string.gsub(text, "<[^>]+>", ""))
end

local function path(root: Instance, dotted: string): Instance?
	local node: Instance? = root
	for name in string.gmatch(dotted, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	return node
end

-- n splats in a row by `killer` (KillFeats counts them), each on a fresh victim id
local function splats(feats: any, killer: number, n: number, now: number)
	for i = 1, n do
		feats:OnElimination({ VictimId = 100 + killer * 10 + i, KillerId = killer }, 1, now)
	end
end

-- The live HUD (Layout GameplayHUDNew) or the lead's Final draft, for HudCallouts' cases.
local function hudTemplate(): (ScreenGui?, string)
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil, "no UI templates folder"
	end
	local drafts = folder:FindFirstChild("Drafts")
	local final = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_Final") else nil
	if final ~= nil and final:IsA("ScreenGui") then
		return final, "Drafts.GameplayHUDScreen_Final"
	end
	local live = folder:FindFirstChild("GameplayHUDScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Layout") == "GameplayHUDNew" then
		return live, "GameplayHUDScreen"
	end
	return nil, "no GameplayHUDNew template"
end

local function state(overrides: { [string]: any }?): any
	local base: { [string]: any } = { Visible = true, Remaining = 100, Live = true, Overtime = false, SpecialReady = false, SpecialKey = "X" }
	for key, value in overrides or {} do
		base[key] = value
	end
	return base
end

return function(t: TestKit.Context)
	t.afterEach(function()
		UiFx.ResetConfiguration()
	end)

	t.describe("Announce: the words (D9 / D30)", function()
		t.it("streak, 1st and flag lines in capitals, names in their ink, numbers in gold, YOUR FLAG in yours", function()
			local plain, rich = Announce.streakLine("Eva_cookie24", PINK, 5)
			t.expect(plain).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect(string.find(rich, '<font color="#' .. PINK:ToHex() .. '">EVA_COOKIE24</font>', 1, true) ~= nil).toBe(true)
			t.expect(string.find(rich, '<font color="#' .. GOLD_HEX .. '">5</font>', 1, true) ~= nil).toBe(true)
			t.expect(string.find(rich, " SPLAT STREAK", 1, true) ~= nil).toBe(true)
			local first, firstRich = Announce.firstLine("Ottolu12", LIME)
			t.expect(first).toBe("OTTOLU12 TOOK 1ST!")
			t.expect(string.find(firstRich, '<font color="#' .. GOLD_HEX .. '">1ST</font>', 1, true) ~= nil).toBe(true)
			local taken, takenRich = Announce.flagLine("FlagTaken", "Pink", PINK, LIME, true)
			t.expect(taken).toBe("PINK TOOK YOUR FLAG!")
			t.expect(string.find(takenRich :: string, '<font color="#' .. PINK:ToHex() .. '">PINK</font>', 1, true) ~= nil).toBe(true)
			t.expect(string.find(takenRich :: string, '<font color="#' .. LIME:ToHex() .. '">YOUR FLAG</font>', 1, true) ~= nil).toBe(true)
			t.expect((Announce.flagLine("FlagTaken", "Lime", LIME, LIME, false))).toBe("LIME TOOK THE FLAG!")
			t.expect((Announce.flagLine("FlagReturned", "Lime", LIME, LIME, true))).toBe("LIME FLAG RETURNED!")
			t.expect((Announce.flagLine("FlagCaptured", "Pink", PINK, LIME, true))).toBe("PINK CAPTURED THE FLAG!")
			t.expect((Announce.flagLine("Banana", "Pink", PINK, LIME, true))).toBeNil()
			-- RichText-safe names
			local _, escaped = Announce.streakLine("a<b&c", PINK, 10)
			t.expect(string.find(escaped, "A&lt;B&amp;C", 1, true) ~= nil).toBe(true)
		end)

		-- (2026-10-22, the user's "make the wording a little bit bigger") the Figma 24.4 / 19.5 px x1.25 on the bar x1.25
		-- (573.2 -> 716.5) with 20 px kept at each end
		t.it("fits the line on the bar: 30.5 px, then down to 24.4 px, then the plate stretches", function()
			local size, width, stretch = Announce.fitLine("LIAMBORN IS ON A 5 SPLAT STREAK")
			t.expect(size).toBeCloseTo(30.5 * 1.155, 1e-3)
			t.expect(stretch).toBe(1)
			t.expect(width < 716.5 - 40).toBe(true)
			local longSize, longWidth, longStretch = Announce.fitLine("ABCDEFGHIJKLMNOPQRST IS ON A 15 SPLAT STREAK")
			t.expect(longSize < 30.5 * 1.155).toBe(true)
			t.expect(longSize >= 24.4 * 1.155 - 1e-6).toBe(true)
			if longSize > 24.4 * 1.155 + 1e-3 then
				t.expect(longWidth).toBeCloseTo(716.5 - 40, 0.5) -- shrunk just enough
				t.expect(longStretch).toBe(1)
			else
				t.expect(longStretch).toBeCloseTo((longWidth + 40) / 716.5, 1e-3)
			end
			local hugeSize, hugeWidth, hugeStretch = Announce.fitLine(string.rep("W", 40) .. " IS ON A 100 SPLAT STREAK")
			t.expect(hugeSize).toBeCloseTo(24.4 * 1.155, 1e-3)
			t.expect(hugeStretch).toBeCloseTo((hugeWidth + 40) / 716.5, 1e-3)
			t.expect(hugeStretch > 1).toBe(true)
		end)

		t.it("lays the banner's row out on the plate: icon, words, key cap, centred 5 px right of its middle", function()
			local layout = Announce.bannerLayout("Tidal Slam", " ready!", "X")
			t.expect(layout.RowWidth).toBeCloseTo(45 + 10 + layout.NameWidth + layout.RestWidth + 12 + 34, 1e-3)
			t.expect(layout.Left).toBeCloseTo(182 - layout.RowWidth / 2, 1e-3)
			t.expect(layout.Stretch).toBeCloseTo(math.max(1, (layout.RowWidth + 36) / 296), 1e-3)
			local touch = Announce.bannerLayout("Tidal Slam", " ready!", "")
			t.expect(touch.RowWidth).toBeCloseTo(layout.RowWidth - 46, 1e-3)
			t.expect(Announce.abilityName("TidalSlam")).toBe("Tidal Slam")
			t.expect(Announce.abilityName("InkGrenade")).toBe("Ink Grenade")
			t.expect(Announce.abilityName("FooBarBaz")).toBe("Foo Bar Baz")
		end)
	end)

	t.describe("Announce: the tree and the plate's motion", function()
		t.it("builds Screen.Announce with both lanes (the CONTRACT names) when the template has none", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			local root = screen:FindFirstChild("Announce") :: Frame
			t.expect(root ~= nil).toBe(true)
			t.expect(root.Archivable).toBe(false)
			t.expect(announce:Inspect().Built).toBe(true)
			for _, name in {
				"LaneA.Unit.Stretch.Plate.Body",
				"LaneA.Unit.Stretch.Plate.Drop1",
				"LaneA.Unit.Stretch.Plate.Drop5",
				"LaneA.Unit.Line",
				"LaneA.Unit.LineShadow",
				"LaneB.Unit.Plate.Body",
				"LaneB.Unit.Plate.Drop3",
				"LaneB.Unit.Icon.Ring",
				"LaneB.Unit.Icon.Image",
				"LaneB.Unit.AbilityName",
				"LaneB.Unit.Rest",
				"LaneB.Unit.Key.Label",
			} do
				t.expect(path(root, name) ~= nil).toBe(true)
			end
			t.expect((path(root, "LaneA.Unit.Line") :: TextLabel).RichText).toBe(true)
			t.expect((path(root, "LaneB.Unit.AbilityName") :: Instance):FindFirstChildOfClass("UIGradient") ~= nil).toBe(true)
			-- the plate's box: the Figma 685 x 99 (x 624) grown x1.25 / x1.1 (2026-10-22) to 856.25 x 108.9 about its centre
			-- x 966.5, its top kept at y 253.25; lane B's plate x0.8 with its middle (177, 49 of its 354 x 89 box) on (960, 452)
			local laneA = path(root, "LaneA") :: Frame
			t.expect(laneA.Size.X.Scale).toBeCloseTo(856.25 / 1920, 1e-5)
			t.expect(laneA.Size.Y.Scale).toBeCloseTo(108.9 / 1080, 1e-5)
			t.expect(laneA.Position.X.Scale).toBeCloseTo((624 + 685 / 2) / 1920, 1e-5)
			t.expect(laneA.Position.Y.Scale).toBeCloseTo((253.25 + 108.9 / 2) / 1080, 1e-5)
			local aspect = laneA:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint
			t.expect(aspect.AspectRatio).toBeCloseTo(856.25 / 108.9, 1e-4)
			-- the words' outline 2.5 px (the Scaler's BaseThickness too); the banner's stays 2 px
			for _, name in { "LaneA.Unit.Line", "LaneA.Unit.LineShadow" } do
				local outline = (path(root, name) :: Instance):FindFirstChildOfClass("UIStroke") :: UIStroke
				t.expect(outline.Thickness).toBe(2.5)
				t.expect(outline:GetAttribute("BaseThickness")).toBe(2.5)
			end
			for _, name in { "LaneB.Unit.Shadow", "LaneB.Unit.NameEdge", "LaneB.Unit.Rest" } do
				local outline = (path(root, name) :: Instance):FindFirstChildOfClass("UIStroke") :: UIStroke
				t.expect(outline:GetAttribute("BaseThickness")).toBe(2)
			end
			local laneB = path(root, "LaneB") :: Frame
			t.expect(laneB.Position.X.Scale).toBeCloseTo(0.5, 1e-5)
			t.expect(laneB.Position.Y.Scale).toBeCloseTo((452 + (0.5 - 49 / 89) * 89 * 0.8) / 1080, 1e-5)
			t.expect(laneB.Size.X.Scale).toBeCloseTo(354 * 0.8 / 1920, 1e-5)
			-- every part anchored at 0.5, 0.5 (CONTRACT.md; Hud/FinalHud checks the template)
			local loose = {}
			for _, part in root:GetDescendants() do
				if part:IsA("GuiObject") and (part.AnchorPoint.X ~= 0.5 or part.AnchorPoint.Y ~= 0.5) then
					table.insert(loose, part.Name)
				end
			end
			t.expect(table.concat(loose, ", ")).toBe("")
			-- hidden at rest
			announce:Step(frame(1), VISIBLE)
			t.expect(laneA.Visible).toBe(false)
			t.expect(laneB.Visible).toBe(false)
			t.expect(screen:GetAttribute("SpotPlate")).toBe(false)
			announce:Destroy()
			t.expect(screen:FindFirstChild("Announce")).toBeNil()
			t.expect(screen:GetAttribute("SpotPlate")).toBeNil()
			host:Destroy()
		end)

		t.it("bakes the tree as a template's own parts that Announce.new binds; rebakes; refuses an Announce it didn't bake", function()
			local host, gui, screen = fakeScreen()
			local root = Announce.bake(screen)
			t.expect(root.Archivable).toBe(true)
			t.expect(root:GetAttribute("BakedBy")).toBe(Announce.BakedBy)
			local runtime = 0
			for _, part in root:GetDescendants() do
				if part:GetAttribute("AnnounceRuntime") ~= nil or not part.Archivable then
					runtime += 1
				end
			end
			t.expect(runtime).toBe(0)
			-- every word scales with the screen (TextScaled kept on: TextWrapped = false after it would turn it off)
			for _, part in root:GetDescendants() do
				if part:IsA("TextLabel") then
					t.expect(part.TextScaled).toBe(true)
				end
			end
			t.expect(path(root, "LaneB.Unit.Name")).toBeNil() -- never a child named after a property
			-- the samples show where the binder draws them, with the goo pictures
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(true)
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(true)
			t.expect(plainOf((path(root, "LaneA.Unit.LineShadow") :: TextLabel).Text)).toBe("LIAMBORN IS ON A 5 SPLAT STREAK")
			t.expect((path(root, "LaneA.Unit.LineShadow") :: TextLabel).RichText).toBe(true)
			t.expect((path(root, "LaneB.Unit.AbilityName") :: TextLabel).Text).toBe("Tidal Slam")
			t.expect((path(root, "LaneB.Unit.Key.Label") :: TextLabel).Text).toBe("X")
			t.expect((path(root, "LaneA.Unit.Stretch.Plate.Body") :: ImageLabel).Image).toBe(Announce.Art.Body.Image)
			t.expect((path(root, "LaneB.Unit.Plate.Drop5") :: ImageLabel).Image).toBe(Announce.Art.Drops[5].Image)
			-- the binder takes the baked parts (no second tree) and hides them until a line comes
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			t.expect(announce:Inspect().Built).toBe(false)
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(false)
			local count = 0
			for _, child in screen:GetChildren() do
				if child.Name == "Announce" then
					count += 1
				end
			end
			t.expect(count).toBe(1)
			announce:Step(frame(1), VISIBLE)
			splats(feats, 3, 5, 1.1)
			announce:Step(frame(2), VISIBLE)
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(true)
			t.expect(plainOf((path(root, "LaneA.Unit.LineShadow") :: TextLabel).Text)).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			announce:Destroy()
			task.wait()
			t.expect(screen:FindFirstChild("Announce")).toBe(root) -- a template's parts stay
			-- a bake replaces its own bake, never someone else's Announce
			local again = Announce.bake(screen)
			t.expect(again ~= root).toBe(true)
			-- one lane: "LaneA" rebakes lane A inside the earlier bake; lane B and an edit to it stay as they are
			local children = #screen:GetChildren()
			local oldA, keptB = path(again, "LaneA") :: Frame, path(again, "LaneB") :: Frame
			keptB:SetAttribute("Edited", true)
			t.expect(Announce.bake(screen, "LaneA")).toBe(again)
			t.expect(#screen:GetChildren()).toBe(children)
			t.expect(#again:GetChildren()).toBe(2)
			t.expect(path(again, "LaneB")).toBe(keptB)
			t.expect(keptB:GetAttribute("Edited")).toBe(true)
			local newA = path(again, "LaneA") :: Frame
			t.expect(newA ~= oldA).toBe(true)
			t.expect(oldA.Parent).toBeNil()
			t.expect(newA.Visible).toBe(true)
			t.expect(newA.Size.X.Scale).toBeCloseTo(856.25 / 1920, 1e-5)
			t.expect(plainOf((path(newA, "Unit.Line") :: TextLabel).Text)).toBe("LIAMBORN IS ON A 5 SPLAT STREAK")
			local loose = 0
			for _, part in newA:GetDescendants() do
				if part:GetAttribute("AnnounceRuntime") ~= nil or not part.Archivable then
					loose += 1
				end
			end
			t.expect(loose).toBe(0)
			t.expect(function()
				Announce.bake(screen, "LaneC")
			end).toThrow()
			again.Name = "Baked"
			local foreign = Instance.new("Frame")
			foreign.Name = "Announce"
			foreign.Parent = screen
			t.expect(function()
				Announce.bake(screen)
			end).toThrow()
			t.expect(function()
				Announce.bake(screen, "LaneA")
			end).toThrow()
			host:Destroy()
		end)

		t.it("every player's 5th splat in a row: the plate pops x0.7 -> 1.04 -> 1 with its words, wiggles, holds 2.2 s, dries", function()
			UiFx.Configure({ ReducedMotion = false })
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE) -- first sight: remembers, no line
			splats(feats, 3, 4, 1.5)
			announce:Step(frame(2), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil()
			splats(feats, 3, 1, 2.5) -- Eva's 5th
			announce:Step(frame(3), VISIBLE)
			local shown = announce:Inspect().Line
			t.expect(shown ~= nil).toBe(true)
			t.expect((shown :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect((shown :: any).Priority).toBe(2)
			t.expect(announce:Inspect().StreakSource).toBe("KillFeats")
			t.expect(screen:GetAttribute("SpotPlate")).toBe(true)
			t.expect(screen:GetAttribute("SpotPlateFlag")).toBe(false)
			local root = screen:FindFirstChild("Announce") :: Frame
			local unit = path(root, "LaneA.Unit") :: Frame
			local scale = unit:FindFirstChild("PlateScale") :: UIScale
			local line = path(root, "LaneA.Unit.Line") :: TextLabel
			local body = path(root, "LaneA.Unit.Stretch.Plate.Body") :: GuiObject
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(true)
			t.expect(string.find(line.Text, PINK:ToHex(), 1, true) ~= nil).toBe(true)
			-- its first frame: x0.7, see-through, the words not in yet; the plate's middle (335.35, 54.45 of the Figma 685 x 99:
			-- the same share of the grown box) stays put while it grows (the unit, anchored at 0.5, moves toward it)
			t.expect(scale.Scale).toBeCloseTo(POP.From, 1e-3)
			t.expect(line.TextTransparency).toBeCloseTo(1, 1e-3)
			local q = Vector2.new(335.35 / 685, 54.45 / 99)
			t.expect(unit.Position.X.Scale).toBeCloseTo(q.X + (0.5 - q.X) * POP.From, 1e-4)
			t.expect(unit.Position.Y.Scale).toBeCloseTo(q.Y + (0.5 - q.Y) * POP.From, 1e-4)
			-- the peak: x1.04 at 0.08 x 2.2 s
			announce:Step(frame(3 + POP.Hit * 2.2), VISIBLE)
			t.expect(scale.Scale).toBeCloseTo(POP.Peak, 1e-3)
			t.expect(line.TextTransparency).toBeCloseTo(1 - math.clamp((POP.Hit * 2.2 - 0.06) / 0.12, 0, 1), 1e-3)
			-- the wiggle: a small tilt and squash as it lands (1.14 deg about 0.26 s in)
			announce:Step(frame(3.26), VISIBLE)
			local sx, sy, turn = Goo.wiggleCalm(0.26 - 0.18)
			t.expect(unit.Rotation).toBeCloseTo(turn, 1e-3)
			t.expect(math.abs(unit.Rotation) > 0.5).toBe(true)
			t.expect(unit.Size.X.Scale).toBeCloseTo(sx, 1e-4)
			t.expect(unit.Size.Y.Scale).toBeCloseTo(sy, 1e-4)
			-- settled: x1, opaque words, droplets out
			announce:Step(frame(4.5), VISIBLE)
			t.expect(scale.Scale).toBeCloseTo(1, 1e-4)
			t.expect(line.TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect(body.BackgroundTransparency + (body :: any).ImageTransparency < 2).toBe(true)
			t.expect((path(root, "LaneA.Unit.Stretch.Plate.Drop5") :: GuiObject).Visible).toBe(true)
			-- holds 2.2 s, then dries: smaller while it fades, words and plate together
			announce:Step(frame(3 + 2.2 - 0.01), VISIBLE)
			t.expect(scale.Scale).toBeCloseTo(1, 1e-4)
			announce:Step(frame(3 + 2.2 + 0.128), VISIBLE)
			local dryScale, dryAlpha = Goo.dry(0.128, 1.6)
			t.expect(scale.Scale).toBeCloseTo(dryScale, 1e-3)
			t.expect(line.TextTransparency).toBeCloseTo(1 - dryAlpha, 1e-3)
			t.expect(announce:Inspect().Line ~= nil).toBe(true) -- the lane is its until it has dried
			announce:Step(frame(3 + 2.2 + 0.43), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil()
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(false)
			t.expect(screen:GetAttribute("SpotPlate")).toBe(false)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("redraws its looks every frame and fades with the screen: a transition's write-back never sticks", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			t.expect(announce:Inspect().Ready).toBe(true) -- bound at rest: the authored looks are taken at once
			announce:Step(frame(1), VISIBLE)
			splats(feats, 3, 5, 1.1)
			announce:Step(frame(2), VISIBLE)
			announce:Step(frame(3), VISIBLE) -- holding: the plate and its words fully shown
			local root = screen:FindFirstChild("Announce") :: Frame
			local body = path(root, "LaneA.Unit.Stretch.Plate.Body") :: ImageLabel
			local line = path(root, "LaneA.Unit.Line") :: TextLabel
			t.expect(line.TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect(body.ImageTransparency).toBeCloseTo(0, 1e-3)
			-- the HUD's show fade starts (it records the looks and drives them to invisible): the plate follows it
			Transitions.Play(gui, "Fade", "In", 60)
			t.expect(Transitions.IsRunning(gui)).toBe(true)
			announce:Step(frame(3.1), VISIBLE)
			t.expect(line.TextTransparency).toBeCloseTo(1 - Transitions.GetVisibility(gui), 1e-3)
			Transitions.Cancel(gui) -- the fade ends: it writes its recorded looks back
			-- anything writing the looks invisible meanwhile (a stale write-back mid-fade) is undone by the next quiet Step
			line.TextTransparency = 1
			body.ImageTransparency = 1
			announce:Step(frame(3.2), VISIBLE)
			t.expect(line.TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect(body.ImageTransparency).toBeCloseTo(0, 1e-3)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("binds during the screen's show fade without taking faded looks as authored; takes them at the first quiet Step", function()
			local host, gui, screen = fakeScreen()
			local root = Announce.bake(screen) -- the template's own parts, authored and showing
			local line = path(root, "LaneA.Unit.Line") :: TextLabel
			local body = path(root, "LaneA.Unit.Stretch.Plate.Body") :: ImageLabel
			Transitions.Play(gui, "Fade", "In", 60) -- the HUD's first show fade: every part driven to invisible
			t.expect(line.TextTransparency).toBeCloseTo(1, 1e-3)
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			t.expect(announce:Inspect().Ready).toBe(false) -- not while it fades
			splats(feats, 3, 5, 1.1)
			announce:Step(frame(1.5), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil() -- the line waits
			t.expect(#announce:Inspect().Queue).toBe(1)
			Transitions.Cancel(gui) -- the fade ends: the authored looks are written back
			announce:Step(frame(2), VISIBLE)
			t.expect(announce:Inspect().Ready).toBe(true)
			announce:Step(frame(3), VISIBLE) -- holding
			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect(line.TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect(body.ImageTransparency).toBeCloseTo(0, 1e-3)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("lays each shadow out exactly like its words: the line's markup recoloured, the same TextBounds (coloured line)", function()
			-- TextBounds need a laid-out screen: a short-lived, non-archivable probe ScreenGui in StarterGui
			local probe = Instance.new("ScreenGui")
			probe.Name = "FinalAnnounceProbe"
			probe.Archivable = false
			probe.DisplayOrder = -100
			probe.IgnoreGuiInset = true
			probe:SetAttribute("Design", "Final")
			local screen = Instance.new("Frame")
			screen.Name = "Screen"
			screen.Size = UDim2.fromScale(1, 1)
			screen.BackgroundTransparency = 1
			screen.Parent = probe
			local abilities = Instance.new("Frame")
			abilities.Name = "Abilities"
			abilities.Visible = false
			abilities:SetAttribute("Icon_TidalSlam", "rbxassetid://77976707559129")
			abilities.Parent = screen
			probe.Parent = StarterGui
			local store = fakeStore()
			roster(store)
			local announce = Announce.new({ screen = screen, store = store, gui = probe })
			announce:Step(frame(1), VISIBLE)
			-- "PINK TOOK YOUR FLAG!": PINK in pink, YOUR FLAG in lime
			announce:OnEvent("Notify", { Kind = "Banner", Data = { Id = "FlagTaken", TeamId = 2, FlagTeamId = 1 } }, 1)
			announce:Step(frame(1.1), VISIBLE)
			announce:Step(frame(2), VISIBLE) -- holding
			local root = screen:FindFirstChild("Announce") :: Frame
			local line = path(root, "LaneA.Unit.Line") :: TextLabel
			local shadow = path(root, "LaneA.Unit.LineShadow") :: TextLabel
			t.expect(line.RichText).toBe(true)
			t.expect(shadow.RichText).toBe(true)
			t.expect(shadow.Text).toBe(Announce.shadowMarkup(line.Text))
			t.expect(plainOf(shadow.Text)).toBe("PINK TOOK YOUR FLAG!")
			t.expect(string.find(shadow.Text, PINK:ToHex(), 1, true)).toBeNil() -- no colour but the shadow's
			t.expect(shadow.TextScaled).toBe(line.TextScaled)
			t.expect(shadow.Size).toBe(line.Size)
			t.expect(shadow.Position.X.Scale).toBeCloseTo(line.Position.X.Scale, 1e-6)
			t.expect(shadow.Position.Y.Scale - line.Position.Y.Scale).toBeCloseTo(1.9 / 108.9, 1e-5) -- 1.9 px down
			local lineBounds, shadowBounds = line.TextBounds, shadow.TextBounds
			t.expect(lineBounds.X > 0).toBe(true) -- laid out
			t.expect(shadowBounds.X).toBeCloseTo(lineBounds.X, 0.01)
			t.expect(shadowBounds.Y).toBeCloseTo(lineBounds.Y, 0.01)
			-- lane B: the name and its dark edge alike; the drop shadow as wide as the name and " ready!" together
			announce:AbilityReady("X", "TidalSlam", "Rare", 2)
			announce:Step(frame(2.6), VISIBLE)
			local name = path(root, "LaneB.Unit.AbilityName") :: TextLabel
			local edge = path(root, "LaneB.Unit.NameEdge") :: TextLabel
			local rest = path(root, "LaneB.Unit.Rest") :: TextLabel
			local drop = path(root, "LaneB.Unit.Shadow") :: TextLabel
			t.expect(name.TextBounds.X > 0).toBe(true)
			t.expect(edge.RichText).toBe(name.RichText)
			t.expect(edge.TextBounds.X).toBeCloseTo(name.TextBounds.X, 0.01)
			t.expect(edge.TextBounds.Y).toBeCloseTo(name.TextBounds.Y, 0.01)
			t.expect(drop.RichText).toBe(name.RichText)
			t.expect(drop.TextBounds.Y).toBeCloseTo(name.TextBounds.Y, 0.01)
			t.expect(drop.TextBounds.Y).toBeCloseTo(rest.TextBounds.Y, 0.01)
			t.expect(math.abs(drop.TextBounds.X - (name.TextBounds.X + rest.TextBounds.X)) < 1.5).toBe(true)
			t.expect(drop.Position.Y.Scale - name.Position.Y.Scale).toBeCloseTo(1.5 / 89, 1e-5) -- still 1.5 px down
			announce:Destroy()
			probe:Destroy()
		end)

		t.it("GooFx = false: no droplets and no wiggle; under the big map nothing shows or starts", function()
			local host, gui, screen = fakeScreen()
			screen:SetAttribute("GooFx", false)
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			splats(feats, 4, 5, 1.2)
			announce:Step(frame(2), VISIBLE)
			local root = screen:FindFirstChild("Announce") :: Frame
			announce:Step(frame(2.26), VISIBLE)
			t.expect((path(root, "LaneA.Unit") :: Frame).Rotation).toBe(0)
			t.expect((path(root, "LaneA.Unit.Stretch.Plate.Drop1") :: GuiObject).Visible).toBe(false)
			-- the map opens: the lane hides; a new line waits for the HUD
			announce:Step(frame(2.5), { Visible = true, MapOpen = true })
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(false)
			announce:Step(frame(5.5), { Visible = true, MapOpen = true }) -- the first line has gone meanwhile
			splats(feats, 3, 5, 5.6)
			announce:Step(frame(6), { Visible = true, MapOpen = true })
			t.expect(announce:Inspect().Line).toBeNil()
			t.expect(#announce:Inspect().Queue).toBe(1)
			announce:Step(frame(7), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			announce:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("Announce: who and when (N4-N9, D10-D12, the queue)", function()
		t.it("reads the Store's Streak first (a late join's server count), announces each multiple of 5 it passes", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			store.Combatants[3].Streak = 9
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			announce:Step(frame(1), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil() -- first sight: no line for a streak already running
			store.Combatants[3].Streak = 11 -- two splats in one frame: passes 10
			announce:Step(frame(2), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 10 SPLAT STREAK")
			t.expect(announce:Inspect().StreakSource).toBe("Store")
			store.Combatants[3].Streak = 0 -- splatted
			store.Combatants[3].Streak = 0
			announce:Step(frame(6), VISIBLE)
			store.Combatants[3].Streak = 4
			announce:Step(frame(7), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil()
			announce:Destroy()
			host:Destroy()
		end)

		t.it("orders the queue: flags > your streak > others = a new 1st; an equal line cuts at 0.8 s; 3 wait, 5 s each", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			splats(feats, 3, 5, 1.1) -- Eva (2)
			announce:Step(frame(2), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Priority).toBe(2)
			splats(feats, 1, 5, 2.1) -- yours (3): waits for the 0.8 s
			splats(feats, 4, 5, 2.1) -- bot_jeams (2)
			announce:Step(frame(2.3), VISIBLE)
			local inspect = announce:Inspect()
			t.expect((inspect.Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect(inspect.Queue[1]).toBe("LIAMBORN IS ON A 5 SPLAT STREAK")
			t.expect(inspect.Queue[2]).toBe("BOT_JEAMS IS ON A 5 SPLAT STREAK")
			-- a flag event jumps to the front
			announce:OnEvent("Notify", { Kind = "Banner", Data = { Id = "FlagTaken", TeamId = 2, FlagTeamId = 1 } }, 2.4)
			t.expect(announce:Inspect().Queue[1]).toBe("PINK TOOK YOUR FLAG!")
			-- 0.8 s in, the flag cuts Eva's line; it starts once that has dried (0.42 s)
			announce:Step(frame(2.81), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Leaving).toBe(true)
			announce:Step(frame(3.24), VISIBLE)
			local flag = announce:Inspect().Line :: any
			t.expect(flag.Text).toBe("PINK TOOK YOUR FLAG!")
			t.expect(flag.Kind).toBe("Flag")
			t.expect(screen:GetAttribute("SpotPlateFlag")).toBe(true)
			-- a 4th waiting line drops the last
			splats(feats, 2, 5, 3.3) -- Ottolu (2)
			splats(feats, 3, 5, 3.3) -- Eva's 10th (2): the 4th
			announce:Step(frame(3.3), VISIBLE)
			local queue = announce:Inspect().Queue
			t.expect(#queue).toBe(3)
			t.expect(queue[1]).toBe("LIAMBORN IS ON A 5 SPLAT STREAK")
			t.expect(table.find(queue, "EVA_COOKIE24 IS ON A 10 SPLAT STREAK")).toBeNil()
			-- the flag holds 2.4 s and dries; then your streak (waiting 4.8 s); bot_jeams', 5 s old by then, is dropped
			announce:Step(frame(7.11), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("LIAMBORN IS ON A 5 SPLAT STREAK")
			t.expect((announce:Inspect().Line :: any).Priority).toBe(3)
			announce:Step(frame(7.35), VISIBLE)
			t.expect(table.find(announce:Inspect().Queue, "BOT_JEAMS IS ON A 5 SPLAT STREAK")).toBeNil()
			t.expect(announce:Inspect().Queue[1]).toBe("OTTOLU12 IS ON A 5 SPLAT STREAK")
			announce:Destroy()
			host:Destroy()
		end)

		t.it("a line waits behind a kill banner / call-out / countdown without ageing, 12 s at most in all", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			screen:SetAttribute("SpotBanner", true) -- a kill-banner line holds the spot the whole time
			splats(feats, 3, 5, 1.1)
			announce:Step(frame(2), VISIBLE) -- queued at 2 s
			for _, clock in { 4, 6, 8, 10, 12, 13.9 } do
				announce:Step(frame(clock), VISIBLE)
			end
			t.expect(#announce:Inspect().Queue).toBe(1) -- 11.9 s behind it: still waiting (it used to go at 5 s)
			announce:Step(frame(14.1), VISIBLE)
			t.expect(#announce:Inspect().Queue).toBe(0) -- 12.1 s: WaitMax
			t.expect(Announce.WaitMax).toBe(12)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("a splat that takes 1st: '<NAME> TOOK 1ST!' (none in the first 20 s, 6 s apart, none when the 1st only died)", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			store.Combatants[2].Kills = 3
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			announce:Step(frame(1), VISIBLE)
			t.expect(announce:Inspect().Leader).toBe(2)
			store.Combatants[3].Kills = 4 -- 10 s in: quiet
			announce:Step(frame(11), VISIBLE)
			t.expect(announce:Inspect().Leader).toBe(3)
			t.expect(announce:Inspect().Line).toBeNil()
			store.Combatants[2].Kills = 5 -- 25 s in
			announce:Step(frame(25), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("OTTOLU12 TOOK 1ST!")
			store.Combatants[3].Kills = 6 -- 3 s later: too soon
			announce:Step(frame(28), VISIBLE)
			t.expect(announce:Inspect().Leader).toBe(3)
			t.expect(announce:Inspect().Line).toBeNil()
			t.expect(#announce:Inspect().Queue).toBe(0)
			store.Combatants[2].Kills = 6 -- a tie: Eva stays 1st by name
			announce:Step(frame(30), VISIBLE)
			t.expect(announce:Inspect().Leader).toBe(3)
			store.Combatants[3].Deaths = 1 -- Eva is splatted: Ottolu is 1st without a splat of his own
			announce:Step(frame(36), VISIBLE)
			t.expect(announce:Inspect().Leader).toBe(2)
			t.expect(announce:Inspect().Line).toBeNil()
			t.expect(#announce:Inspect().Queue).toBe(0)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("shares the spot (D23): waits for a call-out / kill banner / countdown, a flag line excepted; is cut by them", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			screen:SetAttribute("SpotBanner", true)
			splats(feats, 3, 5, 1.1)
			announce:Step(frame(2), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil() -- a kill-banner line holds the spot
			announce:OnEvent("Notify", { Kind = "Banner", Data = { Id = "FlagCaptured", TeamId = 1, FlagTeamId = 2 } }, 2)
			announce:Step(frame(2.1), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("LIME CAPTURED THE FLAG!") -- flags show over it
			screen:SetAttribute("SpotBanner", false)
			announce:Step(frame(2.1 + 2.4 + 0.43), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			-- a call-out cuts it; one cut that early shows again after
			screen:SetAttribute("SpotCallout", true)
			announce:Step(frame(5.2), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Leaving).toBe(true)
			announce:Step(frame(5.7), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil()
			t.expect(announce:Inspect().Queue[1]).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			screen:SetAttribute("SpotCallout", false)
			-- the countdown: lines wait; a flag line shows
			screen:SetAttribute("SpotCountdown", true)
			announce:Step(frame(6), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil()
			announce:OnEvent("Notify", { Kind = "Banner", Data = { Id = "FlagDropped", TeamId = 2, FlagTeamId = 1 } }, 6)
			announce:Step(frame(6.1), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("PINK DROPPED THE FLAG!")
			announce:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("Announce: the ability banner (lane B, N8)", function()
		t.it("'<Ability> ready!': the icon ringed in its rarity's ink, the name in its gradient, the key cap; 1.7 s", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			announce:Step(frame(1), VISIBLE)
			announce:AbilityReady("X", "TidalSlam", "Rare", 1.5)
			announce:Step(frame(1.5), VISIBLE)
			local banner = announce:Inspect().Banner :: any
			t.expect(banner.Text).toBe("Tidal Slam ready!")
			t.expect(banner.Tier).toBe("Rare")
			t.expect(banner.KeyText ~= "").toBe(true)
			local root = screen:FindFirstChild("Announce") :: Frame
			local look = Goo.rarity("Rare")
			t.expect((path(root, "LaneB.Unit.Icon.Ring") :: Frame).BackgroundColor3:ToHex()).toBe(look.Ink:ToHex())
			local gradient = (path(root, "LaneB.Unit.AbilityName") :: Instance):FindFirstChildOfClass("UIGradient") :: UIGradient
			t.expect(gradient.Color.Keypoints[2].Value:ToHex()).toBe(look.Gradient.Keypoints[2].Value:ToHex())
			t.expect((path(root, "LaneB.Unit.Icon.Image") :: ImageLabel).Image).toBe("rbxassetid://77976707559129")
			t.expect((path(root, "LaneB.Unit.AbilityName") :: TextLabel).Text).toBe("Tidal Slam")
			t.expect((path(root, "LaneB.Unit.Rest") :: TextLabel).Text).toBe(" ready!")
			t.expect((path(root, "LaneB.Unit.Key") :: Frame).Visible).toBe(true)
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(true)
			local plate = path(root, "LaneB.Unit.Plate") :: Frame
			t.expect(plate.Size.X.Scale).toBeCloseTo(banner.Stretch, 1e-4)
			-- the icon pops (x0.85 -> 1.05 -> 1), the plate lands like lane A
			local iconScale = (path(root, "LaneB.Unit.Icon") :: Instance):FindFirstChild("PopScale") :: UIScale
			announce:Step(frame(1.5 + 0.04 + 0.121), VISIBLE)
			t.expect(iconScale.Scale).toBeCloseTo(1.05, 2e-2)
			announce:Step(frame(2.2), VISIBLE)
			t.expect(iconScale.Scale).toBeCloseTo(1, 1e-4)
			-- 1.7 s, then it dries; the lane is free 0.35 s later
			announce:Step(frame(1.5 + 1.7 + 0.36), VISIBLE)
			t.expect(announce:Inspect().Banner).toBeNil()
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(false)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("a newer banner cuts the one showing; on touch there is no key cap; nothing while the HUD is away", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			announce:Step(frame(1, "Touch"), VISIBLE)
			announce:AbilityReady("X", "TidalSlam", "Rare", 1)
			announce:Step(frame(1.2, "Touch"), VISIBLE)
			t.expect((announce:Inspect().Banner :: any).KeyText).toBe("")
			local root = screen:FindFirstChild("Announce") :: Frame
			t.expect((path(root, "LaneB.Unit.Key") :: Frame).Visible).toBe(false)
			announce:AbilityReady("G", "InkGrenade", nil, 1.5)
			announce:Step(frame(1.5, "Touch"), VISIBLE)
			t.expect((announce:Inspect().Banner :: any).Text).toBe("Tidal Slam ready!")
			t.expect((announce:Inspect().Banner :: any).Leaving).toBe(true)
			t.expect(announce:Inspect().BannerQueue[1]).toBe("Ink Grenade ready!")
			announce:Step(frame(1.5 + 0.36, "Touch"), VISIBLE)
			local grenade = announce:Inspect().Banner :: any
			t.expect(grenade.Text).toBe("Ink Grenade ready!")
			t.expect(grenade.Tier).toBe("Common") -- ItemRarity's tier when none is given
			-- the map open: no banner
			announce:Step(frame(5, "Touch"), { Visible = true, MapOpen = true })
			announce:AbilityReady("X", "TidalSlam", "Rare", 5)
			announce:Step(frame(5.1, "Touch"), VISIBLE)
			t.expect(announce:Inspect().Banner).toBeNil()
			-- unknown slots and the SOON slot never show
			announce:AbilityReady("Z", "RainCloud", "Uncommon", 6)
			announce:Step(frame(6.1, "Touch"), VISIBLE)
			t.expect(announce:Inspect().Banner).toBeNil()
			announce:Destroy()
			host:Destroy()
		end)
	end)

	-- HudCallouts on a Design = "Final" copy of the live HUD (or the lead's draft)
	local template, why = hudTemplate()
	local it: (string, () -> ()) -> () = if template ~= nil
		then t.it
		else function(name: string, _body: () -> ())
			t.skip(name .. " [skipped: " .. why .. "]", function() end)
		end

	local function copy(host: Instance, final: boolean): (ScreenGui, Instance)
		local gui = ScreenCloner.CloneScreen(template :: ScreenGui, host)
		gui:SetAttribute("Design", if final then "Final" else "Trythis")
		return gui, gui:FindFirstChild("Screen") :: Instance
	end

	t.describe("HudCallouts on a Final template", function()
		it("shows no special pill; notifications become call-outs; no team call-out; no streak banner line", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local _, root = copy(host, true)
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			t.expect(callouts:Inspect().Final).toBe(true)
			t.expect(callouts:HasPrompt()).toBe(true)
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
			callouts:Step({ Now = 2, Dt = 1 / 60 }, state({ SpecialReady = true }))
			callouts:Step({ Now = 2.5, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Prompt).toBeNil()
			t.expect(#callouts:Inspect().PromptQueue).toBe(0)
			local prompt = root:FindFirstChild("SpecialPrompt")
			t.expect(prompt == nil or not (prompt :: GuiObject).Visible).toBe(true)
			-- GO!: the call-out, Rest alone
			callouts:Notify("GO!", 3, 2.6)
			callouts:Step({ Now = 3.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Callout).toBe("GO!")
			t.expect(root:GetAttribute("SpotCallout")).toBe(true)
			-- the special's own prompt (priority 2) is lane B's
			callouts:Notify("Special Ability! Press X", 3.2, 3.2, 2)
			t.expect(#callouts:Inspect().PromptQueue).toBe(0)
			-- a team call-out shows nothing (the plate shows flag lines)
			callouts:Step({ Now = 7, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Callout).toBeNil()
			callouts:TeamCallout("Pink", PINK, "Took Your Flag!", 7)
			callouts:Step({ Now = 7.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Callout).toBeNil()
			-- the viewer's streak line is the plate's (D10); a chain line still shows
			callouts:Banner("Splat Streak x5", "Streak", 8)
			t.expect(#callouts:Inspect().BannerQueue).toBe(0)
			callouts:Banner("Double Splat", "Chain", 8)
			callouts:Step({ Now = 8.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Banner).toBe("Double Splat")
			t.expect(root:GetAttribute("SpotBanner")).toBe(true)
			callouts:Destroy()
			host:Destroy()
		end)

		it("shares the spot with the plate: banner lines wait / give way, a call-out waits for a flag plate, the ring waits", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local _, root = copy(host, true)
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
			-- a plate is up: a banner line waits (and doesn't go stale meanwhile)
			root:SetAttribute("SpotPlate", true)
			callouts:Banner("Revenge", "Revenge", 1)
			callouts:Step({ Now = 1.2, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Banner).toBeNil()
			callouts:Step({ Now = 5.5, Dt = 1 / 60 }, state())
			root:SetAttribute("SpotPlate", false)
			callouts:Step({ Now = 5.6, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Banner).toBe("Revenge")
			-- a flag plate comes in: the line that just popped in gives way and shows again after
			root:SetAttribute("SpotPlate", true)
			root:SetAttribute("SpotPlateFlag", true)
			callouts:Step({ Now = 5.7, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().BannerQueue[1]).toBe("Revenge")
			-- a call-out waits for the flag plate, then starts
			callouts:Notify("OVERTIME!", 6, 2.6)
			t.expect(callouts:Inspect().CalloutPending).toBe("OVERTIME!")
			t.expect(root:GetAttribute("SpotCallout")).toBe(true)
			callouts:Step({ Now = 6.5, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Callout).toBeNil()
			root:SetAttribute("SpotPlate", false)
			root:SetAttribute("SpotPlateFlag", false)
			callouts:Step({ Now = 8, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().CalloutPending).toBeNil()
			callouts:Step({ Now = 8.1, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Callout).toBe("OVERTIME!")
			callouts:Step({ Now = 12, Dt = 1 / 60 }, state())
			-- the countdown: SpotCountdown while it counts; the ring waits while a plate is up and lands again after
			callouts:Step({ Now = 20, Dt = 1 / 60 }, state({ Remaining = 9.5 }))
			t.expect(root:GetAttribute("SpotCountdown")).toBe(true)
			t.expect(callouts:Inspect().Countdown).toBe("10")
			root:SetAttribute("SpotPlate", true)
			callouts:Step({ Now = 20.5, Dt = 1 / 60 }, state({ Remaining = 9 }))
			t.expect(callouts:Inspect().Countdown).toBeNil()
			t.expect(callouts:Inspect().CountdownHeld).toBe(true)
			root:SetAttribute("SpotPlate", false)
			callouts:Step({ Now = 21, Dt = 1 / 60 }, state({ Remaining = 8.5 }))
			t.expect(callouts:Inspect().Countdown).toBe("9")
			t.expect(callouts:Inspect().CountdownHeld).toBe(false)
			callouts:Destroy()
			t.expect(root:GetAttribute("SpotCountdown")).toBeNil()
			host:Destroy()
		end)

		it("with Announce on the same screen: a call-out cuts the plate's line, the plate keeps banner lines off", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local gui, root = copy(host, true)
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = root, store = store, gui = gui, feats = feats })
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local function tick(now: number)
				announce:Step(frame(now), VISIBLE) -- MatchHud steps GameplayHUDNew (Final) before the call-outs
				callouts:Step({ Now = now, Dt = 1 / 60 }, state())
			end
			tick(1)
			splats(feats, 3, 5, 1.1)
			callouts:Banner("Double Splat", "Chain", 1.1)
			tick(2)
			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect(callouts:Inspect().Banner).toBeNil() -- the plate came first this frame
			callouts:Notify("1 MINUTE LEFT!", 2.2, 2.6)
			tick(2.25)
			t.expect(callouts:Inspect().Callout).toBe("1 MINUTE LEFT!")
			t.expect((announce:Inspect().Line :: any).Leaving).toBe(true)
			callouts:Destroy()
			announce:Destroy()
			host:Destroy()
		end)
	end)

	-- the Final template once Announce is baked into it: the lead's draft before the swap, the live one after
	local templates = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local draftsFolder = if templates ~= nil then templates:FindFirstChild("Drafts") else nil
	local draft: Instance? = if draftsFolder ~= nil then draftsFolder:FindFirstChild("GameplayHUDScreen_Final") else nil
	if draft == nil and templates ~= nil then
		local live = templates:FindFirstChild("GameplayHUDScreen")
		draft = if live ~= nil and live:GetAttribute("Design") == "Final" then live else nil
	end
	local baked = draft ~= nil and draft:IsA("ScreenGui") and path(draft, "Screen.Announce") ~= nil
	local itDraft: (string, () -> ()) -> () = if baked
		then t.it
		else function(name: string, _body: () -> ())
			t.skip(name .. " [skipped: no Final template (Drafts.GameplayHUDScreen_Final or a live Design = Final) with a baked Screen.Announce]", function() end)
		end

	t.describe("Announce on the Final template", function()
		itDraft("binds the baked Screen.Announce of the Final template and draws on it", function()
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(draft :: ScreenGui, host)
			t.expect(gui:GetAttribute("Design")).toBe("Final")
			local screen = gui:FindFirstChild("Screen") :: Instance
			local root = screen:FindFirstChild("Announce") :: Frame
			t.expect(root:GetAttribute("BakedBy")).toBe(Announce.BakedBy)
			local loose = {}
			for _, part in (path(draft :: Instance, "Screen.Announce") :: Instance):GetDescendants() do
				if part:IsA("GuiObject") and (part.AnchorPoint.X ~= 0.5 or part.AnchorPoint.Y ~= 0.5) then
					table.insert(loose, part.Name)
				end
				if part:GetAttribute("AnnounceRuntime") ~= nil or not part.Archivable then
					table.insert(loose, part.Name .. " (runtime)")
				end
			end
			t.expect(table.concat(loose, ", ")).toBe("")
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			t.expect(announce:Inspect().Built).toBe(false)
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(false)
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(false)
			announce:Step(frame(1), VISIBLE)
			splats(feats, 3, 5, 1.1)
			announce:AbilityReady("X", "TidalSlam", "Rare", 2)
			announce:Step(frame(2), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect((announce:Inspect().Banner :: any).Text).toBe("Tidal Slam ready!")
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(true)
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(true)
			t.expect(screen:GetAttribute("SpotPlate")).toBe(true)
			announce:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("Announce with HudCallouts on a Final template", function()
		it("a 5-splat streak reached inside a run of kill banners shows right after the last banner ends (lead's repro)", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local gui, root = copy(host, true)
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = root, store = store, gui = gui, feats = feats })
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			-- your splats: two lone ones, then seven 1 s apart: Double / Triple / Quad / Multi Splat ..., each taking over
			-- the banner showing, so it holds the spot from 14 s to about 21-22 s; the streak reaches 5 at 15 s
			local kills = { 1, 7, 13, 14, 15, 16, 17, 18, 19 }
			local streak = "LIAMBORN IS ON A 5 SPLAT STREAK"
			local nextKill, victim = 1, 100
			local queuedAt: number?, shownAt: number?, bannerGoneAt: number? = nil, nil, nil
			local clock = 0
			while clock < 30 do
				clock += 1 / 30
				while nextKill <= #kills and kills[nextKill] <= clock do
					victim += 1
					for _, line in feats:OnElimination({ VictimId = victim, KillerId = 1 }, 1, clock) do
						callouts:Banner(line.Text, line.Kind, clock) -- (HudCallouts drops "Splat Streak xN" on Final)
					end
					nextKill += 1
				end
				announce:Step(frame(clock), VISIBLE) -- MatchHud steps GameplayHUDNew (Final) before the call-outs
				callouts:Step({ Now = clock, Dt = 1 / 30 }, state())
				local inspect = announce:Inspect()
				local showing = inspect.Line ~= nil and (inspect.Line :: any).Text == streak
				if queuedAt == nil and (showing or table.find(inspect.Queue, streak) ~= nil) then
					queuedAt = clock
				end
				if shownAt == nil and showing then
					shownAt = clock
				end
				if bannerGoneAt == nil and clock > 20 and root:GetAttribute("SpotBanner") == false then
					bannerGoneAt = clock
				end
			end
			t.expect(queuedAt ~= nil and math.abs((queuedAt :: number) - 15) < 0.1).toBe(true)
			t.expect(shownAt ~= nil).toBe(true)
			t.expect(bannerGoneAt ~= nil).toBe(true)
			-- it waited longer than the old 5 s life behind the banners, and showed the moment they let go of the spot
			t.expect((shownAt :: number) - (queuedAt :: number) > Announce.QueueLife).toBe(true)
			t.expect((shownAt :: number) >= (bannerGoneAt :: number)).toBe(true)
			t.expect((shownAt :: number) - (bannerGoneAt :: number) < 0.1).toBe(true)
			callouts:Destroy()
			announce:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("HudCallouts without Design = Final", function()
		it("keeps the pill, the team call-out and the streak banner", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local _, root = copy(host, false)
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			t.expect(callouts:Inspect().Final).toBeNil()
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
			callouts:Step({ Now = 2, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Prompt).toBe(HudCallouts.specialText("X"))
			callouts:TeamCallout("Pink", PINK, "Took Your Flag!", 3)
			callouts:Step({ Now = 3.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Callout).toBe("Pink Took Your Flag!")
			callouts:Banner("Splat Streak x5", "Streak", 4)
			t.expect(#callouts:Inspect().BannerQueue).toBe(1)
			t.expect(root:GetAttribute("SpotCallout")).toBeNil()
			callouts:Destroy()
			host:Destroy()
		end)
	end)
end
