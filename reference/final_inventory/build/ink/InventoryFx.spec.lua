--!strict
-- Inventory/InventoryFx (2026-11-04, FinalInventory build; reference/final_inventory/build/ink/CHANGES.md): the
-- FinalInventory effects (PLAN.md §5b) on InventoryMotion's numbers, stepped by dt only: E3 bump (sin(pi q), Quad Out),
-- E5 deny (+-7 design px, 3 swings, 0.25 s + a grey flick, all put back), E6 roll (two copies in a clipping frame, the
-- label gets the new text at once), E7 coin count-up (0.60 Cubic Out, commas) + "+N" rising 22 design px over 0.9 s +
-- the icon bumping x1.18 twice, E11 spinner (540 deg/s, its label gives way), and the "+" / SHOP "Soon!" (the lobby's
-- SoonBubble look: below a button at the top, above otherwise). A code-built board in an unparented ScreenGui
-- (800 x 600 in Edit: 0.556 screen px per design px).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local SoonBubble = require(Client.UI.SoonBubble)
local InventoryFx = require(Client.Controllers.InventoryController.InventoryFx)
local InventoryMotion = require(Client.Controllers.InventoryController.InventoryMotion)

local T = InventoryMotion.T
local C = InventoryMotion.C
local PX = 600 / 1080

type World = { Gui: ScreenGui, Board: Frame, Fly: Frame, Fx: any, Parts: { [string]: GuiObject } }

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

local function world(): World
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local parts: { [string]: GuiObject } = {}
	local board = part("Frame", "Board", gui, 0, 0, 800, 600, 1) :: Frame
	local fly = part("Frame", "FlyLayer", board, 0, 0, 800, 600, 50) :: Frame
	local open = part("ImageButton", "Open1", board, 330, 400, 75, 50, 5)
	parts.Open1 = open
	parts.Art = part("ImageLabel", "Art", open, 0, 0, 75, 50, 1)
	;(parts.Art :: ImageLabel).ImageColor3 = C.Buy
	parts.OpenLabel = part("TextLabel", "Label", open, 0, 0, 75, 50, 3)
	;(parts.OpenLabel :: TextLabel).Text = "x10"
	parts.Spinner = part("ImageLabel", "Spinner", open, 26, 14, 22, 22, 4)
	parts.Spinner.Visible = false
	local count = part("Frame", "Count", board, 100, 100, 45, 18, 5)
	parts.Count = count
	parts.CountLabel = part("TextLabel", "Label", count, 0, 0, 45, 18, 2)
	;(parts.CountLabel :: TextLabel).Text = "x7"
	local stroke = Instance.new("UIStroke")
	stroke.Transparency = 0.2
	stroke.Parent = parts.CountLabel
	local coins = part("Frame", "Coins", board, 560, 10, 200, 40, 8)
	parts.Coins = coins
	parts.Icon = part("ImageLabel", "Icon", coins, 0, 0, 40, 40, 2)
	parts.Amount = part("TextLabel", "Amount", coins, 50, 0, 120, 40, 3)
	;(parts.Amount :: TextLabel).Text = "133,711"
	parts.Gain = part("TextLabel", "Gain", coins, 50, 44, 120, 30, 3)
	parts.Gain.Visible = false
	parts.Plus = part("ImageButton", "PlusBtn", coins, 176, 4, 34, 34, 4)
	parts.Shop = part("ImageButton", "ShopBtn", board, 320, 300, 160, 50, 6)
	local fx = InventoryFx.new({ Layer = fly })
	return { Gui = gui, Board = board, Fly = fly, Fx = fx, Parts = parts }
end

local function bubbles(layer: Instance): { Frame }
	local list: { Frame } = {}
	for _, child in layer:GetChildren() do
		if child.Name == InventoryFx.BubbleName and child:IsA("Frame") then
			table.insert(list, child)
		end
	end
	return list
end

local function bumpScale(g: GuiObject): number?
	local scale = g:FindFirstChild(InventoryFx.ScaleName)
	return if scale ~= nil and scale:IsA("UIScale") then scale.Scale else nil
end

local function near(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 1e-4
end

return function(t: TestKit.Context)
	t.describe("InventoryFx set-up", function()
		t.it("reads the plan's numbers and the lobby's Soon! look, and does nothing while idle", function()
			t.expect(T.Deny.Px).toBe(7)
			t.expect(T.Deny.Swings).toBe(3)
			t.expect(T.Deny.Time).toBeCloseTo(0.25, 1e-9)
			t.expect(T.Coins.CountUp.Time).toBeCloseTo(0.6, 1e-9)
			t.expect(T.OpenN.SpinRate).toBe(540)
			t.expect(InventoryFx.commas(136211)).toBe("136,211")
			t.expect(InventoryFx.commas(999)).toBe("999")
			t.expect(InventoryFx.commas(1000000)).toBe("1,000,000")
			t.expect(InventoryFx.soonEnd()).toBeCloseTo(SoonBubble.endTime(false), 1e-9)
			for _, at in { 0, 0.05, 0.2, 1.4, 1.6 } do
				local scale, alpha = InventoryFx.soonPose(at)
				local lobby = SoonBubble.pose(at, false)
				t.expect(scale).toBeCloseTo((lobby :: any).Scale, 1e-9)
				t.expect(alpha).toBeCloseTo((lobby :: any).Alpha, 1e-9)
				t.expect(InventoryFx.soonShake(at)).toBeCloseTo(SoonBubble.shake(at, false), 1e-9)
			end
			local w = world()
			t.expect(w.Fx:Step(1)).toBe(false)
			t.expect(w.Fx:Inspect().Clock).toBe(0)
			t.expect(w.Fx:Count()).toBe(0)
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryFx Bump (E3)", function()
		t.it("goes 1 -> peak -> 1 on its own UIScale (sin(pi q), q Quad Out) and takes it away after", function()
			local w = world()
			local label = w.Parts.CountLabel
			w.Fx:Bump(label, 1.15, 0.2)
			w.Fx:Step(0.05)
			local q = InventoryMotion.ease({ Time = 0.2, Style = "Quad", Dir = "Out" } :: any, 0.25)
			t.expect(bumpScale(label)).toBeCloseTo(1 + 0.15 * math.sin(math.pi * q), 1e-4)
			w.Fx:Step(0.16)
			t.expect(bumpScale(label)).toBeNil()
			-- a target that already wears a UIScale: its Size is scaled and put back exactly
			local own = Instance.new("UIScale")
			own.Parent = w.Parts.Icon
			local size = w.Parts.Icon.Size
			w.Fx:Bump(w.Parts.Icon)
			w.Fx:Step(0.05)
			t.expect(w.Parts.Icon.Size.X.Offset > size.X.Offset).toBe(true)
			w.Fx:Step(T.Pop.Time)
			t.expect(w.Parts.Icon.Size).toEqual(size)
			t.expect(own.Scale).toBe(1)
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryFx Deny (E5)", function()
		t.it("shakes +-7 design px on X (3 swings, dying out over 0.25 s) and flicks its art grey, then puts both back", function()
			local w = world()
			local button, art = w.Parts.Open1, w.Parts.Art :: ImageLabel
			local rest = button.Position
			w.Fx:Deny(button)
			t.expect(near(art.ImageColor3, C.Deny)).toBe(true) -- the flick starts grey
			local most = 0
			local swings = 0
			local last = 0
			for _ = 1, 26 do -- 26 x 0.01 s: past 0.25 s whatever the float sum does
				w.Fx:Step(0.01)
				local dx = (button.Position.X.Scale - rest.X.Scale) * 800 + (button.Position.X.Offset - rest.X.Offset)
				most = math.max(most, math.abs(dx))
				if dx * last < 0 then
					swings += 1
				end
				if math.abs(dx) > 1e-6 then
					last = dx
				end
			end
			t.expect(most <= 7 * PX + 1e-6).toBe(true)
			t.expect(most > 0.6 * 7 * PX).toBe(true)
			t.expect(swings).toBe(5) -- 3 full swings: 5 crossings
			t.expect(button.Position).toEqual(rest)
			t.expect(near(art.ImageColor3, C.Buy)).toBe(true)
			t.expect(w.Fx:IsBusy()).toBe(false)
			w.Gui:Destroy()
		end)

		t.it("follows the screen moving the button mid-shake, and a second deny keeps the first rest colour", function()
			local w = world()
			local button, art = w.Parts.Open1, w.Parts.Art :: ImageLabel
			w.Fx:Deny(button)
			w.Fx:Step(0.05)
			w.Fx:Deny(button)
			t.expect(near(art.ImageColor3, C.Deny)).toBe(true)
			local moved = UDim2.fromOffset(500, 300)
			button.Position = moved -- the screen re-lays the row
			w.Fx:Step(T.Deny.Time + 0.01)
			t.expect(button.Position).toEqual(moved)
			t.expect(near(art.ImageColor3, C.Buy)).toBe(true)
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryFx Roll (E6)", function()
		t.it("gives the label its new text at once and rolls two copies in a clip (old up and out, new in)", function()
			local w = world()
			local label = w.Parts.CountLabel :: TextLabel
			w.Fx:Roll(w.Parts.Count, "x7", "x2")
			t.expect(label.Text).toBe("x2")
			t.expect(label.Visible).toBe(false)
			local clip = w.Parts.Count:FindFirstChild(InventoryFx.RollName) :: Frame
			t.expect(clip).never.toBeNil()
			t.expect(clip.ClipsDescendants).toBe(true)
			t.expect(clip.Archivable).toBe(false)
			t.expect(clip.Size).toEqual(label.Size)
			local old, new = clip:FindFirstChild("Old") :: TextLabel, clip:FindFirstChild("New") :: TextLabel
			t.expect(old.Text).toBe("x7")
			t.expect(new.Text).toBe("x2")
			w.Fx:Step(0.09)
			local u = InventoryMotion.ease(T.Arrive.Roll, 0.5)
			local rise = 20 * PX / 18 -- a count's label rolls 20 design px
			t.expect(old.Position.Y.Scale).toBeCloseTo(0.5 - rise * u, 1e-4)
			t.expect(new.Position.Y.Scale).toBeCloseTo(0.5 + rise * (1 - u), 1e-4)
			t.expect(old.TextTransparency).toBeCloseTo(u, 1e-4)
			t.expect(new.TextTransparency).toBeCloseTo(1 - u, 1e-4)
			local stroke = old:FindFirstChildOfClass("UIStroke") :: UIStroke
			t.expect(stroke.Transparency).toBeCloseTo(0.2 + 0.8 * u, 1e-4)
			w.Fx:Step(T.Arrive.RollSwap)
			t.expect(w.Parts.Count:FindFirstChild(InventoryFx.RollName)).toBeNil()
			t.expect(label.Visible).toBe(true)
			t.expect(label.Text).toBe("x2")
			w.Gui:Destroy()
		end)

		t.it("a button's label rolls 22 design px; the same text or an auto-layout parent only changes the text", function()
			local w = world()
			w.Fx:Roll(w.Parts.Open1, "x10", "x7")
			local clip = w.Parts.Open1:FindFirstChild(InventoryFx.RollName) :: Frame
			w.Fx:Step(T.Arrive.Roll.Time)
			local new = clip:FindFirstChild("New") :: TextLabel
			t.expect(new.Position.Y.Scale).toBeCloseTo(0.5, 1e-4)
			local label = w.Parts.OpenLabel :: TextLabel
			w.Fx:Step(0.05)
			t.expect(label.Text).toBe("x7")
			w.Fx:Roll(label, "x7", "x7")
			t.expect(label.Parent:FindFirstChild(InventoryFx.RollName)).toBeNil()
			local listed = part("Frame", "Listed", w.Board, 0, 0, 100, 100, 1)
			Instance.new("UIListLayout").Parent = listed
			local inside = part("TextLabel", "Label", listed, 0, 0, 100, 20, 1) :: TextLabel
			w.Fx:Roll(inside, "1", "2")
			t.expect(inside.Text).toBe("2")
			t.expect(listed:FindFirstChild(InventoryFx.RollName)).toBeNil()
			t.expect(inside.Visible).toBe(true)
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryFx CountUp and Gain (E7)", function()
		t.it("counts the coins up (0.60 Cubic Out, commas) while the number and the icon bump twice", function()
			local w = world()
			local amount, icon = w.Parts.Amount :: TextLabel, w.Parts.Icon
			w.Fx:CountUp(amount, 133711, 136211, { Icon = icon })
			t.expect(amount.Text).toBe("133,711")
			w.Fx:Step(0.08)
			local u = InventoryMotion.ease(T.Coins.CountUp, 0.08 / 0.6)
			t.expect(amount.Text).toBe(InventoryFx.commas(math.floor(133711 + 2500 * u + 0.5)))
			local q = InventoryMotion.ease({ Style = "Quad", Dir = "Out" } :: any, 0.5)
			t.expect(bumpScale(icon)).toBeCloseTo(1 + 0.18 * math.sin(math.pi * q), 1e-4)
			t.expect(bumpScale(amount)).toBeCloseTo(1 + 0.08 * math.sin(math.pi * q), 1e-4)
			w.Fx:Step(0.2) -- between the bumps
			t.expect(bumpScale(icon)).toBeCloseTo(1, 1e-6)
			w.Fx:Step(0.25) -- 0.53 s: the second bump
			t.expect((bumpScale(icon) :: number) > 1).toBe(true)
			w.Fx:Step(0.1)
			t.expect(amount.Text).toBe("136,211")
			t.expect(bumpScale(icon)).toBeNil()
			t.expect(w.Fx:IsBusy()).toBe(false)
			w.Gui:Destroy()
		end)

		t.it("a second count while counting starts from the number it shows", function()
			local w = world()
			local amount = w.Parts.Amount :: TextLabel
			w.Fx:CountUp(amount, 100, 1100)
			w.Fx:Step(0.1)
			local shown = tonumber((string.gsub(amount.Text, ",", ""))) :: number
			w.Fx:CountUp(amount, 0, 5000)
			t.expect(amount.Text).toBe(InventoryFx.commas(shown))
			w.Fx:Step(1)
			t.expect(amount.Text).toBe("5,000")
			w.Gui:Destroy()
		end)

		t.it("\"+N\" shows, rises 22 design px over 0.9 s (in by 1/6, out after 60 %) and hides with its look put back", function()
			local w = world()
			local gain = w.Parts.Gain :: TextLabel
			local rest = gain.Position
			w.Fx:Gain(gain, "+2,500")
			t.expect(gain.Visible).toBe(true)
			t.expect(gain.Text).toBe("+2,500")
			t.expect(gain.TextTransparency).toBe(1)
			w.Fx:Step(0.45)
			t.expect(gain.TextTransparency).toBeCloseTo(0, 1e-6)
			local p = 0.5
			local up = (rest.Y.Offset - (gain.Position.Y.Scale * 40 + gain.Position.Y.Offset))
			t.expect(up).toBeCloseTo(22 * PX * (1 - (1 - p) ^ 3), 0.02)
			w.Fx:Step(0.27) -- p = 0.8: half faded
			t.expect(gain.TextTransparency).toBeCloseTo(0.5, 1e-3)
			w.Fx:Step(0.2)
			t.expect(gain.Visible).toBe(false)
			t.expect(gain.Position).toEqual(rest)
			t.expect(gain.TextTransparency).toBe(0)
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryFx Spin (E11)", function()
		t.it("+0.06 the ring fades in (0.12) and turns 540 deg/s while the label gives way; off puts both back", function()
			local w = world()
			local spinner, label = w.Parts.Spinner :: ImageLabel, w.Parts.OpenLabel :: TextLabel
			w.Fx:Spin(spinner, true)
			w.Fx:Step(0.05)
			t.expect(spinner.Visible).toBe(false)
			t.expect(label.TextTransparency).toBe(0)
			w.Fx:Step(0.07) -- 0.12: half way in
			local u = InventoryMotion.ease(T.OpenN.SpinnerIn, 0.5)
			t.expect(spinner.Visible).toBe(true)
			t.expect(spinner.ImageTransparency).toBeCloseTo(1 - u, 1e-4)
			t.expect(label.TextTransparency).toBeCloseTo(u, 1e-4)
			w.Fx:Step(0.1)
			local turn = spinner.Rotation
			w.Fx:Step(0.1)
			t.expect((spinner.Rotation - turn) % 360).toBeCloseTo(54, 1e-3)
			t.expect(w.Fx:Inspect().Spins).toBe(1)
			w.Fx:Spin(spinner, false)
			w.Fx:Step(T.OpenN.SpinnerIn.Time + 0.01)
			t.expect(spinner.Visible).toBe(false)
			t.expect(spinner.Rotation).toBe(0)
			t.expect(spinner.ImageTransparency).toBe(0)
			t.expect(label.TextTransparency).toBe(0)
			t.expect(w.Fx:IsBusy()).toBe(false)
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryFx Soon (\"+\" / SHOP)", function()
		t.it("the \"+\" up top shakes +-10 deg and gets the lobby's Soon! bubble below it; SHOP gets it above", function()
			local w = world()
			local plus, shop = w.Parts.Plus, w.Parts.Shop
			w.Fx:Soon(plus)
			w.Fx:Soon(shop)
			t.expect(#bubbles(w.Fly)).toBe(2)
			w.Fx:Step(0.03)
			t.expect(plus.Rotation).toBeCloseTo(SoonBubble.shake(0.03, false), 1e-4)
			w.Fx:Step(0.37) -- landed
			local below: Frame?, above: Frame? = nil, nil
			for _, bubble in bubbles(w.Fly) do
				if bubble.AbsolutePosition.Y > plus.AbsolutePosition.Y and bubble.AbsolutePosition.Y < 150 then
					below = bubble
				else
					above = bubble
				end
			end
			t.expect(below).never.toBeNil()
			t.expect(above).never.toBeNil()
			local b, a = below :: Frame, above :: Frame
			t.expect(b.AbsolutePosition.Y > plus.AbsolutePosition.Y + plus.AbsoluteSize.Y).toBe(true)
			t.expect((b.AbsolutePosition.X + b.AbsoluteSize.X / 2) - (plus.AbsolutePosition.X + plus.AbsoluteSize.X / 2)).toBeCloseTo(0, 0.6)
			t.expect(a.AbsolutePosition.Y + a.AbsoluteSize.Y < shop.AbsolutePosition.Y).toBe(true)
			t.expect((a.AbsolutePosition.X + a.AbsoluteSize.X / 2) - (shop.AbsolutePosition.X + shop.AbsoluteSize.X / 2)).toBeCloseTo(0, 0.6)
			local text = b:FindFirstChild("Text") :: TextLabel
			t.expect(text.Text).toBe("Soon!")
			t.expect(text.TextColor3).toEqual(SoonBubble.TextColor)
			t.expect(b.Archivable).toBe(false)
			t.expect(b.Active).toBe(false)
			w.Fx:Step(InventoryFx.soonEnd())
			t.expect(#bubbles(w.Fly)).toBe(0)
			t.expect(plus.Rotation).toBe(0)
			t.expect(w.Fx:IsBusy()).toBe(false)
			w.Gui:Destroy()
		end)

		t.it("pressing again restarts it (one bubble per button) and keeps the button's own turn", function()
			local w = world()
			local shop = w.Parts.Shop
			shop.Rotation = 2
			w.Fx:Soon(shop)
			w.Fx:Step(0.03)
			w.Fx:Soon(shop)
			t.expect(#bubbles(w.Fly)).toBe(1)
			w.Fx:Step(InventoryFx.soonEnd() + 0.01)
			t.expect(shop.Rotation).toBe(2)
			w.Gui:Destroy()
		end)
	end)

	t.describe("InventoryFx Clear and Destroy", function()
		t.it("Clear puts everything back now (final counts shown, spinner hidden); a destroyed fx does nothing", function()
			local w = world()
			local button, art = w.Parts.Open1, w.Parts.Art :: ImageLabel
			local rest = button.Position
			w.Fx:Deny(button)
			w.Fx:Roll(w.Parts.Count, "x7", "x2")
			w.Fx:CountUp(w.Parts.Amount :: TextLabel, 1, 5000, { Icon = w.Parts.Icon })
			w.Fx:Gain(w.Parts.Gain :: TextLabel, "+4,999")
			w.Fx:Spin(w.Parts.Spinner, true)
			w.Fx:Soon(w.Parts.Plus)
			w.Fx:Step(0.1)
			w.Fx:Clear()
			t.expect(w.Fx:IsBusy()).toBe(false)
			t.expect(button.Position).toEqual(rest)
			t.expect(near(art.ImageColor3, C.Buy)).toBe(true)
			t.expect(w.Parts.CountLabel.Visible).toBe(true)
			t.expect((w.Parts.Amount :: TextLabel).Text).toBe("5,000")
			t.expect(w.Parts.Gain.Visible).toBe(false)
			t.expect(w.Parts.Spinner.Visible).toBe(false)
			t.expect((w.Parts.OpenLabel :: TextLabel).TextTransparency).toBe(0)
			t.expect(#bubbles(w.Fly)).toBe(0)
			t.expect(bumpScale(w.Parts.Icon)).toBeNil()
			w.Fx:Destroy()
			w.Fx:Deny(button)
			t.expect(w.Fx:IsBusy()).toBe(false)
			w.Gui:Destroy()
		end)
	end)
end
