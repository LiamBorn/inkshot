--!strict
-- Hud/FinalAnnounce (2026-10-21, FinalGameplayHUD build, announce piece; reference/final_gameplay_hud/build/announce/
-- CHANGES.md, PLAN.md §7): GameplayHUDNew.Final.Announce on a FAKE Screen tree (a bare ScreenGui > Screen, no template:
-- the module builds Screen.Announce itself) with a fake Store and MatchHud's KillFeats: the lines' words and colours
-- (D9 / D30) and (2026-10-22) the contrast rule on the lime, the fit on the kill banner's slash, the banner's motion
-- (the splat landing, the words' stamp, the dry-away), the stack (two rows: the newer on top, the older x0.72 / 85 % in
-- the second row; a third pushes the oldest out; the ease back; flags > yours > others; lines 0.5 s apart), streaks for
-- every player (the Store's Streak field or KillFeats), "took 1st" (6 s apart, not in the first 20 s), the CTF flag
-- lines, the kill banner's lines (HudCallouts' inbox, a chain taking over), the ability banner (lane B: rarity ring +
-- gradient, key cap, a newer one cuts in), GooFx = false, the shared spot's attributes. Then HudCallouts on a detached
-- copy of the live GameplayHUDScreen marked Design = "Final": no special pill, notifications in the call-out, no team
-- call-out, no streak banner, its banner lines handed to the stack (or shown by itself without one), the ring / call-out
-- sharing the spot; and the same copy without "Final" behaving as before. A fake clock steps every frame and only
-- properties are read back, so nothing here needs Studio drawing (but the TextBounds probe).
-- (2026-10-29, old HUD cleanup stage 7: build/cleanup/strip/stage7/NOTES.md) HudCallouts lost its own kill banner, the
-- notification pill and the team call-out: without a stack its banner lines show nowhere, and the copy without "Final"
-- draws the countdown and the call-out but no pill, notification or kill-banner line.
-- (2026-10-29, the user: "Scale the announcement/notification bar with the text inside to make it look not so cramped",
-- "remove the little dots around the announcement/notification bar": build/announce/roomy/CHANGES.md) rows 130 px tall
-- with 34 px of band beside the words, the clean slash, no droplets unless Screen.Announce's Dots is true.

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
local InkSplat = require(Client.UI.InkSplat)

local LIME = Color3.fromHex("#a6f01a")
local PINK = Color3.fromHex("#e02cd8")
local GOLD_HEX = Goo.Gold:ToHex()
local PLATE = Color3.fromRGB(158, 232, 32) -- the kill banner's slash green (HudCallouts' BANNER_INK)
-- the stack's row (design px): ROW_H tall, the slash as drawn ROW_W wide; a line lands in LAND_END s (the kill banner's)
local ROW_H, ROW_W = 130, 1182 * 130 / 398 -- (2026-10-29: 100 before)
local LAND_END = InkSplat.landEnd({ From = 0.2, Peak = 1.12, Hit = 0.09, Settle = 0.14, Turn = 18 })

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

-- The parked FinalV3, else the live HUD (Layout GameplayHUDNew), for HudCallouts' cases. (2026-11-13, audit dead
-- specs) no Drafts.GameplayHUDScreen_Final any more: that import went live on 10-21 and nothing parks a screen under it.
local function hudTemplate(): (ScreenGui?, string)
	-- (2026-11-09) these cases test the slash rows' hand-over: the parked FinalV3 since the GameplayShowcase swap (the band: Hud/GameplayShowcase)
	local showcaseParked = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local parkedV3 = if showcaseParked ~= nil then path(showcaseParked, "Drafts.GameplayHUDScreen_FinalV3") else nil
	if parkedV3 ~= nil and parkedV3:IsA("ScreenGui") then
		return parkedV3, "Drafts.GameplayHUDScreen_FinalV3"
	end
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil, "no UI templates folder"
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

-- The stack's row showing `text` (Inspect().Rows), if any.
local function rowNamed(inspect: any, text: string): any
	for _, row in inspect.Rows do
		if row.Text == text then
			return row
		end
	end
	return nil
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

		t.it("fits a line on the kill banner's slash: 30.5 px words; a longer line stretches its middle; past 1200 px they shrink", function()
			local size, width, stretch = Announce.fitLine("Double Splat")
			t.expect(size).toBeCloseTo(30.5 * 1.155, 1e-3)
			t.expect(width > 0).toBe(true)
			t.expect(stretch).toBe(1) -- the kill banner's own words fit the slash as drawn
			-- the slash keeps its ends beside the band's straight run (art x 150 .. 1030), 34 px clear at each end (10 before
			-- 2026-10-29)
			local beside = ROW_W - 880 * ROW_H / 398 + 68
			local streakSize, streakWidth, streakStretch = Announce.fitLine("LIAMBORN IS ON A 5 SPLAT STREAK")
			t.expect(streakSize).toBeCloseTo(30.5 * 1.155, 1e-3)
			t.expect(streakStretch).toBeCloseTo((streakWidth + beside) / ROW_W, 1e-3)
			t.expect(streakStretch > 1).toBe(true)
			local hugeSize, _, hugeStretch = Announce.fitLine(string.rep("W", 40) .. " IS ON A 100 SPLAT STREAK")
			t.expect(hugeSize < 30.5 * 1.155).toBe(true)
			t.expect(hugeSize >= 24.4 * 1.155 - 1e-6).toBe(true)
			t.expect(ROW_W * hugeStretch <= 1200 + 0.5 or math.abs(hugeSize - 24.4 * 1.155) < 1e-6).toBe(true)
		end)

		t.it("keeps coloured words readable on the lime (the contrast rule): a lime name darker, the gold amber, pink as it is", function()
			-- the D30 colours as they come: a lime name blends into the plate, pink stands apart, the gold is close
			t.expect(Announce.contrast(LIME, PLATE) < 0.2).toBe(true)
			t.expect(Announce.contrast(PINK, PLATE) >= 0.2).toBe(true)
			t.expect(Announce.contrast(Goo.Gold, PLATE) < 0.2).toBe(true)
			t.expect(Announce.contrast(Color3.new(1, 1, 1), PLATE) >= 0.2).toBe(true) -- (white: the kill banner's own words)
			-- a lime name: a darker shade of its ink (the same hue), standing apart
			local lime = Announce.readableInk(LIME, PLATE)
			t.expect(Announce.contrast(lime, PLATE) >= 0.2).toBe(true)
			local limeHue, _, limeValue = LIME:ToHSV()
			local darkHue, _, darkValue = lime:ToHSV()
			t.expect(math.abs(limeHue - darkHue) < 0.03).toBe(true)
			t.expect(darkValue < limeValue - 0.15).toBe(true)
			-- Goo's lime / pink by side alike; pink is kept as it is
			local gooLime, gooPink = Color3.fromRGB(162, 240, 12), Color3.fromRGB(253, 58, 228)
			t.expect(Announce.contrast(Announce.readableInk(gooLime, PLATE), PLATE) >= 0.2).toBe(true)
			t.expect(Announce.readableInk(gooPink, PLATE):ToHex()).toBe(gooPink:ToHex())
			t.expect(Announce.readableInk(PINK, PLATE):ToHex()).toBe(PINK:ToHex())
			-- the gold of the numbers turns toward amber, about as bright
			local gold = Announce.readableInk(Goo.Gold, PLATE, true)
			t.expect(Announce.contrast(gold, PLATE) >= 0.2).toBe(true)
			local goldHue = Goo.Gold:ToHSV()
			local amberHue, _, amberValue = gold:ToHSV()
			t.expect(amberHue < goldHue - 0.02).toBe(true)
			t.expect(amberValue > 0.85).toBe(true)
			-- a whole line: its spans recoloured, its words the same
			local plain, rich = Announce.streakLine("LiamBorn", LIME, 5)
			local onPlate = Announce.onPlate(rich, PLATE)
			t.expect(plainOf(onPlate)).toBe(plain)
			t.expect(string.find(onPlate, LIME:ToHex(), 1, true)).toBeNil()
			t.expect(string.find(onPlate, lime:ToHex(), 1, true) ~= nil).toBe(true)
			t.expect(string.find(onPlate, gold:ToHex(), 1, true) ~= nil).toBe(true)
			t.expect(string.find(onPlate, GOLD_HEX, 1, true)).toBeNil()
			local _, flag = Announce.flagLine("FlagTaken", "Pink", PINK, LIME, true)
			local flagOnPlate = Announce.onPlate(flag :: string, PLATE)
			t.expect(string.find(flagOnPlate, PINK:ToHex(), 1, true) ~= nil).toBe(true) -- PINK as it is
			t.expect(string.find(flagOnPlate, lime:ToHex(), 1, true) ~= nil).toBe(true) -- YOUR FLAG darker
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

	t.describe("Announce: the tree and the kill banner's look", function()
		t.it("builds Screen.Announce with both lanes (the CONTRACT names) when the template has none; the stack's rows", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			local root = screen:FindFirstChild("Announce") :: Frame
			t.expect(root ~= nil).toBe(true)
			t.expect(root.Archivable).toBe(false)
			t.expect(announce:Inspect().Built).toBe(true)
			for _, name in {
				"LaneA.Unit.PlateScale",
				"LaneA.Unit.Stretch.Plate.Body",
				"LaneA.Unit.Stretch.Plate.Body.Left",
				"LaneA.Unit.Stretch.Plate.Body.Middle",
				"LaneA.Unit.Stretch.Plate.Body.Right",
				"LaneA.Unit.Stretch.Plate.Drop1",
				"LaneA.Unit.Stretch.Plate.Drop5",
				"LaneA.Unit.Line",
				"LaneA.Unit.Line.SlamScale",
				"LaneA.Unit.LineShadow",
				"LaneA.Unit.LineShadow.SlamScale",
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
			-- the main row's spot: a row as drawn (the slash at ROW_H = 130 px since 2026-10-29: 386.08 x 130) centred on x 966.5 with its top
			-- at y 253.25 (today's lane A spot, under the top 10); lane B's plate x0.8 with its middle on (960, 452)
			local laneA = path(root, "LaneA") :: Frame
			t.expect(laneA.Size.X.Scale).toBeCloseTo(ROW_W / 1920, 1e-5)
			t.expect(laneA.Size.Y.Scale).toBeCloseTo(ROW_H / 1080, 1e-5)
			t.expect(laneA.Position.X.Scale).toBeCloseTo(966.5 / 1920, 1e-5)
			t.expect(laneA.Position.Y.Scale).toBeCloseTo((253.25 + ROW_H / 2) / 1080, 1e-5)
			local aspect = laneA:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint
			t.expect(aspect.AspectRatio).toBeCloseTo(ROW_W / ROW_H, 1e-4)
			-- the kill banner's slash in three: crops of its stored picture (1022 x 344), the ends at x 285 / 735
			local crops = { Left = { 0, 285 }, Middle = { 285, 450 }, Right = { 735, 287 } }
			for name, crop in crops do
				local slice = path(root, "LaneA.Unit.Stretch.Plate.Body." .. name) :: ImageLabel
				t.expect(slice.Image).toBe(Announce.SlashArt.Clean) -- (2026-10-29) the copy without its baked droplets
				t.expect(name .. " " .. slice.ImageRectOffset.X .. " " .. slice.ImageRectSize.X .. " " .. slice.ImageRectSize.Y)
					.toBe(name .. " " .. crop[1] .. " " .. crop[2] .. " 344")
			end
			-- the words: white FredokaOne, a 2.5 px dark outline; the drop dark; the banner's strokes stay 2 px
			for _, name in { "LaneA.Unit.Line", "LaneA.Unit.LineShadow" } do
				local outline = (path(root, name) :: Instance):FindFirstChildOfClass("UIStroke") :: UIStroke
				t.expect(outline.Thickness).toBe(2.5)
				t.expect(outline:GetAttribute("BaseThickness")).toBe(2.5)
			end
			t.expect((path(root, "LaneA.Unit.Line") :: TextLabel).TextColor3:ToHex()).toBe("ffffff")
			t.expect((path(root, "LaneA.Unit.LineShadow") :: TextLabel).TextColor3:ToHex()).toBe("0a0712")
			for _, name in { "LaneB.Unit.Shadow", "LaneB.Unit.NameEdge", "LaneB.Unit.Rest" } do
				local outline = (path(root, name) :: Instance):FindFirstChildOfClass("UIStroke") :: UIStroke
				t.expect(outline:GetAttribute("BaseThickness")).toBe(2)
			end
			local laneB = path(root, "LaneB") :: Frame
			t.expect(laneB.Position.X.Scale).toBeCloseTo(0.5, 1e-5)
			t.expect(laneB.Position.Y.Scale).toBeCloseTo((452 + (0.5 - 49 / 89) * 89 * 0.8) / 1080, 1e-5)
			t.expect(laneB.Size.X.Scale).toBeCloseTo(354 * 0.8 / 1920, 1e-5)
			-- the stack's other rows: runtime copies of Unit, hidden
			for _, name in { "Unit2", "Unit3", "Unit4" } do
				local copyUnit = path(root, "LaneA." .. name) :: Frame
				t.expect(copyUnit ~= nil and copyUnit.Visible == false and copyUnit:GetAttribute("AnnounceRuntime") == true).toBe(true)
				t.expect(path(copyUnit, "Stretch.Plate.Body.Middle") ~= nil and path(copyUnit, "Line.SlamScale") ~= nil).toBe(true)
			end
			-- every part anchored at 0.5, 0.5 (CONTRACT.md; Hud/FinalHud checks the template)
			local loose = {}
			for _, part in root:GetDescendants() do
				if part:IsA("GuiObject") and (part.AnchorPoint.X ~= 0.5 or part.AnchorPoint.Y ~= 0.5) then
					table.insert(loose, part.Name)
				end
			end
			t.expect(table.concat(loose, ", ")).toBe("")
			-- the stack is bound: HudCallouts hands its kill-banner lines over
			t.expect(screen:GetAttribute("AnnounceStack")).toBe(true)
			-- hidden at rest
			announce:Step(frame(1), VISIBLE)
			t.expect(laneA.Visible).toBe(false)
			t.expect(laneB.Visible).toBe(false)
			t.expect(screen:GetAttribute("SpotPlate")).toBe(false)
			announce:Destroy()
			t.expect(screen:FindFirstChild("Announce")).toBeNil()
			t.expect(screen:GetAttribute("SpotPlate")).toBeNil()
			t.expect(screen:GetAttribute("AnnounceStack")).toBeNil()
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
			-- (2026-10-22) the ability banner is off: its switch on the root, false; its sample parts kept, hidden
			t.expect(root:GetAttribute("AbilityBanner")).toBe(false)
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(false)
			t.expect(plainOf((path(root, "LaneA.Unit.LineShadow") :: TextLabel).Text)).toBe("LIAMBORN IS ON A 5 SPLAT STREAK")
			t.expect((path(root, "LaneA.Unit.LineShadow") :: TextLabel).RichText).toBe(true)
			t.expect((path(root, "LaneB.Unit.AbilityName") :: TextLabel).Text).toBe("Tidal Slam")
			t.expect((path(root, "LaneB.Unit.Key.Label") :: TextLabel).Text).toBe("X")
			t.expect((path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel).Image).toBe(Announce.SlashArt.Clean)
			t.expect(root:GetAttribute("Dots")).toBe(false) -- (2026-10-29) no dots; true brings them back
			t.expect((path(root, "LaneA.Unit") :: Frame).Visible).toBe(true)
			-- the sample's lime name is drawn darker on the lime (the contrast rule)
			t.expect(string.find((path(root, "LaneA.Unit.Line") :: TextLabel).Text, "a2f00c", 1, true)).toBeNil()
			t.expect((path(root, "LaneB.Unit.Plate.Drop5") :: ImageLabel).Image).toBe(Announce.Art.Drops[5].Image)
			-- the binder takes the baked parts (no second tree), copies the row for the stack, hides them until a line comes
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
			t.expect(path(root, "LaneA.Unit2") ~= nil).toBe(true)
			announce:Destroy()
			task.wait()
			t.expect(screen:FindFirstChild("Announce")).toBe(root) -- a template's parts stay
			t.expect(path(root, "LaneA.Unit2")).toBeNil() -- its runtime copies go
			local left = 0
			for _, part in root:GetDescendants() do
				if part:GetAttribute("AnnounceRuntime") ~= nil then
					left += 1
				end
			end
			t.expect(left).toBe(0)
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
			t.expect(newA.Size.X.Scale).toBeCloseTo(ROW_W / 1920, 1e-5)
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

		t.it("a line lands like the kill banner: a splat turning in (x0.2 -> 1.12 -> 1), its words stamp, it holds, it dries", function()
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
			local slam = line:FindFirstChild("SlamScale") :: UIScale
			local middle = path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(true)
			t.expect(unit.Visible).toBe(true)
			t.expect(string.find(line.Text, PINK:ToHex(), 1, true) ~= nil).toBe(true)
			-- the row stretched to the words: the slash's middle wider, its ends as drawn
			local _, _, stretch = Announce.fitLine("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect(stretch > 1).toBe(true)
			t.expect(unit.Size.X.Scale).toBeCloseTo(stretch, 1e-4)
			local left = path(root, "LaneA.Unit.Stretch.Plate.Body.Left") :: ImageLabel
			t.expect(left.Size.X.Scale * stretch).toBeCloseTo(285 / 1022, 1e-4)
			t.expect(middle.Size.X.Scale > 450 / 1022 / stretch).toBe(true)
			-- its first frame: x0.2, turned -18 deg (a long row less: its ends swing no further), see-through, no words yet
			t.expect(scale.Scale).toBeCloseTo(0.2, 1e-3)
			t.expect(unit.Rotation).toBeCloseTo(-18 / stretch, 1e-3)
			t.expect(middle.ImageTransparency).toBeCloseTo(1, 1e-3)
			t.expect(slam.Scale).toBeCloseTo(0.001, 1e-4)
			-- the peak: x1.12 at 0.09 x 4 s
			announce:Step(frame(3 + 0.36), VISIBLE)
			t.expect(scale.Scale).toBeCloseTo(1.12, 1e-3)
			t.expect(middle.ImageTransparency).toBeCloseTo(0, 1e-3)
			-- the words stamp from x1.6, 0.24 s in
			announce:Step(frame(3 + 0.24 + 0.16), VISIBLE)
			t.expect(slam.Scale).toBeCloseTo(InkSplat.land(0.16, InkSplat.Presets.Stamp, 1, 1.6).Scale, 1e-3)
			-- at rest from 0.92 s: x1, upright, the words in; (2026-10-29) no droplets fly: the Dots switch is off
			announce:Step(frame(3.5), VISIBLE)
			for index = 1, 5 do
				t.expect((path(root, "LaneA.Unit.Stretch.Plate.Drop" .. index) :: GuiObject).Visible).toBe(false)
			end
			announce:Step(frame(3 + LAND_END + 0.01), VISIBLE)
			t.expect(scale.Scale).toBeCloseTo(1, 1e-4)
			t.expect(unit.Rotation).toBeCloseTo(0, 1e-3)
			t.expect(slam.Scale).toBeCloseTo(1, 1e-3)
			t.expect(line.TextTransparency).toBeCloseTo(0, 1e-3)
			-- it holds 2.2 s once landed, then dries: smaller while it fades, words and slash together
			local exitAt = 3 + LAND_END + Announce.Hold
			announce:Step(frame(exitAt - 0.01), VISIBLE)
			t.expect(scale.Scale).toBeCloseTo(1, 1e-4)
			announce:Step(frame(exitAt + 0.32), VISIBLE)
			local dry = InkSplat.dry(0.32)
			t.expect(scale.Scale).toBeCloseTo(dry.Scale, 1e-3)
			t.expect(line.TextTransparency).toBeCloseTo(1 - dry.Alpha, 1e-3)
			t.expect(middle.ImageTransparency).toBeCloseTo(1 - dry.Alpha, 1e-3)
			t.expect(screen:GetAttribute("SpotPlate")).toBe(true) -- the spot is the stack's until it has dried
			announce:Step(frame(exitAt + InkSplat.dryEnd() + 0.01), VISIBLE)
			t.expect(#announce:Inspect().Rows).toBe(0)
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
			announce:Step(frame(3.1), VISIBLE) -- landed (0.92 s) and holding: the slash and its words fully shown
			local root = screen:FindFirstChild("Announce") :: Frame
			local body = path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel
			local line = path(root, "LaneA.Unit.Line") :: TextLabel
			t.expect(line.TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect(body.ImageTransparency).toBeCloseTo(0, 1e-3)
			-- the HUD's show fade starts (it records the looks and drives them to invisible): the plate follows it
			Transitions.Play(gui, "Fade", "In", 60)
			t.expect(Transitions.IsRunning(gui)).toBe(true)
			announce:Step(frame(3.15), VISIBLE)
			t.expect(line.TextTransparency).toBeCloseTo(1 - Transitions.GetVisibility(gui), 1e-3)
			Transitions.Cancel(gui) -- the fade ends: it writes its recorded looks back
			-- anything writing the looks invisible meanwhile (a stale write-back mid-fade) is undone by the next quiet Step
			line.TextTransparency = 1
			body.ImageTransparency = 1
			announce:Step(frame(3.25), VISIBLE)
			t.expect(line.TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect(body.ImageTransparency).toBeCloseTo(0, 1e-3)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("binds during the screen's show fade without taking faded looks as authored; takes them at the first quiet Step", function()
			local host, gui, screen = fakeScreen()
			local root = Announce.bake(screen) -- the template's own parts, authored and showing
			local line = path(root, "LaneA.Unit.Line") :: TextLabel
			local body = path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel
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
			announce:Step(frame(3.1), VISIBLE) -- landed and holding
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
			announce:Step(frame(2.1), VISIBLE) -- landed and holding
			local root = screen:FindFirstChild("Announce") :: Frame
			local line = path(root, "LaneA.Unit.Line") :: TextLabel
			local shadow = path(root, "LaneA.Unit.LineShadow") :: TextLabel
			t.expect(line.RichText).toBe(true)
			t.expect(shadow.RichText).toBe(true)
			t.expect(shadow.Text).toBe(Announce.shadowMarkup(line.Text, shadow.TextColor3))
			t.expect(plainOf(shadow.Text)).toBe("PINK TOOK YOUR FLAG!")
			t.expect(string.find(shadow.Text, PINK:ToHex(), 1, true)).toBeNil() -- no colour but the shadow's
			t.expect(shadow.TextScaled).toBe(line.TextScaled)
			t.expect(shadow.Size).toBe(line.Size)
			t.expect(shadow.Rotation).toBe(line.Rotation) -- tilted with the band, like the kill banner's title
			t.expect(line.Rotation < 0).toBe(true)
			t.expect(shadow.Position.X.Scale).toBeCloseTo(line.Position.X.Scale, 1e-6)
			t.expect(shadow.Position.Y.Scale - line.Position.Y.Scale).toBeCloseTo(2.6 / ROW_H, 1e-5) -- 2.6 px down
			local lineBounds, shadowBounds = line.TextBounds, shadow.TextBounds
			t.expect(lineBounds.X > 0).toBe(true) -- laid out
			t.expect(shadowBounds.X).toBeCloseTo(lineBounds.X, 0.01)
			t.expect(shadowBounds.Y).toBeCloseTo(lineBounds.Y, 0.01)
			-- lane B (with its switch on): the name and its dark edge alike; the drop shadow as wide as the name and " ready!"
			root:SetAttribute("AbilityBanner", true)
			announce:AbilityReady("X", "TidalSlam", "Rare", 2.1)
			announce:Step(frame(2.7), VISIBLE)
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

		t.it("GooFx = false: no droplets (the Dots switch on too); under the big map nothing shows or starts", function()
			UiFx.Configure({ ReducedMotion = false })
			local host, gui, screen = fakeScreen()
			screen:SetAttribute("GooFx", false)
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			local announceRoot = screen:FindFirstChild("Announce") :: Instance
			announceRoot:SetAttribute("Dots", true) -- (2026-10-29) GooFx off still wins
			announce:Step(frame(1), VISIBLE)
			splats(feats, 4, 5, 1.2)
			announce:Step(frame(2), VISIBLE)
			local root = screen:FindFirstChild("Announce") :: Frame
			for _, clock in { 2.2, 2.5, 2.9 } do
				announce:Step(frame(clock), VISIBLE)
				for index = 1, 5 do
					t.expect((path(root, "LaneA.Unit.Stretch.Plate.Drop" .. index) :: GuiObject).Visible).toBe(false)
				end
			end
			-- the map opens: the lane hides; a new line waits for the HUD
			announce:Step(frame(3), { Visible = true, MapOpen = true })
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(false)
			announce:Step(frame(6), { Visible = true, MapOpen = true }) -- the first line has gone meanwhile
			splats(feats, 3, 5, 6.1)
			announce:Step(frame(6.5), { Visible = true, MapOpen = true })
			t.expect(announce:Inspect().Line).toBeNil()
			t.expect(#announce:Inspect().Queue).toBe(1)
			announce:Step(frame(7), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			announce:Destroy()
			host:Destroy()
		end)

		t.it("(2026-10-29) the bar keeps room around its words and has no dots; Screen.Announce's Dots = true brings them back", function()
			UiFx.Configure({ ReducedMotion = false })
			-- the user: "Scale the announcement/notification bar with the text inside to make it look not so cramped": a row
			-- 130 px tall for 30.5 px words (35.2 of 130, was of 100), 34 px of band kept clear beside them (10 before)
			local straight = 880 * ROW_H / 398 -- the band's straight run as drawn (art x 150 .. 1030)
			local ends = ROW_W - straight
			local size, width, stretch = Announce.fitLine("Double Splat")
			t.expect(stretch).toBe(1)
			t.expect(straight - width >= 2 * 34 - 1e-6).toBe(true)
			t.expect(size / ROW_H).toBeCloseTo(30.5 * 1.155 / 130, 1e-6)
			local _, longWidth, longStretch = Announce.fitLine("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect(longStretch > 1).toBe(true)
			t.expect(ROW_W * longStretch - ends - longWidth).toBeCloseTo(2 * 34, 1e-3) -- 34 px of band each side
			-- "remove the little dots around the announcement/notification bar": the clean slash, no spray
			t.expect(Announce.SlashArt.Dots).toBe("rbxassetid://85428065472457")
			t.expect(Announce.SlashArt.Clean ~= Announce.SlashArt.Dots).toBe(true)
			t.expect(Announce.slashImage(Announce.SlashArt.Dots, false)).toBe(Announce.SlashArt.Clean)
			t.expect(Announce.slashImage(Announce.SlashArt.Clean, true)).toBe(Announce.SlashArt.Dots)
			t.expect(Announce.slashImage("rbxassetid://1", false)).toBe("rbxassetid://1")
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			local root = screen:FindFirstChild("Announce") :: Frame
			t.expect(announce:Inspect().Dots).toBe(false)
			t.expect(announce:Inspect().RowHeight).toBe(130)
			-- every shown row: its slices' picture, and how many droplets are out
			local function look(): (string, number)
				local images, flying = {}, 0
				for _, unit in (path(root, "LaneA") :: Instance):GetChildren() do
					if unit:IsA("GuiObject") and unit.Visible and string.sub(unit.Name, 1, 4) == "Unit" then
						for _, name in { "Left", "Middle", "Right" } do
							images[(path(unit, "Stretch.Plate.Body." .. name) :: ImageLabel).Image] = true
						end
						for index = 1, 5 do
							if (path(unit, "Stretch.Plate.Drop" .. index) :: GuiObject).Visible then
								flying += 1
							end
						end
					end
				end
				local list = {}
				for image in images do
					table.insert(list, image)
				end
				table.sort(list)
				return table.concat(list, " "), flying
			end
			announce:Step(frame(1), VISIBLE)
			splats(feats, 4, 5, 1.2)
			announce:Step(frame(2), VISIBLE)
			t.expect(announce:Inspect().Line ~= nil).toBe(true)
			for _, clock in { 2.1, 2.3, 2.5, 2.9 } do
				announce:Step(frame(clock), VISIBLE)
				local images, flying = look()
				t.expect(images).toBe(Announce.SlashArt.Clean)
				t.expect(flying).toBe(0)
			end
			-- the words' box: 35.2 of the row's 130 px
			t.expect((path(root, "LaneA.Unit.Line") :: TextLabel).Size.Y.Scale).toBeCloseTo(30.5 * 1.155 / ROW_H, 1e-4)
			-- the switch on: the next line draws the dotted slash and throws its droplets (unless the tier throws none)
			announce:Step(frame(7), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil()
			root:SetAttribute("Dots", true)
			splats(feats, 3, 5, 7.1)
			announce:Step(frame(8), VISIBLE)
			t.expect(announce:Inspect().Dots).toBe(true)
			local most = 0
			for _, clock in { 8.2, 8.5 } do
				announce:Step(frame(clock), VISIBLE)
				local images, flying = look()
				t.expect(images).toBe(Announce.SlashArt.Dots)
				most = math.max(most, flying)
			end
			if InkSplat.dropletCount(5) > 0 then
				t.expect(most > 0).toBe(true)
			end
			announce:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("Announce: who and when (N4-N9, D10-D12, the stack)", function()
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
			announce:Step(frame(6), VISIBLE) -- (the 10's line landed at 2, held 2.2 s once landed, dried by 5.76)
			store.Combatants[3].Streak = 4
			announce:Step(frame(7), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil()
			announce:Destroy()
			host:Destroy()
		end)

		t.it("two at once: the newer lands on top, the older eases (0.3 s) to x0.72 / 85 % just under it; a third pushes it out", function()
			UiFx.Configure({ ReducedMotion = false })
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			-- three streaks of priority 2 in one frame: they land StackGap (0.5 s) apart, first come first
			splats(feats, 2, 5, 1.1)
			splats(feats, 3, 5, 1.1)
			splats(feats, 4, 5, 1.1)
			announce:Step(frame(2), VISIBLE)
			local otto, eva, bot = "OTTOLU12 IS ON A 5 SPLAT STREAK", "EVA_COOKIE24 IS ON A 5 SPLAT STREAK", "BOT_JEAMS IS ON A 5 SPLAT STREAK"
			local inspect = announce:Inspect()
			t.expect(#inspect.Rows).toBe(1)
			t.expect(rowNamed(inspect, otto).Slot).toBe(1)
			t.expect(#inspect.Queue).toBe(2)
			announce:Step(frame(2.3), VISIBLE)
			t.expect(#announce:Inspect().Rows).toBe(1) -- not yet: 0.5 s apart
			-- the second lands on top; the first eases into the second row
			announce:Step(frame(2.5), VISIBLE)
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, eva).Slot).toBe(1)
			t.expect(rowNamed(inspect, otto).Slot).toBe(2)
			announce:Step(frame(2.65), VISIBLE) -- halfway
			local moving = rowNamed(announce:Inspect(), otto)
			t.expect(moving.Lower > 0.3 and moving.Lower < 1.1).toBe(true)
			announce:Step(frame(2.85), VISIBLE) -- 0.35 s: in the second row
			inspect = announce:Inspect()
			local second = rowNamed(inspect, otto)
			t.expect(second.Lower).toBeCloseTo(1, 1e-3)
			t.expect(second.Scale).toBeCloseTo(0.72, 2e-3)
			t.expect(second.Alpha).toBeCloseTo(0.85, 2e-3)
			local root = screen:FindFirstChild("Announce") :: Frame
			local function unitOf(text: string): Frame?
				for _, child in (path(root, "LaneA") :: Instance):GetChildren() do
					local line = child:FindFirstChild("Line")
					if child:IsA("Frame") and child.Visible and line ~= nil and plainOf((line :: TextLabel).Text) == text then
						return child
					end
				end
				return nil
			end
			local secondUnit, mainUnit = unitOf(otto) :: Frame, unitOf(eva) :: Frame
			t.expect(secondUnit.Position.Y.Scale).toBeCloseTo(0.5 + 0.84, 1e-3) -- 0.84 rows under the main row's middle
			t.expect(mainUnit.Position.Y.Scale).toBeCloseTo(0.5, 1e-3)
			t.expect(mainUnit.ZIndex > secondUnit.ZIndex).toBe(true)
			t.expect((secondUnit:FindFirstChild("Line") :: TextLabel).TextTransparency).toBeCloseTo(0.15, 2e-3)
			-- the stack stays about 1.7 rows tall: the main row's top to the second row's bottom
			t.expect(0.84 + 0.5 + 0.72 / 2).toBeCloseTo(1.7, 1e-6)
			-- a third pushes the oldest out (it dries where it is); the one on top eases down
			announce:Step(frame(3), VISIBLE)
			inspect = announce:Inspect()
			t.expect(#inspect.Rows).toBe(3)
			t.expect(rowNamed(inspect, bot).Slot).toBe(1)
			t.expect(rowNamed(inspect, eva).Slot).toBe(2)
			local out = rowNamed(inspect, otto)
			t.expect(out.Leaving).toBe(true)
			t.expect(out.Lower).toBeCloseTo(1, 1e-3)
			announce:Step(frame(3 + InkSplat.dryEnd() + 0.05), VISIBLE)
			t.expect(rowNamed(announce:Inspect(), otto)).toBeNil()
			t.expect(#announce:Inspect().Rows).toBe(2)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("stacks by priority: a line lands on top unless the main row outranks it; one both rows outrank waits; the stack eases back", function()
			UiFx.Configure({ ReducedMotion = false })
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			splats(feats, 3, 5, 1.1) -- Eva (2)
			announce:Step(frame(2), VISIBLE)
			local eva, mine = "EVA_COOKIE24 IS ON A 5 SPLAT STREAK", "LIAMBORN IS ON A 5 SPLAT STREAK"
			local flag = "PINK TOOK YOUR FLAG!"
			-- a flag lands on top: Eva eases into the second row
			announce:OnEvent("Notify", { Kind = "Banner", Data = { Id = "FlagTaken", TeamId = 2, FlagTeamId = 1 } }, 2.6)
			announce:Step(frame(2.6), VISIBLE)
			local inspect = announce:Inspect()
			t.expect(rowNamed(inspect, flag).Slot).toBe(1)
			t.expect(rowNamed(inspect, flag).Kind).toBe("Flag")
			t.expect(rowNamed(inspect, eva).Slot).toBe(2)
			t.expect(screen:GetAttribute("SpotPlateFlag")).toBe(true)
			-- your streak (3): the flag (4) outranks it, so it takes the second row and pushes Eva out (shown 1.2 s)
			splats(feats, 1, 5, 3.2)
			announce:Step(frame(3.2), VISIBLE)
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, flag).Slot).toBe(1)
			t.expect(rowNamed(inspect, mine).Slot).toBe(2)
			t.expect(rowNamed(inspect, mine).Priority).toBe(3)
			t.expect(rowNamed(inspect, eva).Leaving).toBe(true)
			-- a kill-banner line of yours (3): the flag outranks it, and the line it would push out has shown only 0.55 s, so it
			-- waits until that has shown 0.8 s (MinShow)
			announce:KillLine("Revenge", "Revenge", 3.7)
			announce:Step(frame(3.75), VISIBLE)
			t.expect(rowNamed(announce:Inspect(), "Revenge")).toBeNil()
			t.expect(announce:Inspect().Queue[1]).toBe("Revenge")
			announce:Step(frame(4.05), VISIBLE)
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, "Revenge").Slot).toBe(2)
			t.expect(rowNamed(inspect, mine).Leaving).toBe(true)
			-- two more of priority 2: both rows outrank them, so they wait
			local otto, bot = "OTTOLU12 IS ON A 5 SPLAT STREAK", "BOT_JEAMS IS ON A 5 SPLAT STREAK"
			splats(feats, 4, 5, 4.2)
			splats(feats, 2, 5, 4.2)
			announce:Step(frame(4.2), VISIBLE)
			inspect = announce:Inspect()
			t.expect(table.concat(inspect.Queue, " | ")).toBe(otto .. " | " .. bot)
			t.expect(rowNamed(inspect, bot)).toBeNil()
			-- the flag holds 2.4 s once landed, then dries: Revenge eases back up to the main row, Ottolu takes the second
			local flagOut = 2.6 + LAND_END + Announce.FlagHold
			announce:Step(frame(flagOut + 0.01), VISIBLE)
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, flag).Leaving).toBe(true)
			t.expect(rowNamed(inspect, "Revenge").Slot).toBe(1)
			t.expect(rowNamed(inspect, otto).Slot).toBe(2)
			t.expect((inspect.Line :: any).Text).toBe("Revenge")
			announce:Step(frame(flagOut + 0.35), VISIBLE)
			t.expect(rowNamed(announce:Inspect(), "Revenge").Lower).toBeCloseTo(0, 1e-3) -- up in the main row
			-- bot_jeams' would push Ottolu's out: not before that has shown 0.8 s
			announce:Step(frame(flagOut + 0.55), VISIBLE)
			t.expect(rowNamed(announce:Inspect(), bot)).toBeNil()
			-- Revenge holds 1.55 s once landed, then dries: Ottolu's eases up, and bot_jeams' (as important) lands on top
			local revengeOut = 4.05 + LAND_END + Announce.KillHold
			announce:Step(frame(revengeOut + 0.01), VISIBLE)
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, "Revenge").Leaving).toBe(true)
			t.expect(rowNamed(inspect, bot).Slot).toBe(1)
			t.expect(rowNamed(inspect, otto).Slot).toBe(2)
			-- 4 wait at most: the least important goes
			splats(feats, 1, 5, 6.6)
			splats(feats, 2, 5, 6.6)
			splats(feats, 3, 5, 6.6)
			splats(feats, 4, 5, 6.6)
			announce:OnEvent("Notify", { Kind = "Banner", Data = { Id = "FlagDropped", TeamId = 2, FlagTeamId = 1 } }, 6.6)
			announce:Step(frame(6.6), VISIBLE)
			local queue = announce:Inspect().Queue
			t.expect(Announce.QueueMax).toBe(4)
			t.expect(#queue).toBe(4)
			t.expect(queue[1]).toBe("PINK DROPPED THE FLAG!")
			t.expect(queue[2]).toBe("LIAMBORN IS ON A 10 SPLAT STREAK")
			t.expect(table.find(queue, "BOT_JEAMS IS ON A 10 SPLAT STREAK")).toBeNil()
			announce:Destroy()
			host:Destroy()
		end)

		t.it("the kill banner's lines join the stack (HudCallouts' inbox): yours, in their own words; a chain takes over on top", function()
			UiFx.Configure({ ReducedMotion = false })
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			-- HudCallouts appends "kind \t now \t text" lines; the next Step takes them (the streak's line is never one: D10)
			screen:SetAttribute("AnnounceStackInbox", "Chain\t1.200\tDouble Splat\nStreak\t1.200\tSplat Streak x5")
			announce:Step(frame(1.2), VISIBLE)
			t.expect(screen:GetAttribute("AnnounceStackInbox")).toBeNil()
			local inspect = announce:Inspect()
			t.expect(#inspect.Rows).toBe(1)
			local double = rowNamed(inspect, "Double Splat")
			t.expect(double.Kind).toBe("Kill")
			t.expect(double.Feat).toBe("Chain")
			t.expect(double.Priority).toBe(Announce.Priority.Mine)
			local root = screen:FindFirstChild("Announce") :: Frame
			t.expect((path(root, "LaneA.Unit.Line") :: TextLabel).Text).toBe("Double Splat") -- its own words, white
			-- your streak (3) lands on top 0.5 s later: the chain line eases into the second row
			splats(feats, 1, 5, 1.5)
			announce:Step(frame(1.75), VISIBLE)
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, "LIAMBORN IS ON A 5 SPLAT STREAK").Slot).toBe(1)
			t.expect(rowNamed(inspect, "Double Splat").Slot).toBe(2)
			-- the chain goes on: the same row takes the new words, punches, stamps them again and moves back on top
			announce:KillLine("Triple Splat", "Chain", 2.2)
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, "Double Splat")).toBeNil()
			local triple = rowNamed(inspect, "Triple Splat")
			t.expect(triple.Slot).toBe(1)
			t.expect(rowNamed(inspect, "LIAMBORN IS ON A 5 SPLAT STREAK").Slot).toBe(2)
			t.expect(#inspect.Rows).toBe(2)
			announce:Step(frame(2.2), VISIBLE)
			local unit: Frame? = nil
			for _, child in (path(root, "LaneA") :: Instance):GetChildren() do
				local line = child:FindFirstChild("Line")
				if line ~= nil and (line :: TextLabel).Text == "Triple Splat" then
					unit = child :: Frame
				end
			end
			t.expect(unit ~= nil).toBe(true)
			local slam = ((unit :: Frame):FindFirstChild("Line") :: Instance):FindFirstChild("SlamScale") :: UIScale
			t.expect(slam.Scale).toBeCloseTo(1.6, 1e-3) -- the words stamp again from x1.6
			announce:Step(frame(2.2 + 0.24), VISIBLE)
			t.expect(((unit :: Frame):FindFirstChild("PlateScale") :: UIScale).Scale > 1.05).toBe(true) -- the punch
			-- its hold starts over: 1.55 s once landed, from the take-over
			local tripleOut = 2.2 + LAND_END + Announce.KillHold
			announce:Step(frame(tripleOut - 0.05), VISIBLE)
			t.expect(rowNamed(announce:Inspect(), "Triple Splat").Leaving).toBe(false)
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
			t.expect(#announce:Inspect().Rows).toBe(1) -- only Ottolu's line, still holding
			t.expect((announce:Inspect().Line :: any).Text).toBe("OTTOLU12 TOOK 1ST!")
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
			screen:SetAttribute("SpotBanner", true) -- HudCallouts draws its own banner (no stack bound there)
			splats(feats, 3, 5, 1.1)
			announce:Step(frame(2), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil() -- a kill-banner line holds the spot
			announce:OnEvent("Notify", { Kind = "Banner", Data = { Id = "FlagCaptured", TeamId = 1, FlagTeamId = 2 } }, 2)
			announce:Step(frame(2.1), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("LIME CAPTURED THE FLAG!") -- flags show over it
			screen:SetAttribute("SpotBanner", false)
			announce:Step(frame(2.7), VISIBLE) -- Eva's line lands in the second row (the flag outranks it)
			local eva = "EVA_COOKIE24 IS ON A 5 SPLAT STREAK"
			t.expect(rowNamed(announce:Inspect(), eva).Slot).toBe(2)
			-- a call-out cuts every row but a flag row; one cut that early shows again after
			screen:SetAttribute("SpotCallout", true)
			announce:Step(frame(3), VISIBLE)
			local inspect = announce:Inspect()
			t.expect(rowNamed(inspect, eva).Leaving).toBe(true)
			t.expect(rowNamed(inspect, "LIME CAPTURED THE FLAG!").Leaving).toBe(false)
			t.expect(inspect.Queue[1]).toBe(eva)
			screen:SetAttribute("SpotCallout", false)
			-- the countdown: lines wait; a flag line shows
			screen:SetAttribute("SpotCountdown", true)
			announce:Step(frame(6), VISIBLE)
			t.expect(rowNamed(announce:Inspect(), eva)).toBeNil()
			t.expect(announce:Inspect().Queue[1]).toBe(eva)
			announce:OnEvent("Notify", { Kind = "Banner", Data = { Id = "FlagDropped", TeamId = 2, FlagTeamId = 1 } }, 6)
			announce:Step(frame(6.1), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("PINK DROPPED THE FLAG!")
			t.expect(rowNamed(announce:Inspect(), eva)).toBeNil()
			announce:Destroy()
			host:Destroy()
		end)
		t.it("(2026-11-18, FinalV5 lead) gives the spot to the round-end words at once: a row they cut goes without its dry-away", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			splats(feats, 3, 5, 1.1)
			announce:Step(frame(1.2), VISIBLE)
			local eva = "EVA_COOKIE24 IS ON A 5 SPLAT STREAK"
			t.expect(rowNamed(announce:Inspect(), eva) ~= nil).toBe(true)
			-- ROUND WON takes the spot: GameplayHUDNew.RoundEnd's RoundEndSpot, which HudCallouts adds to SpotCallout
			screen:SetAttribute("RoundEndSpot", true)
			screen:SetAttribute("SpotCallout", true)
			announce:Step(frame(1.3), VISIBLE)
			local inspect = announce:Inspect()
			t.expect(rowNamed(inspect, eva)).toBeNil() -- gone at once (no 0.64 s dry-away under the words)
			t.expect(#inspect.Queue).toBe(0) -- and it doesn't come back after them
			t.expect(screen:GetAttribute("SpotPlate")).toBe(false)
			-- the words go: nothing comes back
			screen:SetAttribute("RoundEndSpot", nil)
			screen:SetAttribute("SpotCallout", false)
			announce:Step(frame(5), VISIBLE)
			t.expect(rowNamed(announce:Inspect(), eva)).toBeNil()
			t.expect(#announce:Inspect().Rows).toBe(0)
			announce:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("Announce: the ability banner (lane B, N8)", function()
		t.it("is off by default (the user, 10-22: 'Just remove this ability Notification announcement'); its switch brings it back", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			local root = screen:FindFirstChild("Announce") :: Frame
			announce:Step(frame(1), VISIBLE)
			t.expect(announce:Inspect().AbilityBanner).toBe(false)
			-- the X and G slots come off their locks: no banner, nothing queued, lane B hidden
			announce:AbilityReady("X", "TidalSlam", "Rare", 1.5)
			announce:AbilityReady("G", "InkGrenade", nil, 1.5)
			announce:Step(frame(1.5), VISIBLE)
			announce:Step(frame(2), VISIBLE)
			t.expect(announce:Inspect().Banner).toBeNil()
			t.expect(#announce:Inspect().BannerQueue).toBe(0)
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(false)
			t.expect(announce:Inspect().ShownB).toBe(false)
			-- Screen.Announce's AbilityBanner = true brings today's banner back
			root:SetAttribute("AbilityBanner", true)
			t.expect(announce:Inspect().AbilityBanner).toBe(true)
			announce:AbilityReady("X", "TidalSlam", "Rare", 2.5)
			announce:Step(frame(2.5), VISIBLE)
			t.expect((announce:Inspect().Banner :: any).Text).toBe("Tidal Slam ready!")
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(true)
			-- and turning it off takes the banner away at once
			root:SetAttribute("AbilityBanner", false)
			announce:Step(frame(2.6), VISIBLE)
			t.expect(announce:Inspect().Banner).toBeNil()
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(false)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("(switch on) '<Ability> ready!': the icon ringed in its rarity's ink, the name in its gradient, the key cap; 1.7 s", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			local switch = screen:FindFirstChild("Announce") :: Instance
			switch:SetAttribute("AbilityBanner", true)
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

		t.it("(switch on) a newer banner cuts the one showing; on touch there is no key cap; nothing while the HUD is away", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			local switch = screen:FindFirstChild("Announce") :: Instance
			switch:SetAttribute("AbilityBanner", true)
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
		it("shows no special pill; notifications become call-outs; (2026-10-29) no kill-banner line without a stack", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local _, root = copy(host, true)
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			t.expect(callouts:Inspect().Final).toBe(true)
			t.expect(callouts:HasPrompt()).toBe(true)
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
			callouts:Step({ Now = 2, Dt = 1 / 60 }, state({ SpecialReady = true }))
			callouts:Step({ Now = 2.5, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Callout).toBeNil() -- the special becoming ready shows nothing here (lane B's)
			local prompt = root:FindFirstChild("SpecialPrompt")
			t.expect(prompt == nil or not (prompt :: GuiObject).Visible).toBe(true)
			-- GO!: the call-out, Rest alone
			callouts:Notify("GO!", 3, 2.6)
			callouts:Step({ Now = 3.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Callout).toBe("GO!")
			t.expect(root:GetAttribute("SpotCallout")).toBe(true)
			-- the special's own prompt (priority 2) is lane B's: GO! stays
			callouts:Notify("Special Ability! Press X", 3.2, 3.2, 2)
			callouts:Step({ Now = 3.3, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Callout).toBe("GO!")
			-- (2026-10-29, old HUD cleanup stage 7) the viewer's streak line is the plate's (D10); without a stack bound no
			-- kill-banner line shows anywhere (HudCallouts draws none of its own): the KillBanner stays hidden
			callouts:Step({ Now = 7, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Callout).toBeNil()
			callouts:Banner("Splat Streak x5", "Streak", 8)
			callouts:Banner("Double Splat", "Chain", 8)
			callouts:Step({ Now = 8.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(root:GetAttribute("AnnounceStackInbox")).toBeNil()
			t.expect(root:GetAttribute("SpotBanner")).toBe(false)
			t.expect((root:FindFirstChild("KillBanner") :: GuiObject).Visible).toBe(false)
			callouts:Destroy()
			host:Destroy()
		end)

		it("shares the spot with the plate: a call-out waits for a flag plate, the ring waits", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local _, root = copy(host, true)
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
			-- a flag plate is up ((2026-10-29) the kill-banner lines that waited / gave way here are the stack's now)
			root:SetAttribute("SpotPlate", true)
			root:SetAttribute("SpotPlateFlag", true)
			callouts:Step({ Now = 5.7, Dt = 1 / 60 }, state())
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

		it("hands its kill-banner lines to the announcement stack when one is bound (AnnounceStack); (2026-10-29) drops them without", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local _, root = copy(host, true)
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
			root:SetAttribute("AnnounceStack", true) -- (Announce sets it while it is bound)
			callouts:Banner("Double Splat", "Chain", 2)
			callouts:Banner("Revenge", "Revenge", 2)
			callouts:Banner("Splat Streak x5", "Streak", 2) -- never: the stack shows every streak itself (D10)
			t.expect(root:GetAttribute("AnnounceStackInbox")).toBe("Chain\t2.000\tDouble Splat\nRevenge\t2.000\tRevenge")
			callouts:Step({ Now = 2.1, Dt = 1 / 60 }, state())
			t.expect(root:GetAttribute("SpotBanner")).toBe(false)
			t.expect((root:FindFirstChild("KillBanner") :: GuiObject).Visible).toBe(false)
			-- (2026-10-29, old HUD cleanup stage 7) without a stack no line shows: nothing is appended, the KillBanner stays hidden
			root:SetAttribute("AnnounceStack", nil)
			callouts:Banner("Shutdown", "Shutdown", 3)
			callouts:Step({ Now = 3.1, Dt = 1 / 60 }, state())
			t.expect(root:GetAttribute("AnnounceStackInbox")).toBe("Chain\t2.000\tDouble Splat\nRevenge\t2.000\tRevenge")
			t.expect(root:GetAttribute("SpotBanner")).toBe(false)
			t.expect((root:FindFirstChild("KillBanner") :: GuiObject).Visible).toBe(false)
			callouts:Destroy()
			host:Destroy()
		end)

		it("with Announce on the same screen: the banner lines land in the stack; a call-out cuts its rows", function()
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
			-- yours (the kill banner's line) on top; Eva's streak lands under it 0.5 s later
			local inspect = announce:Inspect()
			t.expect((inspect.Line :: any).Text).toBe("Double Splat")
			t.expect(root:GetAttribute("SpotBanner")).toBe(false) -- HudCallouts shows none: it handed the line over
			t.expect((root:FindFirstChild("KillBanner") :: GuiObject).Visible).toBe(false)
			tick(2.5)
			t.expect(rowNamed(announce:Inspect(), "EVA_COOKIE24 IS ON A 5 SPLAT STREAK").Slot).toBe(2)
			callouts:Notify("1 MINUTE LEFT!", 2.6, 2.6)
			tick(2.65)
			tick(2.7)
			t.expect(callouts:Inspect().Callout).toBe("1 MINUTE LEFT!")
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, "Double Splat").Leaving).toBe(true)
			t.expect(rowNamed(inspect, "EVA_COOKIE24 IS ON A 5 SPLAT STREAK").Leaving).toBe(true)
			callouts:Destroy()
			announce:Destroy()
			t.expect(root:GetAttribute("AnnounceStack")).toBeNil()
			host:Destroy()
		end)
	end)


	-- the Final template once Announce is baked into it: the parked FinalV3 (below), else the live one
	local templates = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local draftsFolder = if templates ~= nil then templates:FindFirstChild("Drafts") else nil
	-- (2026-11-09) the slash rows' template is the parked FinalV3 since the GameplayShowcase swap (the live row: Hud/GameplayShowcase)
	local draft: Instance? = if draftsFolder ~= nil then draftsFolder:FindFirstChild("GameplayHUDScreen_FinalV3") else nil
	if draft == nil and templates ~= nil then
		local live = templates:FindFirstChild("GameplayHUDScreen")
		draft = if live ~= nil and live:GetAttribute("Design") == "Final" then live else nil
	end
	local baked = draft ~= nil and draft:IsA("ScreenGui") and path(draft, "Screen.Announce") ~= nil
	local itDraft: (string, () -> ()) -> () = if baked
		then t.it
		else function(name: string, _body: () -> ())
			t.skip(name .. " [skipped: no Final template (Drafts.GameplayHUDScreen_FinalV3 or a live Design = Final) with a baked Screen.Announce]", function() end)
		end

	t.describe("Announce on the Final template", function()
		itDraft("binds the baked Screen.Announce of the Final template and draws on it", function()
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(draft :: ScreenGui, host)
			t.expect(gui:GetAttribute("Design")).toBe("Final")
			local screen = gui:FindFirstChild("Screen") :: Instance
			local root = screen:FindFirstChild("Announce") :: Frame
			t.expect(root:GetAttribute("BakedBy")).toBe(Announce.BakedBy)
			-- (2026-10-29) rebaked at the roomy row (130 px), no dots
			t.expect((path(root, "LaneA") :: Frame).Size.Y.Scale).toBeCloseTo(ROW_H / 1080, 1e-5)
			t.expect(root:GetAttribute("Dots") == true).toBe(false)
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
			-- lane A in the kill banner's look: the template's slash, its words' font
			local banner = screen:FindFirstChild("KillBanner")
			local slash = if banner ~= nil then banner:FindFirstChild("Slash") else nil
			if slash ~= nil and slash:IsA("ImageLabel") then
				-- (2026-10-29) the banner's picture, drawn from its clean copy (no baked droplets) while Dots is off
				t.expect((path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel).Image).toBe(Announce.slashImage(slash.Image, false))
			end
			t.expect(path(root, "LaneA.Unit2") ~= nil).toBe(true) -- the stack's rows (runtime copies)
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(false)
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(false)
			announce:Step(frame(1), VISIBLE)
			splats(feats, 3, 5, 1.1)
			-- (2026-10-22) the ability banner is off on the template: its switch false, lane B hidden, nothing shows
			t.expect(root:GetAttribute("AbilityBanner")).toBe(false)
			t.expect((path(draft :: Instance, "Screen.Announce.LaneB") :: Frame).Visible).toBe(false)
			announce:AbilityReady("X", "TidalSlam", "Rare", 2)
			announce:Step(frame(2), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect(announce:Inspect().Banner).toBeNil()
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(true)
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(false)
			t.expect(screen:GetAttribute("SpotPlate")).toBe(true)
			-- the switch brings it back on the template's own parts
			root:SetAttribute("AbilityBanner", true)
			announce:AbilityReady("X", "TidalSlam", "Rare", 2.1)
			announce:Step(frame(2.1), VISIBLE)
			t.expect((announce:Inspect().Banner :: any).Text).toBe("Tidal Slam ready!")
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(true)
			announce:Destroy()
			t.expect(path(root, "LaneA.Unit2")).toBeNil()
			host:Destroy()
		end)
	end)

	t.describe("Announce with HudCallouts on a Final template", function()
		it("a 5-splat streak reached inside a run of kill banners lands in the stack at once (the lead's repro, 10-21)", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local gui, root = copy(host, true)
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = root, store = store, gui = gui, feats = feats })
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			-- your splats: two lone ones, then seven 1 s apart: Double / Triple / Quad / Multi Splat ..., each taking over the
			-- chain line; the streak reaches 5 at 15 s. They used to hold the streak off until about 21-22 s; now they share
			-- the stack
			local kills = { 1, 7, 13, 14, 15, 16, 17, 18, 19 }
			local streak = "LIAMBORN IS ON A 5 SPLAT STREAK"
			local nextKill, victim = 1, 100
			local queuedAt: number?, shownAt: number? = nil, nil
			local bannerShown, most = false, 0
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
				local row = rowNamed(inspect, streak)
				if queuedAt == nil and (row ~= nil or table.find(inspect.Queue, streak) ~= nil) then
					queuedAt = clock
				end
				if shownAt == nil and row ~= nil then
					shownAt = clock
				end
				bannerShown = bannerShown or root:GetAttribute("SpotBanner") == true
				local up = 0
				for _, each in inspect.Rows do
					if not each.Leaving then
						up += 1
					end
				end
				most = math.max(most, up)
			end
			t.expect(queuedAt ~= nil and math.abs((queuedAt :: number) - 15) < 0.1).toBe(true)
			t.expect(shownAt ~= nil).toBe(true)
			t.expect((shownAt :: number) - (queuedAt :: number) <= Announce.StackGap + 0.05).toBe(true)
			t.expect(bannerShown).toBe(false) -- HudCallouts drew no banner of its own: every line was the stack's
			t.expect(most <= 2).toBe(true) -- two rows at most
			callouts:Destroy()
			announce:Destroy()
			host:Destroy()
		end)
	end)


	t.describe("HudCallouts without Design = Final", function()
		it("(2026-10-29) draws today's countdown and call-out; no pill, notifications or kill-banner line (HasPrompt false: MatchHud's toast line)", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local _, root = copy(host, false)
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			t.expect(callouts:Inspect().Final).toBeNil()
			t.expect(callouts:HasCallout()).toBe(true)
			t.expect(callouts:HasPrompt()).toBe(false) -- MatchHud keeps the notifications on its toast line
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
			callouts:Step({ Now = 2, Dt = 1 / 60 }, state({ SpecialReady = true }))
			callouts:Notify("GO!", 2, 2.6)
			callouts:Banner("Double Splat", "Chain", 2)
			callouts:Banner("Splat Streak x5", "Streak", 2)
			callouts:Step({ Now = 2.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Callout).toBeNil()
			for _, name in { "SpecialPrompt", "KillBanner" } do
				local part = root:FindFirstChild(name)
				t.expect(part == nil or not (part :: GuiObject).Visible).toBe(true)
			end
			t.expect(root:GetAttribute("AnnounceStackInbox")).toBeNil()
			-- the time call-out and the countdown draw as on Final (without the shared spot)
			callouts:TimeCallout(60, 3)
			callouts:Step({ Now = 3.1, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Callout).toBe("1 Minute Left!")
			callouts:Step({ Now = 8, Dt = 1 / 60 }, state({ Remaining = 9.5 }))
			t.expect(callouts:Inspect().Countdown).toBe("10")
			t.expect(root:GetAttribute("SpotCallout")).toBeNil()
			t.expect(root:GetAttribute("SpotCountdown")).toBeNil()
			callouts:Destroy()
			host:Destroy()
		end)
	end)
end
