--!strict
-- Hud/StripFeed (2026-10-19, user request: the "Trythis" HUD; reference/gameplay_hud_trythis/PLAN.md §6 K1-K6, D12-D16;
-- reference/gameplay_hud_trythis/build/feed/CHANGES.md): the kill feed as the Figma strips (GameplayScreen.StripFeed) on a
-- KillFeed with FeedStyle = "Strip" — the row geometry (right edge x 1889.7, the newest row's top y 217, 38.4 apart, plus
-- KillFeed's LeadInset), newest on top, 5 rows for 8 s, the gold / red rows, the entrance (wipe, slides, splat pop, stamp),
-- event rows (FeedModel.eventLine via GameplayScreen:OnFeedEvent; MatchHud: a teammate's SpecialReady edge and a CTF flag
-- banner, no duplicates), today's pills untouched without the attribute; GameplayScreen:OnRefused (the crosshair rig's
-- Refused), the round map's and the Trythis key bar's stand-downs; MatchHud's new actions (Lobby, SubWeapon) and the Lobby
-- row's state for GameplayHUDNew. Detached, script-free copies of the authored HUD (the attribute set on the copy); the
-- place is only read.
-- (2026-10-19, the user's fixes; reference/gameplay_hud_trythis/build/weapons/specs_NOTES.md) new feeds write and measure
-- the names in FredokaOne (StripFeed.FontName), the HUD's font; Barlow still works when set.
-- (2026-10-21, the FinalGameplayHUD: reference/final_gameplay_hud/PLAN.md §11 F1-F5, D1-D5, D29; build/feed/CHANGES.md)
-- KillFeed FeedAnchor = "BottomLeft": rows left-aligned at x 41 above the HP bar, the newest at the bottom (top y 933.2)
-- and the older ones 32.8 px up, the strip wiping in from its left edge, the attacker sliding in from the left, the »
-- popping, the victim stamping, rows leaving to the left (a pushed-out row rising past the top), the dark / gold / red
-- strips with team-ink names (the viewer's own yellow) and no gun picture, FredokaOne always, LeadInset unused; on touch
-- (D29) the rows ride KillFeed to its TouchPosition (top right under the tag counter); without the attribute: today's.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local MatchHudFolder = Client.Controllers.UIController.MatchHud
local Bindings = require(MatchHudFolder.Bindings)
local FeedModel = require(MatchHudFolder.Models.FeedModel)
local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen)
local StripFeed = require(MatchHudFolder.Screens.GameplayScreen.StripFeed)
local MatchHud = require(MatchHudFolder)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Client.Controllers.UiScreens.ScreenCloner)
local UiFx = require(Client.UI.UiFx)

local ATTR = Keys.CombatantAttributes
local SCREENS = Keys.UiScreens
local PINK = Color3.fromHex("#fd3ae4")
local LIME = Color3.fromHex("#a2f00c")
local NAMES = { "Liam", "VEXA", "OKKO", "FROND", "MARLO", "SABLE", "KELP", "MOSS", "NORI", "ZEST", "PIP", "JADE" }

local function templates(): Instance?
	return ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
end

-- The live HUD template copied, with Screen.KillFeed FeedStyle = "Strip" on the copy (the Trythis template has it) and
-- no FeedAnchor (today's top-right feed, whichever template is live).
local function stripCopy(host: Instance): ScreenGui?
	local folder = templates()
	local source = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
	if source == nil or not source:IsA("ScreenGui") then
		return nil
	end
	local gui = ScreenCloner.CloneScreen(source, host)
	local screen = gui:FindFirstChild("Screen")
	local feed = if screen ~= nil then screen:FindFirstChild("KillFeed") else nil
	if feed == nil then
		return nil
	end
	feed:SetAttribute("FeedStyle", "Strip")
	feed:SetAttribute("LeadInset", nil)
	-- (2026-10-21) today's top-right strips: the live Final template anchors its feed bottom left (leftCopy)
	feed:SetAttribute("FeedAnchor", nil)
	return gui
end

-- A template with today's pills (a KillFeed.Kill1 row): the live one, else the parked HUDNew template after the swap.
local function pillsCopy(host: Instance): ScreenGui?
	local folder = templates()
	if folder == nil then
		return nil
	end
	local drafts = folder:FindFirstChild("Drafts")
	for _, source in { folder:FindFirstChild("GameplayHUDScreen"), if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_HUDNew") else nil } :: { Instance? } do
		local screen = if source ~= nil then source:FindFirstChild("Screen") else nil
		local feed = if screen ~= nil then screen:FindFirstChild("KillFeed") else nil
		if source ~= nil and source:IsA("ScreenGui") and feed ~= nil and feed:FindFirstChild("Kill1") ~= nil and feed:GetAttribute("FeedStyle") ~= "Strip" then
			return ScreenCloner.CloneScreen(source, host)
		end
	end
	return nil
end

-- (2026-10-21) A strip copy anchored bottom left (FeedAnchor = "BottomLeft", as the Final template sets it).
local function leftCopy(host: Instance): ScreenGui?
	local gui = stripCopy(host)
	if gui ~= nil then
		((gui:FindFirstChild("Screen") :: Instance):FindFirstChild("KillFeed") :: Instance):SetAttribute("FeedAnchor", "BottomLeft")
	end
	return gui
end

-- 12 players: the viewer is 1 (pink, team 1); odd ids pink, even ids lime.
local function world(): Store.Store
	local store = Store.new()
	store:SetTeam(1, "Pink", PINK)
	store:SetTeam(2, "Lime", LIME)
	for id, name in NAMES do
		store:ApplyAttribute(id, ATTR.DisplayName, name)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	return store
end

local function frame(now: number): GameplayScreen.FrameInfo
	return { Dt = 1 / 60, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }
end

local function kill(screen: GameplayScreen.GameplayScreen, killer: number?, victim: number, weapon: string?, now: number)
	screen:OnElimination({
		VictimId = victim,
		KillerId = killer,
		AssistIds = {},
		SourceKind = if weapon ~= nil then "Weapon" else "Environment",
		WeaponId = weapon,
		Position = Vector3.zero,
		ServerTime = now,
		Headshot = false,
	} :: any, now)
end

-- Steps the screen from `from` to `to` at 60 fps; `each(now)` after every frame.
local function run(screen: GameplayScreen.GameplayScreen, from: number, to: number, each: ((now: number) -> ())?)
	local now = from
	while now < to - 1e-9 do
		now = math.min(now + 1 / 60, to)
		screen:Step(frame(now))
		if each ~= nil then
			each(now)
		end
	end
end

-- (2026-10-21) The same on a device ("Touch": GameplayScreen moves the parts that have a TouchPosition there).
local function runOn(screen: GameplayScreen.GameplayScreen, device: string, from: number, to: number)
	local now = from
	while now < to - 1e-9 do
		now = math.min(now + 1 / 60, to)
		local info = frame(now) :: any
		info.Device = device
		screen:Step(info)
	end
end

local function stripView(screen: GameplayScreen.GameplayScreen): { [string]: any }
	return (screen:Inspect() :: any).StripFeed
end

local function rowNamed(gui: ScreenGui, name: string): Instance?
	local screen = gui:FindFirstChild("Screen") :: Instance
	return (screen:FindFirstChild("KillFeed") :: Instance):FindFirstChild(name)
end

local function lastKey(sequence: any): any
	local keys = sequence.Keypoints
	return keys[#keys].Value
end

-- Colours read back from instances are stored as 32-bit floats: compare within a hair.
local function same(a: Color3?, b: Color3): boolean
	return a ~= nil and math.abs(a.R - b.R) < 2e-3 and math.abs(a.G - b.G) < 2e-3 and math.abs(a.B - b.B) < 2e-3
end

return function(t: TestKit.Context)
	t.beforeEach(function()
		UiFx.ResetConfiguration()
		UiFx.Configure({ ReducedMotion = false })
	end)

	t.describe("StripFeed (pure)", function()
		t.it("places rows at the Figma spots: right edge 1889.7, tops 217 + 38.4 a slot (+ the LeadInset), 33.6 tall", function()
			t.expect(StripFeed.Right).toBe(1889.7)
			t.expect(StripFeed.Height).toBe(33.6)
			t.expect(StripFeed.rowTop(0)).toBe(217)
			t.expect(StripFeed.rowTop(4)).toBeCloseTo(370.6, 1e-9)
			t.expect(StripFeed.rowTop(0, 52)).toBe(269)
			t.expect(StripFeed.Rows).toBe(5)
			t.expect(StripFeed.Life).toBe(8)
			-- a kill: 89 | killer | 6.5 | gun | 8.7 | splat 28.8 | 7.5 | victim | 15
			local kill1 = StripFeed.killLayout(60, 42, 50)
			t.expect(kill1.KillerX).toBe(89)
			t.expect(kill1.GunX).toBeCloseTo(155.5, 1e-9)
			t.expect(kill1.SplatX).toBeCloseTo(206.2, 1e-9)
			t.expect(kill1.VictimX).toBeCloseTo(242.5, 1e-9)
			t.expect(kill1.Width).toBeCloseTo(307.5, 1e-9)
			-- an event: 77 | player | 8 | words | 14
			local event = StripFeed.eventLayout(40, 160)
			t.expect(event.NameX).toBe(77)
			t.expect(event.WordsX).toBe(125)
			t.expect(event.Width).toBe(299)
		end)

		t.it("measures names in Barlow ExtraBold Italic (FredokaOne as the fallback) and sizes the gun by its model", function()
			-- the advance table at 100 px (measured in Studio: "VEXA" 207.5, "Liam" 182)
			t.expect(StripFeed.textWidth("VEXA", 100)).toBeCloseTo(207.5, 1e-6)
			t.expect(StripFeed.textWidth("Liam", 100, "Barlow")).toBeCloseTo(182, 1e-6)
			t.expect(StripFeed.textWidth("VEXA", 23.4)).toBeCloseTo(207.5 * 0.234, 1e-6)
			t.expect(StripFeed.textWidth("VEXA", 100, "FredokaOne")).toBeCloseTo(243, 1e-6)
			t.expect(StripFeed.textWidth("", 23.4)).toBe(0)
			t.expect(StripFeed.textWidth("é", 100) > 0).toBe(true) -- outside ASCII: an average letter
			t.expect(StripFeed.FontAsset).toBe("rbxassetid://12187372847")
			local face = StripFeed.fontFace("Barlow")
			t.expect(face.Weight).toBe(Enum.FontWeight.ExtraBold)
			t.expect(face.Style).toBe(Enum.FontStyle.Italic)
			t.expect(string.find(StripFeed.fontFace("FredokaOne").Family, "FredokaOne", 1, true) ~= nil).toBe(true)
			-- the gun: its side view at 21 px tall; no model, no width (a pictogram takes the slot)
			local folder = ReplicatedStorage:FindFirstChild("WeaponModels")
			if folder ~= nil and folder:FindFirstChild("InkAK") ~= nil then
				local width = StripFeed.gunWidth("InkAK") :: number
				t.expect(width > 21 and width < 21 * 3.4).toBe(true)
				t.expect((StripFeed.gunWidth("InkSniper") :: number) > (StripFeed.gunWidth("InkPistol") :: number)).toBe(true)
			end
			t.expect(StripFeed.gunWidth("NoSuchGun")).toBeNil()
			t.expect(StripFeed.gunWidth(nil)).toBeNil()
		end)

		t.it("K1 curves: the wipe, the slides, the splat's pop with its -40 deg turn, the stamp and the exit", function()
			t.expect(StripFeed.wipe(0)).toBe(0)
			t.expect(StripFeed.wipe(0.2)).toBe(1)
			local previous = -1
			for index = 0, 20 do
				local value = StripFeed.wipe(index / 100)
				t.expect(value >= previous).toBe(true)
				previous = value
			end
			local alpha, offset = StripFeed.slide(0)
			t.expect(alpha).toBe(0)
			t.expect(offset).toBe(24)
			alpha, offset = StripFeed.slide(0.2)
			t.expect(alpha).toBe(1)
			t.expect(offset).toBeCloseTo(0, 1e-9)
			local scale, turn, shown = StripFeed.splatPop(0)
			t.expect(shown).toBe(false)
			t.expect(turn).toBe(-40)
			local peak = 0
			for index = 1, 52 do
				scale = StripFeed.splatPop(index / 200)
				peak = math.max(peak, scale)
			end
			t.expect(peak).toBeCloseTo(1.3, 0.01)
			scale, turn, shown = StripFeed.splatPop(0.26)
			t.expect(scale).toBe(1)
			t.expect(turn).toBeCloseTo(0, 1e-9)
			t.expect(shown).toBe(true)
			local stampAlpha, stamp = StripFeed.stamp(0)
			t.expect(stampAlpha).toBe(0)
			t.expect(stamp).toBe(1.35)
			stampAlpha, stamp = StripFeed.stamp(0.14)
			t.expect(stampAlpha).toBe(1)
			t.expect(stamp).toBeCloseTo(1, 1e-9)
			t.expect(StripFeed.exit(0)).toBe(0)
			t.expect(StripFeed.exit(0.3)).toBe(1)
			-- the step-down spring: from rest, never past its target
			local y, v = 0, 0
			for _ = 1, 90 do
				y, v = StripFeed.spring(y, v, 38.4, StripFeed.Motion.StepRate, 1 / 60)
				t.expect(y <= 38.4 + 1e-9).toBe(true)
			end
			t.expect(y).toBeCloseTo(38.4, 0.01)
		end)

		t.it("keeps the strip's colours put along it while it wipes in (gradient windows), and the shine a soft band", function()
			local look = StripFeed.Looks.Normal :: any
			t.expect(StripFeed.sample(look.Alphas, 0)).toBe(0)
			t.expect(StripFeed.sample(look.Alphas, 0.35)).toBeCloseTo(0.8, 1e-9)
			t.expect(StripFeed.sample(look.Alphas, 1)).toBeCloseTo(0.92, 1e-9)
			t.expect(same(StripFeed.sampleColor(look.Colors, 1), Color3.fromHex("#1e2026"))).toBe(true)
			t.expect(StripFeed.window(look.Alphas, 0, 1)).toEqual({ 0, 0.35, 1 })
			t.expect(StripFeed.window(look.Alphas, 0.5, 1)).toEqual({ 0, 1 }) -- the 0.35 stop is left of the window
			local keys = StripFeed.window(look.Alphas, 0.3, 1)
			t.expect(#keys).toBe(3)
			t.expect(keys[2]).toBeCloseTo((0.35 - 0.3) / 0.7, 1e-9)
			local band = StripFeed.shineKeys(0, 70, 0, 70, 1)
			t.expect(#band).toBe(3)
			t.expect(band[1][2]).toBeCloseTo(1, 1e-9)
			t.expect(band[2][2]).toBeCloseTo(1 - StripFeed.Motion.ShineAlpha, 1e-9)
			t.expect(band[3][2]).toBeCloseTo(1, 1e-9)
			-- the gold / red looks are the live FeedLook colours (D12)
			t.expect(same((StripFeed.Looks.Mine :: any).Colors[1][2], Color3.fromHex("#ffe36b"))).toBe(true)
			t.expect(same(StripFeed.sampleColor((StripFeed.Looks.Mine :: any).Colors, 1), Color3.fromHex("#ffb31a"))).toBe(true)
			t.expect(same(StripFeed.sampleColor((StripFeed.Looks.Died :: any).Colors, 1), Color3.fromHex("#d41f35"))).toBe(true)
			t.expect(StripFeed.kindOf({ Event = { Kind = "Special" }, KillerId = 1 }, 1)).toBe("Event")
			t.expect(StripFeed.kindOf({ KillerId = 1, HasKiller = true, VictimId = 2 }, 1)).toBe("Mine")
			t.expect(StripFeed.kindOf({ KillerId = 2, HasKiller = true, VictimId = 1 }, 1)).toBe("Died")
			t.expect(StripFeed.kindOf({ KillerId = 3, HasKiller = true, VictimId = 2 }, 1)).toBe("Normal")
		end)
	end)

	t.describe("GameplayScreen with a strip KillFeed", function()
		t.it("builds its rows in code: newest on top at y 217, 38.4 apart, right edge 1889.7; 5 rows, each for 8 s", function()
			local host = Instance.new("Folder")
			local gui = stripCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template with a KillFeed")
				return
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			t.expect(stripView(screen)).never.toBeNil()
			-- no template rows: Kill1 / Kill2 (if the template kept them) stay hidden, the rows are runtime "Strip" frames
			for _, name in { "Kill1", "Kill2" } do
				local old = rowNamed(gui, name)
				if old ~= nil then
					t.expect((old :: GuiObject).Visible).toBe(false)
				end
			end
			t.expect(rowNamed(gui, "Line1")).toBeNil()
			for index = 1, 6 do
				kill(screen, 3, 2 * index, "InkAK", 1 + index * 0.05)
			end
			run(screen, 1.3, 2.6)
			local view = screen:Inspect()
			t.expect(#view.Feed).toBe(5)
			t.expect(view.Feed[5]).toBe("OKKO > InkAK > JADE") -- the newest (victim 12), shown on top
			t.expect(view.Feed[1]).toBe("OKKO > InkAK > FROND") -- the first one (victim 2) was pushed out
			local rows = stripView(screen).Rows
			t.expect(#rows).toBe(5)
			for index, row in rows do
				t.expect(row.Slot).toBe(index - 1)
				t.expect(row.Top).toBeCloseTo(217 + 38.4 * (index - 1), 1e-3)
				t.expect(row.Right).toBeCloseTo(1889.7, 1e-3)
				t.expect(row.Visible).toBe(true)
				t.expect(row.Kind).toBe("Kill")
			end
			t.expect(rows[1].Victim).toBe("JADE")
			-- 8 s after it arrived a row leaves (slides out and fades), then hides
			run(screen, 2.6, 9.32)
			t.expect(#screen:Inspect().Feed).toBe(0)
			run(screen, 9.32, 9.8)
			t.expect(#stripView(screen).Rows).toBe(0)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("K1 / K2: wipes in from the right edge, slides the killer and gun, pops the splat, stamps the victim; old rows step down", function()
			local host = Instance.new("Folder")
			local gui = stripCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template with a KillFeed")
				return
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			kill(screen, 3, 2, "InkAK", 1)
			run(screen, 1, 2)
			local first = stripView(screen).Rows[1]
			local firstRow = rowNamed(gui, first.Name) :: any
			kill(screen, 5, 4, "InkSniper", 2)
			local newest = stripView(screen).Rows[1]
			local row = rowNamed(gui, newest.Name) :: any
			t.expect(newest.Victim).toBe("FROND")
			-- 0.1 s in: the strip shows only part of its width, from its right edge; the splat and the victim wait
			run(screen, 2, 2.1)
			local body = row.Body :: ImageLabel
			t.expect(body.Size.X.Scale > 0.5 and body.Size.X.Scale < 1).toBe(true)
			t.expect(body.Position.X.Scale + body.Size.X.Scale / 2).toBeCloseTo(1, 1e-3) -- its right end stays put
			t.expect((row.Splat :: ImageLabel).Visible).toBe(false)
			t.expect(row.Victim.Stamp.Scale).toBeCloseTo(1.35, 1e-4)
			-- 0.2 s: the strip is in; the splat pops past 1; the victim has started its stamp
			run(screen, 2.1, 2.2)
			t.expect(body.Size.X.Scale).toBeCloseTo(1, 1e-3)
			t.expect((row.Splat :: ImageLabel).Visible).toBe(true)
			t.expect(row.Splat.Pop.Scale > 0.9).toBe(true)
			-- the first row stepped down a slot, never past it
			local top = -math.huge
			run(screen, 2.2, 3, function()
				local view = stripView(screen)
				for _, item in view.Rows do
					if item.Name == first.Name then
						t.expect(item.Top <= 255.4 + 1e-3).toBe(true)
						t.expect(item.Top >= top - 1e-6).toBe(true)
						top = item.Top
					end
				end
			end)
			t.expect(top).toBeCloseTo(255.4, 1e-2)
			t.expect(row.Victim.Stamp.Scale).toBeCloseTo(1, 1e-4)
			t.expect(row.Splat.Pop.Scale).toBeCloseTo(1, 1e-4)
			t.expect(firstRow.Visible).toBe(true)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("D12: the viewer's splat is a gold strip (dark names, a gold glow), the viewer splatted a red one; both pop x1.08", function()
			local host = Instance.new("Folder")
			local gui = stripCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template with a KillFeed")
				return
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			kill(screen, 1, 2, "InkShotgun", 1) -- the viewer's splat
			kill(screen, 2, 1, "InkSniper", 1) -- the viewer splatted
			kill(screen, 3, 4, "InkAK", 1) -- a teammate's splat
			run(screen, 1, 1.25)
			t.expect(screen:Inspect().FeedLooks).toEqual({ "Mine", "Died", "Normal" })
			local byLook: { [string]: any } = {}
			for _, item in stripView(screen).Rows do
				byLook[item.Look] = item
			end
			local gold, red, dark = rowNamed(gui, byLook.Mine.Name) :: any, rowNamed(gui, byLook.Died.Name) :: any, rowNamed(gui, byLook.Normal.Name) :: any
			t.expect(same(lastKey(gold.Body.UIGradient.Color), Color3.fromHex("#ffb31a"))).toBe(true)
			t.expect(same(gold.Killer.Text.TextColor3, Color3.fromHex("#1d1230"))).toBe(true)
			t.expect(same(gold.Victim.Text.TextColor3, Color3.fromHex("#1d1230"))).toBe(true)
			t.expect(gold.Killer.Shadow.Visible).toBe(false)
			t.expect((gold.Glow :: ImageLabel).Visible).toBe(true)
			t.expect(byLook.Mine.Pop > 1.03).toBe(true) -- 0.25 s in
			t.expect(same(lastKey(red.Body.UIGradient.Color), Color3.fromHex("#d41f35"))).toBe(true)
			t.expect(same(red.Killer.Text.TextColor3, Color3.new(1, 1, 1))).toBe(true)
			t.expect((red.Glow :: ImageLabel).Visible).toBe(false)
			t.expect(byLook.Died.Pop > 1.03).toBe(true)
			-- a teammate's splat: the dark strip, names in their team inks (lightened), no pop
			t.expect(same(lastKey(dark.Body.UIGradient.Color), Color3.fromHex("#1e2026"))).toBe(true)
			t.expect(same(dark.Killer.Text.TextColor3, PINK:Lerp(Color3.new(1, 1, 1), 0.25))).toBe(true)
			t.expect(same(dark.Victim.Text.TextColor3, LIME:Lerp(Color3.new(1, 1, 1), 0.25))).toBe(true)
			t.expect(byLook.Normal.Pop).toBeCloseTo(1, 1e-4)
			-- the splat in the killer's ink; the gun's sketch dark on gold, white elsewhere
			t.expect(same((gold.Splat :: ImageLabel).ImageColor3, PINK)).toBe(true)
			t.expect(same((red.Splat :: ImageLabel).ImageColor3, LIME)).toBe(true)
			local view = gold.Gun:FindFirstChild("WeaponView") :: ViewportFrame?
			if view ~= nil then
				t.expect(same(view.ImageColor3, Color3.fromHex("#1d1230"))).toBe(true)
			end
			-- the pops settle; the gold glow stays
			run(screen, 1.25, 1.8)
			for _, item in stripView(screen).Rows do
				t.expect(item.Pop).toBeCloseTo(1, 1e-4)
			end
			screen:Destroy()
			host:Destroy()
		end)

		t.it("D7: the rows follow KillFeed's LeadInset down 52 px on a spring (no overshoot) and back up", function()
			local host = Instance.new("Folder")
			local gui = stripCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template with a KillFeed")
				return
			end
			local feed = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("KillFeed") :: Instance
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			kill(screen, 3, 2, "InkAK", 1)
			kill(screen, 5, 4, "InkAK", 1)
			run(screen, 1, 2)
			t.expect(stripView(screen).Rows[1].Top).toBeCloseTo(217, 1e-3)
			feed:SetAttribute("LeadInset", 52)
			local last = 217
			run(screen, 2, 3.2, function()
				local top = stripView(screen).Rows[1].Top
				t.expect(top <= 269 + 1e-3).toBe(true)
				t.expect(top >= last - 1e-6).toBe(true)
				last = top
			end)
			local view = stripView(screen)
			t.expect(view.Inset).toBeCloseTo(52, 1e-3)
			t.expect(view.Rows[1].Top).toBeCloseTo(269, 1e-3)
			t.expect(view.Rows[2].Top).toBeCloseTo(269 + 38.4, 1e-3)
			feed:SetAttribute("LeadInset", 0)
			run(screen, 3.2, 4.4)
			t.expect(stripView(screen).Rows[1].Top).toBeCloseTo(217, 1e-3)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("D15: event rows (a special ready, a flag banner) in the dark strip, worded; the same event again adds none", function()
			local host = Instance.new("Folder")
			local gui = stripCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template with a KillFeed")
				return
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			t.expect(screen:OnFeedEvent({ Kind = "Special", CombatantId = 3, SpecialId = "TidalSlam" }, 1)).toBe(true)
			t.expect(screen:OnFeedEvent({ Kind = "Special", CombatantId = 3, SpecialId = "TidalSlam" }, 1.5)).toBe(false)
			t.expect(screen:OnFeedEvent({ Kind = "Flag", Id = "FlagTaken", CombatantId = 4, TeamId = 2, FlagTeamId = 1 }, 1.6)).toBe(true)
			t.expect(screen:OnFeedEvent({ Kind = "Flag", Id = "FlagTaken", CombatantId = 4, TeamId = 2, FlagTeamId = 1 }, 1.7)).toBe(false)
			t.expect(screen:OnFeedEvent({ Kind = "Special", CombatantId = 3, SpecialId = "NoSuchSpecial" }, 1.8)).toBe(false)
			t.expect(screen:OnFeedEvent({ Kind = "Nothing" }, 1.8)).toBe(false)
			local shimmered = false
			run(screen, 1.6, 2.5, function()
				local view = stripView(screen)
				for _, item in view.Rows do
					if item.Drawn == "FROND TOOK YOUR FLAG" then
						local row = rowNamed(gui, item.Name) :: any
						if (row.Victim.Shimmer :: TextLabel).Visible then
							shimmered = true
						end
					end
				end
			end)
			t.expect(shimmered).toBe(true) -- the words shimmer once (0.6 s from +0.27 s)
			local view = screen:Inspect()
			t.expect(view.Feed).toEqual({ "OKKO TIDAL SLAM READY", "FROND TOOK YOUR FLAG" })
			t.expect(view.FeedLooks).toEqual({ "Event", "Event" })
			local rows = stripView(screen).Rows
			local top = rowNamed(gui, rows[1].Name) :: any
			t.expect(top.Victim.Text.Text).toBe("TOOK YOUR FLAG")
			t.expect(same(top.Victim.Text.TextColor3, Color3.fromHex("#c8cad0"))).toBe(true)
			t.expect(same(top.Killer.Text.TextColor3, LIME:Lerp(Color3.new(1, 1, 1), 0.25))).toBe(true)
			t.expect((top.Splat :: ImageLabel).Visible).toBe(false)
			t.expect((top.Victim.Shimmer :: TextLabel).Visible).toBe(false) -- once, then gone
			t.expect(same(lastKey(top.Body.UIGradient.Color), Color3.fromHex("#1e2026"))).toBe(true)
			-- a later repeat is a new event (past FeedEventRepeat)
			t.expect(screen:OnFeedEvent({ Kind = "Special", CombatantId = 3, SpecialId = "TidalSlam" }, 1 + GameplayScreen.FeedEventRepeat + 0.1)).toBe(true)
			-- a new round forgets the events
			screen:Reset()
			t.expect(screen:OnFeedEvent({ Kind = "Flag", Id = "FlagTaken", CombatantId = 4, TeamId = 2, FlagTeamId = 1 }, 3.2)).toBe(true)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("(user 2026-10-19) new feeds write the names in FredokaOne, the HUD's font, and measure them in it; Barlow still works when set", function()
			t.expect(StripFeed.FontName).toBe("FredokaOne")
			local saved = StripFeed.FontName
			local problems: { string } = {}
			local widths: { [string]: number } = {}
			local names: { [string]: string } = {}
			local ok, err = pcall(function()
				for _, fontName in { "FredokaOne", "Barlow" } do
					StripFeed.FontName = fontName
					local host = Instance.new("Folder")
					local gui = stripCopy(host)
					if gui == nil then
						table.insert(problems, "no GameplayHUDScreen template with a KillFeed")
						host:Destroy()
						return
					end
					local screen = GameplayScreen.new({ Gui = gui, Store = world() })
					kill(screen, 3, 2, "InkAK", 1)
					run(screen, 1, 1.5)
					local view = stripView(screen)
					local want = StripFeed.fontFace(fontName)
					if view.Font ~= fontName then
						table.insert(problems, fontName .. ": the feed says " .. tostring(view.Font))
					end
					-- the feed's own rows ("Strip<n>", built in code; the template's hidden Kill1 / Kill2 pills keep their look)
					local labels = 0
					local feedFrame = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("KillFeed") :: Instance
					for _, row in feedFrame:GetChildren() do
						if string.match(row.Name, "^Strip%d+$") == nil then
							continue
						end
						for _, d in row:GetDescendants() do
							local parent = d.Parent
							if d:IsA("TextLabel") and parent ~= nil and (parent.Name == "Killer" or parent.Name == "Victim") then
								labels += 1
								local face = d.FontFace
								if face.Family ~= want.Family or face.Weight ~= want.Weight or face.Style ~= want.Style then
									table.insert(problems, string.format("%s: %s in %s", fontName, d:GetFullName(), tostring(face)))
									break
								end
							end
						end
					end
					if labels == 0 then
						table.insert(problems, fontName .. ": no name labels")
					end
					local row = view.Rows[1]
					if row == nil then
						table.insert(problems, fontName .. ": no row")
					else
						widths[fontName] = row.Width
						names.Killer, names.Victim = row.Killer, row.Victim
					end
					screen:Destroy()
					host:Destroy()
				end
			end)
			StripFeed.FontName = saved
			if not ok then
				t.fail(tostring(err))
				return
			end
			t.expect(table.concat(problems, "; ")).toBe("")
			-- the same row in the two fonts differs by exactly the names' widths in them (the layout measures in its font)
			if widths.FredokaOne ~= nil and widths.Barlow ~= nil and names.Killer ~= nil then
				local function namesWidth(font: string): number
					return StripFeed.textWidth(names.Killer, StripFeed.NameSize, font) + StripFeed.textWidth(names.Victim, StripFeed.NameSize, font)
				end
				t.expect(widths.FredokaOne - widths.Barlow).toBeCloseTo(namesWidth("FredokaOne") - namesWidth("Barlow"), 1e-6)
				t.expect(widths.FredokaOne ~= widths.Barlow).toBe(true)
			end
		end)

		t.it("without FeedStyle the feed keeps today's pills and takes no event rows", function()
			local host = Instance.new("Folder")
			local gui = pillsCopy(host)
			if gui == nil then
				return -- no template with today's pills (the live one is the Trythis one and the parked one is gone)
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			kill(screen, 3, 2, "InkAK", 1)
			t.expect(screen:OnFeedEvent({ Kind = "Special", CombatantId = 3, SpecialId = "TidalSlam" }, 1)).toBe(false)
			run(screen, 1, 1.5)
			local view = screen:Inspect()
			t.expect(view.Feed).toEqual({ "OKKO > InkAK > VEXA" })
			t.expect(view.FeedLooks).toEqual({ "Normal" })
			t.expect((view :: any).StripFeed).toBeNil()
			t.expect(rowNamed(gui, "Line1")).never.toBeNil()
			t.expect(rowNamed(gui, "Strip1")).toBeNil()
			screen:Destroy()
			host:Destroy()
		end)

		t.it("the Trythis template (when it exists) binds a strip feed", function()
			local folder = templates()
			if folder == nil then
				return
			end
			local live = folder:FindFirstChild("GameplayHUDScreen")
			local drafts = folder:FindFirstChild("Drafts")
			-- (2026-10-21) parked as Drafts.GameplayHUDScreen_TrythisCards by the FinalGameplayHUD swap
			local source: Instance? = if live ~= nil and live:GetAttribute("Design") == "Trythis"
				then live
				elseif drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_TrythisCards") or drafts:FindFirstChild("GameplayHUDScreen_Trythis")
				else nil
			local screenPart = if source ~= nil then source:FindFirstChild("Screen") else nil
			local feed = if screenPart ~= nil then screenPart:FindFirstChild("KillFeed") else nil
			if source == nil or not source:IsA("ScreenGui") or feed == nil or feed:GetAttribute("FeedStyle") ~= "Strip" then
				return -- not built yet
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(source :: ScreenGui, host)
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			kill(screen, 3, 2, "InkAK", 1)
			run(screen, 1, 2)
			local rows = stripView(screen).Rows
			t.expect(#rows).toBe(1)
			t.expect(rows[1].Right).toBeCloseTo(1889.7, 1e-3)
			t.expect(rows[1].Top).toBeCloseTo(217 + (tonumber(feed:GetAttribute("LeadInset")) or 0), 1e-2)
			screen:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("StripFeed bottom left (KillFeed FeedAnchor = BottomLeft, the FinalGameplayHUD)", function()
		local function feedOf(gui: ScreenGui): GuiObject
			return (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("KillFeed") :: GuiObject
		end

		t.it("(F1/F2, D1/D4) pure: left edge 41, the newest row's top 933.2 and bottom 961.5 (over the HP bar), the older rows 32.8 up; the Figma lengths x0.92", function()
			local left = StripFeed.BottomLeft :: any
			t.expect(left.Scale).toBe(0.92)
			t.expect(left.Left).toBe(41)
			t.expect(StripFeed.leftRowTop(0)).toBeCloseTo(933.216, 1e-9)
			t.expect(left.Height).toBeCloseTo(28.2624, 1e-9)
			t.expect(StripFeed.leftRowTop(0) + left.Height).toBeCloseTo(961.4784, 1e-9)
			t.expect(StripFeed.leftRowTop(0) + left.Height < 973.5).toBe(true) -- the HP bar's top (2026-10-18)
			t.expect(StripFeed.leftRowTop(1)).toBeCloseTo(933.216 - 32.844, 1e-9)
			t.expect(StripFeed.leftRowTop(4)).toBeCloseTo(933.216 - 4 * 32.844, 1e-9)
			t.expect(left.NameSize).toBeCloseTo(19.32, 1e-9)
			-- a kill: 16.56 | attacker | 6.44 | » 12.144 | 8.28 | victim | 16.56
			local kill1 = StripFeed.leftKillLayout(60, 50)
			t.expect(kill1.KillerX).toBeCloseTo(16.56, 1e-9)
			t.expect(kill1.ArrowX).toBeCloseTo(83, 1e-9)
			t.expect(kill1.VictimX).toBeCloseTo(103.424, 1e-9)
			t.expect(kill1.Width).toBeCloseTo(169.984, 1e-9)
			-- an event: 16.56 | player | 7.36 | words | 16.56
			local event = StripFeed.leftEventLayout(40, 160)
			t.expect(event.NameX).toBeCloseTo(16.56, 1e-9)
			t.expect(event.WordsX).toBeCloseTo(63.92, 1e-9)
			t.expect(event.Width).toBeCloseTo(240.48, 1e-9)
			-- the attacker comes in from 22.08 px left; a leaving row goes 40.48 px left
			local alpha, offset = StripFeed.slideLeft(0)
			t.expect(alpha).toBe(0)
			t.expect(offset).toBeCloseTo(-22.08, 1e-9)
			alpha, offset = StripFeed.slideLeft(0.2)
			t.expect(alpha).toBe(1)
			t.expect(offset).toBeCloseTo(0, 1e-9)
			t.expect(left.ExitSlide).toBeCloseTo(40.48, 1e-9)
			-- the switch: only "BottomLeft"
			local probe = Instance.new("Frame")
			t.expect(StripFeed.anchorOf(probe)).toBeNil()
			probe:SetAttribute("FeedAnchor", "BottomLeft")
			t.expect(StripFeed.anchorOf(probe)).toBe("BottomLeft")
			probe:SetAttribute("FeedAnchor", "TopRight")
			t.expect(StripFeed.anchorOf(probe)).toBeNil()
			probe:Destroy()
		end)

		t.it("(D3) the strips as drawn: dark #08080b at 88 % (no clear end), gold #ffe36b -> #ffb31a, red #ff5d67 -> #d41f35; the » cyan / dark / white; the shine band", function()
			local looks = StripFeed.LeftLooks :: any
			t.expect(same(StripFeed.sampleColor(looks.Normal.Colors, 0), Color3.fromHex("#08080b"))).toBe(true)
			t.expect(StripFeed.sample(looks.Normal.Alphas, 0)).toBeCloseTo(0.88, 1e-9)
			t.expect(StripFeed.sample(looks.Normal.Alphas, 1)).toBeCloseTo(0.88, 1e-9)
			t.expect(same(StripFeed.sampleColor(looks.Mine.Colors, 0), Color3.fromHex("#ffe36b"))).toBe(true)
			t.expect(same(StripFeed.sampleColor(looks.Mine.Colors, 1), Color3.fromHex("#ffb31a"))).toBe(true)
			t.expect(same(StripFeed.sampleColor(looks.Died.Colors, 0), Color3.fromHex("#ff5d67"))).toBe(true)
			t.expect(same(StripFeed.sampleColor(looks.Died.Colors, 1), Color3.fromHex("#d41f35"))).toBe(true)
			t.expect(same(StripFeed.ArrowColors.Normal, Color3.fromHex("#38d9ff"))).toBe(true)
			t.expect(same(StripFeed.ArrowColors.Mine, Color3.fromHex("#1d1230"))).toBe(true)
			t.expect(same(StripFeed.ArrowColors.Died, Color3.new(1, 1, 1))).toBe(true)
			t.expect(same(StripFeed.You, Color3.fromHex("#ffde36"))).toBe(true)
			-- the import's pictures: the strip and its fill always draw (today's strip stands in until they exist)
			t.expect(StripFeed.leftArt("Strip") ~= nil).toBe(true)
			t.expect(StripFeed.leftArt("Fill") ~= nil).toBe(true)
			t.expect(StripFeed.leftArt("Nothing")).toBeNil()
			-- the shine over a 200 px strip: clear, its triangle peaking at its middle, clear
			local band = StripFeed.bandKeys(50, 64.4, 200, 1)
			t.expect(#band).toBe(5)
			t.expect(band[1][1]).toBe(0)
			t.expect(band[1][2]).toBeCloseTo(1, 1e-9)
			t.expect(band[3][1]).toBeCloseTo(82.2 / 200, 1e-9)
			t.expect(band[3][2]).toBeCloseTo(1 - StripFeed.Motion.ShineAlpha, 1e-9)
			t.expect(band[5][1]).toBe(1)
			t.expect(band[5][2]).toBeCloseTo(1, 1e-9)
			-- half past the strip's left end: it starts at its peak; the times only grow
			local edge = StripFeed.bandKeys(-32.2, 64.4, 200, 1)
			t.expect(edge[1][2]).toBeCloseTo(1 - StripFeed.Motion.ShineAlpha, 1e-6)
			for index = 2, #edge do
				t.expect(edge[index][1] > edge[index - 1][1]).toBe(true)
			end
		end)

		t.it("(F2/F3, D1/D2/D4/D5) rows at x 41 over the HP bar, the newest at the bottom (y 933.2), the older ones up 32.8; FredokaOne; no gun; 5 rows for 8 s, leaving to the left", function()
			local host = Instance.new("Folder")
			local gui = leftCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template with a KillFeed")
				return
			end
			local saved = StripFeed.FontName
			StripFeed.FontName = "Barlow" -- (D2) the bottom-left feed is FredokaOne whatever new feeds start with
			local ok, built = pcall(GameplayScreen.new, { Gui = gui, Store = world() } :: any)
			StripFeed.FontName = saved
			if not ok then
				t.fail(tostring(built))
				return
			end
			local screen = built :: GameplayScreen.GameplayScreen
			local view = stripView(screen)
			t.expect(view.Anchor).toBe("BottomLeft")
			t.expect(view.Font).toBe("FredokaOne")
			for index = 1, 6 do
				kill(screen, 3, 2 * index, "InkAK", 1 + index * 0.05)
			end
			run(screen, 1.3, 2.6)
			local rows = stripView(screen).Rows
			t.expect(#rows).toBe(5)
			for index, row in rows do
				t.expect(row.Slot).toBe(index - 1)
				t.expect(row.Left).toBeCloseTo(41, 1e-3)
				t.expect(row.Top).toBeCloseTo(933.216 - 32.844 * (index - 1), 1e-3)
				t.expect(row.Bottom).toBeCloseTo(961.4784 - 32.844 * (index - 1), 1e-3)
				t.expect(row.Kind).toBe("Kill")
				t.expect(row.Gun).toBeNil() -- (D5) names and » only
				t.expect(row.Arrow).toBe(true)
			end
			t.expect(rows[1].Victim).toBe("JADE") -- the newest, at the bottom
			t.expect(rows[5].Victim).toBe("FROND") -- the first one (VEXA) was pushed out
			t.expect(rows[1].Drawn).toBe("OKKO \u{00BB} JADE")
			-- the names measured at the size Roblox draws them (whole px at the screen's scale), so the » follows them
			local scale = stripView(screen).Scale :: number
			local drawn = StripFeed.textPixels(19.32, scale) / scale
			local widths = StripFeed.leftKillLayout(StripFeed.textWidth("OKKO", drawn, "FredokaOne"), StripFeed.textWidth("JADE", drawn, "FredokaOne"))
			t.expect(rows[1].Width).toBeCloseTo(widths.Width, 1e-6)
			local newest = rowNamed(gui, rows[1].Name) :: any
			t.expect(string.find(newest.Killer.Text.FontFace.Family, "FredokaOne", 1, true) ~= nil).toBe(true)
			t.expect((newest.Gun :: Frame):FindFirstChild("WeaponView")).toBeNil()
			t.expect((newest.Splat :: ImageLabel).Visible).toBe(false)
			t.expect((newest.Pictogram :: Frame).Visible).toBe(false)
			-- 8 s after it arrived a row slides left (at most 40.5 px) and fades, then hides
			run(screen, 2.6, 9.32)
			t.expect(#screen:Inspect().Feed).toBe(0)
			local slid = false
			run(screen, 9.32, 9.5, function()
				for _, row in stripView(screen).Rows do
					if row.Leaving then
						t.expect(row.Left <= 41 + 1e-3).toBe(true)
						t.expect(row.Left >= 41 - 40.48 - 1e-3).toBe(true)
						slid = slid or row.Left < 40
					end
				end
			end)
			t.expect(slid).toBe(true)
			run(screen, 9.5, 9.8)
			t.expect(#stripView(screen).Rows).toBe(0)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("(F1/F2) a new row wipes in from its left edge (a clip), the attacker slides in from the left, the » pops 0 -> 1.3 -> 1, the victim stamps, one shine; the older rows step up", function()
			local host = Instance.new("Folder")
			local gui = leftCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template with a KillFeed")
				return
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			kill(screen, 3, 2, "InkAK", 1)
			run(screen, 1, 2)
			local first = stripView(screen).Rows[1]
			t.expect(first.Top).toBeCloseTo(933.216, 1e-3)
			kill(screen, 5, 4, "InkSniper", 2)
			local newest = stripView(screen).Rows[1]
			local row = rowNamed(gui, newest.Name) :: any
			t.expect(newest.Victim).toBe("FROND")
			t.expect(newest.TargetTop).toBeCloseTo(933.216, 1e-9)
			-- 0.1 s in: it sits in the bottom slot (it landed there); the clip shows the strip's left part, the pictures in
			-- it keep the whole strip's size
			run(screen, 2, 2.1)
			t.expect(stripView(screen).Rows[1].Top).toBeCloseTo(933.216, 1e-3)
			local clip = row.Clip :: Frame
			t.expect(clip.ClipsDescendants).toBe(true)
			t.expect(clip.AnchorPoint.X).toBe(0)
			t.expect(clip.Position.X.Scale).toBe(0)
			t.expect(clip.Size.X.Scale > 0.5 and clip.Size.X.Scale < 1).toBe(true)
			-- the strip picture keeps its box around the whole strip (the import's art reaches a little past or inside it)
			local body = clip:FindFirstChild("Body") :: ImageLabel
			local out = ((StripFeed.leftArt("Strip") :: any).Out) :: any
			local seen = newest.Width * clip.Size.X.Scale -- design px the clip shows
			t.expect((body.Position.X.Scale - body.Size.X.Scale / 2) * seen).toBeCloseTo(-out.Left * 0.92, 1e-2)
			t.expect(body.Size.X.Scale * seen).toBeCloseTo(newest.Width + (out.Left + out.Right) * 0.92, 1e-2)
			-- the » is the import's picture once it exists, else a glyph
			local mark = (row.Arrow :: Frame):FindFirstChildWhichIsA("GuiObject")
			t.expect(mark ~= nil and mark.Name).toBe(if StripFeed.leftArt("Arrow") ~= nil then "Art" else "Glyph")
			local early = (row.Killer :: Frame).Position.X.Scale
			t.expect(row.Victim.Stamp.Scale).toBeCloseTo(1.35, 1e-4) -- the victim waits (+0.18 s)
			-- the » pops past 1 (peak 1.3) and settles; the shine crosses once; the first row steps up a slot, never past it
			local peak, shined, top = 0, false, math.huge
			run(screen, 2.1, 3, function()
				local arrow = row.Arrow :: Frame
				if arrow.Visible then
					peak = math.max(peak, (arrow:FindFirstChild("Pop") :: UIScale).Scale)
				end
				shined = shined or (clip:FindFirstChild("Sheen") :: ImageLabel).Visible
				for _, item in stripView(screen).Rows do
					if item.Name == first.Name then
						t.expect(item.Top >= 933.216 - 32.844 - 1e-3).toBe(true)
						t.expect(item.Top <= top + 1e-3).toBe(true)
						top = item.Top
					end
				end
			end)
			t.expect(peak > 1.25 and peak <= 1.3 + 1e-4).toBe(true)
			t.expect(shined).toBe(true)
			t.expect(top).toBeCloseTo(933.216 - 32.844, 1e-2)
			t.expect(((row.Arrow :: Frame):FindFirstChild("Pop") :: UIScale).Scale).toBeCloseTo(1, 1e-4)
			t.expect((clip:FindFirstChild("Sheen") :: ImageLabel).Visible).toBe(false)
			t.expect(clip.Size.X.Scale).toBeCloseTo(1, 1e-6)
			t.expect(row.Victim.Stamp.Scale).toBeCloseTo(1, 1e-4)
			t.expect((row.Killer :: Frame).Position.X.Scale > early).toBe(true) -- it came in from the left
			screen:Destroy()
			host:Destroy()
		end)

		t.it("(F4, D3/D5) gold strip for the viewer's splat (dark names and »), red for the viewer splatted (white), dark with team-ink names and a cyan » else, the viewer's own name yellow; the pops hold the left edge", function()
			local host = Instance.new("Folder")
			local gui = leftCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template with a KillFeed")
				return
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			kill(screen, 1, 2, "InkShotgun", 1) -- the viewer's splat
			kill(screen, 2, 1, "InkSniper", 1) -- the viewer splatted
			kill(screen, 3, 4, "InkAK", 1) -- a teammate's splat
			local popped: { [string]: boolean } = {}
			run(screen, 1, 1.25, function()
				for _, item in stripView(screen).Rows do
					if item.Pop > 1.03 then
						popped[item.Look] = true
						t.expect(item.Left).toBeCloseTo(41, 1e-3) -- popped about its left edge
					end
				end
			end)
			t.expect(popped.Mine).toBe(true)
			t.expect(popped.Died).toBe(true)
			t.expect(popped.Normal).toBeNil()
			local byLook: { [string]: any } = {}
			for _, item in stripView(screen).Rows do
				byLook[item.Look] = item
			end
			local function gradientOf(look: string): UIGradient
				local row = rowNamed(gui, byLook[look].Name) :: any
				return (row.Clip.Body :: ImageLabel):FindFirstChildOfClass("UIGradient") :: UIGradient
			end
			local gold, red, dark = rowNamed(gui, byLook.Mine.Name) :: any, rowNamed(gui, byLook.Died.Name) :: any, rowNamed(gui, byLook.Normal.Name) :: any
			-- gold: #ffe36b -> #ffb31a, solid; dark names without an outline, a dark »
			t.expect(same(gradientOf("Mine").Color.Keypoints[1].Value, Color3.fromHex("#ffe36b"))).toBe(true)
			t.expect(same(lastKey(gradientOf("Mine").Color), Color3.fromHex("#ffb31a"))).toBe(true)
			t.expect(lastKey(gradientOf("Mine").Transparency)).toBeCloseTo(0, 1e-3)
			t.expect(same(gold.Killer.Text.TextColor3, Color3.fromHex("#1d1230"))).toBe(true)
			t.expect(same(gold.Victim.Text.TextColor3, Color3.fromHex("#1d1230"))).toBe(true)
			t.expect((gold.Killer.Text.UIStroke :: UIStroke).Transparency).toBeCloseTo(1, 1e-3)
			t.expect(gold.Killer.Shadow.Visible).toBe(false)
			t.expect(same(byLook.Mine.ArrowColor, Color3.fromHex("#1d1230"))).toBe(true)
			t.expect(byLook.Mine.Glow).toBe(StripFeed.leftArt("Glow") ~= nil) -- once the import's glow exists
			-- red: #ff5d67 -> #d41f35; white names, a white »
			t.expect(same(lastKey(gradientOf("Died").Color), Color3.fromHex("#d41f35"))).toBe(true)
			t.expect(same(red.Killer.Text.TextColor3, Color3.new(1, 1, 1))).toBe(true)
			t.expect(same(red.Victim.Text.TextColor3, Color3.new(1, 1, 1))).toBe(true)
			t.expect(same(byLook.Died.ArrowColor, Color3.new(1, 1, 1))).toBe(true)
			t.expect(byLook.Died.Glow).toBe(false)
			-- a teammate's splat: #08080b at 88 % all along; the names in their team inks (lightened), a black outline, a cyan »
			t.expect(same(lastKey(gradientOf("Normal").Color), Color3.fromHex("#08080b"))).toBe(true)
			t.expect(gradientOf("Normal").Transparency.Keypoints[1].Value).toBeCloseTo(0.12, 1e-3)
			t.expect(lastKey(gradientOf("Normal").Transparency)).toBeCloseTo(0.12, 1e-3)
			t.expect(same(dark.Killer.Text.TextColor3, PINK:Lerp(Color3.new(1, 1, 1), 0.25))).toBe(true)
			t.expect(same(dark.Victim.Text.TextColor3, LIME:Lerp(Color3.new(1, 1, 1), 0.25))).toBe(true)
			t.expect(same((dark.Killer.Text.UIStroke :: UIStroke).Color, Color3.new(0, 0, 0))).toBe(true)
			t.expect(same(byLook.Normal.ArrowColor, Color3.fromHex("#38d9ff"))).toBe(true)
			-- (D5) no gun on any row
			for _, row in { gold, red, dark } do
				t.expect((row.Splat :: ImageLabel).Visible).toBe(false)
				t.expect((row.Gun :: Frame):FindFirstChild("WeaponView")).toBeNil()
			end
			-- the pops settle at the left edge
			run(screen, 1.25, 1.8)
			for _, item in stripView(screen).Rows do
				t.expect(item.Pop).toBeCloseTo(1, 1e-4)
				t.expect(item.Left).toBeCloseTo(41, 1e-3)
			end
			-- (D3) the viewer's own name on a dark row is yellow (an event row: a flag the viewer took); no » on events
			t.expect(screen:OnFeedEvent({ Kind = "Flag", Id = "FlagTaken", CombatantId = 1, TeamId = 1, FlagTeamId = 2 }, 2)).toBe(true)
			run(screen, 2, 2.5)
			local event = stripView(screen).Rows[1]
			t.expect(event.Kind).toBe("Event")
			t.expect(same(event.KillerColor, Color3.fromHex("#ffde36"))).toBe(true)
			t.expect(same(event.VictimColor, Color3.fromHex("#c8cad0"))).toBe(true)
			t.expect(event.Arrow).toBe(false)
			t.expect(event.Left).toBeCloseTo(41, 1e-3)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("(F2) a sixth row pushes the oldest out: it rises one slot past the top as it slides left and fades", function()
			local host = Instance.new("Folder")
			local gui = leftCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template with a KillFeed")
				return
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			for index = 1, 5 do
				kill(screen, 3, 2 * index, "InkAK", 1)
			end
			run(screen, 1, 2)
			local rows = stripView(screen).Rows
			t.expect(#rows).toBe(5)
			local oldest = rows[5]
			t.expect(oldest.Slot).toBe(4)
			kill(screen, 5, 12, "InkAK", 2)
			local seen, rose = false, false
			run(screen, 2, 2.3, function()
				for _, item in stripView(screen).Rows do
					if item.Name == oldest.Name then
						seen = true
						t.expect(item.Leaving).toBe(true)
						t.expect(item.Slot).toBe(5)
						t.expect(item.TargetTop).toBeCloseTo(933.216 - 5 * 32.844, 1e-9)
						t.expect(item.Top <= oldest.Top + 1e-3).toBe(true)
						t.expect(item.Left <= 41 + 1e-3).toBe(true)
						rose = rose or item.Top < oldest.Top - 1
					end
				end
			end)
			t.expect(seen).toBe(true)
			t.expect(rose).toBe(true)
			run(screen, 2.3, 2.6)
			local after = stripView(screen).Rows
			t.expect(#after).toBe(5)
			for _, item in after do
				t.expect(item.Name ~= oldest.Name).toBe(true)
			end
			screen:Destroy()
			host:Destroy()
		end)

		t.it("LeadInset does not move the bottom-left rows", function()
			local host = Instance.new("Folder")
			local gui = leftCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template with a KillFeed")
				return
			end
			feedOf(gui):SetAttribute("LeadInset", 52)
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			kill(screen, 3, 2, "InkAK", 1)
			run(screen, 1, 2)
			local view = stripView(screen)
			t.expect(view.Inset).toBe(0)
			t.expect(view.InsetTarget).toBe(0)
			t.expect(view.Rows[1].Top).toBeCloseTo(933.216, 1e-3)
			t.expect(view.Rows[1].TargetTop).toBeCloseTo(933.216, 1e-9)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("(D29) on touch the rows ride KillFeed to its TouchPosition (LeftFrame): top right under the tag counter; back on PC", function()
			local host = Instance.new("Folder")
			local gui = leftCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template with a KillFeed")
				return
			end
			local feed = feedOf(gui)
			local spot = StripFeed.LeftFrame
			feed.Position = spot.Position -- as the Final template places it
			feed:SetAttribute("TouchPosition", spot.TouchPosition)
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			for index = 1, 5 do
				kill(screen, 3, 2 * index, "InkAK", 1)
			end
			runOn(screen, "KeyboardMouse", 1, 2)
			local pc = stripView(screen)
			-- the frame's bottom-left corner on the rows' (its 380 x 104 kept)
			t.expect(pc.Frame.X).toBeCloseTo(41, 1e-3)
			t.expect(pc.Frame.Y + pc.Frame.H).toBeCloseTo(961.4784, 1e-3)
			t.expect(pc.Frame.W).toBeCloseTo(spot.Size.X, 1e-3)
			t.expect(pc.Rows[1].ScreenLeft).toBeCloseTo(41, 1e-3)
			t.expect(pc.Rows[1].ScreenBottom).toBeCloseTo(961.4784, 1e-3)
			runOn(screen, "Touch", 2, 2.2)
			t.expect(feed.Position.X.Scale).toBeCloseTo(spot.TouchPosition.X.Scale, 1e-6)
			t.expect(feed.Position.Y.Scale).toBeCloseTo(spot.TouchPosition.Y.Scale, 1e-6)
			local touch = stripView(screen)
			t.expect(#touch.Rows).toBe(5)
			-- in the 1920 design: the frame's centre at 0.9145 x 1920 (on a 19.5:9 phone, 390 px from its right edge)
			t.expect(touch.Rows[1].ScreenLeft).toBeCloseTo(spot.TouchPosition.X.Scale * 1920 - 190, 1e-2)
			t.expect(touch.Rows[1].ScreenBottom).toBeCloseTo(291.4784, 1e-2)
			t.expect(touch.Rows[5].ScreenTop > 52.68 + 55.68).toBe(true) -- under the tag counter (Figma y 52.7, 55.7 tall)
			for _, row in touch.Rows do
				t.expect(row.ScreenLeft + row.Width <= 1920).toBe(true)
			end
			runOn(screen, "KeyboardMouse", 2.2, 2.4)
			t.expect(stripView(screen).Rows[1].ScreenLeft).toBeCloseTo(41, 1e-3)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("without FeedAnchor (or with another value) the strip feed is today's top-right one: no clip, no », right edge 1889.7", function()
			local host = Instance.new("Folder")
			for _, value in { "", "TopRight" } do
				local gui = stripCopy(host)
				if gui == nil then
					t.fail("no GameplayHUDScreen template with a KillFeed")
					return
				end
				if value ~= "" then
					feedOf(gui):SetAttribute("FeedAnchor", value)
				end
				local screen = GameplayScreen.new({ Gui = gui, Store = world() })
				kill(screen, 3, 2, "InkAK", 1)
				run(screen, 1, 2)
				local view = stripView(screen)
				t.expect(view.Anchor).toBeNil()
				t.expect(view.Frame).toBeNil()
				local row = view.Rows[1]
				t.expect(row.Right).toBeCloseTo(1889.7, 1e-3)
				t.expect(row.Top).toBeCloseTo(217, 1e-3)
				t.expect(row.Left).toBeNil()
				t.expect(row.Killer).toBe("OKKO")
				local strip = rowNamed(gui, row.Name) :: Instance
				t.expect(strip:FindFirstChild("Clip")).toBeNil()
				t.expect(strip:FindFirstChild("Arrow")).toBeNil()
				t.expect(strip:FindFirstChild("Body") ~= nil).toBe(true)
				screen:Destroy()
				gui:Destroy()
			end
			host:Destroy()
		end)

		t.it("the Final template (when it exists) binds a bottom-left strip feed over its HP bar, with a touch place top right", function()
			local folder = templates()
			if folder == nil then
				return
			end
			local live = folder:FindFirstChild("GameplayHUDScreen")
			local drafts = folder:FindFirstChild("Drafts")
			local source: Instance? = if live ~= nil and live:GetAttribute("Design") == "Final" then live elseif drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_Final") else nil
			local screenPart = if source ~= nil then source:FindFirstChild("Screen") else nil
			local feed = if screenPart ~= nil then screenPart:FindFirstChild("KillFeed") else nil
			if source == nil or not source:IsA("ScreenGui") or feed == nil or feed:GetAttribute("FeedAnchor") ~= "BottomLeft" then
				return -- not built yet
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(source :: ScreenGui, host)
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			kill(screen, 3, 2, "InkAK", 1)
			run(screen, 1, 2)
			local view = stripView(screen)
			t.expect(view.Anchor).toBe("BottomLeft")
			local row = view.Rows[1]
			t.expect(row.Left).toBeCloseTo(41, 1e-3)
			t.expect(row.Bottom).toBeCloseTo(961.4784, 1e-3)
			local root = gui:FindFirstChild("Screen") :: Instance
			local hp = root:FindFirstChild("Player")
			if hp ~= nil and hp:IsA("GuiObject") then
				t.expect(row.ScreenBottom <= StripFeed.designRect(hp, root, 1920, 1080).Y + 1e-3).toBe(true)
			end
			local touch = feed:GetAttribute("TouchPosition")
			t.expect(typeof(touch)).toBe("UDim2")
			if typeof(touch) == "UDim2" then
				t.expect(touch.X.Scale > 0.7).toBe(true)
				t.expect(touch.Y.Scale < 0.35).toBe(true)
			end
			screen:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("GameplayScreen hooks for the Trythis parts", function()
		t.it("OnRefused reaches the crosshair rig's Refused once per moment; a rig without it is left alone", function()
			local host = Instance.new("Folder")
			local gui = stripCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			local any = screen :: any
			local real = any._rig
			local calls: { number } = {}
			any._rig = {
				Refused = function(_self: any, now: number)
					table.insert(calls, now)
				end,
			}
			t.expect(screen:OnRefused(1)).toBe(true)
			t.expect(screen:OnRefused(1 + GameplayScreen.RefusedRepeat / 2)).toBe(false) -- the warning a frame later
			t.expect(screen:OnRefused(1.5)).toBe(true)
			t.expect(calls).toEqual({ 1, 1.5 })
			any._rig = {}
			t.expect(screen:OnRefused(3)).toBe(false)
			any._rig = nil
			t.expect(screen:OnRefused(4)).toBe(false)
			any._rig = real
			screen:Destroy()
			host:Destroy()
		end)

		t.it("MapStyle = Round: no pose parts or shine on the map card (GameplayHUDNew moves it); Design = Trythis: no KeyBar pose", function()
			local host = Instance.new("Folder")
			local folder = templates()
			local source = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
			if source == nil or not source:IsA("ScreenGui") then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local function bind(round: boolean, trythis: boolean): (ScreenGui, GameplayScreen.GameplayScreen)
				local gui = ScreenCloner.CloneScreen(source :: ScreenGui, host)
				gui:SetAttribute("Redesign", true)
				gui:SetAttribute("Design", if trythis then "Trythis" else nil)
				local minimap = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("Minimap")
				if minimap ~= nil then
					minimap:SetAttribute("MapStyle", if round then "Round" else nil)
				end
				return gui, GameplayScreen.new({ Gui = gui, Store = world() })
			end
			local plainGui, plain = bind(false, false)
			local roundGui, round = bind(true, true)
			local function part(gui: ScreenGui, path: string): Instance?
				local node: Instance? = gui:FindFirstChild("Screen")
				for name in string.gmatch(path, "[^%.]+") do
					node = if node ~= nil then node:FindFirstChild(name) else nil
				end
				return node
			end
			local plainMap = part(plainGui, "Minimap")
			local roundMap = part(roundGui, "Minimap")
			if plainMap ~= nil and roundMap ~= nil then
				t.expect(plainMap:FindFirstChild("HudMotion") ~= nil).toBe(true) -- today's card: posed by the aim area
				t.expect(roundMap:FindFirstChild("HudMotion")).toBeNil()
				t.expect(roundMap:FindFirstChild("CardShine")).toBeNil()
				-- the mount is unchanged: into MapScreen.MapClip when there is one, else MapScreen / the card
				local content = Instance.new("Frame")
				content.Name = "InkMinimap"
				round:MountMinimap(content)
				t.expect(content:IsDescendantOf(roundMap)).toBe(true)
				local clip = part(roundGui, "Minimap.MapScreen.MapClip")
				if clip ~= nil then
					t.expect(content.Parent).toBe(clip)
				end
				round:MountMinimap(nil)
				content:Destroy()
			end
			local plainBar = part(plainGui, "KeyBar")
			local roundBar = part(roundGui, "KeyBar")
			if plainBar ~= nil and roundBar ~= nil then
				t.expect(plainBar:FindFirstChild("HudMotion") ~= nil).toBe(true)
				t.expect(roundBar:FindFirstChild("HudMotion")).toBeNil()
			end
			run(round, 1, 1.2) -- steps without the parts
			plain:Destroy()
			round:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("MatchHud hooks for the Trythis parts", function()
		t.it("specialEdges: a teammate's SpecialReady turning true, once; never the viewer, an enemy or a first sight", function()
			local store = world()
			local seen: { [number]: boolean } = {}
			store:ApplyAttribute(3, ATTR.SpecialReady, true) -- ready before it was ever seen
			t.expect(MatchHud.specialEdges(store, seen, 1, 1)).toEqual({})
			store:ApplyAttribute(5, ATTR.SpecialReady, true) -- a teammate
			store:ApplyAttribute(4, ATTR.SpecialReady, true) -- an enemy
			store:ApplyAttribute(1, ATTR.SpecialReady, true) -- the viewer (the prompt pill shows it)
			t.expect(MatchHud.specialEdges(store, seen, 1, 1)).toEqual({ 5 })
			t.expect(MatchHud.specialEdges(store, seen, 1, 1)).toEqual({}) -- the same value again
			store:ApplyAttribute(5, ATTR.SpecialReady, false)
			t.expect(MatchHud.specialEdges(store, seen, 1, 1)).toEqual({})
			store:ApplyAttribute(5, ATTR.SpecialReady, true)
			t.expect(MatchHud.specialEdges(store, seen, 1, 1)).toEqual({ 5 })
			store:ApplyAttribute(7, ATTR.SpecialReady, true)
			t.expect(MatchHud.specialEdges(store, seen, 1, 0)).toEqual({}) -- no team: no rows
		end)

		t.it("event rows reach the strip feed; NO INK / RELOAD shakes the rig; Lobby / SubWeapon actions; the Lobby row's state", function()
			local folder = templates()
			local source = if folder ~= nil then folder:FindFirstChild(SCREENS.GameplayHUDScreen) else nil
			if source == nil or not source:IsA("ScreenGui") then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local host = Instance.new("Folder")
			local ui = {
				Guis = {} :: { [string]: ScreenGui },
				Ready = Signal.new(),
				Bound = Signal.new(),
				WaitFor = function(self: any, name: string): ScreenGui?
					return self.Guis[name]
				end,
				Get = function(self: any, name: string): ScreenGui?
					return self.Guis[name]
				end,
				IsReady = function(): boolean
					return true
				end,
				Show = function(self: any, name: string): boolean
					local gui = self.Guis[name]
					if gui ~= nil then
						gui.Enabled = true
					end
					return gui ~= nil
				end,
				Hide = function(self: any, name: string): boolean
					local gui = self.Guis[name]
					if gui ~= nil then
						gui.Enabled = false
					end
					return gui ~= nil
				end,
				SetDefaultSelection = function() end,
			}
			local gui = stripCopy(host) :: ScreenGui
			ui.Guis[SCREENS.GameplayHUDScreen] = gui
			local root = Instance.new("Folder")
			local preview = Bindings.ensurePreviewFolder(root)
			local combatants = preview:FindFirstChild(Keys.Instances.CombatantsFolder) :: Folder
			local function record(id: number, attributes: { [string]: any }): Folder
				local entry = Instance.new("Folder")
				entry.Name = tostring(id)
				for name, value in attributes do
					entry:SetAttribute(name, value)
				end
				entry.Parent = combatants
				return entry
			end
			local me = record(1, { [ATTR.DisplayName] = "Me", [ATTR.TeamId] = 1, [ATTR.Alive] = true, [ATTR.HP] = 200, [ATTR.MaxHP] = 200, [ATTR.Ammo] = 9, [ATTR.MagSize] = 12 })
			local mate = record(3, { [ATTR.DisplayName] = "OKKO", [ATTR.TeamId] = 1, [ATTR.Alive] = true, [ATTR.SpecialId] = "TidalSlam", [ATTR.SpecialReady] = false })
			local foe = record(2, { [ATTR.DisplayName] = "FROND", [ATTR.TeamId] = 2, [ATTR.Alive] = true, [ATTR.SpecialId] = "InkTempest", [ATTR.SpecialReady] = false })
			local player = preview:FindFirstChild("Player") :: Folder
			player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
			player:SetAttribute(Keys.PlayerAttributes.Deployed, true)
			local match = preview:FindFirstChild("Match") :: Folder
			match:SetAttribute(Keys.MatchAttributes.MatchId, "m1")
			match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
			local pressed, released = Signal.new(), Signal.new()
			local presses, releases = 0, 0
			pressed:Connect(function()
				presses += 1
			end)
			released:Connect(function()
				releases += 1
			end)
			local hud = MatchHud.new({
				AutoStep = false,
				Source = Bindings.preview(preview),
				UiScreens = ui,
				Input = { SubWeaponPressed = pressed, SubWeaponReleased = released },
			})
			for _ = 1, 120 do
				if hud:Inspect().Ready then
					break
				end
				task.wait()
			end
			task.wait()
			hud:Step(1 / 60)
			local function feed(): { string }
				local view = hud:Inspect().Gameplay
				return if view ~= nil then view.Feed else {}
			end
			t.expect(feed()).toEqual({})
			-- a teammate's special becomes ready (an enemy's too: no row for it); the same value again: nothing new
			mate:SetAttribute(ATTR.SpecialReady, true)
			foe:SetAttribute(ATTR.SpecialReady, true)
			task.wait()
			hud:Step(1 / 60)
			t.expect(feed()).toEqual({ "OKKO TIDAL SLAM READY" })
			mate:SetAttribute(ATTR.SpecialReady, true)
			task.wait()
			hud:Step(1 / 60)
			t.expect(feed()).toEqual({ "OKKO TIDAL SLAM READY" })
			-- a CTF flag banner (sent twice): one row; the call-out path still runs
			local events = preview:FindFirstChild("Events") :: BindableEvent
			local banner = { Kind = "Banner", Text = "FLAG TAKEN!", Data = { Id = "FlagTaken", Text = "FLAG TAKEN!", TeamId = 2, CombatantId = 2, FlagTeamId = 1 } }
			events:Fire("Notify", banner)
			events:Fire("Notify", banner)
			task.wait()
			hud:Step(1 / 60)
			t.expect(feed()).toEqual({ "OKKO TIDAL SLAM READY", "FROND TOOK YOUR FLAG" })
			-- RELOAD raised (an empty magazine, no reload running): the crosshair rig's Refused
			local gameplay = (hud :: any)._screens.Gameplay
			local rig = if gameplay ~= nil then gameplay._rig else nil
			if rig ~= nil then
				local refusals = 0
				rig.Refused = function(_self: any, _now: number)
					refusals += 1
				end
				me:SetAttribute(ATTR.Ammo, 0)
				task.wait()
				hud:Step(1 / 60)
				hud:Step(1 / 60)
				t.expect(refusals).toBe(1)
				rig.Refused = nil
			end
			-- GameplayHUDNew gets the Lobby row's state (the pair GameplayScreen:SetLobby gets)
			local hudNew = (hud :: any)._screens.GameplayNew
			if hudNew ~= nil then
				local info: any = nil
				local step = hudNew.Step
				hudNew.Step = function(self: any, stepFrame: any, stepInfo: any)
					info = stepInfo
					return step(self, stepFrame, stepInfo)
				end
				hud:Step(1 / 60)
				hudNew.Step = nil
				t.expect(info ~= nil).toBe(true)
				if info ~= nil then
					t.expect(type(info.LobbyText)).toBe("string")
					t.expect(type(info.LobbyTone)).toBe("string")
				end
			end
			-- the key hints' clicks: SubWeapon = a tap of G (pressed, then released), Lobby = the lobby-leave request
			local actions = MatchHud.hudNewActions(hud)
			t.expect(type(actions.Lobby)).toBe("function")
			t.expect(type(actions.SubWeapon)).toBe("function")
			t.expect(type(actions.Settings)).toBe("function")
			t.expect(type(actions.Board)).toBe("function")
			actions.SubWeapon()
			task.wait(0.12)
			t.expect(presses).toBe(1)
			t.expect(releases).toBe(1)
			actions.Lobby()
			local history = hud:Inspect().History
			t.expect(table.find(history, "lobby:send") ~= nil).toBe(true)
			t.expect(table.find(history, "event:special:3") ~= nil).toBe(true)
			t.expect(table.find(history, "event:FlagTaken") ~= nil).toBe(true)
			hud:Destroy()
			root:Destroy()
			host:Destroy()
		end)
	end)
end
