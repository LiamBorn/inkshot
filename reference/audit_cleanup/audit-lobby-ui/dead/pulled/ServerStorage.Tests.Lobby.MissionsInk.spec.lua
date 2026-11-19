--!strict
-- Lobby/MissionsInk (2026-11-04, Missions build; reference/missions/build/ms-ink/CHANGES.md): the Missions screen's
-- ink (PLAN.md §5a I1-I11, D22-D27) on the InkSplat kit. A click lands the button's own splat at its LEFT end in its
-- colour (1.43 x its height, 7.5 % in, -9 deg, behind its art), holds 0.35 s and dries 0.20 s Quad In; CLAIM alone
-- wears it while selected; CLAIM's drawn splat lands on the click and takes CLAIMED's #1B1B1B as it dries; the
-- selected-tab splat jumps and lands; kit splats land behind what they react to; droplets keep the kit's budget; the
-- ink runs on its own clock (Step(dt) only) and leaves nothing behind.
-- A code-built fake board (CONTRACT §2 names) in an unparented ScreenGui; every instant is sampled with Step.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local InkSplat = require(Client.UI.InkSplat)
local Missions = Client.Controllers.PassController.Missions
local MissionsInk = require(Missions.MissionsInk)
local MissionsMotion = require(Missions.MissionsMotion)

local STAMP = InkSplat.Presets.Stamp
local GREEN = Color3.fromHex("49F365")
local RED = Color3.fromHex("FF3D5E")
local DARK = Color3.fromHex("262626")
local CLAIMED = Color3.fromHex("1B1B1B")
local INK_DARK = Color3.fromHex("1F9C3C")
local SPLAT_IMAGE = "rbxassetid://104354803303416"

type World = {
	Gui: ScreenGui,
	Board: Frame,
	Layer: Frame,
	Ink: any,
	T: number,
	Tier: { string },
	P: { [string]: GuiObject },
}

local function part(class: string, name: string, parent: Instance, cx: number, cy: number, w: number, h: number, z: number): GuiObject
	local made = Instance.new(class) :: GuiObject
	made.Name = name
	made.AnchorPoint = Vector2.new(0.5, 0.5) -- the user's rule: centred anchors
	made.Position = UDim2.fromOffset(cx, cy)
	made.Size = UDim2.fromOffset(w, h)
	made.ZIndex = z
	made.BackgroundTransparency = 1
	made.Parent = parent
	return made
end

-- a bar button laid out like the template's: ImageButton > Art (z 2), Label (z 3)
local function bar(name: string, parent: Instance, cx: number, cy: number, w: number, h: number, z: number): GuiObject
	local button = part("ImageButton", name, parent, cx, cy, w, h, z)
	part("ImageLabel", "Art", button, w / 2, h / 2, w, h, 2)
	part("TextLabel", "Label", button, w / 2, h / 2, w, h, 3)
	return button
end

local function world(options: { [string]: any }?): World
	local o = options or {}
	local tier = { o.Tier or "High" }
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local P: { [string]: GuiObject } = {}
	local board = part("Frame", "Board", gui, 400, 300, 800, 600, 1) :: Frame
	local templates = part("Frame", "Templates", board, 400, 300, 800, 600, 1)
	templates.Visible = false
	local splat = part("ImageLabel", "Splat", templates, 50, 50, 100, 100, 1) :: ImageLabel
	splat.Image = SPLAT_IMAGE
	local drop = part("Frame", "Drop", templates, 10, 10, 10, 10, 1)
	drop.BackgroundTransparency = 0
	Instance.new("UICorner").Parent = drop
	-- the left column (DAILY 400 x 103 as in Figma, RESET, BACK) and the rail with DAILY's splat
	local left = part("Frame", "Left", board, 400, 300, 800, 600, 3)
	P.Panel = part("ImageLabel", "RewardPanel", left, 150, 250, 300, 500, 1)
	local rail = part("Frame", "Rail", left, 220, 300, 440, 600, 2)
	P.DailyBtn = bar("DailyBtn", left, 220, 300, 400, 103, 4)
	P.DailySplat = part("ImageLabel", "DailySplat", rail, 20 + 7.725, 300, 147, 147, 1)
	P.DailySplat.Rotation = -9
	P.ResetBtn = bar("ResetBtn", left, 195, 420, 350, 78, 5)
	P.BackBtn = bar("BackBtn", left, 152, 520, 265, 84, 6)
	P.Ring = part("Frame", "Ring", left, 150, 120, 140, 140, 7)
	P.Tag = part("Frame", "ClaimableTag", left, 150, 210, 272, 46, 8)
	-- the sub tabs (306 x 75 each, 22 px apart) and the selected-tab splat at CHALLENGES' left end (+8, +34)
	local sub = part("Frame", "SubTabs", board, 640, 60, 640, 90, 4)
	P.SubTabs = sub
	P.RewardsBtn = bar("RewardsBtn", sub, 153, 37.5, 306, 75, 2)
	P.ChallengesBtn = bar("ChallengesBtn", sub, 481, 37.5, 306, 75, 3)
	P.TabSplat = part("ImageLabel", "TabSplat", sub, 336, 34, 120, 120, 1)
	P.TabSplat.Rotation = -9
	-- a card with its title and a 128 x 46 CLAIM holding the user's drawn splat (hidden at rest)
	local card = part("Frame", "Card", board, 560, 300, 460, 77, 5)
	P.Card = card
	local title = part("TextLabel", "Title", card, 28 + 200, 27, 400, 22, 3) :: TextLabel
	title.Text = "SPLAT 15 ENEMIES"
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 21
	title.TextXAlignment = Enum.TextXAlignment.Left
	P.Title = title
	local claim = part("ImageButton", "ClaimBtn", card, 380, 38.5, 128, 46, 6)
	part("ImageLabel", "Glow", claim, 64, 23, 140, 58, 1)
	part("ImageLabel", "Art", claim, 64, 23, 128, 46, 2)
	part("TextLabel", "Label", claim, 64, 23, 128, 46, 3)
	local drawn = part("ImageLabel", "Splat", claim, 2.8, 28.1, 59.9, 57.1, 5) :: ImageLabel
	drawn.Rotation = -29.2
	drawn.Image = SPLAT_IMAGE
	drawn.ImageColor3 = GREEN
	drawn.ImageTransparency = 1
	P.ClaimBtn = claim
	P.ClaimSplat = drawn
	-- the "+" square whose own image is its art (no children), and a scrolling list
	local coins = part("Frame", "Coins", board, 700, 30, 192, 43, 6)
	P.Coins = coins
	P.PlusBtn = part("ImageButton", "PlusBtn", coins, 170, 21.5, 35, 35, 3)
	P.Icon = part("ImageLabel", "Icon", coins, 12, 21.5, 50, 50, 2)
	local list = part("ScrollingFrame", "List", board, 560, 480, 460, 200, 7)
	P.List = list
	P.ListCard = part("Frame", "ListCard", list, 230, 40, 440, 77, 1)
	P.Hidden = part("Frame", "Hidden", board, 0, 0, 0, 0, 9)
	local layer = part("Frame", "FlyLayer", board, 400, 300, 800, 600, 50) :: Frame
	local ink = MissionsInk.new(layer, {
		Splat = splat,
		Drop = drop,
		Size = 0.6,
		TimeScale = 4,
		Motion = MissionsMotion,
		Switches = o.Switches,
		Tier = function(): string
			return tier[1]
		end,
		Seed = 11,
	})
	return { Gui = gui, Board = board, Layer = layer, Ink = ink, T = 0, Tier = tier, P = P }
end

-- moves the ink's own clock to `t` seconds after the world was made
local function stepTo(w: World, t: number): boolean
	local busy = w.Ink:Step(t - w.T)
	w.T = t
	return busy
end

local function centreOf(g: GuiObject): Vector2
	return g.AbsolutePosition + g.AbsoluteSize / 2
end

local function shownDrops(layer: Frame): number
	local count = 0
	for _, item in layer:GetChildren() do
		if item.Name == "Droplet" and (item :: GuiObject).Visible then
			count += 1
		end
	end
	return count
end

local function holders(parent: Instance): { Frame }
	local list: { Frame } = {}
	for _, item in parent:GetChildren() do
		if item.Name == "InkSplat" and item:IsA("Frame") then
			table.insert(list, item)
		end
	end
	return list
end

local function images(holder: Instance): { ImageLabel }
	local list: { ImageLabel } = {}
	for _, item in holder:GetChildren() do
		if item:IsA("ImageLabel") then
			table.insert(list, item)
		end
	end
	table.sort(list, function(a, b)
		return a.ZIndex < b.ZIndex
	end)
	return list
end

local function made(root: Instance): number
	local count = 0
	for _, item in root:GetDescendants() do
		if item:GetAttribute(MissionsInk.Attribute) ~= nil then
			count += 1
		end
	end
	return count
end

local function close(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 2e-3 and math.abs(a.G - b.G) < 2e-3 and math.abs(a.B - b.B) < 2e-3
end

return function(t: TestKit.Context)
	t.describe("MissionsInk set-up", function()
		t.it("uses CONTRACT §5's colours and switches, the kit's speed and MissionsMotion's numbers", function()
			t.expect(InkSplat.TimeScale).toBe(4)
			t.expect(MissionsInk.Size).toBe(0.6)
			t.expect(MissionsInk.TimeScale).toBe(4)
			t.expect(MissionsInk.Colors.Green).toEqual(GREEN)
			t.expect(MissionsInk.Colors.Red).toEqual(RED)
			t.expect(MissionsInk.Colors.Dark).toEqual(DARK)
			t.expect(MissionsInk.Colors.Coin).toEqual(Color3.fromHex("FCC604"))
			t.expect(MissionsInk.Colors.Gem).toEqual(Color3.fromHex("2E95FA"))
			t.expect(MissionsInk.Colors.Claimed).toEqual(CLAIMED)
			t.expect(MissionsInk.Colors.Pink).toEqual(Color3.fromHex("F3496E"))
			t.expect(MissionsInk.Switches.InkFx).toBe(true)
			t.expect(MissionsInk.Switches.ClickSplatSide).toBe("Left")
			t.expect(MissionsInk.Switches.SelectSplat).toBe("Click")
			t.expect(MissionsInk.Switches.ClickBurst).toBe(false)
			t.expect(MissionsInk.Switches.ClaimSplat).toBe("OnClick")
			t.expect(MissionsInk.Switches.ClaimSelectSplat).toBe(true)
			t.expect(MissionsInk.Budget.High).toBe(10)
			t.expect(MissionsInk.Budget.Medium).toBe(6)
			t.expect(MissionsInk.Budget.Low).toBe(0)
			local w = world()
			local n = w.Ink._n
			t.expect(n.PressSize).toBe(MissionsMotion.T.Press.Splat.Size)
			t.expect(n.Inset).toBe(MissionsMotion.T.Press.Splat.Inset)
			t.expect(n.Rotation).toBe(MissionsMotion.T.Press.Splat.Rotation)
			t.expect(n.Hold).toBe(MissionsMotion.T.Press.Splat.Hold)
			t.expect(n.PressDry).toBe(MissionsMotion.T.Press.SplatDry.Time)
			t.expect(n.ClaimDrops).toBe(MissionsMotion.T.Claim.Splat.Drops)
			t.expect(n.ClaimDryAt).toBe(MissionsMotion.T.Claim.SplatDry.Delay)
			t.expect(n.TabDelay).toBe(MissionsMotion.T.Tab.Splat.Delay)
			local seen = w.Ink:Inspect()
			t.expect(seen.Size).toBe(0.6)
			t.expect(seen.TimeScale).toBe(4)
			t.expect(seen.Busy).toBe(false)
			t.expect(w.Ink:Step(1)).toBe(false) -- nothing live: Step returns at once
			t.expect(made(w.Gui)).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("runs only on its own clock: nothing moves between Steps", function()
			local w = world()
			w.Ink:ClickSplat(w.P.DailyBtn, GREEN)
			local image = w.Ink:SplatOf(w.P.DailyBtn) :: ImageLabel
			local before = image.Size
			task.wait(0.1)
			t.expect(image.Size).toEqual(before)
			w.Ink:Step(0)
			t.expect(image.Size).toEqual(before)
			w.Gui:Destroy()
		end)
	end)

	t.describe("MissionsInk ClickSplat (I3, D23 / D24 / D26)", function()
		t.it("lands at the 400 x 103 bar's left end: 1.43 x its height, 7.5 % in, -9 deg, behind its art", function()
			local w = world()
			local daily = w.P.DailyBtn
			local handle = w.Ink:ClickSplat(daily, GREEN)
			t.expect(handle).never.toBeNil()
			local image = handle.Image :: ImageLabel
			t.expect(image.Parent).toBe(daily)
			t.expect(image.Name).toBe("ClickSplat")
			t.expect(image.Archivable).toBe(false)
			t.expect(image.Image).toBe(SPLAT_IMAGE) -- the Map Voting splat (Templates.Splat)
			t.expect(image.ZIndex).toBe(1) -- under Art (2) and Label (3)
			t.expect(image.ImageColor3).toEqual(GREEN)
			t.expect(image.ImageTransparency).toBeCloseTo(0, 1e-6) -- shown at once, no fade-in
			local r = 103 / 400
			t.expect(image.Position.X.Scale).toBeCloseTo(0.075 * r, 1e-5)
			t.expect(image.Position.Y.Scale).toBeCloseTo(0.5, 1e-6)
			-- the kit's Stamp from x1.6, turning in from 6 deg
			t.expect(image.Size.X.Scale).toBeCloseTo(1.43 * r * STAMP.From, 1e-4)
			t.expect(image.Size.Y.Scale).toBeCloseTo(1.43 * STAMP.From, 1e-4)
			t.expect(math.abs(math.abs(image.Rotation + 9) - STAMP.Turn) < 1e-3).toBe(true)
			-- at rest (a long hold, so it is still there): 147.29 px square, its centre 7.725 px in from the bar's left
			-- edge, at mid-height
			w.Ink:Clear()
			local again = w.Ink:ClickSplat(daily, GREEN, { Hold = 5 })
			t.expect(again.Image).toBe(image) -- the same pooled splat
			stepTo(w, InkSplat.landEnd(STAMP) + 0.01)
			local splat = again.Image :: ImageLabel
			t.expect(splat.AbsoluteSize.X).toBeCloseTo(1.43 * 103, 0.6)
			t.expect(splat.AbsoluteSize.Y).toBeCloseTo(1.43 * 103, 0.6)
			local edge = daily.AbsolutePosition
			local c = centreOf(splat)
			t.expect(c.X - edge.X).toBeCloseTo(0.075 * 103, 0.6)
			t.expect(c.Y - edge.Y).toBeCloseTo(103 / 2, 0.6)
			t.expect(splat.Rotation).toBeCloseTo(-9, 1e-3)
			w.Gui:Destroy()
		end)

		t.it("holds 0.35 s, then dries x0.85 + fade over 0.20 s Quad In, and hides", function()
			local w = world()
			local handle = w.Ink:ClickSplat(w.P.BackBtn, RED)
			local image = handle.Image :: ImageLabel
			local r = 84 / 265
			stepTo(w, 0.34)
			t.expect(image.ImageTransparency).toBeCloseTo(0, 1e-6)
			t.expect(image.Visible).toBe(true)
			local land = InkSplat.land(0.45, STAMP, 1).Scale
			stepTo(w, 0.45) -- 0.10 s into the dry: v = 0.25
			t.expect(image.ImageTransparency).toBeCloseTo(0.25, 1e-3)
			t.expect(image.Size.Y.Scale).toBeCloseTo(1.43 * land * (1 - 0.15 * 0.25), 1e-4)
			t.expect(image.Size.X.Scale).toBeCloseTo(1.43 * r * land * (1 - 0.15 * 0.25), 1e-4)
			t.expect(stepTo(w, 0.551)).toBe(true) -- droplets still sit
			t.expect(image.Visible).toBe(false)
			t.expect(image.ImageTransparency).toBe(1)
			t.expect(w.Ink:Inspect().ButtonsLive).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("takes each button's colour and throws round(6 x 0.8) = 5 droplets of it", function()
			local w = world()
			local cases = {
				{ w.P.BackBtn, RED },
				{ w.P.ResetBtn, DARK },
				{ w.P.DailyBtn, GREEN },
			}
			for _, case in cases do
				local before = w.Ink:Inspect().Drops
				local handle = w.Ink:ClickSplat(case[1], case[2])
				t.expect(handle.Image.ImageColor3).toEqual(case[2])
				t.expect(w.Ink:Inspect().Drops - before).toBe(5)
			end
			-- RESET's first press turns it red (SURE?): the binder passes the colour the click leaves it
			local sure = w.Ink:ClickSplat(w.P.ResetBtn, RED, { Drops = 5 })
			t.expect(sure.Image.ImageColor3).toEqual(RED)
			t.expect(#w.P.ResetBtn:GetChildren()).toBe(3) -- one splat per button: Art, Label, ClickSplat
			stepTo(w, 0.3)
			local colors = {}
			for _, item in w.Layer:GetChildren() do
				if item.Name == "Droplet" and (item :: Frame).Visible then
					colors[(item :: Frame).BackgroundColor3:ToHex()] = true
				end
			end
			t.expect(colors[RED:ToHex()]).toBe(true)
			t.expect(colors[DARK:ToHex()]).toBe(true)
			t.expect(colors[GREEN:ToHex()]).toBe(true)
			w.Gui:Destroy()
		end)

		t.it("wears the '+' square's centred (1.6 x its height); a button whose own image is its art gets a box just under it", function()
			local w = world()
			local plus = w.P.PlusBtn
			local handle = w.Ink:ClickSplat(plus, Color3.fromHex("FCC604"), { Centre = true, Hold = 5 })
			local image = handle.Image :: ImageLabel
			local holder = image.Parent :: Frame
			t.expect(holder.Name).toBe("ClickSplatHolder")
			t.expect(holder.Parent).toBe(w.P.Coins)
			t.expect(holder.ZIndex).toBe(plus.ZIndex - 1)
			t.expect(holder.Position).toEqual(plus.Position)
			t.expect(holder.Size).toEqual(plus.Size)
			t.expect(holder.AnchorPoint).toEqual(plus.AnchorPoint)
			t.expect(image.Position).toEqual(UDim2.fromScale(0.5, 0.5))
			stepTo(w, InkSplat.landEnd(STAMP) + 0.01)
			t.expect(image.AbsoluteSize.Y).toBeCloseTo(1.6 * 35, 0.6)
			t.expect((centreOf(image) - centreOf(plus)).Magnitude < 0.6).toBe(true)
			w.Gui:Destroy()
		end)

		t.it("ClickSplatSide Center centres it; ClickBurst adds the 11-04 burst behind the button", function()
			local w = world({ Switches = { ClickSplatSide = "Center", ClickBurst = true } })
			local handle = w.Ink:ClickSplat(w.P.BackBtn, RED, { Hold = 5 })
			t.expect(handle.Image.Position).toEqual(UDim2.fromScale(0.5, 0.5))
			local burst = holders(w.P.BackBtn.Parent :: Instance)
			t.expect(#burst).toBe(1)
			t.expect(burst[1].ZIndex).toBe(w.P.BackBtn.ZIndex - 1)
			w.Gui:Destroy()
		end)

		t.it("the earlier looks (SelectSplat Hover, CornerSplats off) burst at the left end instead of the splat", function()
			for _, switches in { { SelectSplat = "Hover" }, { CornerSplats = false } } do
				local w = world({ Switches = switches })
				local back = w.P.BackBtn
				t.expect(w.Ink:ClickSplat(back, RED, { Drops = 7 })).toBeNil()
				t.expect(w.Ink:SplatOf(back)).toBeNil()
				local burst = holders(back.Parent :: Instance)
				t.expect(#burst).toBe(1)
				-- at the left end: 12 % of its height in, 1.15 x 1.5 x its height
				local centre = centreOf(burst[1])
				t.expect(centre.X - back.AbsolutePosition.X).toBeCloseTo(0.12 * 84, 0.6)
				t.expect(burst[1].AbsoluteSize.X).toBeCloseTo(1.5 * 1.15 * 84, 0.6)
				t.expect(images(burst[1])[1].ImageColor3).toEqual(RED)
				t.expect(w.Ink:Inspect().Drops).toBe(6) -- round(7 x 0.8)
				w.Gui:Destroy()
			end
		end)

		t.it("InkFx off: the splat simply shows (no landing, no droplets) and the kit splats stay away", function()
			local w = world({ Switches = { InkFx = false } })
			local handle = w.Ink:ClickSplat(w.P.DailyBtn, GREEN)
			t.expect(handle.Image.Size.Y.Scale).toBeCloseTo(1.43, 1e-4)
			t.expect(handle.Image.Rotation).toBeCloseTo(-9, 1e-4)
			t.expect(w.Ink:Inspect().Drops).toBe(0)
			w.Ink:Land(w.P.Ring, nil, "Splat", { Drops = 6 })
			w.Ink:OpenFlash(w.P.Panel)
			t.expect(w.Ink:Inspect().Splats).toBe(0)
			stepTo(w, 0.6)
			t.expect(handle.Image.Visible).toBe(false)
			w.Gui:Destroy()
		end)
	end)

	t.describe("MissionsInk SelectSplat (D27: CLAIM only)", function()
		t.it("CLAIM wears it while selected (3 drops), keeps it still, dries it 0.20 s when let go", function()
			local w = world()
			local claim = w.P.ClaimBtn
			w.Ink:SelectSplat(claim, true, GREEN)
			local image = w.Ink:SplatOf(claim) :: ImageLabel
			t.expect(image).never.toBeNil()
			t.expect(image.Parent).toBe(claim)
			t.expect(image.ZIndex).toBe(0) -- under Glow (1), Art (2), Label (3) and the drawn Splat (5)
			t.expect(w.Ink:Inspect().Drops).toBe(2) -- max(2, round(3 x 0.8))
			t.expect(image.Position.X.Scale).toBeCloseTo(0.075 * 46 / 128, 1e-5)
			t.expect(image.Size.Y.Scale).toBeCloseTo(1.43 * STAMP.From, 1e-4)
			stepTo(w, InkSplat.landEnd(STAMP) + 0.01)
			t.expect(image.Size.Y.Scale).toBeCloseTo(1.43, 1e-5)
			t.expect(image.ImageTransparency).toBeCloseTo(0, 1e-6)
			stepTo(w, 5) -- still selected: it stays
			t.expect(image.Visible).toBe(true)
			t.expect(image.ImageTransparency).toBeCloseTo(0, 1e-6)
			w.Ink:SelectSplat(claim, true, GREEN) -- selected again: no second landing
			t.expect(w.Ink:Inspect().Drops).toBe(0)
			w.Ink:SelectSplat(claim, false)
			stepTo(w, 5.1)
			t.expect(image.ImageTransparency).toBeCloseTo(0.25, 1e-3)
			stepTo(w, 5.21)
			t.expect(image.Visible).toBe(false)
			t.expect(w.Ink:IsBusy()).toBe(false)
			w.Gui:Destroy()
		end)

		t.it("every other button stays click-only; ClaimSelectSplat false, hidden CLAIMs and Hover mode behave", function()
			local w = world()
			w.Ink:SelectSplat(w.P.BackBtn, true, RED)
			t.expect(w.Ink:SplatOf(w.P.BackBtn)).toBeNil()
			w.P.ClaimBtn.Visible = false -- a CLAIM hidden until its mission is done can't be selected
			w.Ink:SelectSplat(w.P.ClaimBtn, true, GREEN)
			t.expect(w.Ink:SplatOf(w.P.ClaimBtn)).toBeNil()
			w.Gui:Destroy()
			local off = world({ Switches = { ClaimSelectSplat = false } })
			off.Ink:SelectSplat(off.P.ClaimBtn, true, GREEN)
			t.expect(off.Ink:SplatOf(off.P.ClaimBtn)).toBeNil()
			off.Gui:Destroy()
			local hover = world({ Switches = { SelectSplat = "Hover" } })
			hover.Ink:SelectSplat(hover.P.BackBtn, true, RED)
			t.expect(hover.Ink:SplatOf(hover.P.BackBtn)).never.toBeNil()
			hover.Gui:Destroy()
		end)
	end)

	t.describe("MissionsInk ClaimLand / ClaimDry (I5 / I11, D22)", function()
		t.it("the drawn splat lands x1.6 -> 0.96 -> 1 with 10 drops, takes #1B1B1B and dries from +0.30", function()
			local w = world()
			local claim, drawn = w.P.ClaimBtn, w.P.ClaimSplat :: ImageLabel
			w.Ink:SelectSplat(claim, true, GREEN)
			local selection = w.Ink:SplatOf(claim) :: ImageLabel
			stepTo(w, 1)
			local dropsBefore = w.Ink:Inspect().Drops
			w.Ink:ClaimLand(claim)
			t.expect(w.Ink:Inspect().Drops - dropsBefore).toBe(8) -- round(10 x 0.8) (<= 10 on High)
			local scale = drawn:FindFirstChild("InkLand") :: UIScale
			t.expect(scale).never.toBeNil()
			t.expect(scale.Scale).toBeCloseTo(STAMP.From, 1e-5)
			t.expect(drawn.Visible).toBe(true)
			t.expect(drawn.ImageTransparency).toBeCloseTo(0, 1e-6)
			t.expect(drawn.ImageColor3).toEqual(GREEN)
			t.expect(math.abs(math.abs(drawn.Rotation + 29.2) - STAMP.Turn) < 1e-3).toBe(true)
			-- the press lets go of the selection splat
			stepTo(w, 1.05)
			t.expect(selection.ImageTransparency > 0.01).toBe(true)
			stepTo(w, 1.08)
			w.Ink:ClaimDry(claim, CLAIMED) -- CLAIMED shows at +0.08
			stepTo(w, 1.15) -- half way through the 0.14 s Quad Out
			t.expect(close(drawn.ImageColor3, GREEN:Lerp(CLAIMED, 0.75))).toBe(true)
			stepTo(w, 1.25)
			t.expect(close(drawn.ImageColor3, CLAIMED)).toBe(true)
			stepTo(w, 1.29)
			t.expect(drawn.ImageTransparency).toBeCloseTo(0, 1e-6) -- still landed, not drying yet
			local land = InkSplat.land(0.45, STAMP, 1).Scale
			stepTo(w, 1.45) -- 0.15 s into the 0.30 s dry: v = 0.25
			t.expect(drawn.ImageTransparency).toBeCloseTo(0.25, 1e-3)
			t.expect(((drawn:FindFirstChild("InkLand") :: UIScale).Scale)).toBeCloseTo(land * (1 - 0.15 * 0.25), 1e-4)
			stepTo(w, 1.61)
			-- gone, and its look at rest is back (hidden, green, unturned, no InkLand)
			t.expect(drawn.ImageTransparency).toBe(1)
			t.expect(drawn.ImageColor3).toEqual(GREEN)
			t.expect(drawn.Rotation).toBeCloseTo(-29.2, 1e-4)
			t.expect(drawn:FindFirstChild("InkLand")).toBeNil()
			t.expect(w.Ink:Inspect().Claims).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("a late answer still dries: never sooner than 0.22 s after ClaimDry; no colour = a refused claim", function()
			local w = world()
			local claim, drawn = w.P.ClaimBtn, w.P.ClaimSplat :: ImageLabel
			w.Ink:ClaimLand(claim)
			stepTo(w, 0.9)
			t.expect(drawn.ImageTransparency).toBeCloseTo(0, 1e-6)
			t.expect(drawn:FindFirstChild("InkLand")).toBeNil() -- at rest: our UIScale went
			t.expect(w.Ink:IsBusy()).toBe(w.Ink:Inspect().Drops > 0)
			w.Ink:ClaimDry(claim, CLAIMED)
			stepTo(w, 1.11)
			t.expect(drawn.ImageTransparency).toBeCloseTo(0, 1e-6)
			stepTo(w, 1.12 + 0.15)
			t.expect(drawn.ImageTransparency).toBeCloseTo(0.25, 1e-2)
			stepTo(w, 1.5)
			t.expect(drawn.ImageTransparency).toBe(1)
			-- refused: it dries in its own green
			w.Ink:ClaimLand(claim)
			stepTo(w, 1.6)
			w.Ink:ClaimDry(claim)
			stepTo(w, 1.85)
			t.expect(drawn.ImageColor3).toEqual(GREEN)
			stepTo(w, 2.3)
			t.expect(drawn.ImageTransparency).toBe(1)
			w.Gui:Destroy()
		end)
	end)

	t.describe("MissionsInk TabSplat (I2)", function()
		t.it("jumps to the new tab 0.04 s after the switch and lands (Stamp, 5 of 6 drops), then rests", function()
			local w = world()
			local splat = w.P.TabSplat
			local start = splat.Position
			w.Ink:TabSplat(splat, w.P.RewardsBtn)
			stepTo(w, 0.03)
			t.expect(splat.Position).toEqual(start)
			t.expect(splat:FindFirstChild("InkLand")).toBeNil()
			stepTo(w, 0.05)
			t.expect(splat.Position).toEqual(start + (w.P.RewardsBtn.Position - w.P.ChallengesBtn.Position))
			local scale = splat:FindFirstChild("InkLand") :: UIScale
			t.expect(scale).never.toBeNil()
			t.expect(scale.Scale).toBeCloseTo(InkSplat.land(0.01, STAMP, 1).Scale, 1e-4)
			t.expect(w.Ink:Inspect().Drops).toBe(5)
			stepTo(w, 0.04 + InkSplat.landEnd(STAMP) + 0.01)
			t.expect(splat:FindFirstChild("InkLand")).toBeNil()
			t.expect(splat.Rotation).toBeCloseTo(-9, 1e-4)
			t.expect(splat.Position).toEqual(start + (w.P.RewardsBtn.Position - w.P.ChallengesBtn.Position))
			-- back again; then a click on the open tab lands it in place at once
			w.Ink:TabSplat(splat, w.P.ChallengesBtn)
			stepTo(w, 1.0)
			t.expect(splat.Position).toEqual(start)
			w.Ink:TabSplat(splat, w.P.ChallengesBtn)
			t.expect(splat:FindFirstChild("InkLand")).never.toBeNil()
			t.expect(splat.Position).toEqual(start)
			w.Gui:Destroy()
		end)

		t.it("DAILY's splat lands again in place on a DAILY click", function()
			local w = world()
			local splat = w.P.DailySplat
			local start = splat.Position
			w.Ink:TabSplat(splat, w.P.DailyBtn)
			local scale = splat:FindFirstChild("InkLand") :: UIScale
			t.expect(scale).never.toBeNil()
			t.expect(scale.Scale).toBeCloseTo(STAMP.From, 1e-5)
			t.expect(splat.Position).toEqual(start)
			stepTo(w, InkSplat.landEnd(STAMP) + 0.01)
			t.expect(splat:FindFirstChild("InkLand")).toBeNil()
			w.Gui:Destroy()
		end)
	end)

	t.describe("MissionsInk OpenFlash, Land, Dot (I1 / I6 / I7 / I8 / I9)", function()
		t.it("I1: two splats fitted behind the panel (1.12 w x 1.04 h), dark then green, + the tab splats at +0.12", function()
			local w = world()
			local panel = w.P.Panel
			w.Ink:OpenFlash(panel, { Splats = { w.P.DailySplat, w.P.TabSplat } })
			local list = holders(panel.Parent :: Instance)
			t.expect(#list).toBe(1)
			local holder = list[1]
			t.expect(holder.ZIndex).toBe(panel.ZIndex - 1)
			t.expect(holder.AbsoluteSize.X).toBeCloseTo(1.12 * 300, 0.6)
			t.expect(holder.AbsoluteSize.Y).toBeCloseTo(1.04 * 500, 0.6)
			local pieces = images(holder)
			t.expect(#pieces).toBe(2)
			t.expect(pieces[1].ImageColor3).toEqual(INK_DARK)
			t.expect(pieces[2].ImageColor3).toEqual(GREEN)
			t.expect(pieces[2].Size.X.Scale).toBeCloseTo(0.97, 1e-4)
			t.expect(pieces[1].Rotation % 180).toBeCloseTo(0, 1e-4) -- a fitted splat only turns 0 / 180
			stepTo(w, 0.019)
			t.expect(pieces[1].ImageTransparency).toBe(1) -- its 0.02 s
			stepTo(w, 0.1)
			t.expect(pieces[1].ImageTransparency < 1).toBe(true)
			t.expect(pieces[2].ImageTransparency).toBe(1) -- the green waits 0.05 kit s (0.2 s)
			t.expect(w.Ink:Inspect().Landings).toBe(0)
			stepTo(w, 0.13)
			t.expect(w.Ink:Inspect().Landings).toBe(2) -- DAILY and the open sub tab land
			stepTo(w, 0.3)
			t.expect(pieces[2].ImageTransparency < 1).toBe(true)
			w.Gui:Destroy()
		end)

		t.it("I6 / I9: a kit splat lands behind the ring / tag, x Size x 0.6 of its longer side, + droplets", function()
			local w = world()
			local ring = w.P.Ring
			local spec = table.clone(MissionsMotion.T.Claim.RingSplat)
			spec.Delay = nil
			w.Ink:Land(ring, MissionsInk.Colors.Pink, "Splat", spec)
			local list = holders(ring.Parent :: Instance)
			t.expect(#list).toBe(1)
			t.expect(list[1].ZIndex).toBe(ring.ZIndex - 1)
			t.expect(list[1].AbsoluteSize.X).toBeCloseTo(1.05 * 0.6 * 140, 0.6)
			t.expect(images(list[1])[1].ImageColor3).toEqual(MissionsInk.Colors.Pink)
			t.expect(w.Ink:Inspect().Drops).toBe(5)
			w.Ink:Land(w.P.Tag, GREEN, "Stamp", MissionsMotion.T.Claim.TagSplat)
			stepTo(w, 0.001)
			local tag = holders(w.P.Tag.Parent :: Instance)
			t.expect(#tag).toBe(2)
			-- the Stamp starts at x1.6
			local stamp = images(tag[2])[1]
			t.expect(stamp.Size.X.Scale).toBeCloseTo(InkSplat.land(0.001, STAMP, 1).Scale, 1e-3)
			-- held 0.20 kit s, faded 0.35 kit s
			stepTo(w, InkSplat.landEnd(InkSplat.Presets.Splat) + 0.2 * 4 + 0.35 * 4 + 0.02)
			t.expect(#holders(ring.Parent :: Instance)).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("I7 / I8: Dot takes MissionsMotion's { Drops, Size } and sits behind a title's own text", function()
			local w = world()
			local title = w.P.Title :: TextLabel
			w.Ink:Dot(title, GREEN, MissionsMotion.T.Reset.Dot)
			local list = holders(title.Parent :: Instance)
			t.expect(#list).toBe(1)
			t.expect(list[1].ZIndex).toBe(title.ZIndex - 1)
			local bounds = title.TextBounds
			local side = if bounds.X > 0 then 0.9 * 0.6 * math.max(bounds.X, bounds.Y) else 0.9 * 0.6 * 400
			t.expect(list[1].AbsoluteSize.X).toBeCloseTo(side, 0.6)
			if bounds.X > 0 then
				t.expect(centreOf(list[1]).X - title.AbsolutePosition.X).toBeCloseTo(bounds.X / 2, 0.6)
			end
			t.expect(w.Ink:Inspect().Drops).toBe(2) -- max(2, round(3 x 0.8))
			w.Ink:Dot(w.P.Icon, MissionsInk.Colors.GoldInk, MissionsMotion.T.Claim.CounterDot)
			local dot = holders(w.P.Coins)
			t.expect(#dot).toBe(1)
			t.expect(dot[1].AbsoluteSize.X).toBeCloseTo(1.6 * 0.6 * 50, 0.6)
			w.Gui:Destroy()
		end)

		t.it("kit splats climb out of a scrolling list instead of being clipped by it", function()
			local w = world()
			w.Ink:Land(w.P.ListCard, GREEN, "Splat")
			t.expect(#holders(w.P.List)).toBe(0)
			local out = holders(w.P.List.Parent :: Instance)
			t.expect(#out).toBe(1)
			t.expect(out[1].ZIndex).toBe(w.P.List.ZIndex - 1)
			w.Gui:Destroy()
		end)
	end)

	t.describe("MissionsInk droplets (the kit's budget)", function()
		t.it("throws at most 10 on High, 6 on Medium, none on Low per moment; at most MaxLive at once", function()
			local w = world()
			local at = Vector2.new(300, 300)
			w.Ink:Spray(at, 20, GREEN, { Radius = 40 })
			t.expect(w.Ink:Inspect().Drops).toBe(10) -- round(20 x 0.8) = 16, capped at 10
			w.Tier[1] = "Medium"
			w.Ink:Spray(at, 20, GREEN, { Radius = 40 })
			t.expect(w.Ink:Inspect().Drops).toBe(16) -- 60 % of 16 = 10, capped at 6
			w.Ink:ClaimLand(w.P.ClaimBtn)
			t.expect(w.Ink:Inspect().Drops).toBe(21) -- 60 % of 8 = 5
			w.Tier[1] = "Low"
			w.Ink:ClickSplat(w.P.BackBtn, RED)
			t.expect(w.Ink:Inspect().Drops).toBe(21) -- none on Low (the splat still lands)
			t.expect(w.Ink:Inspect().ButtonsLive).toBe(1)
			w.Tier[1] = "High"
			for _ = 1, 20 do
				w.Ink:Spray(at, 10, GREEN, { Radius = 40 })
			end
			t.expect(w.Ink:Inspect().Drops).toBe(MissionsInk.MaxLive)
			t.expect(w.Ink:Inspect().Made).toBe(MissionsInk.MaxLive) -- the oldest went back to the pool first
			w.Gui:Destroy()
		end)

		t.it("pools: finished droplets and kit splats rest hidden at transparency 1 and are reused", function()
			local w = world()
			w.Ink:Land(w.P.Ring, GREEN, "Splat", { Drops = 6 })
			stepTo(w, 10)
			t.expect(w.Ink:IsBusy()).toBe(false)
			local seen = w.Ink:Inspect()
			t.expect(seen.Pool).toBe(5)
			t.expect(seen.FreeImages).toBe(1)
			t.expect(seen.FreeHolders).toBe(1)
			for _, item in w.Layer:GetChildren() do
				t.expect((item :: Frame).Visible).toBe(false)
				t.expect((item :: Frame).BackgroundTransparency).toBe(1)
			end
			w.Ink:Land(w.P.Ring, GREEN, "Splat", { Drops = 6 })
			t.expect(w.Ink:Inspect().Made).toBe(5) -- reused, none made
			t.expect(w.Ink:Inspect().FreeImages).toBe(0)
			w.Gui:Destroy()
		end)
	end)

	t.describe("MissionsInk Close, Clear, Destroy (I10)", function()
		t.it("Close dries everything within M9's close and leaves nothing showing", function()
			local w = world()
			w.Ink:OpenFlash(w.P.Panel, { Splats = { w.P.DailySplat, w.P.TabSplat } })
			w.Ink:ClickSplat(w.P.BackBtn, RED)
			w.Ink:SelectSplat(w.P.ClaimBtn, true, GREEN)
			w.Ink:ClaimLand(w.P.ClaimBtn)
			w.Ink:Land(w.P.Ring, MissionsInk.Colors.Pink, "Splat", { Drops = 6 })
			w.Ink:TabSplat(w.P.TabSplat, w.P.RewardsBtn)
			stepTo(w, 0.3)
			local moved = w.P.TabSplat.Position
			w.Ink:Close()
			local within = MissionsMotion.closeLength(10)
			t.expect(within).toBeCloseTo(0.46, 1e-6)
			stepTo(w, 0.3 + within + 0.01)
			t.expect(w.Ink:IsBusy()).toBe(false)
			t.expect(shownDrops(w.Layer)).toBe(0)
			t.expect(w.Ink:Inspect().Splats).toBe(0)
			t.expect(w.Ink:Inspect().ButtonsLive).toBe(0)
			t.expect(w.Ink:Inspect().Claims).toBe(0)
			t.expect((w.P.ClaimSplat :: ImageLabel).ImageTransparency).toBe(1)
			t.expect(w.P.TabSplat:FindFirstChild("InkLand")).toBeNil()
			t.expect(w.P.TabSplat.Position).toEqual(moved)
			w.Gui:Destroy()
		end)

		t.it("Clear puts the board back now; a pending tab move still happens (without its landing)", function()
			local w = world()
			local start = w.P.TabSplat.Position
			w.Ink:TabSplat(w.P.TabSplat, w.P.RewardsBtn)
			w.Ink:ClaimLand(w.P.ClaimBtn)
			w.Ink:ClickSplat(w.P.DailyBtn, GREEN)
			w.Ink:Clear()
			t.expect(w.P.TabSplat.Position).toEqual(start + (w.P.RewardsBtn.Position - w.P.ChallengesBtn.Position))
			t.expect(w.P.TabSplat:FindFirstChild("InkLand")).toBeNil()
			t.expect((w.P.ClaimSplat :: ImageLabel).ImageTransparency).toBe(1)
			t.expect((w.P.ClaimSplat :: ImageLabel).Rotation).toBeCloseTo(-29.2, 1e-4)
			t.expect((w.Ink:SplatOf(w.P.DailyBtn) :: ImageLabel).Visible).toBe(false)
			t.expect(w.Ink:IsBusy()).toBe(false)
			t.expect(shownDrops(w.Layer)).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("Destroy leaves nothing MissionsInk made, and a destroyed ink does nothing", function()
			local w = world()
			w.Ink:OpenFlash(w.P.Panel, { Splats = { w.P.DailySplat, w.P.TabSplat } })
			w.Ink:ClickSplat(w.P.BackBtn, RED)
			w.Ink:ClickSplat(w.P.PlusBtn, MissionsInk.Colors.Coin, { Centre = true })
			w.Ink:SelectSplat(w.P.ClaimBtn, true, GREEN)
			w.Ink:ClaimLand(w.P.ClaimBtn)
			w.Ink:Dot(w.P.Title, GREEN, 3)
			w.Ink:TabSplat(w.P.TabSplat, w.P.RewardsBtn)
			stepTo(w, 0.2)
			t.expect(made(w.Gui) > 0).toBe(true)
			w.Ink:Destroy()
			task.wait() -- Destroying handlers run deferred
			t.expect(made(w.Gui)).toBe(0)
			t.expect(#w.Layer:GetChildren()).toBe(0)
			t.expect((w.P.ClaimSplat :: ImageLabel).ImageTransparency).toBe(1)
			t.expect((w.P.ClaimSplat :: ImageLabel).ImageColor3).toEqual(GREEN)
			t.expect(w.Ink:Step(1)).toBe(false)
			w.Ink:ClickSplat(w.P.BackBtn, RED)
			w.Ink:Land(w.P.Ring)
			t.expect(made(w.Gui)).toBe(0)
			t.expect(w.Ink:Inspect().Destroyed).toBe(true)
			w.Gui:Destroy()
		end)
	end)
end
