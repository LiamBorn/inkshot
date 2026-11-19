--!strict
-- Hud/FinalCoins (2026-10-21, FinalGameplayHUD build, coins piece; reference/final_gameplay_hud/PLAN.md §8 M1-M7 + §9
-- B1-B5, build/CONTRACT.md, build/coins/CHANGES.md): GameplayHUDNew.Final.Coins on a fake Screen tree (no parts: all
-- built at runtime; the parts as the Figma import draws them: wrapped Text + Shadow labels, CanvasGroup history rows,
-- Bonus1-3 only, no Shine; and copies of the real parts: the Final template's, else the import's) — the pure layout and
-- curves; M1 the calm
-- plate pop with the line riding it, the splatted name in its team's ink (D30), the count-up; M2 the staggered bonus
-- lines and the pulse; M3 the history lines at 42 % / 22 %; M4 leaving bottom-up and drying; M5 / B1-B4 the flying coins,
-- the pill's slide and its yellow count (D18-D20); B5 coins granted mid-match; the payout fold (D18); M6 the limits;
-- M7 the open map; D29 phones; GooFx; the names from OnEvent; Reset / Destroy; the screen's own fades (UiScreens
-- Transitions: no writes while one runs, the authored looks read at rest, healed at the next quiet Step); every shade
-- laid out exactly like its words (the same TextBounds, also under UiScale). Detached, non-archivable trees (the drawn
-- checks mount theirs in CoreGui): the place is only read.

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

-- copies of the real parts: the live template once it is the Final one, else the lead's Drafts.GameplayHUDScreen_Final,
-- else the Figma import (nil when none has them yet); also the source's root and whether it is a Final template
local function realTree(screen: Instance): (string?, Instance?, boolean)
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	local sources: { Instance? } = {
		if live ~= nil and live:GetAttribute("Design") == "Final" then live else nil,
		if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_Final") else nil,
		if drafts ~= nil then drafts:FindFirstChild("FinalGameplayHUDScreen_Import") else nil,
	}
	for i = 1, 3 do
		local source = sources[i]
		local root = if source ~= nil then source:FindFirstChild("Screen") or source else nil
		if root ~= nil and root:FindFirstChild("CoinFeed") ~= nil and root:FindFirstChild("Currency") ~= nil then
			for _, name in { "CoinFeed", "Currency", "FlyingCoins" } do
				local part = root:FindFirstChild(name)
				if part ~= nil then
					local copy = part:Clone()
					if name == "CoinFeed" then
						-- (2026-10-27 polish) the orange line's own parts: a FinalV2 template's feed says Style = "XP"
						-- (Final.XPFeed shows the lines; Hud/FinalXPFeed tests that style)
						copy:SetAttribute("Style", nil)
					end
					copy.Parent = screen
				end
			end
			return (source :: Instance):GetFullName(), root, i < 3
		end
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

local function transparencyOf(item: Instance): number
	if item:IsA("ImageLabel") then
		return item.ImageTransparency
	elseif item:IsA("TextLabel") then
		return item.TextTransparency
	elseif item:IsA("UIStroke") then
		return item.Transparency
	end
	return (item :: GuiObject).BackgroundTransparency
end

-- a stand-in UiScreens.Transitions whose fade runs while `state.Running`
local function transitionsOf(state: { Running: boolean }): any
	return {
		IsRunning = function(_gui: Instance): boolean
			return state.Running
		end,
	}
end

-- a screen fade's first frame under `root`, as UiScreens.Transitions draws it: every part under transparency 1 recorded
-- and driven to 1 (nothing made after this is recorded); the returned settle() writes the recorded values back, as the
-- fade does when it ends
local function screenFade(root: Instance): () -> ()
	local entries: { { any } } = {}
	local function take(item: Instance, property: string)
		local part: any = item
		local value = part[property]
		if value < 1 then
			table.insert(entries, { item, property, value })
			part[property] = 1
		end
	end
	for _, item in root:GetDescendants() do
		if item:IsA("GuiObject") then
			take(item, "BackgroundTransparency")
			if item:IsA("TextLabel") then
				take(item, "TextTransparency")
				take(item, "TextStrokeTransparency")
			elseif item:IsA("ImageLabel") then
				take(item, "ImageTransparency")
			end
		elseif item:IsA("UIStroke") then
			take(item, "Transparency")
		end
	end
	return function()
		for _, entry in entries do
			local part: any = entry[1]
			part[entry[2]] = entry[3]
		end
	end
end

return function(t: TestKit.Context)
	t.describe("Final.Coins (pure)", function()
		t.it("measures FredokaOne like the strip feed and lays a line out coin | 3 | amount | gap | reason, centred", function()
			t.expect(Coins.textWidth("VEXA", 100)).toBeCloseTo(243, 1e-6)
			t.expect(Coins.textWidth("", 24.4)).toBe(0)
			t.expect(Coins.textWidth("VEXA", 24.4)).toBeCloseTo(243 * 0.244, 1e-6)
			local main = Coins.Main
			local layout = Coins.rowLayout(main.X, main.Coin, main.Amount, main.Reason, "5", "Splatted VEXA!", main.Gap)
			local wa = Coins.textWidth("5", main.Amount)
			local wr = Coins.textWidth("Splatted VEXA!", main.Reason)
			t.expect(layout.Width).toBeCloseTo(45 + 3 + wa + 22 + wr, 1e-9)
			t.expect(layout.Left + layout.Width / 2).toBeCloseTo(952, 1e-9)
			t.expect(layout.CoinX).toBeCloseTo(layout.Left + 22.5, 1e-9)
			t.expect(layout.ReasonX).toBeCloseTo(layout.AmountX + wa + 22, 1e-9)
			-- the preview's spots: the main line at (952, 638.5), bonus lines from (962, 685) 35.5 apart, history 36 apart
			t.expect(main.Y).toBe(638.5)
			t.expect(Coins.Bonus.Y).toBe(685)
			t.expect(Coins.Bonus.Step).toBe(35.5)
			t.expect(Coins.History.Step).toBe(36)
			t.expect(Coins.History.Alpha).toEqual({ 0.42, 0.22 })
		end)

		t.it("words the lines (D16) and paints the splatted name in its team's ink (D30)", function()
			local rich, plain = Coins.reasonFor("Splat", "VEXA", LIME)
			t.expect(plain).toBe("Splatted VEXA!")
			t.expect(string.find(string.lower(rich), '<font color="#a2f00c">vexa</font>', 1, true) ~= nil).toBe(true)
			t.expect(string.find(rich, "Splatted ", 1, true) ~= nil).toBe(true)
			local _, bare = Coins.reasonFor("Splat", nil, nil)
			t.expect(bare).toBe("Splatted!")
			t.expect(select(2, Coins.reasonFor("Headshot"))).toBe("Headshot!")
			t.expect(select(2, Coins.reasonFor("Dominating"))).toBe("Dominating!")
			t.expect(select(2, Coins.reasonFor("Assist"))).toBe("Assist!")
			t.expect(select(2, Coins.reasonFor("Bounty", nil, nil, "Bounty"))).toBe("Bounty!")
			-- a name is escaped for RichText
			local odd = Coins.reasonFor("Splat", "<b>x", PINK)
			t.expect(string.find(odd, "&lt;b&gt;x", 1, true) ~= nil).toBe(true)
		end)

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
			for _, path in { "Unit", "Unit.Plate", "Unit.Plate.Body", "Unit.Coin", "Unit.Amount", "Unit.Reason", "Unit.AmountShade", "Unit.ReasonShade", "Unit.Smear", "Bonus1.Coin", "Bonus4.Reason", "Hist2.Amount" } do
				local node: Instance? = feed
				for part in string.gmatch(path, "[^%.]+") do
					node = if node ~= nil then node:FindFirstChild(part) else nil
				end
				t.expect(node ~= nil).toBe(true)
			end
			for i = 1, 5 do
				t.expect((feed :: any).Unit.Plate:FindFirstChild("Drop" .. i) ~= nil).toBe(true)
			end
			t.expect(((feed :: any).Unit.Reason :: TextLabel).RichText).toBe(true)
			-- the assets.json pictures: the goo plate one 9-slice (its ends fixed), the history lines CanvasGroups
			local body = (feed :: any).Unit.Plate.Body :: ImageLabel
			t.expect(body.ScaleType).toBe(Enum.ScaleType.Slice)
			t.expect(body.SliceCenter).toEqual(Rect.new(250, 103, 650, 105))
			t.expect(body:GetAttribute("SlicePngHeight")).toBe(208)
			t.expect(body.Image).toBe("rbxassetid://74374829457671")
			t.expect((feed :: any).Hist1:IsA("CanvasGroup")).toBe(true)
			t.expect(((feed :: any).Unit :: Frame).Visible).toBe(false)
			t.expect(((feed :: any).Bonus1 :: Frame).Visible).toBe(false)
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
			-- the built parts sit where they are calibrated: the plate on (784, 596) 354 feed px wide, the pill's coin on
			-- its Figma spot
			t.expect(view.FeedPx.X).toBeCloseTo(819.8, 1e-3)
			t.expect(view.FeedPx.W).toBeCloseTo(288, 1e-3)
			t.expect(view.PillPx.W).toBeCloseTo(265, 0.5)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("binds the parts as the import draws them: calibrated on the plate, wrapped labels, CanvasGroup rows, copies", function()
			local coins, screen, gui = setup(true)
			t.expect(coins:Inspect().Built).toEqual({ CoinFeed = "Template", Currency = "Template", FlyingCoins = "Runtime" })
			local feed = screen:FindFirstChild("CoinFeed") :: Frame
			t.expect(count(screen, "CoinFeed")).toBe(1)
			t.expect(count(feed, "Unit")).toBe(1)
			t.expect(count(feed, "Bonus1")).toBe(1)
			t.expect(count(screen, "Currency")).toBe(1)
			-- the feed px of the import's box: the plate (1.2292 of it) is 354 px wide, centred on (961, 640.5)
			local view = coins:Inspect()
			t.expect(view.FeedPx.W).toBeCloseTo(288, 0.01)
			t.expect(view.FeedPx.X).toBeCloseTo(819.8, 0.05)
			t.expect(view.FeedPx.Y + view.FeedPx.H).toBeCloseTo(841.4, 0.05)
			t.expect(view.PillPx.W).toBeCloseTo(265, 0.05)
			-- a missing 4th bonus line is a copy of the template's 3rd (its look); the pill's Shine the panel's white Fill
			local bonus4 = feed:FindFirstChild("Bonus4") :: Frame
			t.expect(bonus4 ~= nil and bonus4:GetAttribute("HudNewRuntime") == true).toBe(true)
			t.expect((bonus4 :: any).Amount.Text:IsA("TextLabel")).toBe(true)
			local shine = (screen :: any).Currency:FindFirstChild("Shine")
			t.expect(shine ~= nil and shine:IsA("ImageLabel")).toBe(true)
			t.expect(same((shine :: ImageLabel).ImageColor3, Color3.new(1, 1, 1))).toBe(true)
			coins:OnReward({ SPLAT, HEADSHOT, DOMINATING, HEADSHOT, DOMINATING }, T0 + 0.1, splatOf(2))
			run(coins, T0, T0 + 2)
			local unit = (feed :: any).Unit
			t.expect((unit :: Frame).Visible).toBe(true)
			-- the wrapped labels: Text drawn at an exact size (no TextScaled / FitLine), RichText; the template Shadow hidden,
			-- its copy "Shade" showing the plain words, RichText too (laid out as its Text is)
			local reason = unit.Reason
			t.expect((reason.Text :: TextLabel).Text).toBe(coins:Inspect().Main.Rich)
			t.expect((reason.Text :: TextLabel).RichText).toBe(true)
			t.expect((reason.Text :: TextLabel).TextScaled).toBe(false)
			t.expect(reason.Text:GetAttribute("FitLine")).toBe(false)
			t.expect((reason.Shadow :: TextLabel).Visible).toBe(false)
			t.expect((reason.Shade :: TextLabel).Text).toBe("Splatted VEXA!")
			t.expect((reason.Shade :: TextLabel).RichText).toBe(true)
			t.expect((unit.Amount.Text :: TextLabel).Text).toBe("21")
			-- the text is drawn at its Figma px x the screen px per feed px (a detached gui takes the viewport's size)
			local size = feed.AbsoluteSize
			local k = if size.X > 0 then size.X / view.FeedPx.W else 1
			t.expect((unit.Amount.Text :: TextLabel).TextSize).toBeCloseTo(math.clamp(38.7 * k, 1, 100), 1)
			-- the template's outline keeps its BaseThickness (x the screen's scale, UiScale's factor)
			local screenSize = screen.AbsoluteSize
			local sk = if screenSize.X > 0 and screenSize.Y > 0 then math.min(screenSize.X / 1920, screenSize.Y / 1080) else 1
			t.expect(((unit.Amount.Text :: TextLabel):FindFirstChildOfClass("UIStroke") :: UIStroke).Thickness).toBeCloseTo(3 * sk, 0.02)
			-- nothing shows RichText tags as words (UiScale mirrors a Text into its "Shadow")
			for _, d in feed:GetDescendants() do
				if d:IsA("TextLabel") and d.Visible and string.find(d.Text, "<font", 1, true) ~= nil then
					t.expect(d.RichText).toBe(true)
				end
			end
			-- every plate layer fades from its own look (the gloss keeps its 60 %)
			t.expect((unit.Plate.Gloss :: ImageLabel).ImageTransparency).toBeCloseTo(GLOSS_BASE, 1e-3)
			t.expect((unit.Plate.Body :: ImageLabel).ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect(#coins:Inspect().Bonuses).toBe(4)
			-- a CanvasGroup history line fades as one
			coins:OnReward({ ASSIST }, T0 + 2)
			run(coins, T0 + 2, T0 + 2.5)
			t.expect(((feed :: any).Hist1 :: CanvasGroup).GroupTransparency).toBeCloseTo(1 - 0.42, 1e-3)
			t.expect(coins:Inspect().History[1].Amount).toBe("21")
			-- the plate dries with every layer
			run(coins, T0 + 2.5, T0 + 2 + 3 + 0.65)
			t.expect((unit.Plate.Gloss :: ImageLabel).ImageTransparency).toBeGreaterThan(GLOSS_BASE + 0.05)
			t.expect((unit.Plate.Outline :: ImageLabel).ImageTransparency).toBeGreaterThan(0.3)
			-- the pill's number keeps the template's scaled text (it pops with its box)
			local amount = (screen :: any).Currency.Amount :: TextLabel
			t.expect(amount.TextScaled).toBe(true)
			coins:Destroy()
			-- Destroy puts the template's parts back as authored and removes what it made
			t.expect((unit :: Frame).Size.X.Scale).toBeCloseTo(1.2292, 1e-4)
			t.expect(feed:FindFirstChild("Bonus4")).toBeNil()
			t.expect((reason :: Instance):FindFirstChild("Shade")).toBeNil()
			gui:Destroy()
		end)

		t.it("binds copies of the real parts (the Final template's, else the import's) without tags or doubles", function()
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
			t.expect(view.FeedPx.W > 150 and view.FeedPx.W < 500).toBe(true)
			coins:OnReward({ SPLAT, HEADSHOT, DOMINATING }, T0, splatOf(2))
			run(coins, T0, T0 + 1.2)
			view = coins:Inspect()
			t.expect(view.Main.Amount).toBe("13")
			t.expect(#view.Bonuses).toBe(2)
			local feed = screen:FindFirstChild("CoinFeed") :: Frame
			for _, d in feed:GetDescendants() do
				if d:IsA("TextLabel") and d.Visible and string.find(d.Text, "<font", 1, true) ~= nil then
					t.expect(d.RichText).toBe(true)
				end
			end
			t.expect(count(feed, "Unit")).toBe(1)
			t.expect(view.Pill.Shown).toBe(true)
			-- on the Final template nothing structural is built at bind: only the per-bind Shade copies (and the flying
			-- coins' sprites in their holder) are runtime parts
			if final then
				t.expect(view.Built).toEqual({ CoinFeed = "Template", Currency = "Template", FlyingCoins = "Template" })
				for _, name in { "CoinFeed", "Currency" } do
					for _, d in (screen:FindFirstChild(name) :: Instance):GetDescendants() do
						if d:GetAttribute("HudNewRuntime") == true and d.Name ~= "Shade" then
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

	t.describe("Final.Coins (coin feed M1-M7)", function()
		t.it("M1: the plate and its line pop up calmly together, wiggle a little, the name in its ink, the amount counts up", function()
			local coins, screen, gui = setup(false)
			coins:OnReward({ SPLAT }, T0, splatOf(2))
			local first = nil :: any
			local peak, low, turn, smear = 0, 9, 0, 0
			local early = 0
			run(coins, T0, T0 + 1.4, function(now)
				local main = coins:Inspect().Main
				if main == nil then
					return
				end
				if first == nil then
					first = main
				end
				peak = math.max(peak, main.Scale.X)
				low = math.min(low, main.Scale.X)
				turn = math.max(turn, math.abs(main.Rotation))
				smear = math.max(smear, main.Smear)
				if now < T0 + 0.17 then
					early = math.max(early, math.abs(main.Rotation))
				end
			end)
			t.expect(low).toBeGreaterThanOrEqual(0.7) -- from x0.7 ...
			t.expect(peak).toBeGreaterThan(1.02) -- ... a gentle overshoot ...
			t.expect(peak).toBeLessThan(1.07)
			t.expect(early).toBeLessThan(1e-6) -- no turn while it pops
			t.expect(turn).toBeGreaterThan(0.3) -- the small wiggle as it lands
			t.expect(turn).toBeLessThanOrEqual(1.6)
			t.expect(smear).toBeGreaterThan(0.3) -- the white streak while the number counts
			local main = coins:Inspect().Main
			t.expect(main.Scale.X).toBeCloseTo(1, 1e-6)
			t.expect(main.Scale.Y).toBeCloseTo(1, 1e-6)
			t.expect(main.Rotation).toBeCloseTo(0, 1e-6)
			t.expect(main.Alpha).toBeCloseTo(1, 1e-6)
			t.expect(main.Amount).toBe("5")
			t.expect(main.Reason).toBe("Splatted VEXA!")
			t.expect(string.find(string.lower(main.Rich), "a2f00c", 1, true) ~= nil).toBe(true) -- VEXA is lime
			-- the line rides the unit: the unit carries the plate, coin, amount and reason
			local unit = (screen :: any).CoinFeed.Unit
			t.expect(unit.Coin.Parent).toBe(unit)
			t.expect(unit.Plate.Parent).toBe(unit)
			t.expect((unit.Reason :: TextLabel).Text).toBe(main.Rich)
			-- the coin pops without spinning: it stays round
			local coin = unit.Coin :: GuiObject
			t.expect(coin.Size.X.Scale * 354).toBeCloseTo(coin.Size.Y.Scale * 89, 1e-3) -- float32 sizes
			-- the droplets came out from under the plate (at their home size now)
			for i = 1, 5 do
				t.expect((unit.Plate["Drop" .. i] :: GuiObject).Visible).toBe(true)
			end
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("M1: the amount counts 0 -> its value over 0.28 s, 0.06 s after the line lands", function()
			local coins, _, gui = setup(false)
			coins:OnReward({ { Kind = "Splat", Amount = 40 } }, T0, splatOf(2))
			run(coins, T0, T0 + 0.07)
			local start = tonumber(coins:Inspect().Main.Amount) :: number
			run(coins, T0 + 0.07, T0 + 0.2)
			local mid = tonumber(coins:Inspect().Main.Amount) :: number
			run(coins, T0 + 0.2, T0 + 0.35)
			t.expect(start).toBeLessThan(5)
			t.expect(mid > start and mid < 40).toBe(true)
			t.expect(coins:Inspect().Main.Amount).toBe("40")
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("M2: a bonus line drops in on top 0.35 s later, the total counts up to it and the plate + line pulse together", function()
			local coins, _, gui = setup(false)
			coins:OnReward({ SPLAT, HEADSHOT, DOMINATING }, T0, splatOf(2))
			run(coins, T0, T0 + 0.34)
			t.expect(#coins:Inspect().Bonuses).toBe(0)
			t.expect(coins:Inspect().Pending).toBe(2)
			local pulse = 0
			local entryY = nil :: number?
			run(coins, T0 + 0.34, T0 + 0.69, function(now)
				local view = coins:Inspect()
				if now > T0 + 0.35 and now < T0 + 0.5 then
					pulse = math.max(pulse, view.Main.Scale.X)
				end
				if entryY == nil and #view.Bonuses > 0 then
					entryY = view.Bonuses[1].Y
				end
			end)
			t.expect(pulse).toBeGreaterThan(1.03) -- x1.05
			t.expect(entryY :: number).toBeLessThan(685) -- it drops in from above its spot
			local view = coins:Inspect()
			t.expect(#view.Bonuses).toBe(1)
			t.expect(view.Bonuses[1].Reason).toBe("Headshot!")
			t.expect(view.Bonuses[1].Amount).toBe("3")
			run(coins, T0 + 0.69, T0 + 1.1)
			view = coins:Inspect()
			t.expect(#view.Bonuses).toBe(2)
			t.expect(view.Bonuses[1].Reason).toBe("Dominating!") -- the newest on top
			t.expect(view.Bonuses[2].Reason).toBe("Headshot!")
			t.expect(view.Bonuses[1].Y).toBeCloseTo(685, 1e-6)
			t.expect(view.Bonuses[2].Y).toBeCloseTo(685 + 35.5, 1e-6)
			t.expect(view.Main.Amount).toBe("13")
			t.expect(view.Main.Reason).toBe("Splatted VEXA!")
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("M3: a new reward shrinks the one on show into the history lines, 42 % then 22 % (M6: 2 at most)", function()
			local coins, _, gui = setup(false)
			coins:OnReward({ SPLAT, HEADSHOT }, T0, splatOf(2))
			run(coins, T0, T0 + 1)
			coins:OnReward({ ASSIST }, T0 + 1)
			run(coins, T0 + 1, T0 + 1.4)
			local view = coins:Inspect()
			t.expect(view.Main.Reason).toBe("Assist!")
			t.expect(#view.Bonuses).toBe(0)
			t.expect(#view.History).toBe(1)
			t.expect(view.History[1].Amount).toBe("8")
			t.expect(view.History[1].Reason).toBe("Splatted VEXA!")
			t.expect(view.History[1].Alpha).toBeCloseTo(0.42, 1e-6)
			coins:OnReward({ SPLAT }, T0 + 1.4, splatOf(4))
			run(coins, T0 + 1.4, T0 + 1.8)
			coins:OnReward({ SPLAT }, T0 + 1.8, splatOf(2))
			run(coins, T0 + 1.8, T0 + 2.2)
			view = coins:Inspect()
			t.expect(#view.History).toBe(2)
			t.expect(view.History[1].Reason).toBe("Splatted FROND!")
			t.expect(view.History[2].Reason).toBe("Assist!")
			t.expect(view.History[1].Alpha).toBeCloseTo(0.42, 1e-6)
			t.expect(view.History[2].Alpha).toBeCloseTo(0.22, 1e-6)
			t.expect(view.History[2].Y - view.History[1].Y).toBeCloseTo(36, 1e-6)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("M4: 3 s after its last line the bonus lines fade bottom-up, the plate dries with its line, history 0.5 s later", function()
			local coins, _, gui = setup(false)
			coins:OnReward({ SPLAT, HEADSHOT, DOMINATING }, T0, splatOf(2))
			local leaveAt = T0 + 0.7 + 3
			run(coins, T0, leaveAt + 0.06)
			local view = coins:Inspect()
			t.expect(view.Bonuses[2].Alpha).toBeLessThan(1) -- the bottom line goes first
			t.expect(view.Bonuses[1].Alpha).toBeCloseTo(1, 1e-6)
			t.expect(view.Main.Alpha).toBeCloseTo(1, 1e-6)
			run(coins, leaveAt + 0.06, leaveAt + 0.65)
			view = coins:Inspect()
			t.expect(#view.Bonuses == 0 or view.Bonuses[1].Alpha < 0.01).toBe(true)
			t.expect(view.Main.Alpha).toBeLessThan(0.6) -- drying ...
			t.expect(view.Main.Scale.X).toBeLessThan(1) -- ... it shrinks as it fades
			run(coins, leaveAt + 0.65, leaveAt + 0.95)
			t.expect(coins:Inspect().HasReward).toBe(false)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("M5 / B1-B4: coins fly to the pill; it slides in, counts profile + this round's coins in yellow, leaves 3.5 s after", function()
			local coins, screen, gui = setup(false)
			t.expect(coins:Inspect().Pill.Shown).toBe(false)
			coins:OnReward({ SPLAT }, T0, splatOf(2))
			run(coins, T0, T0 + 0.5)
			local view = coins:Inspect()
			t.expect(view.Flying).toBe(3) -- coinCount(5)
			t.expect(view.Pill.Shown).toBe(true)
			t.expect(math.abs(view.Pill.Offset)).toBeLessThan(20)
			t.expect(view.Pill.Text).toBe("100,460") -- nothing has landed yet
			local landed = T0 + 0.15 + 2 * 0.06 + 0.55
			run(coins, T0 + 0.5, landed + 0.05)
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
			run(coins, T0 + 0.1, T0 + 1.2)
			t.expect(coins:Inspect().Balance).toBe(100965)
			-- the match pays: RewardGranted first, then the profile that carries the round's 5 (+ the win's 200)
			store.Reward = { Xp = 300, Currency = 205, Lines = {}, LeveledUp = false }
			run(coins, T0 + 1.2, T0 + 1.3)
			t.expect(coins:Inspect().Earned).toBe(5) -- still shown until the profile has it
			store.Profile = { Level = 3, Currency = 101165 }
			run(coins, T0 + 1.3, T0 + 1.4)
			view = coins:Inspect()
			t.expect(view.Earned).toBe(0)
			t.expect(view.Balance).toBe(101165)
			-- a new round's coins start over
			coins:OnReward({ SPLAT }, T0 + 1.4, splatOf(2))
			run(coins, T0 + 1.4, T0 + 2.4)
			t.expect(coins:Inspect().Earned).toBe(5)
			store.Match.MatchId = "match-2"
			run(coins, T0 + 2.4, T0 + 2.5)
			t.expect(coins:Inspect().Earned).toBe(0)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("M6: at most 4 bonus lines; the total keeps them all", function()
			local coins, _, gui = setup(false)
			coins:OnReward({ SPLAT, HEADSHOT, DOMINATING, HEADSHOT, DOMINATING, HEADSHOT }, T0, splatOf(2))
			run(coins, T0, T0 + 2.4)
			local view = coins:Inspect()
			t.expect(#view.Bonuses).toBe(4)
			t.expect(view.Main.Amount).toBe("24")
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("M7: the coin feed, the flying coins and the pill step aside while the big map is open", function()
			local coins, screen, gui = setup(false)
			coins:OnReward({ SPLAT }, T0, splatOf(2))
			run(coins, T0, T0 + 0.5, nil, { Visible = true, MapOpen = true })
			t.expect(((screen :: any).CoinFeed :: Frame).Visible).toBe(false)
			t.expect(((screen :: any).FlyingCoins :: Frame).Visible).toBe(false)
			t.expect(((screen :: any).Currency :: Frame).Visible).toBe(false)
			run(coins, T0 + 0.5, T0 + 0.6)
			t.expect(((screen :: any).CoinFeed :: Frame).Visible).toBe(true)
			t.expect(((screen :: any).Currency :: Frame).Visible).toBe(true)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("D29: on a phone only the main line shows and the pill rises 120 px; PhoneLayout = false turns it off", function()
			local coins, screen, gui = setup(false)
			local home = ((screen :: any).Currency :: Frame).Position
			coins:OnReward({ SPLAT, HEADSHOT }, T0, splatOf(2))
			run(coins, T0, T0 + 0.8, nil, nil, "Touch")
			local view = coins:Inspect()
			t.expect(view.Phone).toBe(true)
			t.expect(#view.Bonuses).toBe(0)
			t.expect(view.Main.Amount).toBe("8")
			t.expect(view.Pill.Raised).toBe(true)
			local now = ((screen :: any).Currency :: Frame).Position
			t.expect(now.Y.Scale).toBeCloseTo(home.Y.Scale - 120 / 1080, 1e-6)
			screen:SetAttribute("PhoneLayout", false)
			run(coins, T0 + 0.8, T0 + 0.9, nil, nil, "Touch")
			t.expect(coins:Inspect().Phone).toBe(false)
			t.expect(#coins:Inspect().Bonuses).toBe(1)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("GooFx = false: no droplets (the flat look)", function()
			local coins, screen, gui = setup(false)
			screen:SetAttribute("GooFx", false)
			coins:OnReward({ SPLAT }, T0, splatOf(2))
			run(coins, T0, T0 + 0.6)
			for i = 1, 5 do
				t.expect(((screen :: any).CoinFeed.Unit.Plate["Drop" .. i] :: GuiObject).Visible).toBe(false)
			end
			t.expect(((screen :: any).CoinFeed.Unit :: Frame).Visible).toBe(true)
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("names the splatted player from OnEvent too, whichever call comes first", function()
			local coins, _, gui = setup(false)
			coins:OnEvent("CombatantEliminated", splatOf(2), T0)
			coins:OnReward({ SPLAT }, T0)
			run(coins, T0, T0 + 0.3)
			t.expect(coins:Inspect().Main.Reason).toBe("Splatted VEXA!")
			coins:OnReward({ SPLAT }, T0 + 0.3)
			coins:OnEvent("CombatantEliminated", splatOf(4), T0 + 0.3)
			run(coins, T0 + 0.3, T0 + 0.6)
			t.expect(coins:Inspect().Main.Reason).toBe("Splatted FROND!")
			-- nobody to name: "Splatted!"
			coins:OnReward({ SPLAT }, T0 + 0.6)
			run(coins, T0 + 0.6, T0 + 0.9)
			t.expect(coins:Inspect().Main.Reason).toBe("Splatted!")
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("Reset clears the feed and hides the pill; Destroy removes what it built", function()
			local coins, screen, gui = setup(false)
			coins:OnReward({ SPLAT, HEADSHOT }, T0, splatOf(2))
			run(coins, T0, T0 + 0.6)
			t.expect(coins:Inspect().HasReward).toBe(true)
			coins:Reset()
			t.expect(coins:Inspect().HasReward).toBe(false)
			t.expect(coins:Inspect().Pending).toBe(0)
			t.expect(((screen :: any).CoinFeed.Unit :: Frame).Visible).toBe(false)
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
			t.expect(coins:Inspect().Looked).toBe(true) -- bound at rest: the looks it fades from are the authored ones
			coins:OnReward({ SPLAT, HEADSHOT }, T0, splatOf(2))
			run(coins, T0, T0 + 1)
			local feed = (screen :: any).CoinFeed
			local unit, bonus = feed.Unit, feed.Bonus1
			local parts: { Instance } = {
				unit.Coin,
				unit.Amount.Text,
				unit.Amount.Text:FindFirstChildOfClass("UIStroke"),
				unit.Amount.Shade,
				unit.Reason.Text,
				unit.Reason.Shade,
				unit.Plate.Body,
				unit.Plate.Gloss,
				bonus.Coin,
				bonus.Amount.Text,
				bonus.Reason.Shade,
			}
			local looks = {}
			for i, part in parts do
				looks[i] = transparencyOf(part)
			end
			t.expect(looks[2]).toBeCloseTo(0, 1e-3)
			t.expect(looks[8]).toBeCloseTo(GLOSS_BASE, 1e-3)
			-- a fade starts and drives every part (here 1 is written into all of them); Coins steps on and writes none
			fade.Running = true
			for _, d in feed:GetDescendants() do
				if d:IsA("TextLabel") then
					d.TextTransparency = 1
				elseif d:IsA("ImageLabel") then
					d.ImageTransparency = 1
				elseif d:IsA("UIStroke") then
					d.Transparency = 1
				end
			end
			run(coins, T0 + 1, T0 + 1.3)
			t.expect(coins:Inspect().Fading).toBe(true)
			t.expect(coins:Inspect().Main.Amount).toBe("8") -- the line goes on (its words, poses)
			for _, part in parts do
				t.expect(transparencyOf(part)).toBe(1)
			end
			-- it ends, even without writing back what it recorded: the next quiet Step restores every driven part
			fade.Running = false
			run(coins, T0 + 1.3, T0 + 1.3 + 1 / 60)
			t.expect(coins:Inspect().Fading).toBe(false)
			for i, part in parts do
				t.expect(transparencyOf(part)).toBeCloseTo(looks[i], 1e-3)
			end
			coins:Destroy()
			gui:Destroy()
		end)

		t.it("bound during the screen's show fade, it reads the authored looks once the fade ends (not its ~1), copies too", function()
			local fade = { Running = true }
			local gui, screen = host()
			importTree(screen)
			for _, d in screen:GetDescendants() do
				if d.Name == "Shadow" and d:IsA("TextLabel") then
					d.TextTransparency = 0.25 -- the shadows' authored look
				end
			end
			local settle = screenFade(screen)
			local coins = Coins.new({ Screen = screen, Store = world(), Gui = gui, Now = T0, Transitions = transitionsOf(fade) }) :: any
			t.expect(coins:Inspect().Fading).toBe(true)
			t.expect(coins:Inspect().Looked).toBe(false)
			local feed = (screen :: any).CoinFeed
			local unit = feed.Unit
			coins:OnReward({ SPLAT, HEADSHOT, DOMINATING, HEADSHOT, DOMINATING }, T0, splatOf(2))
			run(coins, T0, T0 + 0.3)
			t.expect(coins:Inspect().Looked).toBe(false)
			t.expect((unit.Plate.Gloss :: ImageLabel).ImageTransparency).toBe(1) -- the fade's, left alone
			t.expect((unit :: Frame).Visible).toBe(true) -- the line itself goes on
			-- the fade ends and writes back what it recorded (not the 4th bonus row: Coins copied it from the 3rd mid-fade)
			settle()
			fade.Running = false
			run(coins, T0 + 0.3, T0 + 2)
			local view = coins:Inspect()
			t.expect(view.Looked).toBe(true)
			t.expect(#view.Bonuses).toBe(4)
			t.expect((unit.Plate.Gloss :: ImageLabel).ImageTransparency).toBeCloseTo(GLOSS_BASE, 1e-3)
			t.expect((unit.Plate.Body :: ImageLabel).ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect((unit.Amount.Text :: TextLabel).TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect((unit.Amount.Shade :: TextLabel).TextTransparency).toBeCloseTo(0.25, 1e-3)
			-- the copied row took its source's looks once the fade had written them back
			local bonus4 = feed.Bonus4
			t.expect(bonus4:GetAttribute("HudNewRuntime")).toBe(true)
			t.expect((bonus4.Amount.Shadow :: TextLabel).TextTransparency).toBeCloseTo(0.25, 1e-3)
			t.expect((bonus4.Amount.Shade :: TextLabel).Visible).toBe(true)
			t.expect((bonus4.Amount.Shade :: TextLabel).TextTransparency).toBeCloseTo(0.25, 1e-3)
			t.expect((bonus4.Reason.Text :: TextLabel).TextTransparency).toBeCloseTo(0, 1e-3)
			-- Destroy leaves the template's parts at their authored looks (a later bind reads them)
			run(coins, T0 + 2, T0 + 5.3) -- drying away
			t.expect((unit.Plate.Gloss :: ImageLabel).ImageTransparency).toBeGreaterThan(GLOSS_BASE + 0.05)
			coins:Destroy()
			t.expect((unit.Plate.Gloss :: ImageLabel).ImageTransparency).toBeCloseTo(GLOSS_BASE, 1e-3)
			t.expect((unit.Plate.Drop1 :: ImageLabel).ImageTransparency).toBeCloseTo(0, 1e-3)
			gui:Destroy()
		end)

		t.it("asks the real UiScreens.Transitions about its ScreenGui: no writes while it plays, healed after", function()
			local Transitions = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens.Transitions) :: any
			local gui, screen = host()
			importTree(screen)
			local coins = Coins.new({ Screen = screen, Store = world(), Gui = gui, Now = T0, Transitions = Transitions }) :: any
			coins:OnReward({ SPLAT }, T0, splatOf(2))
			run(coins, T0, T0 + 1)
			t.expect(coins:Inspect().Fading).toBe(false)
			local gloss = (screen :: any).CoinFeed.Unit.Plate.Gloss :: ImageLabel
			local text = (screen :: any).CoinFeed.Unit.Amount.Text :: TextLabel
			-- a show fade from hidden: it records the looks and draws its first frame (everything at 1)
			Transitions.Play(gui, "Fade", "In", 0.3)
			run(coins, T0 + 1, T0 + 1.1)
			t.expect(coins:Inspect().Fading).toBe(true)
			t.expect(gloss.ImageTransparency).toBe(1)
			t.expect(text.TextTransparency).toBe(1)
			-- stopped: the recorded looks come back, and Coins steps on from them
			Transitions.Cancel(gui)
			run(coins, T0 + 1.1, T0 + 1.2)
			t.expect(coins:Inspect().Fading).toBe(false)
			t.expect(gloss.ImageTransparency).toBeCloseTo(GLOSS_BASE, 1e-3)
			t.expect(text.TextTransparency).toBeCloseTo(0, 1e-3)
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

	t.describe("Final.Coins (shades)", function()
		-- a part's Text and Shade: the same flags, size and font, and (where Studio lays the screen out) the same TextBounds
		local function sameWords(part: any, drawn: boolean): boolean
			local text, shade = part.Text :: TextLabel, part.Shade :: TextLabel
			t.expect(text.TextScaled).toBe(false)
			t.expect(shade.TextScaled).toBe(false)
			t.expect(text.RichText).toBe(true)
			t.expect(shade.RichText).toBe(true)
			t.expect(shade.TextSize).toBeCloseTo(text.TextSize, 1e-3)
			t.expect(shade.FontFace == text.FontFace).toBe(true)
			t.expect(shade.Size).toEqual(text.Size)
			if drawn and text.TextBounds.X > 0 then
				t.expect(shade.TextBounds.X).toBeCloseTo(text.TextBounds.X, 0.01)
				t.expect(shade.TextBounds.Y).toBeCloseTo(text.TextBounds.Y, 0.01)
				return true
			end
			return false
		end

		t.it("every Shade lays its words out exactly like its Text: main, bonus and history lines (the same TextBounds)", function()
			-- TextBounds need a laid-out screen: each tree's ScreenGui in CoreGui (Edit mode: never the place)
			local okCore, core = pcall(function(): Instance
				return game:GetService("CoreGui")
			end)
			for _, tree in { "import", "real" } do
				local gui, screen = host()
				if tree == "import" then
					importTree(screen)
				elseif realTree(screen) == nil then
					gui:Destroy()
					continue -- nothing in the place to copy yet
				end
				local drawn = okCore and pcall(function()
					gui.Parent = core
				end)
				local coins = Coins.new({ Screen = screen, Store = world(), Gui = gui, Now = T0 }) :: any
				coins:OnReward({ SPLAT, HEADSHOT, DOMINATING }, T0, splatOf(2))
				run(coins, T0, T0 + 1.4)
				task.wait()
				task.wait()
				local feed = (screen :: any).CoinFeed
				t.expect(#coins:Inspect().Bonuses).toBe(2)
				local measured = 0
				for _, part in { feed.Unit.Amount, feed.Unit.Reason, feed.Bonus1.Amount, feed.Bonus1.Reason, feed.Bonus2.Reason } do
					if sameWords(part, drawn) then
						measured += 1
					end
				end
				-- the next reward moves this one into the history lines
				coins:OnReward({ ASSIST }, T0 + 1.4)
				run(coins, T0 + 1.4, T0 + 2)
				task.wait()
				task.wait()
				t.expect(coins:Inspect().History[1].Amount).toBe("13")
				for _, part in { feed.Hist1.Amount, feed.Hist1.Reason, feed.Unit.Reason } do
					if sameWords(part, drawn) then
						measured += 1
					end
				end
				if drawn then
					t.expect(tree .. " " .. measured).toBe(tree .. " 8") -- Studio laid the screen out: every pair was measured
				end
				coins:Destroy()
				gui:Destroy()
			end
		end)

		t.it("UiScale (the HUD's ScreenGui attached first, as live) no longer turns its Text labels back to TextScaled", function()
			local UiScale = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiScale) :: any
			local gui, screen = host()
			importTree(screen)
			local attachment = UiScale.Attach(gui)
			task.wait() -- it now watches every FitLine label (each Text and Shadow) and re-fits it as its box changes size
			local coins = Coins.new({ Screen = screen, Store = world(), Gui = gui, Now = T0 }) :: any
			task.wait()
			coins:OnReward({ SPLAT, HEADSHOT }, T0, splatOf(2))
			local now = T0
			for _ = 1, 6 do
				run(coins, now, now + 0.2) -- the boxes pop and wiggle: their sizes change every frame
				now += 0.2
				task.wait() -- UiScale's size handlers run
			end
			local feed = (screen :: any).CoinFeed
			for _, part in { feed.Unit.Amount, feed.Unit.Reason, feed.Bonus1.Amount, feed.Bonus1.Reason } do
				sameWords(part, false)
			end
			attachment:Destroy()
			coins:Destroy()
			gui:Destroy()
		end)
	end)
end
