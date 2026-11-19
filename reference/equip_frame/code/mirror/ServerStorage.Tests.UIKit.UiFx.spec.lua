--!strict
-- UIKit/UiFx (Chat 30): button state transitions (ButtonState), drip geometry (DripMath), the bound
-- button on detached instances (state layers, dimming, sounds, activation, drips), gamepad selection
-- links, gradients, shine and text copies; (2026-10-12, live fix) the Reduce Motion switch (HonorReducedMotion).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)

local ButtonState = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx.ButtonState)
local DripMath = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx.DripMath)

-- Long enough for any drip sequence (grow + settle, pull + drop + hold + retract) to finish.
local TIMING_SETTLED = 0.9

-- A fake designer button: art, two drips behind it, Hover / Pressed layers, a title and its copy.
local function fakeButton(layerNames: { string }?): (ImageButton, { [string]: GuiObject })
	local button = Instance.new("ImageButton")
	button.Name = "FakeBtn"
	button.Size = UDim2.fromOffset(200, 120)
	local parts: { [string]: GuiObject } = {}
	local function add(className: string, name: string, z: number): GuiObject
		local item = Instance.new(className :: any) :: GuiObject
		item.Name = name
		item.ZIndex = z
		item.Parent = button
		parts[name] = item
		return item
	end
	local drip1 = add("ImageLabel", "Drip1", 1)
	drip1.AnchorPoint = Vector2.new(0.5, 0.5)
	drip1.Position = UDim2.fromScale(0.658, 0.824)
	drip1.Size = UDim2.fromScale(0.273, 0.286)
	local drip2 = add("ImageLabel", "Drip2", 2)
	drip2.AnchorPoint = Vector2.new(0.5, 0.5)
	drip2.Position = UDim2.fromScale(0.362, 0.782)
	drip2.Size = UDim2.fromScale(0.214, 0.203)
	local art = add("ImageLabel", "Frame", 3) :: ImageLabel
	art.ImageColor3 = Color3.new(1, 1, 1)
	local title = add("TextLabel", "Title", 6) :: TextLabel
	title.Text = "Loadout"
	title.TextColor3 = Color3.new(1, 1, 1)
	local copy = add("TextLabel", "TitleShadow", 5) :: TextLabel
	copy.Text = "Loadout"
	local names: { string } = layerNames or { "Hover", "Pressed" }
	for _, layerName in names do
		local layer = add("Frame", layerName, 7)
		layer.Visible = true -- the kit must hide them at bind
	end
	return button, parts
end

return function(t: TestKit.Context)
	local played: { string } = {}

	t.beforeEach(function()
		table.clear(played)
		UiFx.ResetConfiguration()
		UiFx.Configure({
			PlaySound = function(cue: string)
				table.insert(played, cue)
			end,
			ReducedMotion = true, -- instant visuals: no tweens in Edit-mode specs
		})
	end)

	t.afterEach(function()
		UiFx.ResetConfiguration()
	end)

	t.describe("ButtonState", function()
		local function run(events: { string }): ButtonState.Visual
			local state = ButtonState.new()
			local visual: ButtonState.Visual = "Idle"
			for _, event in events do
				state, visual = ButtonState.apply(state, event :: any)
			end
			return visual
		end

		t.it("follows pointer, press, selection and disable events by priority", function()
			t.expect(run({})).toBe("Idle")
			t.expect(run({ "PointerEnter" })).toBe("Hot")
			t.expect(run({ "PointerEnter", "PressDown" })).toBe("Pressed")
			t.expect(run({ "PointerEnter", "PressDown", "PressUp" })).toBe("Hot")
			t.expect(run({ "PointerEnter", "PressDown", "PointerLeave" })).toBe("Idle")
			t.expect(run({ "PointerEnter", "PressDown", "TouchEnded" })).toBe("Idle")
			t.expect(run({ "SelectionGained" })).toBe("Hot")
			t.expect(run({ "SelectionGained", "PointerEnter", "PointerLeave" })).toBe("Hot")
			t.expect(run({ "SelectionGained", "SelectionLost" })).toBe("Idle")
			t.expect(run({ "PointerEnter", "Disable" })).toBe("Disabled")
			t.expect(run({ "Disable", "PressDown" })).toBe("Disabled")
			t.expect(run({ "Disable", "PointerEnter", "Enable" })).toBe("Hot")
			t.expect(run({ "PointerEnter", "SelectionGained", "PressDown", "Reset" })).toBe("Idle")
			t.expect(run({ "Disable", "Reset" })).toBe("Disabled")
		end)

		t.it("never mutates the given state and rejects unknown events", function()
			local state = ButtonState.new()
			local nextState = ButtonState.apply(state, "PointerEnter")
			t.expect(state.Hovered).toBe(false)
			t.expect(nextState.Hovered).toBe(true)
			t.expect(function()
				ButtonState.apply(state, "Explode" :: any)
			end).toThrow("unknown event")
		end)

		t.it("shows the hover layer only while hot and the pressed layer only while pressed", function()
			local hover, pressed = ButtonState.layers("Hot")
			t.expect(hover and not pressed).toBe(true)
			hover, pressed = ButtonState.layers("Pressed")
			t.expect(not hover and pressed).toBe(true)
			hover, pressed = ButtonState.layers("Disabled")
			t.expect(hover or pressed).toBe(false)
		end)
	end)

	t.describe("DripMath", function()
		local rest: DripMath.Pose = {
			Position = UDim2.new(0.658, 4, 0.824, 10),
			Size = UDim2.new(0.273, 0, 0.286, 20),
			AnchorPoint = Vector2.new(0.5, 0.5),
		}
		local PARENT = Vector2.new(200, 120)

		local function rect(pose: DripMath.Pose): (number, number, number, number)
			local w = pose.Size.X.Scale * PARENT.X + pose.Size.X.Offset
			local h = pose.Size.Y.Scale * PARENT.Y + pose.Size.Y.Offset
			local x = pose.Position.X.Scale * PARENT.X + pose.Position.X.Offset - pose.AnchorPoint.X * w
			local y = pose.Position.Y.Scale * PARENT.Y + pose.Position.Y.Offset - pose.AnchorPoint.Y * h
			return x, y, w, h
		end

		t.it("recognises drip names and orders them", function()
			for _, name in { "Drip", "Drip1", "Drip2", "Drip3", "Drip12" } do
				t.expect(DripMath.isDripName(name)).toBe(true)
			end
			for _, name in { "Drips", "drip1", "Drip1a", "TitleDrip" } do
				t.expect(DripMath.isDripName(name)).toBe(false)
			end
			t.expect(DripMath.order("Drip")).toBe(0)
			t.expect(DripMath.order("Drip2")).toBe(2)
			t.expect(DripMath.order("Other")).toBe(math.huge)
		end)

		t.it("re-expresses the rest pose top-anchored without moving it", function()
			local top = DripMath.topAnchored(rest)
			t.expect(top.AnchorPoint.Y).toBe(0)
			t.expect(top.AnchorPoint.X).toBe(0.5)
			local x1, y1, w1, h1 = rect(rest)
			local x2, y2, w2, h2 = rect(top)
			t.expect(x2).toBeCloseTo(x1, 1e-6)
			t.expect(y2).toBeCloseTo(y1, 1e-6)
			t.expect(w2).toBeCloseTo(w1, 1e-6)
			t.expect(h2).toBeCloseTo(h1, 1e-6)
		end)

		t.it("stretches downward from a fixed top: past the authored shape on overshoot / drop, shorter when pulled", function()
			local _, restTop, restWidth, restHeight = rect(rest)
			for _, kind in { "Overshoot", "Drop", "Pull", "Intro" } do
				for index = 1, 4 do
					local stretch = DripMath.stretchFor(kind :: any, index)
					local _, top, width, height = rect(DripMath.stretched(rest, stretch))
					t.expect(top).toBeCloseTo(restTop, 1e-6)
					t.expect(width).toBeCloseTo(restWidth, 1e-6)
					t.expect(height).toBeCloseTo(restHeight * stretch, 0.51) -- offsets are whole pixels
					if kind == "Overshoot" or kind == "Drop" then
						t.expect(stretch).toBeGreaterThan(1)
					else
						t.expect(stretch).toBeLessThan(1)
					end
				end
			end
			t.expect(DripMath.stretchFor("Drop", 1)).toBeGreaterThan(DripMath.stretchFor("Overshoot", 1))
			t.expect(DripMath.stretchFor("Overshoot", 5)).toBe(DripMath.stretchFor("Overshoot", 1)) -- cycles
			local bottomRest = DripMath.bottomScale(DripMath.stretched(rest, 1))
			t.expect(DripMath.bottomScale(DripMath.stretched(rest, 1.5))).toBeGreaterThan(bottomRest)
			t.expect(DripMath.bottomScale(DripMath.stretched(rest, 0.5))).toBeLessThan(bottomRest)
		end)

		t.it("hides a drip completely at stretch 0 (zero height, top kept: no sliver at any resolution)", function()
			local _, restTop = rect(rest)
			local hidden = DripMath.stretched(rest, DripMath.Hidden)
			t.expect(hidden.Size.Y.Scale).toBe(0)
			t.expect(hidden.Size.Y.Offset).toBe(0)
			local _, top, width, height = rect(hidden)
			t.expect(top).toBeCloseTo(restTop, 1e-6)
			t.expect(width).toBeGreaterThan(0)
			t.expect(height).toBe(0)
			t.expect(DripMath.isHidden(0)).toBe(true)
			t.expect(DripMath.isHidden(0.0001)).toBe(true)
			t.expect(DripMath.isHidden(0.2)).toBe(false)
			t.expect(DripMath.Shown).toBe(1)
		end)
	end)

	t.describe("Button (detached, reduced motion)", function()
		t.it("hides the designer layers at bind and shows them per state", function()
			local button, parts = fakeButton()
			local handle = UiFx.Button(button)
			t.expect(parts.Hover.Visible).toBe(false)
			t.expect(parts.Pressed.Visible).toBe(false)
			handle:Feed("PointerEnter")
			t.expect(handle:GetVisual()).toBe("Hot")
			t.expect(parts.Hover.Visible).toBe(true)
			handle:Feed("PressDown")
			t.expect(parts.Hover.Visible).toBe(false)
			t.expect(parts.Pressed.Visible).toBe(true)
			handle:Feed("PressUp")
			t.expect(parts.Pressed.Visible).toBe(false)
			t.expect(parts.Hover.Visible).toBe(true)
			handle:Feed("PointerLeave")
			t.expect(parts.Hover.Visible).toBe(false)
			t.expect(played).toEqual({ "UiHover" }) -- one hover sound, entering from Idle only
			handle:Destroy()
			button:Destroy()
		end)

		t.it("binds the Lobby-style StateHovered / StatePressed layers too", function()
			local button, parts = fakeButton({ "StateHovered", "StatePressed" })
			local handle = UiFx.Button(button)
			handle:Feed("SelectionGained")
			t.expect(parts.StateHovered.Visible).toBe(true)
			t.expect(parts.StatePressed.Visible).toBe(false)
			handle:Destroy()
			button:Destroy()
		end)

		t.it("is idempotent and merges options", function()
			local button = fakeButton()
			local first = UiFx.Button(button)
			local options: UiFx.ButtonOptions = { Sound = "UiConfirm" }
			local second = UiFx.Button(button, options)
			t.expect(second).toBe(first)
			t.expect(UiFx.Get(button)).toBe(first)
			t.expect(UiFx.Activate(button)).toBe(true)
			t.expect(table.find(played, "UiConfirm")).never.toBeNil()
			first:Destroy()
			t.expect(UiFx.Get(button)).toBeNil()
			button:Destroy()
		end)

		t.it("activates with click and drip sounds, refuses while disabled, and dims / restores the art", function()
			local button, parts = fakeButton()
			local handle = UiFx.Button(button)
			local activations = 0
			handle.Activated:Connect(function()
				activations += 1
			end)
			t.expect(UiFx.Activate(button)).toBe(true)
			t.expect(activations).toBe(1)
			t.expect(played).toEqual({ "UiClick", "UiDrip" })
			table.clear(played)
			handle:SetDisabled(true)
			t.expect(handle:IsDisabled()).toBe(true)
			t.expect(handle:GetVisual()).toBe("Disabled")
			local art = parts.Frame :: ImageLabel
			local title = parts.Title :: TextLabel
			t.expect(art.ImageColor3).toBe(Color3.new(1, 1, 1):Lerp(Color3.new(0, 0, 0), 0.5))
			t.expect(title.TextColor3).toBe(Color3.new(1, 1, 1):Lerp(Color3.new(0, 0, 0), 0.5))
			t.expect(UiFx.Activate(button)).toBe(false)
			t.expect(activations).toBe(1)
			t.expect(played).toEqual({ "UiError" })
			handle:SetDisabled(false)
			t.expect(art.ImageColor3).toBe(Color3.new(1, 1, 1))
			t.expect(title.TextColor3).toBe(Color3.new(1, 1, 1))
			handle:Destroy()
			button:Destroy()
		end)

		t.it("honours silent / custom sounds and the OnActivated callback", function()
			local button = fakeButton()
			local called = false
			UiFx.Button(button, {
				Sound = false,
				DripSound = false,
				OnActivated = function()
					called = true
				end,
			})
			UiFx.Activate(button)
			task.wait()
			t.expect(played).toEqual({})
			t.expect(called).toBe(true)
			local handle = UiFx.Get(button) :: UiFx.ButtonHandle
			handle:Destroy()
			button:Destroy()
		end)

		t.it("hides a button's drips at rest and fades the authored shape in / out (reduced motion)", function()
			local button, parts = fakeButton()
			local drip = parts.Drip1 :: ImageLabel
			local restPosition, restSize, restAnchor = drip.Position, drip.Size, drip.AnchorPoint
			local handle = UiFx.Button(button)
			local drips = UiFx.Drips(button) :: UiFx.DripSet
			t.expect(drips).never.toBeNil()
			t.expect(drips.RestHidden).toBe(true) -- every button's drips rest hidden (the kit default)
			t.expect(drips:IsHidden()).toBe(true)
			t.expect(drip.Visible).toBe(false)
			t.expect(drip.Size.Y.Scale).toBe(0)
			t.expect(drip.Size.Y.Offset).toBe(0)
			t.expect(drip.AnchorPoint.Y).toBe(0) -- top-anchored at its authored top edge
			handle:Feed("PointerEnter")
			t.expect(drips:IsExtended()).toBe(true)
			t.expect(drip.Visible).toBe(true)
			t.expect(drip.Size.Y.Scale).toBeCloseTo(restSize.Y.Scale, 1e-6) -- the authored shape
			handle:Feed("PointerLeave")
			t.expect(drips:IsExtended()).toBe(false)
			task.wait(0.35) -- the fade out
			t.expect(drip.Visible).toBe(false)
			t.expect(drip.ImageTransparency).toBe(0) -- restored while invisible
			t.expect(drips:IsHidden()).toBe(true)
			drips:Snap(1.5)
			t.expect(drip.Visible).toBe(true)
			t.expect(drip.Size.Y.Scale).toBeCloseTo(restSize.Y.Scale * 1.5, 1e-6)
			drips:Snap()
			t.expect(drips:IsHidden()).toBe(true)
			handle:Feed("SelectionGained") -- gamepad selection shows them too
			t.expect(drip.Visible).toBe(true)
			handle:Reset() -- screen hidden: back to the hidden rest at once
			t.expect(drip.Visible).toBe(false)
			handle:Destroy() -- restores the authored pose
			t.expect(drip.Position).toBe(restPosition)
			t.expect(drip.Size).toBe(restSize)
			t.expect(drip.AnchorPoint).toBe(restAnchor)
			t.expect(drip.Visible).toBe(true)
			button:Destroy()
		end)

		t.it("keeps a panel's drips on the authored shape at rest", function()
			local panel = Instance.new("Frame")
			local drip = Instance.new("ImageLabel")
			drip.Name = "Drip2"
			drip.Position = UDim2.fromScale(0.2, 0.9)
			drip.Size = UDim2.fromScale(0.2, 0.1)
			drip.Parent = panel
			local drips = UiFx.Drips(panel) :: UiFx.DripSet
			t.expect(drips.RestHidden).toBe(false)
			t.expect(drip.Visible).toBe(true)
			t.expect(drip.Size.Y.Scale).toBeCloseTo(0.1, 1e-6)
			drips:Extend()
			drips:Rest()
			t.expect(drip.Visible).toBe(true)
			t.expect(drip.Size.Y.Scale).toBeCloseTo(0.1, 1e-6)
			drips:Destroy()
			panel:Destroy()
		end)

		t.it("animates hover, leave, click, key / pad activation and touch with motion", function()
			UiFx.Configure({ ReducedMotion = false })
			local button = fakeButton()
			local handle = UiFx.Button(button)
			local drips = UiFx.Drips(button) :: UiFx.DripSet
			local function targets(): { number }
				return drips:GetState().Targets
			end
			-- hover: grow out past the authored shape (overshoot), then settle on it
			handle:Feed("PointerEnter")
			local state = drips:GetState()
			t.expect(state.Visible).toEqual({ true, true })
			t.expect(targets()[1]).toBe(DripMath.stretchFor("Overshoot", 1))
			task.wait(TIMING_SETTLED)
			t.expect(targets()).toEqual({ 1, 1 })
			-- leave: retract behind the art, then invisible
			handle:Feed("PointerLeave")
			t.expect(targets()).toEqual({ 0, 0 })
			task.wait(TIMING_SETTLED)
			t.expect(drips:IsHidden()).toBe(true)
			-- click while hovered: pull up, drop past the authored length, settle shown
			handle:Feed("PointerEnter")
			task.wait(TIMING_SETTLED)
			handle:Splash()
			t.expect(targets()[1]).toBe(DripMath.stretchFor("Pull", 1))
			task.wait(TIMING_SETTLED)
			t.expect(targets()).toEqual({ 1, 1 })
			handle:Feed("PointerLeave")
			task.wait(TIMING_SETTLED)
			-- a key / pad activation without hover: straight down fast, then back behind the art
			UiFx.Activate(button)
			t.expect(targets()[1]).toBe(DripMath.stretchFor("Drop", 1))
			task.wait(TIMING_SETTLED)
			t.expect(drips:IsHidden()).toBe(true)
			-- touch: the press drips down fast, the release retracts shortly after
			handle:Feed("PressDown")
			t.expect(targets()[1]).toBe(DripMath.stretchFor("Drop", 1))
			t.expect(drips:IsExtended()).toBe(true)
			handle:Feed("TouchEnded")
			t.expect(targets()).toEqual({ 0, 0 })
			task.wait(TIMING_SETTLED)
			t.expect(drips:IsHidden()).toBe(true)
			handle:Destroy()
			button:Destroy()
		end)

		t.it("does not bind drips when asked not to, and refuses non-buttons", function()
			local button = fakeButton()
			UiFx.Button(button, { Drips = false })
			t.expect(UiFx.Drips(Instance.new("Frame"))).toBeNil()
			t.expect(function()
				UiFx.Button(Instance.new("Frame") :: any)
			end).toThrow("must be a GuiButton")
			local handle = UiFx.Get(button) :: UiFx.ButtonHandle
			handle:Destroy()
			button:Destroy()
		end)

		t.it("binds every button below a root and resets them", function()
			local root = Instance.new("Frame")
			local a = fakeButton()
			local b = fakeButton()
			a.Parent = root
			b.Parent = root
			t.expect(UiFx.BindAll(root)).toBe(2)
			local handle = UiFx.Get(a) :: UiFx.ButtonHandle
			handle:Feed("PointerEnter")
			t.expect(handle:GetVisual()).toBe("Hot")
			UiFx.ResetButtons(root)
			t.expect(handle:GetVisual()).toBe("Idle")
			root:Destroy()
		end)
	end)

	t.describe("gamepad selection", function()
		local function buttons(count: number): { GuiObject }
			local list: { GuiObject } = {}
			for _ = 1, count do
				table.insert(list, Instance.new("TextButton"))
			end
			return list
		end

		t.it("links a vertical list (with and without wrap) and a horizontal one", function()
			local list = buttons(3)
			UiFx.LinkSelection(list, "Vertical")
			t.expect(list[1].NextSelectionDown).toBe(list[2])
			t.expect(list[2].NextSelectionUp).toBe(list[1])
			t.expect(list[3].NextSelectionDown).toBeNil()
			UiFx.LinkSelection(list, "Vertical", true)
			t.expect(list[3].NextSelectionDown).toBe(list[1])
			t.expect(list[1].NextSelectionUp).toBe(list[3])
			local row = buttons(2)
			UiFx.LinkSelection(row, "Horizontal")
			t.expect(row[1].NextSelectionRight).toBe(row[2])
			t.expect(row[2].NextSelectionLeft).toBe(row[1])
			t.expect(function()
				UiFx.LinkSelection(row, "Diagonal" :: any)
			end).toThrow("axis")
		end)

		t.it("links a grid with short rows clamped to their last column", function()
			local top, bottom = buttons(3), buttons(2)
			UiFx.LinkGrid({ top, bottom })
			t.expect(top[3].NextSelectionDown).toBe(bottom[2])
			t.expect(bottom[1].NextSelectionUp).toBe(top[1])
			t.expect(top[1].NextSelectionRight).toBe(top[2])
			t.expect(bottom[2].NextSelectionDown).toBeNil()
		end)

		t.it("gives each screen one unparented selection ring, scaled with the screen", function()
			local gui = Instance.new("ScreenGui")
			local ring = UiFx.SelectionRingFor(gui)
			t.expect(UiFx.SelectionRingFor(gui)).toBe(ring)
			t.expect(ring.Parent).toBeNil()
			UiFx.SetRingScale(gui, 2)
			local stroke = ring:FindFirstChildOfClass("UIStroke") :: UIStroke
			t.expect(stroke.Thickness).toBe(6)
			UiFx.SetRingScale(gui, 0.3)
			t.expect(stroke.Thickness).toBe(2)
			gui:Destroy()
		end)
	end)

	t.describe("colour and text", function()
		t.it("shades white art light-to-dark and reuses / restores an authored gradient", function()
			local lime = Color3.fromRGB(178, 240, 44)
			local sequence = UiFx.ShadeSequence(lime, 0.25)
			t.expect(#sequence.Keypoints).toBe(3)
			t.expect(sequence.Keypoints[2].Value).toBe(lime)
			t.expect(sequence.Keypoints[1].Value).toBe(lime:Lerp(Color3.new(1, 1, 1), 0.25))
			t.expect(sequence.Keypoints[3].Value).toBe(lime:Lerp(Color3.new(0, 0, 0), 0.25))
			local plain = Instance.new("ImageLabel")
			local made = UiFx.Gradient(plain, lime)
			t.expect(made.Name).toBe("UiFxGradient")
			t.expect(made.Rotation).toBe(90)
			UiFx.ClearGradient(plain)
			t.expect(plain:FindFirstChildOfClass("UIGradient")).toBeNil()
			local authored = Instance.new("Frame")
			local own = Instance.new("UIGradient")
			own.Rotation = 45
			own.Parent = authored
			local before = own.Color
			t.expect(UiFx.Gradient(authored, ColorSequence.new(lime), { Rotation = 0 })).toBe(own)
			t.expect(own.Rotation).toBe(0)
			UiFx.ClearGradient(authored)
			t.expect(own.Rotation).toBe(45)
			t.expect(own.Color).toBe(before)
			plain:Destroy()
			authored:Destroy()
		end)

		t.it("adds a sweeping shine copy of an image only without reduced motion", function()
			local image = Instance.new("ImageLabel")
			image.Image = "rbxassetid://1"
			local none = UiFx.Shine(image) -- reduced motion (beforeEach)
			t.expect(image:FindFirstChild("UiFxShine")).toBeNil()
			none:Destroy()
			UiFx.Configure({ ReducedMotion = false })
			local shine = UiFx.Shine(image, { Period = 2 })
			local overlay = image:FindFirstChild("UiFxShine") :: ImageLabel
			t.expect(overlay).never.toBeNil()
			t.expect(overlay.Image).toBe("rbxassetid://1")
			t.expect(overlay:FindFirstChildOfClass("UIGradient")).never.toBeNil()
			shine:Destroy()
			t.expect(image:FindFirstChild("UiFxShine")).toBeNil()
			UiFx.Shine(Instance.new("Frame")):Destroy() -- frames: no shine, no error
			image:Destroy()
		end)

		t.it("sets a label and its designer copy", function()
			local parent = Instance.new("Frame")
			local title = Instance.new("TextLabel")
			title.Name = "Title"
			title.Parent = parent
			local copy = Instance.new("TextLabel")
			copy.Name = "TitleShadow"
			copy.Parent = parent
			UiFx.SetText(title, "Shop")
			t.expect(copy.Text).toBe("Shop")
			local text = Instance.new("TextLabel")
			text.Name = "Text"
			text.Parent = parent
			local shadow = Instance.new("TextLabel")
			shadow.Name = "Shadow"
			shadow.Parent = parent
			UiFx.SetText(text, "Owned")
			t.expect(shadow.Text).toBe("Owned")
			parent:Destroy()
		end)
	end)

	t.describe("the Reduce Motion switch (2026-10-12, live fix: ignored game-wide)", function()
		t.it("ignores Roblox's Reduce Motion unless the switch is on; a Configure override always wins", function()
			-- switch off, no override: full motion even when Roblox says Reduce Motion (the user's live Player)
			t.expect(UiFx.resolveReduced(nil, false, true)).toBe(false)
			t.expect(UiFx.resolveReduced(nil, false, false)).toBe(false)
			t.expect(UiFx.resolveReduced(nil, false, nil)).toBe(false)
			-- the rollback (switch on): Roblox's setting decides
			t.expect(UiFx.resolveReduced(nil, true, true)).toBe(true)
			t.expect(UiFx.resolveReduced(nil, true, false)).toBe(false)
			t.expect(UiFx.resolveReduced(nil, true, nil)).toBe(false)
			-- Configure's override wins either way
			t.expect(UiFx.resolveReduced(true, false, false)).toBe(true)
			t.expect(UiFx.resolveReduced(false, true, true)).toBe(false)
		end)

		t.it("reads the switch from the module's HonorReducedMotion attribute (set, a boolean)", function()
			local attr = StarterPlayer.StarterPlayerScripts.Client.UI.UiFx:GetAttribute("HonorReducedMotion")
			t.expect(typeof(attr)).toBe("boolean")
			t.expect(UiFx.HonorsReducedMotion()).toBe(attr == true)
			UiFx.ResetConfiguration()
			if attr ~= true then
				t.expect(UiFx.IsReducedMotion()).toBe(false) -- switch off, no override: the full motion
			end
			UiFx.Configure({ ReducedMotion = true })
			t.expect(UiFx.IsReducedMotion()).toBe(true)
			UiFx.Configure({ ReducedMotion = false })
			t.expect(UiFx.IsReducedMotion()).toBe(false)
		end)
	end)

	t.it("every cue the kit plays exists on the UI bus", function()
		for _, cue in UiFx.Sounds :: { [string]: string } do
			local spec = (AudioConfig.Cues :: any)[cue]
			t.expect(spec).never.toBeNil()
			if spec ~= nil then
				t.expect(spec.Bus).toBe("UI")
			end
		end
	end)
end
