--!strict
-- Menus/SettingsInk (2026-11-02, FinalSettings build; reference/final_settings/build/ink/CHANGES.md): the FinalSettings
-- ink splats on the InkSplat kit (PLAN.md §5a I1-I10 without the Account parts, the preview's makeFx numbers). Splats
-- land or burst just under what they react to (climbing out of auto-layouts and scrolling frames), droplets fly in the
-- overlay at the kit's tier counts (x0.8 for the 0.6 knob), the selected-tab splat lands itself (Stamp) and is put
-- back, the toast lands, holds, dries and hides with its look restored, Close dries everything, and nothing is left.
-- A code-built board in an unparented ScreenGui (800 x 600 in Edit) and a fake clock: every instant can be sampled.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local InkSplat = require(Client.UI.InkSplat)
local SettingsInk = require(Client.Controllers.UIController.Menus.Model.SettingsInk)
local SettingsMotion = require(Client.Controllers.UIController.Menus.Model.SettingsMotion)

local P = InkSplat.Presets
local T0 = 100

type World = {
	Gui: ScreenGui,
	Layer: Frame,
	Ink: any,
	Clock: { number },
	Tier: { string },
	Parts: { [string]: GuiObject },
}

local function part(class: string, name: string, parent: Instance, x: number, y: number, w: number, h: number, z: number): GuiObject
	local made = Instance.new(class) :: GuiObject
	made.Name = name
	made.Position = UDim2.fromOffset(x, y)
	made.Size = UDim2.fromOffset(w, h)
	made.ZIndex = z
	made.BackgroundTransparency = 1
	made.Parent = parent
	return made
end

local function world(options: { [string]: any }?): World
	local o = options or {}
	local clock, tier = { T0 }, { o.Tier or "High" }
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local parts: { [string]: GuiObject } = {}
	local board = part("Frame", "Board", gui, 0, 0, 800, 600, 1)
	parts.Fades = part("Frame", "Fades", board, 0, 0, 800, 600, 1)
	parts.PanelSplats = part("Frame", "PanelSplats", board, 0, 0, 800, 600, 2)
	parts.Panel = part("ImageLabel", "Panel", board, 200, 100, 500, 300, 3)
	local row = part("Frame", "Row", board, 200, 420, 500, 50, 4)
	parts.Row = row
	parts.Bg = part("Frame", "Bg", row, 0, 0, 500, 50, 1)
	parts.Pill = part("Frame", "Pill", row, 400, 15, 50, 20, 2)
	parts.Knob = part("Frame", "Knob", row, 430, 15, 20, 20, 3)
	parts.Option = part("ImageButton", "Option", row, 300, 10, 60, 30, 4)
	local footer = part("Frame", "Footer", board, 0, 0, 800, 600, 5)
	parts.Footer = footer
	parts.Reset = part("ImageButton", "Reset", footer, 480, 540, 100, 32, 1)
	parts.Save = part("ImageButton", "Save", footer, 600, 540, 100, 32, 2)
	local toast = part("Frame", "Toast", footer, 250, 536, 160, 40, 3)
	toast.Visible = false
	parts.Toast = toast
	local art = part("ImageLabel", "Art", toast, 0, 0, 160, 40, 1) :: ImageLabel
	art.ImageTransparency = 0.2
	parts.Art = art
	local label = part("TextLabel", "Label", toast, 0, 0, 160, 40, 2) :: TextLabel
	label.TextTransparency = 0
	label.TextStrokeTransparency = 1
	parts.Label = label
	local rail = part("Frame", "Rail", board, 10, 80, 180, 400, 6)
	parts.Rail = rail
	local splat = part("ImageLabel", "SelectedSplat", rail, 20, 40, 66, 66, 1)
	splat.AnchorPoint = Vector2.new(0.5, 0.5)
	splat.Rotation = -9
	parts.SelectedSplat = splat
	parts.Tab = part("ImageButton", "TabGeneral", rail, 0, 20, 180, 60, 2)
	local listed = part("Frame", "Listed", board, 20, 500, 150, 90, 7)
	Instance.new("UIListLayout").Parent = listed
	parts.Listed = listed
	parts.Item = part("Frame", "Item", listed, 0, 0, 150, 30, 1)
	local scroller = part("ScrollingFrame", "Scroller", board, 600, 20, 180, 60, 8)
	parts.Scroller = scroller
	parts.Inside = part("Frame", "Inside", scroller, 10, 10, 60, 30, 1)
	parts.Hidden = part("Frame", "Hidden", board, 0, 0, 0, 0, 9)
	local layer = SettingsInk.layer(gui, 100)
	local ink = SettingsInk.new(layer, {
		Tier = function(): string
			return tier[1]
		end,
		Clock = function(): number
			return clock[1]
		end,
		Reduced = o.Reduced,
		Pixel = o.Pixel,
		Seed = 7,
	})
	return { Gui = gui, Layer = layer, Ink = ink, Clock = clock, Tier = tier, Parts = parts }
end

local function stepTo(w: World, t: number)
	w.Clock[1] = t
	w.Ink:Step(t)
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

local function images(holder: Frame): { ImageLabel }
	local list: { ImageLabel } = {}
	for _, child in holder:GetChildren() do
		if child:IsA("ImageLabel") then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a, b)
		return a.ZIndex < b.ZIndex
	end)
	return list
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

local function centreOf(g: GuiObject): Vector2
	return g.AbsolutePosition + g.AbsoluteSize / 2
end

local function isArt(image: string): boolean
	return table.find(InkSplat.Art.Splats, image) ~= nil
end

return function(t: TestKit.Context)
	t.describe("SettingsInk set-up", function()
		t.it("uses the kit's speed, the settings colours and the 0.6 knob", function()
			t.expect(InkSplat.TimeScale).toBe(4)
			t.expect(SettingsInk.Size).toBe(0.6)
			t.expect(SettingsInk.Colors.Green).toEqual(Color3.fromHex("49f365"))
			t.expect(SettingsInk.Colors.Dark).toEqual(Color3.fromHex("1f9c3c"))
			t.expect(SettingsInk.Colors.Red).toEqual(Color3.fromHex("ff3d5e"))
			local w = world()
			t.expect(w.Layer.Archivable).toBe(false)
			t.expect(w.Layer.BackgroundTransparency).toBe(1)
			t.expect(SettingsInk.layer(w.Gui, 100)).toBe(w.Layer) -- found again by name
			t.expect(w.Ink:Inspect().Size).toBe(0.6)
			w.Gui:Destroy()
		end)

		t.it("does nothing while idle: Step makes nothing and nothing is busy", function()
			local w = world()
			t.expect(w.Ink:Step(T0 + 1)).toBe(false) -- Step says whether anything is live
			stepTo(w, T0 + 2)
			t.expect(w.Ink:IsBusy()).toBe(false)
			t.expect(w.Ink:Count()).toBe(0)
			t.expect(#w.Layer:GetChildren()).toBe(0)
			t.expect(allHolders(w.Gui)).toBe(0)
			-- a target that isn't drawn (zero size) gets no ink at all
			w.Ink:Press(w.Parts.Hidden)
			w.Ink:Land(w.Parts.Hidden, nil, { Drops = 6 })
			w.Ink:Flick(w.Parts.Hidden)
			t.expect(w.Ink:IsBusy()).toBe(false)
			w.Gui:Destroy()
		end)
	end)

	t.describe("SettingsInk Press (I3 / I5 / I8 deny)", function()
		t.it("bursts a splat just under the button, x1.5 x 0.6 of its longer side, and throws 6 of 7 droplets", function()
			local w = world()
			local save = w.Parts.Save
			w.Ink:Press(save)
			local list = holders(w.Parts.Footer)
			t.expect(#list).toBe(1)
			local holder = list[1]
			t.expect(holder.ZIndex).toBe(save.ZIndex - 1)
			t.expect(holder.Archivable).toBe(false)
			local side = 1.5 * 0.6 * 100
			t.expect(holder.AbsoluteSize.X).toBeCloseTo(side, 0.6)
			t.expect(holder.AbsoluteSize.Y).toBeCloseTo(side, 0.6)
			t.expect((centreOf(holder) - centreOf(save)).Magnitude < 0.6).toBe(true)
			local pieces = images(holder)
			t.expect(#pieces).toBe(1)
			t.expect(pieces[1].ImageColor3).toEqual(SettingsInk.Colors.Green)
			t.expect(isArt(pieces[1].Image)).toBe(true)
			t.expect(pieces[1].ImageTransparency).toBe(1) -- nothing shows before the first Step
			t.expect(w.Ink:Inspect().Drops).toBe(6) -- round(7 x 0.8)
			-- the kit's burst: x0.35 -> x1 at 0.08 kit s (alpha 0.9), then x1.12 while it fades
			t.expect(w.Ink:Step(T0 + InkSplat.scaled(0.08))).toBe(true)
			t.expect(pieces[1].Size.X.Scale).toBeCloseTo(1, 1e-3)
			t.expect(pieces[1].ImageTransparency).toBeCloseTo(0.1, 1e-3)
			t.expect(shownDrops(w.Layer)).toBe(6)
			stepTo(w, T0 + InkSplat.burstEnd() + 0.01)
			t.expect(#holders(w.Parts.Footer)).toBe(0)
			stepTo(w, T0 + 10)
			t.expect(w.Ink:IsBusy()).toBe(false)
			for _, child in w.Layer:GetChildren() do
				t.expect((child :: Frame).Visible).toBe(false)
				t.expect((child :: Frame).BackgroundTransparency).toBe(1) -- pooled at 1: a screen fade never records one
			end
			w.Gui:Destroy()
		end)

		t.it("throws the tier's share: Medium 60 %, Low none, reduced motion none; colours and counts come through", function()
			local w = world({ Tier = "Medium" })
			w.Ink:Press(w.Parts.Save, SettingsInk.Colors.Red, 7)
			t.expect(w.Ink:Inspect().Drops).toBe(4) -- 6 at the knob, 60 % on Medium
			t.expect(images(holders(w.Parts.Footer)[1])[1].ImageColor3).toEqual(SettingsInk.Colors.Red)
			w.Tier[1] = "Low"
			w.Ink:Press(w.Parts.Reset)
			t.expect(w.Ink:Inspect().Drops).toBe(4)
			t.expect(w.Ink:Inspect().Splats).toBe(2) -- the splat still bursts
			w.Tier[1] = "High"
			w.Ink:Press(w.Parts.Reset, nil, 8, 1.3)
			t.expect(w.Ink:Inspect().Drops).toBe(4 + 6) -- round(8 x 0.8)
			w.Gui:Destroy()
			local reduced = world({ Reduced = true })
			reduced.Ink:Press(reduced.Parts.Save)
			t.expect(reduced.Ink:Inspect().Drops).toBe(0)
			t.expect(reduced.Ink:Inspect().Splats).toBe(1)
			reduced.Gui:Destroy()
			-- with no Tier source it follows the kit's own tier
			local plain = SettingsInk.new(Instance.new("Frame"))
			t.expect(plain:_count(6)).toBe(InkSplat.dropletCount(6))
			plain:Destroy()
		end)
	end)

	t.describe("SettingsInk Land (I6 / I8)", function()
		t.it("lands from x0.2 to one overshoot, rests, sits Hold kit s, then fades over Fade kit s", function()
			local w = world()
			local option = w.Parts.Option
			w.Ink:Land(option, nil, { Size = 1.45, Hold = 0.12, Fade = 0.3, Drops = 6 })
			local list = holders(w.Parts.Row)
			t.expect(#list).toBe(1)
			t.expect(list[1].ZIndex).toBe(option.ZIndex - 1)
			t.expect(list[1].AbsoluteSize.X).toBeCloseTo(1.45 * 0.6 * 60, 0.6)
			local image = images(list[1])[1]
			stepTo(w, T0)
			t.expect(image.Size.X.Scale).toBeCloseTo(P.Splat.From, 1e-6)
			t.expect(image.ImageTransparency).toBe(1)
			stepTo(w, T0 + InkSplat.scaled(P.Splat.Hit))
			t.expect(image.Size.X.Scale).toBeCloseTo(P.Splat.Peak, 1e-4)
			local rest = InkSplat.landEnd(P.Splat)
			stepTo(w, T0 + rest + InkSplat.scaled(0.12) - 0.01)
			t.expect(image.Size.X.Scale).toBeCloseTo(1, 1e-6)
			t.expect(image.ImageTransparency).toBeCloseTo(0, 1e-6)
			stepTo(w, T0 + rest + InkSplat.scaled(0.12 + 0.15))
			t.expect(image.ImageTransparency).toBeCloseTo(0.25, 1e-3) -- 1 - (1 - 0.5^2)
			stepTo(w, T0 + rest + InkSplat.scaled(0.12 + 0.3) + 0.01)
			t.expect(#holders(w.Parts.Row)).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("throws round(n x 0.8) droplets, the first 0.04 kit s after it lands", function()
			local w = world()
			w.Ink:Land(w.Parts.Option, nil, { Drops = 6 })
			t.expect(w.Ink:Inspect().Drops).toBe(5)
			stepTo(w, T0 + InkSplat.scaled(0.04) - 0.02)
			t.expect(shownDrops(w.Layer)).toBe(0)
			stepTo(w, T0 + InkSplat.scaled(0.04) + 0.2)
			t.expect(shownDrops(w.Layer)).toBe(5)
			w.Gui:Destroy()
		end)

		t.it("Behind picks what it draws under; false puts it over everything in the overlay", function()
			local w = world()
			w.Ink:Land(w.Parts.Knob, nil, { Behind = w.Parts.Panel })
			local under = holders(w.Parts.Panel.Parent :: Instance)
			t.expect(#under).toBe(1)
			t.expect(under[1].ZIndex).toBe(w.Parts.Panel.ZIndex - 1)
			t.expect((centreOf(under[1]) - centreOf(w.Parts.Knob)).Magnitude < 0.6).toBe(true) -- still on the target
			w.Ink:Land(w.Parts.Knob, nil, { Behind = false })
			local over = holders(w.Layer)
			t.expect(#over).toBe(1)
			t.expect(over[1].ZIndex).toBe(1)
			w.Ink:Land(w.Parts.Knob, nil, { Behind = true })
			t.expect(#holders(w.Parts.Row)).toBe(1)
			w.Gui:Destroy()
		end)

		t.it("climbs out of auto-layouts and scrolling frames, which would move or clip it", function()
			local w = world()
			w.Ink:Press(w.Parts.Item)
			t.expect(#holders(w.Parts.Listed)).toBe(0)
			local laid = holders(w.Parts.Listed.Parent :: Instance)
			t.expect(#laid).toBe(1)
			t.expect(laid[1].ZIndex).toBe(w.Parts.Listed.ZIndex - 1)
			w.Ink:Dot(w.Parts.Inside)
			t.expect(#holders(w.Parts.Scroller)).toBe(0)
			t.expect(#holders(w.Parts.Scroller.Parent :: Instance)).toBe(2)
			w.Gui:Destroy()
		end)

		t.it("Stamp and Panel presets land from their own start sizes", function()
			local w = world()
			w.Ink:Land(w.Parts.Option, nil, { Preset = "Stamp" })
			w.Ink:Land(w.Parts.Knob, nil, { Preset = P.Panel })
			stepTo(w, T0)
			t.expect(images(holders(w.Parts.Row)[1])[1].Size.X.Scale).toBeCloseTo(P.Stamp.From, 1e-6)
			t.expect(images(holders(w.Parts.Row)[2])[1].Size.X.Scale).toBeCloseTo(P.Panel.From, 1e-6)
			w.Gui:Destroy()
		end)
	end)

	t.describe("SettingsInk OpenFlash (I1)", function()
		t.it("fits two splats to the panel (1.30 w x 1.36 h), dark first, green 0.05 kit s later over it, 0.06 s in", function()
			local w = world()
			local panel = w.Parts.Panel
			w.Ink:OpenFlash(panel)
			local list = holders(panel.Parent :: Instance)
			t.expect(#list).toBe(1)
			local holder = list[1]
			t.expect(holder.ZIndex).toBe(panel.ZIndex - 1)
			t.expect(holder.AbsoluteSize.X).toBeCloseTo(1.3 * 500, 0.6)
			t.expect(holder.AbsoluteSize.Y).toBeCloseTo(1.36 * 300, 0.6)
			local dark, green = images(holder)[1], images(holder)[2]
			t.expect(dark.ImageColor3).toEqual(SettingsInk.Colors.Dark)
			t.expect(green.ImageColor3).toEqual(SettingsInk.Colors.Green)
			t.expect(w.Ink:Inspect().Drops).toBe(0) -- the flash throws none
			stepTo(w, T0 + 0.05)
			t.expect(dark.ImageTransparency).toBe(1)
			local start = T0 + 0.06
			stepTo(w, start + 0.1)
			t.expect(dark.ImageTransparency < 1).toBe(true)
			t.expect(green.ImageTransparency).toBe(1)
			t.expect(dark.Size.X.Scale > P.Panel.From).toBe(true)
			local lag = InkSplat.scaled(0.05)
			stepTo(w, start + lag + InkSplat.landEnd(P.Panel) + 0.01)
			t.expect(green.Size.X.Scale).toBeCloseTo(0.97, 1e-6)
			t.expect(dark.Size.X.Scale).toBeCloseTo(1, 1e-6)
			-- fitted: turned 0° or 180° only, never turning while it lands
			for _, at in { 0.02, 0.3, 0.9, 2 } do
				stepTo(w, start + at)
				t.expect(dark.Rotation % 180).toBe(0)
				t.expect(green.Rotation % 180).toBe(0)
			end
			stepTo(w, start + lag + InkSplat.landEnd(P.Panel) + InkSplat.scaled(0.3 + 0.35) + 0.01)
			t.expect(#holders(panel.Parent :: Instance)).toBe(0)
			t.expect(w.Ink:IsBusy()).toBe(false)
			w.Gui:Destroy()
		end)
	end)

	t.describe("SettingsInk Self landing (I1 / I2: the selected-tab splat)", function()
		t.it("lands the target itself (Stamp: x1.6 -> x0.96 -> x1, turning in), throws 6 of 8 and puts it back", function()
			local w = world()
			local splat = w.Parts.SelectedSplat
			w.Ink:Land(splat, nil, { Self = true, Preset = "Stamp", Drops = 8 })
			t.expect(allHolders(w.Gui)).toBe(0) -- no second picture
			local scale = splat:FindFirstChild(SettingsInk.ScaleName) :: UIScale
			t.expect(scale).never.toBeNil()
			t.expect(scale.Scale).toBeCloseTo(P.Stamp.From, 1e-6)
			t.expect(math.abs(splat.Rotation + 9)).toBeCloseTo(P.Stamp.Turn, 1e-6)
			t.expect(w.Ink:Inspect().Drops).toBe(6)
			stepTo(w, T0 + InkSplat.scaled(P.Stamp.Hit))
			t.expect(scale.Scale).toBeCloseTo(P.Stamp.Peak, 1e-4)
			stepTo(w, T0 + InkSplat.landEnd(P.Stamp) + 0.01)
			t.expect(splat:FindFirstChild(SettingsInk.ScaleName)).toBeNil()
			t.expect(splat.Rotation).toBe(-9)
			t.expect(splat.ImageTransparency).toBe(0) -- it never fades
			w.Gui:Destroy()
		end)

		t.it("waits in its start pose through a Delay, and a restart keeps the authored turn and size", function()
			local w = world()
			local splat = w.Parts.SelectedSplat
			w.Ink:Land(splat, nil, { Self = true, Delay = 0.04 })
			stepTo(w, T0 + 0.03)
			local scale = splat:FindFirstChild(SettingsInk.ScaleName) :: UIScale
			t.expect(scale.Scale).toBeCloseTo(P.Stamp.From, 1e-6)
			stepTo(w, T0 + 0.04 + InkSplat.scaled(0.05))
			w.Ink:Land(splat, nil, { Self = true, Drops = 8 }) -- the next tab, mid-landing
			t.expect(w.Ink:Inspect().Landings).toBe(1)
			stepTo(w, w.Clock[1] + InkSplat.landEnd(P.Stamp) + 0.01)
			t.expect(splat.Rotation).toBe(-9)
			t.expect(splat:FindFirstChild(SettingsInk.ScaleName)).toBeNil()
			-- a target that already wears a UIScale: its Size is scaled instead, then put back exactly
			local own = Instance.new("UIScale")
			own.Parent = splat
			local size = splat.Size
			w.Ink:Land(splat, nil, { Self = true })
			t.expect(splat:FindFirstChild(SettingsInk.ScaleName)).toBeNil()
			t.expect(splat.Size.X.Offset).toBeCloseTo(size.X.Offset * P.Stamp.From, 1) -- offsets are whole px
			stepTo(w, w.Clock[1] + InkSplat.landEnd(P.Stamp) + 0.01)
			t.expect(splat.Size).toEqual(size)
			t.expect(own.Scale).toBe(1)
			w.Gui:Destroy()
		end)
	end)

	t.describe("SettingsInk Flick (I4) and Dot (I7)", function()
		t.it("flicks droplets only (2 of 3), and plops a Dot splat from nothing under the knob with 2 droplets", function()
			local w = world()
			w.Ink:Flick(w.Parts.Tab)
			t.expect(w.Ink:Inspect().Splats).toBe(0)
			t.expect(w.Ink:Inspect().Drops).toBe(2)
			w.Ink:Dot(w.Parts.Knob)
			local list = holders(w.Parts.Row)
			t.expect(#list).toBe(1)
			t.expect(list[1].ZIndex).toBe(w.Parts.Knob.ZIndex - 1) -- over the pill, under the knob
			t.expect(list[1].AbsoluteSize.X).toBeCloseTo(2.2 * 0.6 * 20, 0.6)
			stepTo(w, T0)
			t.expect(images(list[1])[1].Size.X.Scale).toBeCloseTo(P.Dot.From, 1e-6)
			t.expect(w.Ink:Inspect().Drops).toBe(4)
			stepTo(w, T0 + InkSplat.landEnd(P.Dot) + InkSplat.scaled(0.15 + 0.3) + 0.01)
			t.expect(#holders(w.Parts.Row)).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("sizes droplets in design px through Pixel", function()
			local w = world({ Pixel = function(): number
				return 2
			end })
			w.Ink:Flick(w.Parts.Tab)
			t.expect(w.Ink._drops[1].Pixel).toBe(2)
			w.Gui:Destroy()
		end)
	end)

	t.describe("SettingsInk Toast (I9)", function()
		t.it("shows the toast, lands it over a flash with 8 droplets, holds, dries, hides it and puts its look back", function()
			local w = world()
			local toast, art, label = w.Parts.Toast, w.Parts.Art :: ImageLabel, w.Parts.Label :: TextLabel
			local authored = art.ImageTransparency -- 0.2 as a float
			w.Ink:Toast(toast, 1.6)
			t.expect(toast.Visible).toBe(true)
			local scale = toast:FindFirstChild(SettingsInk.ScaleName) :: UIScale
			t.expect(scale).never.toBeNil()
			t.expect(scale.Scale).toBeCloseTo(P.Splat.From, 1e-6)
			t.expect(toast.Rotation).toBeCloseTo(-8, 1e-6)
			t.expect(art.ImageTransparency).toBe(1)
			t.expect(label.TextTransparency).toBe(1)
			local list = holders(w.Parts.Footer)
			t.expect(#list).toBe(1)
			t.expect(list[1].ZIndex).toBe(toast.ZIndex - 1)
			t.expect(list[1].AbsoluteSize.X).toBeCloseTo(0.92 * 0.6 * 160, 0.6)
			t.expect(#images(list[1])).toBe(2)
			t.expect(w.Ink:Inspect().Drops).toBe(8) -- round(10 x 0.8)
			stepTo(w, T0 + 0.06)
			t.expect(art.ImageTransparency).toBeCloseTo(0.2, 1e-6)
			t.expect(label.TextTransparency).toBeCloseTo(0, 1e-6)
			stepTo(w, T0 + InkSplat.landEnd(P.Splat))
			t.expect(scale.Scale).toBeCloseTo(1, 1e-6)
			t.expect(toast.Rotation).toBeCloseTo(0, 1e-6)
			stepTo(w, T0 + 1.5)
			local green = images(list[1])[2]
			t.expect(green.ImageTransparency).toBeCloseTo(0, 1e-6) -- its ink holds while it shows
			stepTo(w, T0 + 1.6 + 0.08)
			t.expect(scale.Scale < 1 and scale.Scale > 0.85).toBe(true)
			t.expect(art.ImageTransparency > 0.2).toBe(true)
			stepTo(w, T0 + 1.6 + 0.17)
			t.expect(toast.Visible).toBe(false)
			t.expect(toast:FindFirstChild(SettingsInk.ScaleName)).toBeNil()
			t.expect(toast.Rotation).toBe(0)
			t.expect(art.ImageTransparency).toBe(authored)
			t.expect(label.TextTransparency).toBe(0)
			t.expect(label.TextStrokeTransparency).toBe(1)
			t.expect(#holders(w.Parts.Footer)).toBe(1) -- its ink is drying
			stepTo(w, T0 + 1.6 + InkSplat.dryEnd() + 0.01)
			t.expect(#holders(w.Parts.Footer)).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("starts again when a second toast comes while one shows (the first ink dries)", function()
			local w = world()
			local toast, art = w.Parts.Toast, w.Parts.Art :: ImageLabel
			local authored = art.ImageTransparency
			w.Ink:Toast(toast)
			stepTo(w, T0 + 1.0)
			w.Ink:Toast(toast)
			t.expect(w.Ink:Inspect().Toasts).toBe(1)
			t.expect(#holders(w.Parts.Footer)).toBe(2)
			stepTo(w, T0 + 1.0 + InkSplat.dryEnd() + 0.01)
			t.expect(#holders(w.Parts.Footer)).toBe(1)
			t.expect(toast.Visible).toBe(true)
			stepTo(w, T0 + 1.0 + 1.6 + 0.17)
			t.expect(toast.Visible).toBe(false)
			t.expect(art.ImageTransparency).toBe(authored)
			w.Gui:Destroy()
		end)
	end)

	t.describe("SettingsInk with the screen's calls", function()
		t.it("lands the template's SelectedSplat itself on the contract's call (no Self); Self = false lays a splat", function()
			local w = world()
			local splat = w.Parts.SelectedSplat
			w.Ink:Land(splat, SettingsInk.Colors.Green, { Preset = "Stamp", Drops = 6 })
			t.expect(allHolders(w.Gui)).toBe(0)
			t.expect(splat:FindFirstChild(SettingsInk.ScaleName)).never.toBeNil()
			t.expect(w.Ink:Inspect().Landings).toBe(1)
			t.expect(w.Ink:Inspect().Drops).toBe(5) -- round(6 x 0.8)
			stepTo(w, T0 + InkSplat.landEnd(P.Stamp) + 0.01)
			t.expect(splat.Rotation).toBe(-9)
			w.Ink:Land(splat, nil, { Self = false })
			t.expect(#holders(w.Parts.Rail)).toBe(1)
			t.expect(splat:FindFirstChild(SettingsInk.ScaleName)).toBeNil()
			w.Gui:Destroy()
		end)

		t.it("times moments on the screen's own clock: the `now` Step last got, run on in real time", function()
			local w = world()
			local free = SettingsInk.new(SettingsInk.layer(w.Gui, 101), { Tier = function(): string
				return "High"
			end })
			free:Step(500)
			free:Press(w.Parts.Save)
			local start = free._pieces[1].Start
			t.expect(start >= 500 and start < 500.5).toBe(true)
			free:Destroy()
			w.Gui:Destroy()
		end)

		t.it("sprays droplets only, from a GuiObject (0.7 x its size out) or a point", function()
			local w = world()
			w.Ink:Spray(w.Parts.SelectedSplat)
			t.expect(w.Ink:Inspect().Splats).toBe(0)
			t.expect(w.Ink:Inspect().Drops).toBe(6) -- round(8 x 0.8)
			t.expect(w.Ink._drops[1].Radius).toBeCloseTo(0.7 * 66 * 0.6, 1e-3)
			w.Ink:Spray(Vector2.new(100, 100), 3, SettingsInk.Colors.Red, { Radius = 20, Delay = 0.16 })
			t.expect(w.Ink:Inspect().Drops).toBe(8)
			t.expect(w.Ink._drops[8].Start).toBeCloseTo(T0 + 0.16, 1e-6)
			w.Gui:Destroy()
		end)

		t.it("Toast { Move = false } lays only the ink, at the toast's rest size, held for `hold`, then dried", function()
			local w = world()
			local toast, art = w.Parts.Toast, w.Parts.Art :: ImageLabel
			local authored = art.ImageTransparency
			local screenScale = Instance.new("UIScale") -- the screen lands the toast itself
			screenScale.Scale = 0.2
			screenScale.Parent = toast
			w.Ink:Toast(toast, 1.6, { Move = false })
			t.expect(toast.Visible).toBe(false) -- left to the screen
			t.expect(toast:FindFirstChild(SettingsInk.ScaleName)).toBeNil()
			t.expect(screenScale.Scale).toBeCloseTo(0.2, 1e-6) -- untouched (a float32 reads back as 0.2000000030)
			t.expect(w.Ink:Inspect().Toasts).toBe(0)
			local list = holders(w.Parts.Footer)
			t.expect(#list).toBe(1)
			t.expect(list[1].AbsoluteSize.X).toBeCloseTo(0.92 * 0.6 * 160, 0.6) -- measured at rest
			t.expect(w.Ink:Inspect().Drops).toBe(8)
			stepTo(w, T0 + 1.5)
			t.expect(images(list[1])[2].ImageTransparency).toBeCloseTo(0, 1e-6)
			t.expect(art.ImageTransparency).toBe(authored)
			stepTo(w, T0 + 1.6 + InkSplat.dryEnd() + 0.01)
			t.expect(#holders(w.Parts.Footer)).toBe(0)
			w.Gui:Destroy()
		end)
	end)

	t.describe("SettingsInk Close (I10), Clear and Destroy", function()
		t.it("Close dries everything within M13's close (0.29 s): splats, droplets, the toast and a landing target", function()
			local w = world()
			w.Ink:Press(w.Parts.Save)
			w.Ink:Land(w.Parts.Option, nil, { Drops = 6 })
			w.Ink:Flick(w.Parts.Tab)
			w.Ink:Toast(w.Parts.Toast)
			stepTo(w, T0 + 0.5)
			local land = images(holders(w.Parts.Row)[1])[1]
			local before = land.Size.X.Scale
			w.Ink:Land(w.Parts.SelectedSplat, nil, { Self = true, Drops = 8 })
			w.Ink:Close()
			local within = SettingsMotion.T.Close.Screen.Delay + SettingsMotion.T.Close.Screen.Time
			t.expect(within).toBeCloseTo(0.29, 1e-6)
			stepTo(w, T0 + 0.5 + within / 2)
			t.expect(land.Size.X.Scale < before).toBe(true)
			t.expect(land.Size.X.Scale >= 0.85 * P.Splat.Peak).toBe(true)
			t.expect(w.Ink:Inspect().Drops > 0).toBe(true) -- droplets still drying, in flight or sitting
			t.expect(w.Ink:Step(T0 + 0.5 + within + 0.01)).toBe(false)
			t.expect(allHolders(w.Gui)).toBe(0)
			t.expect(shownDrops(w.Layer)).toBe(0)
			t.expect(w.Parts.Toast.Visible).toBe(false)
			t.expect(w.Parts.SelectedSplat:FindFirstChild(SettingsInk.ScaleName)).toBeNil()
			t.expect(w.Parts.SelectedSplat.Rotation).toBe(-9)
			-- a longer close keeps the kit's own pace (it never dries slower than 0.64 s)
			w.Ink:Press(w.Parts.Save)
			w.Ink:Close(2)
			stepTo(w, w.Clock[1] + InkSplat.dryEnd() + 0.01)
			t.expect(w.Ink:IsBusy()).toBe(false)
			w.Gui:Destroy()
		end)

		t.it("Clear removes everything at once and puts the board back; Destroy also drops the pool", function()
			local w = world()
			local splat, toast = w.Parts.SelectedSplat, w.Parts.Toast
			local authored = (w.Parts.Art :: ImageLabel).ImageTransparency
			w.Ink:OpenFlash(w.Parts.Panel)
			w.Ink:Press(w.Parts.Save)
			w.Ink:Dot(w.Parts.Knob)
			w.Ink:Land(splat, nil, { Self = true, Drops = 8 })
			w.Ink:Toast(toast)
			stepTo(w, T0 + 0.3)
			w.Ink:Clear()
			t.expect(w.Ink:IsBusy()).toBe(false)
			t.expect(w.Ink:Count()).toBe(0)
			t.expect(allHolders(w.Gui)).toBe(0)
			t.expect(splat:FindFirstChild(SettingsInk.ScaleName)).toBeNil()
			t.expect(splat.Rotation).toBe(-9)
			t.expect(toast.Visible).toBe(false)
			t.expect(toast:FindFirstChild(SettingsInk.ScaleName)).toBeNil()
			t.expect((w.Parts.Art :: ImageLabel).ImageTransparency).toBe(authored)
			t.expect(shownDrops(w.Layer)).toBe(0)
			t.expect(#w.Layer:GetChildren() > 0).toBe(true) -- the pool stays for the next moment
			w.Ink:Destroy()
			t.expect(#w.Layer:GetChildren()).toBe(0)
			w.Ink:Press(w.Parts.Save) -- a destroyed ink does nothing
			w.Ink:Step(T0 + 1)
			t.expect(allHolders(w.Gui)).toBe(0)
			w.Gui:Destroy()
		end)
	end)
end
