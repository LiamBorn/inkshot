--!strict
-- Hud/FinalCoins (2026-10-21, FinalGameplayHUD build, coins piece; reference/final_gameplay_hud/PLAN.md §8 M5-M7 + §9
-- B1-B5, build/CONTRACT.md, build/coins/CHANGES.md): GameplayHUDNew.Final.Coins on a fake Screen tree (no parts: all
-- built at runtime; the parts as the Figma import draws them; and copies of the real parts: the live Final template's) —
-- the pure curves; M5 / B1-B4 the flying coins, the pill's slide and its yellow count (D18-D20); B5 coins granted
-- mid-match; the payout fold (D18); M6 every line's coins; M7 the open map; D29 phones; Reset / Destroy; the screen's
-- own fades (UiScreens Transitions: no writes while one runs, healed at the next quiet Step). (2026-10-28, old HUD
-- cleanup stage 3: build/cleanup/strip/stage3/NOTES_COINS.md) the orange coin line is gone, and its cases (M1-M4, the
-- layout and words, GooFx, the names, the authored looks, the shades) with it: the coin feed is a hidden box whose parts
-- stay as drawn, and a template without Style = "XP" gets the XP style (its case). Detached, non-archivable trees: the
-- place is only read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local FinalFolder = MatchHudFolder.Screens.GameplayHUDNew.Final
local Store = require(MatchHudFolder.Store)
local Coins = require(FinalFolder.Coins)

local ATTR = Keys.CombatantAttributes
local PINK = Color3.fromHex("#fd3ae4")
local LIME = Color3.fromHex("#a2f00c")
local NAMES = { "Liam", "VEXA", "OKKO", "FROND" }
local SPLAT = { Kind = "Splat", Label = "Eliminated", Amount = 5 }
local HEADSHOT = { Kind = "Headshot", Label = "Headshot", Amount = 3 }
local DOMINATING = { Kind = "Dominating", Label = "Dominating!", Amount = 5 }
local ASSIST = { Kind = "Assist", Label = "Assisting", Amount = 3 }
local T0 = 100
-- (2026-10-28, old HUD cleanup stage 3) a line's coins leave this long after it lands, on every template: Clear (0.1
-- without a Screen.XPFeed) + XPFlyAfter, the XP lines' timing
local LEAVE = 0.1 + Coins.XPFlyAfter

-- 4 players: the viewer is 1 (pink, team 1); even ids lime (team 2)
local function world(): any
	local store = Store.new()
	store:SetTeam(1, "Pink", PINK)
	store:SetTeam(2, "Lime", LIME)
	for id, name in NAMES do
		store:ApplyAttribute(id, ATTR.DisplayName, name)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store.Match.MatchId = "match-1"
	store.Profile = { Level = 3, Currency = 100460 }
	return store
end

local function splatOf(victim: number): { [string]: any }
	return { VictimId = victim, KillerId = 1, AssistIds = {}, SourceKind = "Weapon", Headshot = false, Position = Vector3.zero, ServerTime = 0 }
end

-- a detached ScreenGui with an empty 1920 x 1080 Screen (the Final template's root)
local function host(): (ScreenGui, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = "FinalCoinsSpec"
	gui.Archivable = false
	local screen = Instance.new("Frame")
	screen.Name = "Screen"
	screen.AnchorPoint = Vector2.new(0.5, 0.5)
	screen.Position = UDim2.fromScale(0.5, 0.5)
	screen.Size = UDim2.fromScale(1, 1)
	screen.BackgroundTransparency = 1
	screen:SetAttribute("DW", 1920)
	screen:SetAttribute("DH", 1080)
	screen.Parent = gui
	return gui, screen
end

-- the parts as the Figma import draws them (Drafts.FinalGameplayHUDScreen_Import, 10-21): the CoinFeed box 288 x 220.8
-- with the plate (the Unit) overflowing it, picture layers, Amount / Reason as Frames holding Shadow + Text, Bonus1-3,
-- Hist1-2 as CanvasGroups; the Currency box 265 x 52.8 with Panel, Gloss, CoinBack, Coin and a scaled Amount (no Shine)
local GLOSS_BASE = 0.6
local function importTree(screen: Instance)
	local function frame(name: string, parent: Instance, cx: number, cy: number, w: number, h: number, class: string?): GuiObject
		local f = Instance.new((class or "Frame") :: any) :: GuiObject
		f.Name = name
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(cx, cy)
		f.Size = UDim2.fromScale(w, h)
		f.BackgroundTransparency = 1
		f.Parent = parent
		return f
	end
	local function text(name: string, parent: Instance, cx: number, cy: number, w: number, h: number, color: string, words: string)
		local box = frame(name, parent, cx, cy, w, h)
		for _, entry in { { "Shadow", "#0a0a12", 0.5586, 1 }, { "Text", color, 0.5, 2 } } do
			local label = frame(entry[1] :: string, box, 0.5, entry[3] :: number, 1, 1, "TextLabel") :: TextLabel
			label.TextColor3 = Color3.fromHex(entry[2] :: string)
			label.TextScaled = true
			label.Text = words
			label.ZIndex = entry[4] :: number
			label:SetAttribute("FitLine", true)
			local stroke = Instance.new("UIStroke")
			stroke:SetAttribute("BaseThickness", 3)
			stroke.Parent = label
		end
	end
	local function line(parent: Instance)
		frame("Coin", parent, 0.1, 0.5, 0.2, 1, "ImageLabel")
		text("Amount", parent, 0.33, 0.5, 0.3, 0.9, "#ffde36", "75")
		text("Reason", parent, 0.8, 0.5, 0.9, 0.6, "#ffffff", "Regicide!")
	end
	local feed = frame("CoinFeed", screen, 963.8 / 1920, 791 / 1080, 288 / 1920, 220.8 / 1080)
	local unit = frame("Unit", feed, 0.4903, 0.0901, 1.2292, 0.4031)
	local plate = frame("Plate", unit, 0.5, 0.5, 1, 1)
	for i, name in { "Outline", "Body", "Bar", "Waves", "BarLine", "Gloss" } do
		local layer = frame(name, plate, 0.49, 0.55, 0.97, 0.9, "ImageLabel") :: ImageLabel
		layer.ZIndex = 5 + i
		if name == "Gloss" then
			layer.ImageTransparency = GLOSS_BASE
		end
	end
	for i = 1, 5 do
		frame("Drop" .. i, plate, 0.2 * i - 0.05, 0.1, 0.05, 0.15, "ImageLabel").ZIndex = i
	end
	frame("Coin", unit, 0.1511, 0.4888, 0.1271, 0.5056, "ImageLabel")
	text("Amount", unit, 0.3305, 0.4764, 0.2203, 0.5022, "#ffde36", "915")
	text("Reason", unit, 0.6955, 0.4865, 0.4859, 0.3169, "#ffffff", "Tagged Eva!")
	for i = 1, 3 do
		line(frame("Bonus" .. i, feed, 0.46, 0.15 + 0.16 * i, 0.6, 0.145))
	end
	for i = 1, 2 do
		line(frame("Hist" .. i, feed, 0.44, 0.6 + 0.16 * i, 0.8, 0.16, "CanvasGroup"))
	end
	local cur = frame("Currency", screen, 1754.1 / 1920, 540.1 / 1080, 265 / 1920, 52.8 / 1080)
	frame("Panel", cur, 0.5389, 0.5019, 0.8792, 1.0227, "ImageLabel")
	frame("Gloss", cur, 0.5706, 0.4981, 0.8604, 0.9848, "ImageLabel").ZIndex = 2
	frame("CoinBack", cur, 0.1075, 0.5019, 0.2226, 1.0417, "ImageLabel").ZIndex = 3
	frame("Coin", cur, 0.1045, 0.4886, 0.1698, 0.8523, "ImageLabel").ZIndex = 4
	local amount = frame("Amount", cur, 0.6442, 0.4981, 0.6226, 0.75, "TextLabel") :: TextLabel
	amount.TextScaled = true
	amount.Text = "100,460"
	amount.ZIndex = 5
end

-- copies of the real parts: the live template while it is the Final one (nil when it has none); also the source's root
-- and whether it is a Final template. (2026-10-28, reference/final_gameplay_hud/build/cleanup) the Final draft and the
-- Figma import it used to fall back on are gone.
local function realTree(screen: Instance): (string?, Instance?, boolean)
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	local source = if live ~= nil and live:GetAttribute("Design") == "Final" then live else nil
	local root = if source ~= nil then source:FindFirstChild("Screen") or source else nil
	if root ~= nil and root:FindFirstChild("CoinFeed") ~= nil and root:FindFirstChild("Currency") ~= nil then
		for _, name in { "CoinFeed", "Currency", "FlyingCoins" } do
			local part = root:FindFirstChild(name)
			if part ~= nil then
				local copy = part:Clone()
				if name == "CoinFeed" then
					-- (2026-10-27 polish) a FinalV2 template's feed says Style = "XP" (Hud/FinalXPFeed tests that style);
					-- (2026-10-28, old HUD cleanup stage 3) Coins ignores it now: the copy without it is the no-Style case
					copy:SetAttribute("Style", nil)
				end
				copy.Parent = screen
			end
		end
		return (source :: Instance):GetFullName(), root, true
	end
	return nil, nil, false
end

local function frameAt(now: number, device: string?): { [string]: any }
	return { Dt = 1 / 60, Now = now, ServerNow = now, Device = device or "KeyboardMouse" }
end

-- steps from `from` to `to` at 60 fps; `each(now)` after every frame
local function run(coins: any, from: number, to: number, each: ((now: number) -> ())?, info: any?, device: string?)
	local now = from
	while now < to - 1e-9 do
		now = math.min(now + 1 / 60, to)
		coins:Step(frameAt(now, device), info or { Visible = true, MapOpen = false })
		if each ~= nil then
			each(now)
		end
	end
end

local function setup(template: boolean?): (any, Frame, ScreenGui, any)
	local gui, screen = host()
	if template then
		importTree(screen)
	end
	local store = world()
	local coins = Coins.new({ Screen = screen, Store = store, Gui = gui, Now = T0 }) :: any
	coins:Step(frameAt(T0), { Visible = true, MapOpen = false })
	return coins, screen, gui, store
end

-- Colours read back from instances are stored as 32-bit floats: compare within a hair.
local function same(a: Color3?, b: Color3): boolean
	return a ~= nil and math.abs(a.R - b.R) < 2e-3 and math.abs(a.G - b.G) < 2e-3 and math.abs(a.B - b.B) < 2e-3
end

local function count(parent: Instance, name: string): number
	local n = 0
	for _, child in parent:GetChildren() do
		if child.Name == name then
			n += 1
		end
	end
	return n
end

-- a stand-in UiScreens.Transitions whose fade runs while `state.Running`
local function transitionsOf(state: { Running: boolean }): any
	return {
		IsRunning = function(_gui: Instance): boolean
			return state.Running
		end,
	}
end

return function(t: TestKit.Context)
	t.describe("Final.Coins (pure)", function()
		t.it("M5 / B2-B4 curves: 3-6 coins arcing to the pill, the pill's outBack slide and inBack exit, the shine", function()
			t.expect(Coins.coinCount(3)).toBe(3)
			t.expect(Coins.coinCount(5)).toBe(3)
			t.expect(Coins.coinCount(20)).toBe(5)
			t.expect(Coins.coinCount(250)).toBe(6)
			local x, y, scale, flip, alpha = Coins.flight(0, 100, 600, 1700, 540, 0)
			t.expect(x).toBe(100)
			t.expect(y).toBe(600)
			t.expect(scale).toBeCloseTo(0.8, 1e-9)
			t.expect(flip).toBeCloseTo(1, 1e-9)
			t.expect(alpha).toBe(0)
			x, y, scale = Coins.flight(1, 100, 600, 1700, 540, 0)
			t.expect(x).toBeCloseTo(1700, 1e-6)
			t.expect(y).toBeCloseTo(540, 1e-6)
			t.expect(scale).toBeCloseTo(1.3, 1e-9)
			local _, mid = Coins.flight(0.5, 100, 600, 1700, 540, 0)
			t.expect(mid).toBeCloseTo(570 - 150, 1e-6) -- 150 px above the straight line at the top of the arc
			local _, lifted = Coins.flight(0.5, 100, 600, 1700, 540, 1)
			t.expect(lifted).toBeCloseTo(570 - 160, 1e-6)
			t.expect(Coins.pillSlide(nil, nil)).toBe(320)
			t.expect(Coins.pillSlide(0, nil)).toBeCloseTo(320, 1e-9)
			t.expect(Coins.pillSlide(0.4, nil)).toBeCloseTo(0, 1e-9)
			local overshoot = 0
			for i = 1, 40 do
				overshoot = math.min(overshoot, Coins.pillSlide(i / 100, nil))
			end
			t.expect(overshoot).toBeLessThan(-5) -- outBack: it slides a little past its spot
			t.expect(Coins.pillSlide(9, 0)).toBeCloseTo(0, 1e-9)
			t.expect(Coins.pillSlide(9, 0.35)).toBeCloseTo(320, 1e-6)
			t.expect((Coins.shineBand(0))).toBe(0)
			local shine, offset = Coins.shineBand(0.5)
			t.expect(shine).toBeCloseTo(0.35, 1e-9)
			t.expect(offset).toBeCloseTo(123 / 237.12 - 0.5, 1e-9)
			-- §2b: the feed x0.8 toward (961, 842), the pill x0.85 toward (1887, 540)
			-- (the import's boxes: the feed raised 60 px, its bottom on the anchor; the pill's right edge on its anchor)
			local feed = Coins.feedRect()
			t.expect(feed.W).toBeCloseTo(288 * 0.8, 1e-6)
			t.expect(feed.Y + feed.H).toBeCloseTo(842, 0.5)
			t.expect(feed.X + feed.W / 2).toBeCloseTo(961, 3)
			local pill = Coins.pillRect()
			t.expect(pill.W).toBeCloseTo(265 * 0.85, 1e-6)
			t.expect(pill.X + pill.W).toBeCloseTo(1887, 0.5)
			t.expect(pill.Y + pill.H / 2).toBeCloseTo(540, 0.5)
		end)
	end)

	t.describe("Final.Coins (parts)", function()
		t.it("builds every missing part at the §2b spots, hidden at rest, marked HudNewRuntime", function()
			local coins, screen, gui = setup(false)
			local view = coins:Inspect()
			t.expect(view.Built).toEqual({ CoinFeed = "Runtime", Currency = "Runtime", FlyingCoins = "Runtime" })
			local goo = FinalFolder:FindFirstChild("Goo")
			if goo ~= nil then
				t.expect(view.Kit).toBe("Goo")
			end
			local feed = screen:FindFirstChild("CoinFeed") :: Frame
			t.expect(feed ~= nil).toBe(true)
			t.expect(feed:GetAttribute("HudNewRuntime")).toBe(true)
			t.expect(feed.Archivable).toBe(false)
			local rect = Coins.feedRect()
			t.expect(feed.AnchorPoint).toEqual(Vector2.new(0.5, 0.5))
			t.expect(feed.Position.X.Scale).toBeCloseTo((rect.X + rect.W / 2) / 1920, 1e-6)
			t.expect(feed.Position.Y.Scale).toBeCloseTo((rect.Y + rect.H / 2) / 1080, 1e-6)
			t.expect(feed.Size.X.Scale).toBeCloseTo(rect.W / 1920, 1e-6)
			-- (2026-10-28, old HUD cleanup stage 3) an empty box now (no coin line: no Unit, Bonus or Hist rows), hidden
			t.expect(#feed:GetChildren()).toBe(1)
			t.expect(feed:FindFirstChildOfClass("UIAspectRatioConstraint") ~= nil).toBe(true)
			t.expect(feed.Visible).toBe(false)
			local cur = screen:FindFirstChild("Currency") :: Frame
			for _, name in { "Panel", "Gloss", "CoinBack", "Coin", "Amount", "Shine" } do
				t.expect(cur:FindFirstChild(name) ~= nil).toBe(true)
			end
			t.expect(cur.Visible).toBe(false)
			local pill = Coins.pillRect()
			t.expect(cur.Position.X.Scale).toBeCloseTo((pill.X + pill.W / 2) / 1920, 1e-6)
			t.expect(screen:FindFirstChild("FlyingCoins") ~= nil).toBe(true)
			t.expect(view.Pill.Shown).toBe(false)
			t.expect(view.Pill.Offset).toBe(320)
			-- the built pill sits where it is calibrated: its coin on its Figma spot
			t.expect(view.PillPx.W).toBeCloseTo(265, 0.5)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("binds the parts as the import draws them: the coin feed's parts left as drawn and hidden, the pill calibrated on its coin", function()
			local coins, screen, gui = setup(true)
			t.expect(coins:Inspect().Built).toEqual({ CoinFeed = "Template", Currency = "Template", FlyingCoins = "Runtime" })
			local feed = screen:FindFirstChild("CoinFeed") :: Frame
			t.expect(count(screen, "CoinFeed")).toBe(1)
			t.expect(count(feed, "Unit")).toBe(1)
			t.expect(count(screen, "Currency")).toBe(1)
			-- the pill's px of the import's box: its coin (0.1698 of it) is 45 px wide
			t.expect(coins:Inspect().PillPx.W).toBeCloseTo(265, 0.05)
			-- the pill's Shine is the panel's white Fill
			local shine = (screen :: any).Currency:FindFirstChild("Shine")
			t.expect(shine ~= nil and shine:IsA("ImageLabel")).toBe(true)
			t.expect(same((shine :: ImageLabel).ImageColor3, Color3.new(1, 1, 1))).toBe(true)
			-- (2026-10-28, old HUD cleanup stage 3) the coin line is gone: its parts stay as the import draws them (nothing
			-- built, copied or re-fitted in the feed) and hidden, the box too, through a whole reward
			local unit = (feed :: any).Unit
			local unitSize = (unit :: Frame).Size
			coins:OnReward({ SPLAT, HEADSHOT, DOMINATING, HEADSHOT, DOMINATING }, T0 + 0.1, splatOf(2))
			feed.Visible = true -- GameplayHUDNew shows the box each frame the map is closed (its map rule)
			run(coins, T0, T0 + 2)
			t.expect(feed.Visible).toBe(false)
			for _, child in feed:GetChildren() do
				if child:IsA("GuiObject") then
					t.expect(child.Name .. " " .. tostring(child.Visible)).toBe(child.Name .. " false")
				end
			end
			for _, d in feed:GetDescendants() do
				if d:GetAttribute("HudNewRuntime") == true then
					t.fail(d:GetFullName() .. " was made in the coin feed")
				end
			end
			t.expect(feed:FindFirstChild("Bonus4")).toBeNil()
			t.expect((unit.Reason :: Instance):FindFirstChild("Shade")).toBeNil()
			t.expect((unit.Reason.Text :: TextLabel).Text).toBe("Tagged Eva!")
			t.expect((unit.Reason.Text :: TextLabel).TextScaled).toBe(true)
			t.expect(unit.Reason.Text:GetAttribute("FitLine")).toBe(true)
			t.expect((unit :: Frame).Size).toEqual(unitSize)
			t.expect((unit.Plate.Gloss :: ImageLabel).ImageTransparency).toBeCloseTo(GLOSS_BASE, 1e-3)
			-- the coins of all five lines reach the pill
			t.expect(coins:Inspect().Earned).toBe(21)
			-- the pill's number keeps the template's scaled text (it pops with its box)
			local amount = (screen :: any).Currency.Amount :: TextLabel
			t.expect(amount.TextScaled).toBe(true)
			coins:Destroy()
			-- Destroy removes what it made (the Shine, the flying coins' holder) and leaves the feed as drawn
			t.expect((screen :: any).Currency:FindFirstChild("Shine")).toBeNil()
			t.expect(screen:FindFirstChild("FlyingCoins")).toBeNil()
			t.expect((unit :: Frame).Size).toEqual(unitSize)
			gui:Destroy()
		end)

		t.it("binds copies of the real parts (the live Final template's, without its Style): nothing built in them, the coin feed hidden, the pill counting", function()
			local gui, screen = host()
			local from, source, final = realTree(screen)
			if from == nil then
				gui:Destroy()
				return -- nothing in the place to copy yet
			end
			-- the Final template carries every part as authored (Archivable, no HudNewRuntime): nothing runtime in it
			if final and source ~= nil then
				for _, name in { "CoinFeed", "Currency", "FlyingCoins" } do
					local part = source:FindFirstChild(name)
					t.expect(part ~= nil).toBe(true)
					if part ~= nil then
						for _, d in part:GetDescendants() do
							if d:GetAttribute("HudNewRuntime") == true or not d.Archivable then
								t.fail(d:GetFullName() .. " is a runtime part in the template")
							end
						end
					end
				end
			end
			local coins = Coins.new({ Screen = screen, Store = world(), Gui = gui, Now = T0 }) :: any
			coins:Step(frameAt(T0), { Visible = true, MapOpen = false })
			local view = coins:Inspect()
			t.expect(view.Built.CoinFeed).toBe("Template")
			t.expect(view.Built.Currency).toBe("Template")
			-- (2026-10-28, old HUD cleanup stage 3) this copy has no Style: the XP style all the same (no coin line)
			t.expect(view.Style).toBe("XP")
			coins:OnReward({ SPLAT, HEADSHOT, DOMINATING }, T0, splatOf(2))
			run(coins, T0, T0 + 1.6)
			view = coins:Inspect()
			t.expect(view.Earned).toBe(13)
			t.expect(view.Pill.Shown).toBe(true)
			local feed = screen:FindFirstChild("CoinFeed") :: Frame
			t.expect(feed.Visible).toBe(false)
			for _, child in feed:GetChildren() do
				if child:IsA("GuiObject") then
					t.expect(child.Name .. " " .. tostring(child.Visible)).toBe(child.Name .. " false")
				end
			end
			-- the flying coins show the template's main coin picture
			local unit = feed:FindFirstChild("Unit")
			local mainCoin = if unit ~= nil then unit:FindFirstChild("Coin") else nil
			local sprite = (screen :: any).FlyingCoins:FindFirstChild("Coin1")
			t.expect(sprite ~= nil).toBe(true)
			if sprite ~= nil and mainCoin ~= nil and mainCoin:IsA("ImageLabel") then
				t.expect((sprite :: ImageLabel).Image).toBe((mainCoin :: ImageLabel).Image)
			end
			-- on the Final template nothing is built in the feed or the pill, at bind or after (only the flying coins'
			-- sprites, in their holder)
			if final then
				t.expect(view.Built).toEqual({ CoinFeed = "Template", Currency = "Template", FlyingCoins = "Template" })
				for _, name in { "CoinFeed", "Currency" } do
					for _, d in (screen:FindFirstChild(name) :: Instance):GetDescendants() do
						if d:GetAttribute("HudNewRuntime") == true then
							t.fail(d:GetFullName() .. " was built at runtime on the Final template")
						end
					end
				end
			end
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("leaves today's coin feed alone (a Screen with CoinFeed.Line1: this one is built beside it)", function()
			-- a Screen with today's feed (Line1 / Line2): ours is built beside it, the old one untouched
			local oldGui, oldScreen = host()
			local old = Instance.new("Frame")
			old.Name = "CoinFeed"
			old.Parent = oldScreen
			local line1 = Instance.new("Frame")
			line1.Name = "Line1"
			line1.Parent = old
			local beside = Coins.new({ Screen = oldScreen, Store = world() }) :: any
			t.expect(oldScreen:FindFirstChild("CoinFeedFinal") ~= nil).toBe(true)
			t.expect(old:FindFirstChild("Unit")).toBeNil()
			beside:Destroy()
			oldGui:Destroy()
		end)
	end)

	t.describe("Final.Coins (flying coins and the pill: M5-M7, B1-B5, D29)", function()
		t.it("M5 / B1-B4: coins fly to the pill; it slides in, counts profile + this round's coins in yellow, leaves 3.5 s after", function()
			local coins, screen, gui = setup(false)
			t.expect(coins:Inspect().Pill.Shown).toBe(false)
			coins:OnReward({ SPLAT }, T0, splatOf(2))
			-- (2026-10-28, old HUD cleanup stage 3) they leave Clear + XPFlyAfter after their line (the XP lines' timing)
			run(coins, T0, T0 + LEAVE + 0.15)
			local view = coins:Inspect()
			t.expect(view.Flying).toBe(3) -- coinCount(5)
			t.expect(view.Pill.Shown).toBe(true)
			t.expect(math.abs(view.Pill.Offset)).toBeLessThan(20)
			t.expect(view.Pill.Text).toBe("100,460") -- nothing has landed yet
			local landed = T0 + LEAVE + 2 * 0.06 + 0.55
			run(coins, T0 + LEAVE + 0.15, landed + 0.05)
			view = coins:Inspect()
			t.expect(view.Earned).toBe(5)
			t.expect(view.Balance).toBe(100465)
			t.expect(view.Pill.Counting).toBe(true)
			t.expect(view.Pill.Gold).toBe(true)
			local amount = (screen :: any).Currency.Amount :: TextLabel
			t.expect(same(amount.TextColor3, Color3.fromRGB(255, 222, 54))).toBe(true)
			run(coins, landed + 0.05, landed + 0.6)
			view = coins:Inspect()
			t.expect(view.Pill.Text).toBe("100,465")
			t.expect(view.Pill.Gold).toBe(false)
			t.expect(same(amount.TextColor3, Color3.new(1, 1, 1))).toBe(true)
			t.expect(view.Flying).toBe(0)
			-- (B4) it stays until 3.5 s after the count ends, then slides out
			run(coins, landed + 0.6, landed + 0.5 + 3.5 - 0.05)
			t.expect(coins:Inspect().Pill.Shown).toBe(true)
			run(coins, landed + 0.5 + 3.5 - 0.05, landed + 0.5 + 3.5 + 0.45)
			view = coins:Inspect()
			t.expect(view.Pill.Shown).toBe(false)
			t.expect(view.Pill.Offset).toBeCloseTo(320, 1e-6)
			t.expect(((screen :: any).Currency :: Frame).Visible).toBe(false)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("(2026-10-28) a template without Style = XP (absent / Goo) gets the XP style too: no coin line, the coins from the feed's centre or the origin, timed like the XP lines", function()
			-- the import's parts carry no Style (as the old Goo rollback): Coins does what Style = "XP" did
			local coins, screen, gui = setup(true)
			local feed = screen:FindFirstChild("CoinFeed") :: Frame
			t.expect(feed:GetAttribute("Style")).toBeNil()
			local view = coins:Inspect()
			t.expect(view.Style).toBe("XP")
			t.expect(view.Main).toBeNil()
			t.expect(view.Bonuses).toBeNil()
			t.expect(feed.Visible).toBe(false)
			coins:OnEvent("CombatantEliminated", splatOf(2), T0) -- taken, nothing kept (the coins carry no names)
			coins:OnReward({ SPLAT, HEADSHOT }, T0, splatOf(2))
			-- no origin: from the coin feed's centre (the import's box, centred on (963.8, 791)), LEAVE after the line
			local box = coins._feedBox
			t.expect(box.X + box.W / 2).toBeCloseTo(963.8, 1e-3)
			t.expect(box.Y + box.H / 2).toBeCloseTo(791, 1e-3)
			t.expect(#coins._flying).toBe(3)
			t.expect(coins._flying[1].X).toBeCloseTo(box.X + box.W / 2, 1e-6)
			t.expect(coins._flying[1].Y).toBeCloseTo(box.Y + box.H / 2, 1e-6)
			t.expect(coins._flying[1].At).toBeCloseTo(T0 + LEAVE, 1e-9)
			-- the headshot's line 0.18 s later (the XP stagger; the coin line's was 0.35)
			t.expect(coins:Inspect().Pending).toBe(1)
			run(coins, T0, T0 + 0.2)
			local headAt = nil
			for _, f in coins._flying do
				if f.Kind == "Headshot" and headAt == nil then
					headAt = f.At
				end
			end
			t.expect(headAt).toBeCloseTo(T0 + 0.18 + LEAVE, 1e-9)
			-- with an origin they leave it (Final sets one only with an XP Feed, which binds only on Style = "XP")
			coins:SetCoinOrigin(function(): (Vector2?, any?)
				return Vector2.new(900, 800), 1
			end)
			coins:OnReward({ ASSIST }, T0 + 0.2)
			local last = coins._flying[#coins._flying]
			t.expect(last.Kind).toBe("Assist")
			t.expect(last.X).toBe(900)
			t.expect(last.Y).toBe(800)
			t.expect(last.Key).toBe(1)
			run(coins, T0 + 0.2, T0 + 2)
			t.expect(coins:Inspect().Earned).toBe(11)
			t.expect(feed.Visible).toBe(false)
			coins:Destroy()
			gui:Destroy()
			-- a Screen.XPFeed's Stagger / Clear set the timing
			local gui2, screen2 = host()
			importTree(screen2)
			local xpFeed = Instance.new("Frame")
			xpFeed.Name = "XPFeed"
			xpFeed:SetAttribute("Stagger", 0.25)
			xpFeed:SetAttribute("Clear", 0.2)
			xpFeed.Parent = screen2
			local timed = Coins.new({ Screen = screen2, Store = world(), Gui = gui2, Now = T0 }) :: any
			timed:OnReward({ SPLAT, HEADSHOT }, T0)
			t.expect(timed._flying[1].At).toBeCloseTo(T0 + 0.2 + Coins.XPFlyAfter, 1e-9)
			run(timed, T0, T0 + 0.3)
			local head = timed._flying[#timed._flying]
			t.expect(head.Kind).toBe("Headshot")
			t.expect(head.At).toBeCloseTo(T0 + 0.25 + 0.2 + Coins.XPFlyAfter + 2 * Coins.FlyGap, 1e-9)
			timed:Destroy()
			gui2:Destroy()
		end)

		t.it("B5 / D18: a quest's coins mid-match count up the same way; the payout folds this round's coins in (no double count)", function()
			local coins, _, gui, store = setup(false)
			store.Profile = { Level = 3, Currency = 100960 } -- a quest paid 500
			run(coins, T0, T0 + 0.1)
			local view = coins:Inspect()
			t.expect(view.Pill.Counting).toBe(true)
			t.expect(view.Balance).toBe(100960)
			t.expect(view.Flying).toBe(0)
			t.expect(view.Pill.Shown).toBe(true)
			coins:OnReward({ SPLAT }, T0 + 0.1, splatOf(2))
			run(coins, T0 + 0.1, T0 + 1.4) -- (2026-10-28) its coins land LEAVE + 0.12 + 0.55 s after the line
			t.expect(coins:Inspect().Balance).toBe(100965)
			-- the match pays: RewardGranted first, then the profile that carries the round's 5 (+ the win's 200)
			store.Reward = { Xp = 300, Currency = 205, Lines = {}, LeveledUp = false }
			run(coins, T0 + 1.4, T0 + 1.5)
			t.expect(coins:Inspect().Earned).toBe(5) -- still shown until the profile has it
			store.Profile = { Level = 3, Currency = 101165 }
			run(coins, T0 + 1.5, T0 + 1.6)
			view = coins:Inspect()
			t.expect(view.Earned).toBe(0)
			t.expect(view.Balance).toBe(101165)
			-- a new round's coins start over
			coins:OnReward({ SPLAT }, T0 + 1.6, splatOf(2))
			run(coins, T0 + 1.6, T0 + 2.9)
			t.expect(coins:Inspect().Earned).toBe(5)
			store.Match.MatchId = "match-2"
			run(coins, T0 + 2.9, T0 + 3)
			t.expect(coins:Inspect().Earned).toBe(0)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("M6: every line's coins fly and count, however many lines a splat has (the coin line's 4-row limit is gone)", function()
			local coins, _, gui = setup(false)
			coins:OnReward({ SPLAT, HEADSHOT, DOMINATING, HEADSHOT, DOMINATING, HEADSHOT }, T0, splatOf(2))
			run(coins, T0, T0 + 2.6)
			local view = coins:Inspect()
			t.expect(view.Pending).toBe(0)
			t.expect(view.InFlight).toBe(0)
			t.expect(view.Earned).toBe(24)
			t.expect(view.Balance).toBe(100484)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("M7: the flying coins and the pill step aside while the big map is open (the coin feed's box stays hidden)", function()
			local coins, screen, gui = setup(false)
			coins:OnReward({ SPLAT }, T0, splatOf(2))
			run(coins, T0, T0 + 0.5, nil, { Visible = true, MapOpen = true })
			t.expect(((screen :: any).CoinFeed :: Frame).Visible).toBe(false)
			t.expect(((screen :: any).FlyingCoins :: Frame).Visible).toBe(false)
			t.expect(((screen :: any).Currency :: Frame).Visible).toBe(false)
			run(coins, T0 + 0.5, T0 + 0.6)
			t.expect(((screen :: any).CoinFeed :: Frame).Visible).toBe(false) -- (2026-10-28) no coin line: always hidden
			t.expect(((screen :: any).FlyingCoins :: Frame).Visible).toBe(true)
			t.expect(((screen :: any).Currency :: Frame).Visible).toBe(true)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("D29: on a phone the pill rises 120 px; PhoneLayout = false turns it off", function()
			local coins, screen, gui = setup(false)
			local home = ((screen :: any).Currency :: Frame).Position
			coins:OnReward({ SPLAT, HEADSHOT }, T0, splatOf(2))
			run(coins, T0, T0 + 0.8, nil, nil, "Touch")
			local view = coins:Inspect()
			t.expect(view.Phone).toBe(true)
			t.expect(view.Pill.Raised).toBe(true)
			local now = ((screen :: any).Currency :: Frame).Position
			t.expect(now.Y.Scale).toBeCloseTo(home.Y.Scale - 120 / 1080, 1e-6)
			screen:SetAttribute("PhoneLayout", false)
			run(coins, T0 + 0.8, T0 + 0.9, nil, nil, "Touch")
			view = coins:Inspect()
			t.expect(view.Phone).toBe(false)
			t.expect(view.Pill.Raised).toBe(false)
			t.expect(((screen :: any).Currency :: Frame).Position.Y.Scale).toBeCloseTo(home.Y.Scale, 1e-6)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("Reset clears the lines waiting and the coins in flight and hides the pill; Destroy removes what it built", function()
			local coins, screen, gui = setup(false)
			coins:OnReward({ SPLAT, HEADSHOT }, T0, splatOf(2))
			run(coins, T0, T0 + 0.1)
			t.expect(coins:Inspect().Pending).toBe(1)
			run(coins, T0 + 0.1, T0 + 0.6)
			t.expect(coins:Inspect().InFlight).toBe(6)
			coins:Reset()
			local view = coins:Inspect()
			t.expect(view.Pending).toBe(0)
			t.expect(view.InFlight).toBe(0)
			t.expect(view.Earned).toBe(0)
			t.expect(((screen :: any).CoinFeed :: Frame).Visible).toBe(false)
			t.expect(((screen :: any).Currency :: Frame).Visible).toBe(false)
			run(coins, T0 + 0.6, T0 + 0.8)
			t.expect(coins:Inspect().Pill.Shown).toBe(false)
			coins:Destroy()
			t.expect(screen:FindFirstChild("CoinFeed")).toBeNil()
			t.expect(screen:FindFirstChild("Currency")).toBeNil()
			t.expect(screen:FindFirstChild("FlyingCoins")).toBeNil()
			gui:Destroy()
		end)
	end)

	t.describe("Final.Coins (UiScreens fades)", function()
		t.it("a running screen fade owns the transparencies: none is written, and the next quiet Step restores them", function()
			local fade = { Running = false }
			local gui, screen = host()
			importTree(screen)
			local coins = Coins.new({ Screen = screen, Store = world(), Gui = gui, Now = T0, Transitions = transitionsOf(fade) }) :: any
			t.expect(coins:Inspect().Fading).toBe(false)
			-- (2026-10-28, old HUD cleanup stage 3) the coin line it checked is gone: on the flying coins now
			coins:OnReward({ SPLAT }, T0, splatOf(2))
			run(coins, T0, T0 + LEAVE + 0.2)
			local sprites: { ImageLabel } = {}
			for _, d in (screen :: any).FlyingCoins:GetChildren() do
				if d:IsA("ImageLabel") and d.Visible then
					table.insert(sprites, d)
				end
			end
			t.expect(#sprites).toBe(3) -- coinCount(5), all in full flight
			for _, sprite in sprites do
				t.expect(sprite.ImageTransparency).toBeCloseTo(0, 1e-3)
			end
			-- a fade starts and drives every part (here 1 is written into all of them); Coins steps on and writes none
			fade.Running = true
			local from: { UDim2 } = {}
			for i, sprite in sprites do
				sprite.ImageTransparency = 1
				from[i] = sprite.Position
			end
			run(coins, T0 + LEAVE + 0.2, T0 + LEAVE + 0.35)
			t.expect(coins:Inspect().Fading).toBe(true)
			for i, sprite in sprites do
				t.expect(sprite.ImageTransparency).toBe(1)
				t.expect(sprite.Position ~= from[i]).toBe(true) -- the coins fly on (poses go on)
			end
			-- it ends, even without writing back what it recorded: the next quiet Step restores every driven part
			fade.Running = false
			run(coins, T0 + LEAVE + 0.35, T0 + LEAVE + 0.35 + 1 / 60)
			t.expect(coins:Inspect().Fading).toBe(false)
			for _, sprite in sprites do
				t.expect(sprite.ImageTransparency).toBeCloseTo(0, 1e-3)
			end
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("asks the real UiScreens.Transitions about its ScreenGui: no writes while it plays, healed after", function()
			local Transitions = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens.Transitions) :: any
			local gui, screen = host()
			importTree(screen)
			local coins = Coins.new({ Screen = screen, Store = world(), Gui = gui, Now = T0, Transitions = Transitions }) :: any
			coins:OnReward({ SPLAT }, T0, splatOf(2))
			run(coins, T0, T0 + LEAVE + 0.2)
			t.expect(coins:Inspect().Fading).toBe(false)
			-- (2026-10-28, old HUD cleanup stage 3) on a flying coin (the coin line it checked is gone)
			local sprite = (screen :: any).FlyingCoins.Coin1 :: ImageLabel
			t.expect(sprite.Visible).toBe(true)
			t.expect(sprite.ImageTransparency).toBeCloseTo(0, 1e-3)
			-- a show fade from hidden: it records the looks and draws its first frame (everything at 1)
			Transitions.Play(gui, "Fade", "In", 0.3)
			run(coins, T0 + LEAVE + 0.2, T0 + LEAVE + 0.3)
			t.expect(coins:Inspect().Fading).toBe(true)
			t.expect(sprite.ImageTransparency).toBe(1)
			-- stopped: the recorded looks come back, and Coins steps on from them
			Transitions.Cancel(gui)
			run(coins, T0 + LEAVE + 0.3, T0 + LEAVE + 0.4)
			t.expect(coins:Inspect().Fading).toBe(false)
			t.expect(sprite.ImageTransparency).toBeCloseTo(0, 1e-3)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("finds UiScreens.Transitions on its own where it lives (as the top-10 row does)", function()
			local gui, screen = host()
			local coins = Coins.new({ Screen = screen, Store = world(), Gui = gui, Now = T0 }) :: any
			local here = FinalFolder.Coins:FindFirstAncestor("Controllers")
			local expected = here ~= nil and here:FindFirstChild("UiScreens") ~= nil and (here :: any).UiScreens:FindFirstChild("Transitions") ~= nil
			t.expect(expected).toBe(true)
			t.expect(coins:Inspect().Transitions).toBe(true)
			coins:Destroy()
			gui:Destroy()
		end)
	end)
end
