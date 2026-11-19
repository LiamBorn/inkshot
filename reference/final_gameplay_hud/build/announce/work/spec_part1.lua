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
local ROW_H, ROW_W = 100, 1182 * 100 / 398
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
			-- the slash keeps its ends beside the band's straight run (art x 150 .. 1030), 10 px clear at each end
			local beside = ROW_W - 880 * ROW_H / 398 + 20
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

