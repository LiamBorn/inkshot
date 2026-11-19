--!strict
-- Inventory/InventoryInk (2026-11-04, FinalInventory build; reference/final_inventory/build/ink/CHANGES.md): the
-- FinalInventory ink (PLAN.md §5a I1-I10) on the InkSplat kit, with the user's rule: a button's splat lands at its
-- LEFT end (its own Splat child, where the template put it), ONLY on a click, in the button's OWN colour; it holds
-- 0.35 s, dries 0.20 s and hides. Open xN holds until Release; the X's splat re-lands and stays; a square "+" bursts;
-- Stamp lands a count splat itself (scale + turn only); OpenFlash fits two splats 1.36 x 1.48 under the Box; Dot plops
-- under a target; Dry hides; Close dries everything within M13's 0.45 s; InkFx = false is a no-op; there is no hover
-- or focus ink at all. A code-built board in an unparented ScreenGui (800 x 600 in Edit), stepped by dt only.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local InkSplat = require(Client.UI.InkSplat)
local InventoryInk = require(Client.Controllers.InventoryController.InventoryInk)
local InventoryMotion = require(Client.Controllers.InventoryController.InventoryMotion)

local P = InkSplat.Presets
local T = InventoryMotion.T
local C = InventoryMotion.C

type World = { Gui: ScreenGui, Board: Frame, Fly: Frame, Ink: any, Tier: { string }, Parts: { [string]: GuiObject } }

local function part(class: string, name: string, parent: Instance, x: number, y: number, w: number, h: number, z: number): GuiObject
	local made = Instance.new(class) :: GuiObject
	made.Name = name
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = UDim2.fromOffset(x + w / 2, y + h / 2)
	made.Size = UDim2.fromOffset(w, h)
	made.ZIndex = z
	made.BackgroundTransparency = 1
	made.Parent = parent
	return made
end

local function splat(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, turn: number, shown: boolean): ImageLabel
	local made = part("ImageLabel", "Splat", parent, x, y, w, h, 2) :: ImageLabel
	made.ImageColor3 = color
	made.Rotation = turn
	made.Visible = shown
	return made
end

-- the §3 names: ContentsBtn / Open1 / BackBtn / CloseBtn / PlusBtn with their Splat children, a card's Count.Splat,
-- the pop-up's Flash > Ink1, Ink2 under a scale-sized Box, the coin Icon
local function world(options: { [string]: any }?): World
	local o = options or {}
	local tier = { o.Tier or "High" }
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local parts: { [string]: GuiObject } = {}
	local board = part("Frame", "Board", gui, 0, 0, 800, 600, 1) :: Frame
	local fly = part("Frame", "FlyLayer", board, 0, 0, 800, 600, 50) :: Frame
	parts.Contents = part("ImageButton", "ContentsBtn", board, 100, 400, 159, 50, 5)
	parts.ContentsSplat = splat(parts.Contents, -25, 0, 60, 57, C.Contents, -31, false)
	parts.Open1 = part("ImageButton", "Open1", board, 330, 400, 75, 50, 5)
	parts.OpenSplat = splat(parts.Open1, -40, -15, 81, 80, C.Buy, -32.5, false)
	parts.Back = part("ImageButton", "BackBtn", board, 10, 520, 132, 42, 6)
	parts.BackSplat = splat(parts.Back, -25, -9, 60, 60, C.Back, -9, false)
	parts.Plain = part("ImageButton", "ShopBtn", board, 300, 500, 160, 50, 6) -- no Splat child
	parts.Close = part("ImageButton", "CloseBtn", board, 600, 100, 60, 60, 6)
	parts.XSplat = splat(parts.Close, 1, 1, 58, 57, C.X, -10.41, true)
	parts.Plus = part("ImageButton", "PlusBtn", board, 700, 20, 34, 34, 6)
	parts.PlusSplat = splat(parts.Plus, -10, -10, 54, 54, C.Gold, 0, false)
	local card = part("ImageButton", "Card_KoiCrate", board, 100, 100, 135, 168, 3)
	parts.Card = card
	local count = part("Frame", "Count", card, -20, -20, 44, 43, 5)
	parts.Count = count
	parts.CountSplat = splat(count, 0, 0, 44, 43, C.Green, -10.41, true)
	parts.CountSplat.ZIndex = 1
	local popup = part("Frame", "Popup", board, 200, 150, 400, 200, 10)
	parts.Popup = popup
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.AnchorPoint = Vector2.new(0.5, 0.5)
	flash.Position = UDim2.fromScale(0.5, 0.5)
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundTransparency = 1
	flash.ZIndex = 1
	flash.Parent = popup
	parts.Flash = flash
	if o.NoInks ~= true then
		parts.Ink1 = part("ImageLabel", "Ink1", flash, 0, 0, 10, 10, 1)
		parts.Ink2 = part("ImageLabel", "Ink2", flash, 0, 0, 10, 10, 1)
		parts.Ink1.Visible = false
		parts.Ink2.Visible = false
	end
	local box = Instance.new("ImageLabel")
	box.Name = "Box"
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromScale(0.8, 0.8) -- 320 x 160
	box.BackgroundTransparency = 1
	box.ZIndex = 2
	box.Parent = popup
	parts.Box = box
	local coins = part("Frame", "Coins", board, 560, 10, 200, 40, 8)
	parts.Coins = coins
	parts.Icon = part("ImageLabel", "Icon", coins, 0, 0, 40, 40, 2)
	local ink = InventoryInk.new(fly, {
		Seed = 7,
		Tier = function(): string
			return tier[1]
		end,
	})
	return { Gui = gui, Board = board, Fly = fly, Ink = ink, Tier = tier, Parts = parts }
end

local function holders(parent: Instance): { Frame }
	local list: { Frame } = {}
	for _, child in parent:GetChildren() do
		if child.Name == "InkSplat" and child:IsA("Frame") then
			table.insert(list, child)
		end
	end
	return list
end

local function allHolders(root: Instance): number
	local count = 0
	for _, item in root:GetDescendants() do
		if item.Name == "InkSplat" and item:IsA("Frame") then
			count += 1
		end
	end
	return count
end

local function shownDrops(layer: Frame): number
	local count = 0
	for _, child in layer:GetChildren() do
		if child.Name == "Droplet" and child:IsA("Frame") and child.Visible then
			count += 1
		end
	end
	return count
end

local function land(g: GuiObject): UIScale?
	return g:FindFirstChild(InventoryInk.ScaleName) :: UIScale?
end

local function centreOf(g: GuiObject): Vector2
	return g.AbsolutePosition + g.AbsoluteSize / 2
end

local function withInkOff(fn: () -> ())
	local motion = InventoryMotion :: any
	local was = motion.InkFx
	motion.InkFx = false
	local ok, err = pcall(fn)
	motion.InkFx = was
	if not ok then
		error(err, 0)
	end
end

return function(t: TestKit.Context)
	t.describe("InventoryInk set-up", function()
		t.it("uses the kit's speed, the 0.6 knob and the buttons' own colours", function()
			t.expect(InkSplat.TimeScale).toBe(4)
			t.expect(InventoryInk.Size).toBe(0.6)
			t.expect(InventoryInk.Colors.Contents).toEqual(Color3.fromHex("5ab2ff"))
			t.expect(InventoryInk.Colors.Buy).toEqual(Color3.fromHex("49f365"))
			t.expect(InventoryInk.Colors.Back).toEqual(Color3.fromHex("ff3d5e"))
			t.expect(InventoryInk.Colors.X).toEqual(Color3.fromHex("f34949"))
			local w = world()
			t.expect(w.Ink:Inspect().Size).toBe(0.6)
			w.Gui:Destroy()
		end)

		t.it("has no hover or focus ink (the user's 11-04 rule) and does nothing while idle", function()
			local w = world()
			t.expect(w.Ink.Hover).toBeNil()
			t.expect(w.Ink.Focus).toBeNil()
			t.expect(w.Ink.Flick).toBeNil()
			t.expect(w.Ink.Select).toBeNil()
			t.expect(w.Ink:Step(1)).toBe(false)
			t.expect(w.Ink:Inspect().Clock).toBe(0) -- the clock only moves while something is live
			t.expect(w.Ink:IsBusy()).toBe(false)
			t.expect(#w.Fly:GetChildren()).toBe(0)
			t.expect(allHolders(w.Gui)).toBe(0)
			t.expect(w.Parts.ContentsSplat.Visible).toBe(false)
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryInk Press (I3: a click)", function()
		t.it("shows the button's own Splat at its left end in the given colour and lands it (Stamp, turning in)", function()
			local w = world()
			local s = w.Parts.ContentsSplat :: ImageLabel
			local spot = centreOf(s)
			w.Ink:Press(w.Parts.Contents, C.Contents)
			t.expect(s.Visible).toBe(true)
			t.expect(s.ImageColor3).toEqual(C.Contents)
			t.expect(allHolders(w.Gui)).toBe(0) -- no second picture: the template's own splat
			t.expect((land(s) :: UIScale).Scale).toBeCloseTo(P.Stamp.From, 1e-6)
			t.expect(math.abs(s.Rotation + 31)).toBeCloseTo(P.Stamp.Turn, 1e-4)
			t.expect((centreOf(s) - spot).Magnitude < 0.6).toBe(true) -- where the template put it (the left end)
			t.expect(w.Ink:Inspect().Drops).toBe(5) -- round(6 x 0.8)
			t.expect(w.Ink:Inspect().Clicks).toBe(1)
			w.Ink:Step(InkSplat.scaled(P.Stamp.Hit))
			t.expect((land(s) :: UIScale).Scale).toBeCloseTo(P.Stamp.Peak, 1e-4)
			t.expect(shownDrops(w.Fly)).toBe(5)
			w.Gui:Destroy()
		end)

		t.it("holds 0.35 s, dries over 0.20 s (Quad In, x0.85 + fade), then hides and puts the template back", function()
			local w = world()
			local s = w.Parts.ContentsSplat :: ImageLabel
			w.Ink:Press(w.Parts.Contents, Color3.fromHex("ff00ff"))
			w.Ink:Step(T.Press.Hold - 0.01)
			t.expect(s.ImageTransparency).toBe(0)
			w.Ink:Step(0.01 + 0.1)
			t.expect(s.ImageTransparency).toBeCloseTo(0.25, 1e-3) -- (0.1 / 0.2)^2
			w.Ink:Step(0.11)
			t.expect(s.Visible).toBe(false)
			t.expect(land(s)).toBeNil()
			t.expect(s.Rotation).toBe(-31)
			t.expect(s.ImageTransparency).toBe(0)
			t.expect(s.ImageColor3).toEqual(C.Contents) -- the template's colour is put back
			t.expect(w.Ink:Inspect().Clicks).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("keeps the splat's own colour when none is given, and throws its droplets in that colour", function()
			local w = world()
			local s = w.Parts.BackSplat :: ImageLabel
			w.Ink:Press(w.Parts.Back)
			t.expect(s.ImageColor3).toEqual(C.Back)
			w.Ink:Step(0.3)
			local seen = false
			for _, child in w.Fly:GetChildren() do
				if child:IsA("Frame") and child.Visible then
					t.expect(child.BackgroundColor3).toEqual(C.Back)
					seen = true
				end
			end
			t.expect(seen).toBe(true)
			w.Gui:Destroy()
		end)

		t.it("throws the tier's share: Medium 60 %, Low none (the splat still lands)", function()
			local w = world({ Tier = "Medium" })
			w.Ink:Press(w.Parts.Contents)
			t.expect(w.Ink:Inspect().Drops).toBe(3) -- 5 at the knob, 60 % on Medium
			w.Tier[1] = "Low"
			w.Ink:Press(w.Parts.Back)
			t.expect(w.Ink:Inspect().Drops).toBe(3)
			t.expect(w.Ink:Inspect().Clicks).toBe(2)
			w.Gui:Destroy()
		end)

		t.it("a press during the dry starts it again", function()
			local w = world()
			local s = w.Parts.ContentsSplat :: ImageLabel
			w.Ink:Press(w.Parts.Contents)
			w.Ink:Step(0.45)
			t.expect(s.ImageTransparency > 0).toBe(true)
			w.Ink:Press(w.Parts.Contents)
			t.expect(s.ImageTransparency).toBe(0)
			t.expect((land(s) :: UIScale).Scale).toBeCloseTo(P.Stamp.From, 1e-6)
			w.Ink:Step(0.3)
			t.expect(s.Visible).toBe(true)
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryInk Open xN (I6) and Release", function()
		t.it("an amount's splat lands with 10 droplets (8 at the knob) and holds until Release", function()
			local w = world()
			local s = w.Parts.OpenSplat :: ImageLabel
			w.Ink:Press(w.Parts.Open1, C.Buy)
			t.expect(w.Ink:Inspect().Drops).toBe(8)
			t.expect(w.Ink:Inspect().Held).toBe(1)
			w.Ink:Step(3)
			t.expect(s.Visible).toBe(true)
			t.expect(s.ImageTransparency).toBe(0)
			t.expect(land(s)).never.toBeNil() -- held (at rest, x1)
			w.Ink:Release(w.Parts.Open1)
			w.Ink:Step(0.1)
			t.expect(s.ImageTransparency).toBeCloseTo(0.25, 1e-3)
			w.Ink:Step(0.11)
			t.expect(s.Visible).toBe(false)
			t.expect(land(s)).toBeNil()
			t.expect(w.Ink:Inspect().Held).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("Release { Now = true } puts it back at once; Held = false makes it an ordinary click", function()
			local w = world()
			local s = w.Parts.OpenSplat :: ImageLabel
			w.Ink:Press(w.Parts.Open1)
			w.Ink:Step(0.5)
			w.Ink:Release(w.Parts.Open1, { Now = true })
			t.expect(s.Visible).toBe(false)
			t.expect(land(s)).toBeNil()
			t.expect(s.Rotation).toBe(-32.5)
			w.Ink:Press(w.Parts.Open1, nil, { Held = false })
			w.Ink:Step(T.Press.Hold + 0.21)
			t.expect(s.Visible).toBe(false)
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryInk the X (I5), the \"+\" and buttons without a Splat", function()
		t.it("the X's splat shows at rest: a click lands it again with 6 red drops and it stays", function()
			local w = world()
			local s = w.Parts.XSplat :: ImageLabel
			w.Ink:Press(w.Parts.Close, C.X)
			t.expect(w.Ink:Inspect().Stamps).toBe(1)
			t.expect(w.Ink:Inspect().Clicks).toBe(0)
			t.expect((land(s) :: UIScale).Scale).toBeCloseTo(P.Stamp.From, 1e-6)
			t.expect(w.Ink:Inspect().Drops).toBe(5)
			w.Ink:Step(InkSplat.landEnd(P.Stamp) + 0.01)
			t.expect(s.Visible).toBe(true)
			t.expect(land(s)).toBeNil()
			t.expect(s.Rotation).toBeCloseTo(-10.41, 1e-4)
			w.Gui:Destroy()
		end)

		t.it("a square \"+\" bursts its splat (x0.35 -> x1 at 0.08 kit s, alpha 0.9) and hides it after", function()
			local w = world()
			local s = w.Parts.PlusSplat :: ImageLabel
			w.Ink:Press(w.Parts.Plus, C.Gold)
			t.expect(s.ImageTransparency).toBe(1) -- nothing shows before the first Step
			w.Ink:Step(InkSplat.scaled(0.08))
			t.expect((land(s) :: UIScale).Scale).toBeCloseTo(1, 1e-3)
			t.expect(s.ImageTransparency).toBeCloseTo(0.1, 1e-3)
			w.Ink:Step(0.6) -- past a click's 0.35 s hold: a burst fades by itself, it isn't cut short
			t.expect(s.Visible).toBe(true)
			t.expect(s.ImageTransparency > 0.1 and s.ImageTransparency < 1).toBe(true)
			t.expect((land(s) :: UIScale).Scale > 1).toBe(true) -- spreading to x1.12 while it fades
			w.Ink:Step(InkSplat.burstEnd())
			t.expect(s.Visible).toBe(false)
			t.expect(s.ImageTransparency).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("no Splat child: a kit splat lands just under the button at its left end (1.43 x h, 7.5 % in)", function()
			local w = world()
			local button = w.Parts.Plain
			w.Ink:Press(button, C.Buy)
			local list = holders(w.Board)
			t.expect(#list).toBe(1)
			local holder = list[1]
			t.expect(holder.ZIndex).toBe(button.ZIndex - 1)
			t.expect(holder.AbsoluteSize.X).toBeCloseTo(1.43 * 50, 0.6)
			local left = button.AbsolutePosition.X
			t.expect(centreOf(holder).X).toBeCloseTo(left + 0.075 * 50, 0.6)
			t.expect(centreOf(holder).Y).toBeCloseTo(centreOf(button).Y, 0.6)
			w.Ink:Step(T.Press.Hold + 0.21)
			t.expect(#holders(w.Board)).toBe(0)
			-- a card (taller than 150 design px) never gets a click splat
			local tall = part("ImageButton", "Tall", w.Board, 600, 300, 150, 300, 3)
			w.Ink:Press(tall)
			t.expect(#holders(w.Board)).toBe(0)
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryInk Stamp (I2) and Dry (I8)", function()
		t.it("a hidden count splat keeps its look through the delay, then shows and lands itself", function()
			local w = world()
			local s = w.Parts.CountSplat :: ImageLabel
			s.Visible = false
			w.Ink:Stamp(s, { Delay = T.Open.CountSplat.After })
			w.Ink:Step(0.05)
			t.expect(s.Visible).toBe(false)
			w.Ink:Step(0.04)
			t.expect(s.Visible).toBe(true)
			t.expect((land(s) :: UIScale).Scale < P.Stamp.From).toBe(true)
			w.Ink:Step(InkSplat.landEnd(P.Stamp))
			t.expect(land(s)).toBeNil()
			t.expect(s.Rotation).toBeCloseTo(-10.41, 1e-4)
			t.expect(s.Visible).toBe(true)
			t.expect(w.Ink:IsBusy()).toBe(false)
			w.Gui:Destroy()
		end)

		t.it("a stamp never writes the splat's transparency (the card's fade owns it)", function()
			local w = world()
			local s = w.Parts.CountSplat :: ImageLabel
			s.ImageTransparency = 0.4
			w.Ink:Stamp(s)
			for _ = 1, 8 do
				w.Ink:Step(0.1)
				t.expect(s.ImageTransparency).toBeCloseTo(0.4, 1e-6)
			end
			w.Gui:Destroy()
		end)

		t.it("Dry shrinks it to x0.85 while it fades (0.30 Quad In), then hides it with its look put back", function()
			local w = world()
			local s = w.Parts.CountSplat :: ImageLabel
			w.Ink:Dry(s)
			w.Ink:Step(0.15)
			t.expect((land(s) :: UIScale).Scale).toBeCloseTo(1 - 0.15 * 0.25, 1e-3)
			t.expect(s.ImageTransparency).toBeCloseTo(0.25, 1e-3)
			w.Ink:Step(0.16)
			t.expect(s.Visible).toBe(false)
			t.expect(s.ImageTransparency).toBe(0)
			t.expect(land(s)).toBeNil()
			w.Ink:Stamp(s) -- and a stamp brings it back
			t.expect(s.Visible).toBe(true)
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryInk OpenFlash (I1)", function()
		t.it("lands two splats under the Box in the crate's colours, 1.36 x 1.48 of it, lobes peeking out", function()
			local w = world()
			local ink1, ink2 = w.Parts.Ink1 :: ImageLabel, w.Parts.Ink2 :: ImageLabel
			local plate, face = Color3.fromHex("c58c3c"), Color3.fromHex("f58f01")
			w.Ink:OpenFlash(w.Parts.Box, plate, face, w.Parts.Flash)
			t.expect(ink1.ImageColor3).toEqual(plate)
			t.expect(ink2.ImageColor3).toEqual(face)
			t.expect(ink1.Rotation).toBe(0)
			t.expect(ink2.Rotation).toBe(180)
			t.expect(ink2.ZIndex > ink1.ZIndex).toBe(true) -- the face colour over the plate colour
			t.expect(ink1.Visible).toBe(false)
			w.Ink:Step(T.Popup.FlashDelay + 0.01)
			t.expect(ink1.Visible).toBe(true)
			t.expect(ink2.Visible).toBe(false)
			w.Ink:Step(InkSplat.scaled(T.Popup.FlashGap))
			t.expect(ink2.Visible).toBe(true)
			w.Ink:Step(InkSplat.landEnd(P.Panel))
			local box = w.Parts.Box
			t.expect(ink1.AbsoluteSize.X / box.AbsoluteSize.X).toBeCloseTo(1 + 0.6 * 0.6, 1e-3)
			t.expect(ink1.AbsoluteSize.Y / box.AbsoluteSize.Y).toBeCloseTo(1 + 0.8 * 0.6, 1e-3)
			t.expect(ink2.AbsoluteSize.X / ink1.AbsoluteSize.X).toBeCloseTo(T.Popup.FlashInner, 1e-3)
			t.expect((centreOf(ink1) - centreOf(box)).Magnitude < 0.6).toBe(true)
			t.expect(ink1.ImageTransparency).toBeCloseTo(0, 1e-6)
			-- it holds 0.25 and fades 0.40 kit s, then hides
			w.Ink:Step(InkSplat.scaled(T.Popup.FlashHold + T.Popup.FlashFade) + 0.05)
			t.expect(ink1.Visible).toBe(false)
			t.expect(ink2.Visible).toBe(false)
			t.expect(w.Ink:Inspect().Flash).toBe(false)
			w.Gui:Destroy()
		end)

		t.it("sizes from the Flash frame when it is the panel inside the Box picture (the template's shadowed Box)", function()
			local w = world()
			local flash, box = w.Parts.Flash, w.Parts.Box
			flash.Size = UDim2.fromScale(0.8, 0.8) -- the panel, 320 x 160
			box.Size = UDim2.fromScale(0.84, 0.86) -- the picture: the panel and its baked shadow round it
			w.Ink:OpenFlash(box, C.Green, C.Dark, flash)
			w.Ink:Step(T.Popup.FlashDelay + InkSplat.landEnd(P.Panel) + 0.01)
			local ink1 = w.Parts.Ink1
			t.expect(ink1.AbsoluteSize.X / flash.AbsoluteSize.X).toBeCloseTo(1 + 0.6 * 0.6, 1e-3)
			t.expect(ink1.AbsoluteSize.Y / flash.AbsoluteSize.Y).toBeCloseTo(1 + 0.8 * 0.6, 1e-3)
			t.expect((centreOf(ink1) - centreOf(flash)).Magnitude < 0.6).toBe(true)
			w.Gui:Destroy()
		end)

		t.it("Dry on the Flash frame (M8) dries both within 0.20 s; missing Ink1 / Ink2 are made at runtime", function()
			local w = world({ NoInks = true })
			local flash = w.Parts.Flash
			w.Ink:OpenFlash(w.Parts.Box, C.Green, C.Dark, flash)
			local ink1 = flash:FindFirstChild("Ink1") :: ImageLabel
			t.expect(ink1).never.toBeNil()
			t.expect(ink1.Archivable).toBe(false)
			w.Ink:Step(0.5)
			t.expect(ink1.Visible).toBe(true)
			w.Ink:Dry(flash)
			w.Ink:Step(T.Close.FlashDry.Time + 0.01)
			t.expect(ink1.Visible).toBe(false)
			t.expect(w.Ink:Inspect().Flash).toBe(false)
			w.Ink:Destroy()
			t.expect(flash:FindFirstChild("Ink1")).toBeNil()
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryInk Dot (I7 / I9)", function()
		t.it("plops a Dot splat just under the target in its parent and throws 2 of 3 droplets", function()
			local w = world()
			w.Ink:Dot(w.Parts.CountSplat, C.Green)
			local list = holders(w.Parts.Count)
			t.expect(#list).toBe(1)
			t.expect(list[1].ZIndex).toBe(w.Parts.CountSplat.ZIndex - 1)
			t.expect(w.Ink:Inspect().Drops).toBe(2)
			w.Ink:Dot(w.Parts.Icon, C.Gold)
			t.expect(#holders(w.Parts.Coins)).toBe(1)
			w.Ink:Step(InkSplat.landEnd(P.Dot) + InkSplat.scaled(0.15 + 0.3) + 0.01)
			t.expect(#holders(w.Parts.Count)).toBe(0)
			t.expect(#holders(w.Parts.Coins)).toBe(0)
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryInk Close (I10), InkFx and cleanup", function()
		t.it("Close dries every click splat, the held amount, the flash, dots and droplets within 0.45 s", function()
			local w = world()
			w.Ink:Press(w.Parts.Contents)
			w.Ink:Press(w.Parts.Open1)
			w.Ink:Press(w.Parts.Plain)
			w.Ink:OpenFlash(w.Parts.Box, C.Green, C.Dark, w.Parts.Flash)
			w.Ink:Dot(w.Parts.Icon, C.Gold)
			w.Ink:Step(0.3)
			w.Ink:Stamp(w.Parts.CountSplat)
			w.Ink:Close()
			local within = T.CloseScreen.CardFold.Time + 6 * (T.CloseScreen.CardFold.Stagger :: number)
				+ T.CloseScreen.AllAfter + T.CloseScreen.All.Time
			t.expect(within).toBeCloseTo(0.45, 1e-6)
			w.Ink:Step(within / 2)
			t.expect(w.Ink:IsBusy()).toBe(true)
			t.expect(w.Ink:Step(within / 2 + 0.01)).toBe(false)
			t.expect(w.Parts.ContentsSplat.Visible).toBe(false)
			t.expect(w.Parts.OpenSplat.Visible).toBe(false)
			t.expect(w.Parts.Ink1.Visible).toBe(false)
			t.expect(allHolders(w.Gui)).toBe(0)
			t.expect(shownDrops(w.Fly)).toBe(0)
			t.expect(w.Parts.CountSplat.Visible).toBe(true) -- part of the design: it settles at rest and stays
			t.expect(land(w.Parts.CountSplat)).toBeNil()
			w.Gui:Destroy()
		end)

		t.it("InventoryMotion.InkFx = false: no ink at all (a stamp only shows the splat at rest)", function()
			local w = world()
			withInkOff(function()
				w.Ink:Press(w.Parts.Contents)
				w.Ink:Press(w.Parts.Plain)
				w.Ink:OpenFlash(w.Parts.Box, C.Green, C.Dark, w.Parts.Flash)
				w.Ink:Dot(w.Parts.Icon)
				w.Ink:Dry(w.Parts.CountSplat)
				t.expect(w.Ink:IsBusy()).toBe(false)
				t.expect(w.Parts.ContentsSplat.Visible).toBe(false)
				t.expect(allHolders(w.Gui)).toBe(0)
				local s = w.Parts.CountSplat
				s.Visible = false
				w.Ink:Stamp(s)
				t.expect(s.Visible).toBe(true)
				t.expect(land(s)).toBeNil()
			end)
			t.expect((InventoryMotion :: any).InkFx).toBe(true)
			w.Gui:Destroy()
		end)

		t.it("Clear puts everything back now; Destroy drops the pool; a destroyed ink does nothing", function()
			local w = world()
			w.Ink:Press(w.Parts.Contents)
			w.Ink:Press(w.Parts.Open1)
			w.Ink:Stamp(w.Parts.CountSplat)
			w.Ink:Dot(w.Parts.Icon)
			w.Ink:Step(0.1)
			w.Ink:Clear()
			t.expect(w.Ink:IsBusy()).toBe(false)
			t.expect(w.Ink:Count()).toBe(0)
			t.expect(w.Parts.ContentsSplat.Visible).toBe(false)
			t.expect(land(w.Parts.ContentsSplat)).toBeNil()
			t.expect(w.Parts.ContentsSplat.Rotation).toBe(-31)
			t.expect(w.Parts.CountSplat.Visible).toBe(true)
			t.expect(land(w.Parts.CountSplat)).toBeNil()
			t.expect(allHolders(w.Gui)).toBe(0)
			t.expect(shownDrops(w.Fly)).toBe(0)
			t.expect(#w.Fly:GetChildren() > 0).toBe(true) -- the pool stays for the next moment
			w.Ink:Destroy()
			t.expect(#w.Fly:GetChildren()).toBe(0)
			w.Ink:Press(w.Parts.Contents)
			t.expect(w.Parts.ContentsSplat.Visible).toBe(false)
			w.Gui:Destroy()
		end)

		t.it("a splat whose button was destroyed mid-press is dropped quietly", function()
			local w = world()
			w.Ink:Press(w.Parts.Contents)
			w.Parts.Contents:Destroy()
			t.expect(w.Ink:Step(0.1)).toBe(true) -- droplets still fly
			t.expect(w.Ink:Inspect().Clicks).toBe(0)
			w.Gui:Destroy()
		end)
	end)
end
