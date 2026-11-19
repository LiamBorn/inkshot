--!strict
-- (2026-11-02, FinalSettings build, rows session; reference/final_settings/build/rows/CHANGES.md) Menus/Model/FinalRows on
-- its code-built stand-in prototypes (CONTRACT §3 names), Edit mode, a fixed clock (ctx.Manual + ctx.Clock), a logging
-- ink and a fake KeyBindsController on the real KeyBinds rules: every kind builds anchored at 0.5, 0.5; sliders show the
-- game's units, count, step +-5 with repeat and glide back on reset; toggles flip with the knob, squash and the ON burst;
-- pickers grow the pick and re-flow; steppers clamp and dim; keys listen, bind, deny reserved keys and shake the cap whose
-- key was taken; pads show fixed glyphs; the header rule; the drawn crosshair; hover; no transparency writes after build.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local FinalRows = require(Menus.Model.FinalRows)
local SettingsBinding = require(Menus.Model.SettingsBinding)
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)

local GREEN = Color3.fromHex("49f365")
local RED = Color3.fromHex("ff3d5e")

local MUSIC = { Kind = "Setting", Key = "MusicVolume", Label = "MUSIC", Desc = "Background music volume", Display = "Percent" }
local FOV = { Kind = "Setting", Key = "FieldOfView", Label = "FIELD OF VIEW", Desc = "See more of the arena around you", Display = "Number" }
local SENS = {
	Kind = "Setting",
	Key = "MouseSensitivity",
	DeviceKeys = { KeyboardMouse = "MouseSensitivity", Gamepad = "GamepadSensitivity", Touch = "TouchSensitivity" },
	Label = "SENSITIVITY",
	Desc = "How fast the camera turns",
	Display = "Decimal",
}
local REDROW = { Kind = "Setting", Key = "CrosshairR", Label = "RED", Desc = "Crosshair color: red", Display = "Number", Tint = "#ff5c6c" }
local OPACITY = { Kind = "Setting", Key = "CrosshairOutlineT", Label = "OUTLINE OPACITY", Desc = "How dark the edge is", Display = "Percent", Invert = true }
local SHAKE = { Kind = "Setting", Key = "CameraShake", Label = "CAMERA SHAKE", Desc = "Shake the camera", OnValue = 1, OffValue = 0 }
local FPS = { Kind = "Setting", Key = "ShowFps", Label = "SHOW FPS", Desc = "Display your frame rate" }
local QUALITY = { Kind = "Setting", Key = "GraphicsQuality", Label = "GRAPHICS QUALITY", Desc = "Lower it for smoother runs", OptionLabels = { "AUTO", "LOW", "MEDIUM", "HIGH" } }
local AIMMODE = { Kind = "Setting", Key = "ToggleAim", Label = "AIM MODE", Desc = "Hold or tap", OptionLabels = { "HOLD", "TOGGLE" } }
local JUMP = { Kind = "Bind", Action = "Jump", Label = "JUMP", Desc = "Jump" }
local SLIDE = { Kind = "Bind", Action = "Slide", Label = "CROUCH / SLIDE", Desc = "Drop into a fast slide" }
local LOBBY = { Kind = "Bind", Action = "Lobby", Label = "LOBBY", Desc = "Leave the round" }
local BINDS = { Kind = "Header", Label = "KEY BINDS", Hint = "Click a key, then press a new one", PadHint = "Fixed on a controller" }
local PREVIEW = { Kind = "Preview", Label = "CROSSHAIR PREVIEW", Desc = "Every change shows here right away" }

type World = {
	Values: { [string]: any },
	Binding: any,
	Clock: number,
	Ink: { any },
	Sounds: { string },
	Gui: ScreenGui,
	Ctx: any,
	Views: { any },
	Controller: any,
}

-- a KeyBindsController on the real KeyBinds rules (D8 clash rule, reserved keys); Press(key) answers the capture
local function fakeController(): any
	local overrides = {}
	local c: any = { Changed = Signal.new(), Pending = nil, Captures = 0 }
	function c.IsEnabled(_self: any): boolean
		return true
	end
	function c.IsCapturing(_self: any): boolean
		return c.Pending ~= nil
	end
	function c.Get(_self: any, id: string): { string }
		return KeyBinds.Resolve(overrides)[id]
	end
	local function apply(o: any, r: any): any
		if r.Error == nil then
			overrides = o
			for _, id in r.Changed do
				c.Changed:Fire(id)
			end
		end
		return r
	end
	function c.Set(_self: any, id: string, slot: number, key: string): any
		return apply(KeyBinds.Set(overrides, id, slot, key))
	end
	function c.Reset(_self: any, id: string): any
		return apply(KeyBinds.Reset(overrides, id))
	end
	function c.Capture(_self: any, onKey: (string?) -> ()): () -> ()
		c.Captures += 1
		c.Pending = onKey
		return function()
			if c.Pending == onKey then
				c.Pending = nil
			end
		end
	end
	function c.Press(key: string?)
		local f = c.Pending
		c.Pending = nil
		if f ~= nil then
			f(key)
		end
	end
	return c
end

local function world(opts: { [string]: any }?): World
	local o = opts or {}
	local values: { [string]: any } = SettingsSchema.defaults() :: any
	local source: any = { Changed = Signal.new() }
	function source.GetValue(_self: any, key: string): any
		return values[key]
	end
	function source.Set(_self: any, key: string, value: any)
		local ok, clean = SettingsSchema.sanitizeValue(key, value)
		if ok and values[key] ~= clean then
			values[key] = clean
			source.Changed:Fire(key, clean)
		end
	end
	local w: any = { Values = values, Clock = 100, Ink = {}, Sounds = {}, Views = {} }
	w.Binding = SettingsBinding.new(source)
	w.Gui = Instance.new("ScreenGui") -- unparented: rows count as on screen (Enabled), nothing renders
	local inkObject = setmetatable({}, {
		__index = function(_, verb: string)
			return function(_self: any, target: any, color: any, a: any, b: any)
				table.insert(w.Ink, { Verb = verb, Target = target, Color = color, A = a, B = b, At = w.Clock })
			end
		end,
	})
	w.Controller = if o.Controller then fakeController() else false
	w.Ctx = {
		Device = o.Device or "KeyboardMouse",
		Manual = true,
		Clock = function(): number
			return w.Clock
		end,
		Ink = if o.NoInk then nil else inkObject,
		Sounds = function(cue: string)
			table.insert(w.Sounds, cue)
		end,
		KeyBindsController = w.Controller,
		CrosshairPreview = false,
		Audio = false,
		IsHeld = o.IsHeld,
	}
	return w
end

local function build(w: World, kind: string, item: any): any
	local view = FinalRows.build(kind, nil, item, w.Binding, w.Ctx)
	view.Gui.Parent = w.Gui
	table.insert(w.Views, view)
	return view
end

local function run(w: World, view: any, seconds: number)
	local steps = math.max(1, math.ceil(seconds / 0.016 - 1e-6))
	for _ = 1, steps do
		w.Clock += 0.016
		view:Step(w.Clock)
	end
end

local function destroy(w: World)
	for _, view in w.Views do
		view:Destroy()
	end
	w.Binding:Destroy()
	w.Gui:Destroy()
end

-- a part's box in the row's design px (the module's own maths, walked up to the row)
local function boxOf(view: any, object: GuiObject): { X: number, Y: number, W: number, H: number }
	if object == view.Gui then
		return { X = 0, Y = 0, W = view._dw, H = view._dh }
	end
	local pb = boxOf(view, object.Parent :: GuiObject)
	local s, p, a = object.Size, object.Position, object.AnchorPoint
	local w = s.X.Scale * pb.W + s.X.Offset
	local h = s.Y.Scale * pb.H + s.Y.Offset
	return { X = pb.X + p.X.Scale * pb.W + p.X.Offset - a.X * w, Y = pb.Y + p.Y.Scale * pb.H + p.Y.Offset - a.Y * h, W = w, H = h }
end

local function inkOf(w: World, verb: string): { any }
	local found = {}
	for _, entry in w.Ink do
		if entry.Verb == verb then
			table.insert(found, entry)
		end
	end
	return found
end

local function hideOf(object: Instance): number
	local gradient = object:FindFirstChildOfClass("UIGradient")
	if gradient == nil then
		return 0
	end
	return gradient.Transparency.Keypoints[1].Value
end

-- the imported template's row prototypes (Drafts.SettingsScreen_Final, or the live SettingsScreen once swapped)
local function templatePrototypes(): Instance?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local gui: Instance? = nil
	local live = ui:FindFirstChild("SettingsScreen")
	if live ~= nil and live:GetAttribute("Design") == "Final" then
		gui = live
	else
		local drafts = ui:FindFirstChild("Drafts")
		gui = if drafts ~= nil then drafts:FindFirstChild("SettingsScreen_Final") else nil
	end
	return if gui ~= nil then gui:FindFirstChild("Prototypes", true) else nil
end

-- a stand-in shaped like the import: Option / OptionSelected / Keycap are ImageButtons holding Art (+ Glow) + Label,
-- the toggle's glow sits beside the pill and its OFF label is hidden off the row
local function importShaped(kind: string): GuiObject
	local proto = FinalRows.prototype(kind)
	local function asButton(name: string)
		local old = proto:FindFirstChild(name) :: GuiObject
		local button = Instance.new("ImageButton")
		button.Name = name
		button.Image = ""
		button.BackgroundTransparency = 1
		button.AutoButtonColor = false
		button.AnchorPoint = old.AnchorPoint
		button.Position = old.Position
		button.Size = old.Size
		button.ZIndex = old.ZIndex
		local art = Instance.new("ImageLabel")
		art.Name = "Art"
		art.BackgroundTransparency = 1
		art.ImageColor3 = (old :: Frame).BackgroundColor3
		art.AnchorPoint = Vector2.new(0.5, 0.5)
		art.Position = UDim2.fromScale(0.5, 0.5)
		art.Size = UDim2.fromScale(1.02, 1.06)
		art.Parent = button
		for _, child in old:GetChildren() do
			if child:IsA("GuiObject") then
				child.Parent = button
			end
		end
		old:Destroy()
		button.Parent = proto
	end
	if kind == "Picker" then
		asButton("Option")
		asButton("OptionSelected")
		-- the template's two sample options sit ~244 px left of the controls' edge
		for _, name in { "Option", "OptionSelected" } do
			local button = proto:FindFirstChild(name) :: GuiObject
			button.Position = button.Position - UDim2.fromScale(244 / 1341.89, 0)
		end
	elseif kind == "Key" then
		local cap = proto:FindFirstChild("Keycap") :: GuiObject
		local button = Instance.new("ImageButton")
		button.Name = "Keycap"
		button.Image = ""
		button.BackgroundTransparency = 1
		button.AnchorPoint = cap.AnchorPoint
		button.Position = cap.Position
		button.Size = cap.Size
		for _, child in cap:GetChildren() do
			child.Parent = button
		end
		cap:Destroy()
		button.Parent = proto
	elseif kind == "Toggle" then
		local pill = proto:FindFirstChild("Pill") :: GuiObject
		local glow = pill:FindFirstChild("Glow") :: GuiObject
		glow.Parent = proto
		glow.Size = UDim2.fromScale(pill.Size.X.Scale * 1.25, pill.Size.Y.Scale * 1.6)
		glow.Position = pill.Position
		local off = proto:FindFirstChild("OffLabel") :: GuiObject
		off.Visible = false -- the template ships the OFF label hidden (in its place)
	end
	return proto
end

return function(t: TestKit.Context)
	t.describe("kinds", function()
		t.it("maps FinalLayout items to row kinds (pickers become steppers on touch)", function()
			t.expect(FinalRows.kindOf(MUSIC, "KeyboardMouse")).toBe("Slider")
			t.expect(FinalRows.kindOf(SHAKE, "KeyboardMouse")).toBe("Toggle")
			t.expect(FinalRows.kindOf(FPS, "KeyboardMouse")).toBe("Toggle")
			t.expect(FinalRows.kindOf(QUALITY, "KeyboardMouse")).toBe("Picker")
			t.expect(FinalRows.kindOf(QUALITY, "Touch")).toBe("Stepper")
			t.expect(FinalRows.kindOf(AIMMODE, "KeyboardMouse")).toBe("Picker")
			t.expect(FinalRows.kindOf(JUMP, "KeyboardMouse")).toBe("Key")
			t.expect(FinalRows.kindOf(BINDS, "KeyboardMouse")).toBe("Header")
			t.expect(FinalRows.kindOf(PREVIEW, "KeyboardMouse")).toBe("Preview")
		end)
		t.it("builds every kind from its stand-in, every part anchored at 0.5, 0.5, with the design heights", function()
			local w = world({ Controller = true })
			local kinds = {
				{ "Slider", MUSIC, 76.8 },
				{ "Toggle", SHAKE, 76.8 },
				{ "Picker", QUALITY, 76.8 },
				{ "Stepper", QUALITY, 76.8 },
				{ "Key", JUMP, 76.8 },
				{ "Header", BINDS, 44 },
				{ "Preview", PREVIEW, 150 },
			}
			local bad = {}
			for _, entry in kinds do
				local view = build(w, entry[1], entry[2])
				t.expect(view.Height).toBeCloseTo(entry[3], 1e-6)
				t.expect(view.Kind).toBe(entry[1])
				for _, d in view.Gui:GetDescendants() do
					if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
						table.insert(bad, d:GetFullName())
					end
				end
				if entry[1] == "Header" or entry[1] == "Preview" then
					t.expect(#view.Focusables).toBe(0)
				else
					t.expect(view.Focusables[1]).toBe(view.Hit)
				end
			end
			t.expect(bad).toEqual({})
			destroy(w)
		end)
		t.it("shows the game's units (D3): volumes 0-100, sensitivity 1.00, FOV degrees, opacity from transparency", function()
			t.expect(FinalRows.format(MUSIC, nil, 0.6)).toBe("60")
			t.expect(FinalRows.format(SENS, nil, 1)).toBe("1.00")
			t.expect(FinalRows.format(SENS, nil, 1.234)).toBe("1.25")
			t.expect(FinalRows.format(FOV, nil, 82)).toBe("82")
			t.expect(FinalRows.format(OPACITY, { Min = 0, Max = 1 }, 0.2)).toBe("80")
			t.expect(FinalRows.keyText("LeftShift")).toBe("LSHIFT")
			t.expect(FinalRows.keyText("Space")).toBe("SPACE")
			t.expect(FinalRows.keyText("MouseButton1")).toBe("LMB")
		end)
	end)

	t.describe("slider", function()
		t.it("puts the knob at the value on the track and the value in game units", function()
			local w = world()
			local view = build(w, "Slider", MUSIC)
			local k = view._k
			local track, knob = boxOf(view, k.Track), boxOf(view, k.Knob)
			t.expect(knob.X + knob.W / 2).toBeCloseTo(track.X + 0.6 * track.W, 0.05)
			t.expect(boxOf(view, k.Fill).W).toBeCloseTo(0.6 * track.W, 0.05)
			t.expect((k.Value :: TextLabel).Text).toBe("60")
			destroy(w)
		end)
		t.it("steps +-5 per press on 0-100 rows and 1 on FOV, clamped at the ends, and the value counts (E7)", function()
			local w = world()
			local music = build(w, "Slider", MUSIC)
			t.expect(music:Adjust(1)).toBe(true)
			t.expect(w.Values.MusicVolume).toBeCloseTo(0.65, 1e-6)
			run(w, music, 0.05)
			local mid = music:Inspect().Fraction
			t.expect(mid > 0.6 and mid < 0.65).toBe(true)
			run(w, music, 0.3)
			t.expect(music:Inspect().Shown).toBe("65")
			local fov = build(w, "Slider", FOV)
			fov:Adjust(-1)
			t.expect(w.Values.FieldOfView).toBe(81)
			w.Binding:SetValue("FieldOfView", 100)
			fov:Adjust(1)
			t.expect(w.Values.FieldOfView).toBe(100)
			destroy(w)
		end)
		t.it("repeats while ◀ ▶ is held: after 0.4 s, every 0.08 s", function()
			local held = { true }
			local w = world({
				IsHeld = function(_dir: number): boolean
					return held[1]
				end,
			})
			local view = build(w, "Slider", MUSIC)
			view:Adjust(1)
			run(w, view, 0.38)
			t.expect(w.Values.MusicVolume).toBeCloseTo(0.65, 1e-6)
			run(w, view, 0.2) -- 0.4, 0.48, 0.56
			t.expect(w.Values.MusicVolume).toBeCloseTo(0.8, 1e-6)
			held[1] = false
			run(w, view, 0.3)
			t.expect(w.Values.MusicVolume).toBeCloseTo(0.8, 1e-6)
			destroy(w)
		end)
		t.it("drags: the fill follows the pointer, the knob grows, release plops ink and settles on the snapped value", function()
			local w = world()
			local view = build(w, "Slider", MUSIC)
			local k = view._k
			-- a track 445 px wide at x 100 (the row is not on screen, so the drag maths gets a fake track)
			k.Track = { AbsoluteSize = Vector2.new(445, 10), AbsolutePosition = Vector2.new(100, 0) } :: any
			view:_startDrag({ UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(100 + 445 * 0.333, 0, 0) } :: any)
			t.expect(view:Inspect().Dragging).toBe(true)
			t.expect(view:Inspect().Fraction).toBeCloseTo(0.333, 1e-3)
			t.expect(w.Values.MusicVolume).toBeCloseTo(0.35, 1e-6)
			run(w, view, 0.2)
			t.expect(k.KnobScale.Scale.Scale).toBeCloseTo(1.34, 1e-3)
			k.Release()
			t.expect(#inkOf(w, "Dot")).toBe(1)
			run(w, view, 0.3)
			t.expect(view:Inspect().Fraction).toBeCloseTo(0.35, 1e-3)
			t.expect(k.KnobScale.Scale.Scale).toBeCloseTo(1, 1e-3)
			destroy(w)
		end)
		t.it("tints the R / G / B fills and runs Outline Opacity backwards", function()
			local w = world()
			local red = build(w, "Slider", REDROW)
			local gradient = red._k.Fill:FindFirstChildOfClass("UIGradient") :: UIGradient
			t.expect(gradient.Color.Keypoints[1].Value).toEqual(Color3.fromHex("ff5c6c"))
			local opacity = build(w, "Slider", OPACITY)
			t.expect((opacity._k.Value :: TextLabel).Text).toBe("80")
			opacity:Adjust(1) -- more opacity = less transparency
			t.expect(w.Values.CrosshairOutlineT).toBeCloseTo(0.15, 1e-6)
			destroy(w)
		end)
		t.it("RESET (M12) glides back to the default after its delay, over 0.38 s", function()
			local w = world()
			local view = build(w, "Slider", MUSIC)
			w.Binding:SetValue("MusicVolume", 0)
			run(w, view, 0.5)
			view:ResetToDefault(0.1)
			run(w, view, 0.05)
			t.expect(w.Values.MusicVolume).toBe(0)
			run(w, view, 0.08)
			t.expect(w.Values.MusicVolume).toBeCloseTo(0.6, 1e-6)
			run(w, view, 0.15)
			local f = view:Inspect().Fraction
			t.expect(f > 0.2 and f < 0.6).toBe(true)
			run(w, view, 0.4)
			t.expect(view:Inspect().Fraction).toBeCloseTo(0.6, 1e-3)
			destroy(w)
		end)
	end)

	t.describe("toggle", function()
		t.it("flips with the knob, the squash and the ON / OFF cross-fade; ON bursts at the knob after 0.13 s (I5)", function()
			local w = world()
			local view = build(w, "Toggle", FPS)
			local k = view._k
			t.expect(view:Inspect().On).toBe(false)
			t.expect(hideOf(k.On)).toBe(1)
			t.expect(hideOf(k.Off)).toBe(0)
			local restW = boxOf(view, k.Knob).W
			t.expect(view:Activate(nil)).toBe(true)
			t.expect(w.Values.ShowFps).toBe(true)
			run(w, view, 0.12)
			t.expect(boxOf(view, k.Knob).W > restW * 1.1).toBe(true)
			t.expect(#inkOf(w, "Press")).toBe(0)
			run(w, view, 0.03)
			t.expect(#inkOf(w, "Press")).toBe(1)
			t.expect(inkOf(w, "Press")[1].Color).toEqual(GREEN)
			run(w, view, 0.5)
			local pill, knob = boxOf(view, k.Pill), boxOf(view, k.Knob)
			t.expect(knob.X + knob.W > pill.X + pill.W - 3).toBe(true)
			t.expect(hideOf(k.On)).toBe(0)
			t.expect(hideOf(k.Off)).toBe(1)
			t.expect(table.find(w.Sounds, "Toggle")).never.toBeNil()
			view:Activate(nil) -- the same press arriving twice is one press
			view:Activate(nil)
			t.expect(w.Values.ShowFps).toBe(false)
			run(w, view, 0.5)
			t.expect(#inkOf(w, "Press")).toBe(1) -- no burst on OFF
			destroy(w)
		end)
		t.it("Camera Shake ON = 1 / OFF = 0 (D5); ◀ is OFF, ▶ is ON", function()
			local w = world()
			local view = build(w, "Toggle", SHAKE)
			t.expect(view:Inspect().On).toBe(true)
			view:Adjust(-1)
			t.expect(w.Values.CameraShake).toBe(0)
			run(w, view, 0.1)
			view:Adjust(1)
			t.expect(w.Values.CameraShake).toBe(1)
			destroy(w)
		end)
		t.it("follows a change made elsewhere", function()
			local w = world()
			local view = build(w, "Toggle", FPS)
			w.Binding:SetValue("ShowFps", true)
			run(w, view, 0.5)
			t.expect(view:Inspect().On).toBe(true)
			t.expect(hideOf(view._k.On)).toBe(0)
			destroy(w)
		end)
	end)

	t.describe("picker", function()
		t.it("grows the pick to 141 x 56 and re-flows the rest from the right edge, 9.7 px apart (M7)", function()
			local w = world()
			local view = build(w, "Picker", QUALITY)
			local k = view._k
			t.expect(#k.Opts).toBe(4)
			t.expect(k.Index).toBe(1) -- AUTO
			t.expect(view:Activate(k.Opts[4].Holder)).toBe(true)
			t.expect(w.Values.GraphicsQuality).toBe("High")
			run(w, view, 0.5)
			local high, medium = boxOf(view, k.Opts[4].Holder), boxOf(view, k.Opts[3].Holder)
			t.expect(high.X + high.W).toBeCloseTo(1311.2, 0.01)
			t.expect(high.H).toBeCloseTo(56, 0.01)
			t.expect(high.W >= 140.99 - 1e-6).toBe(true)
			t.expect(medium.H).toBeCloseTo(45.12, 0.01)
			t.expect(high.X - (medium.X + medium.W)).toBeCloseTo(9.7, 0.01)
			t.expect(hideOf(k.Opts[4].Green)).toBe(0)
			t.expect(hideOf(k.Opts[1].Green)).toBe(1)
			destroy(w)
		end)
		t.it("the pick lands on a splat 0.06 s later (I6); A / ▶ go to the next option and wrap", function()
			local w = world()
			local view = build(w, "Picker", QUALITY)
			view:Adjust(1)
			t.expect(w.Values.GraphicsQuality).toBe("Low")
			t.expect(#inkOf(w, "Land")).toBe(0)
			run(w, view, 0.08)
			t.expect(#inkOf(w, "Land")).toBe(1)
			view:Adjust(-1)
			run(w, view, 0.1)
			view:Adjust(-1)
			t.expect(w.Values.GraphicsQuality).toBe("High")
			run(w, view, 0.1)
			view:Activate(nil)
			t.expect(w.Values.GraphicsQuality).toBe("Auto")
			destroy(w)
		end)
		t.it("shows a boolean as two options (Aim Mode HOLD / TOGGLE)", function()
			local w = world()
			local view = build(w, "Picker", AIMMODE)
			local k = view._k
			t.expect(#k.Opts).toBe(2)
			t.expect(k.Opts[1].Text).toBe("HOLD")
			view:Activate(k.Opts[2].Holder)
			t.expect(w.Values.ToggleAim).toBe(true)
			destroy(w)
		end)
	end)

	t.describe("stepper (touch)", function()
		t.it("slides to the next option, clamps and dims at the ends, flicks 3 droplets; a tap on the row wraps", function()
			local w = world({ Device = "Touch" })
			local view = build(w, "Stepper", QUALITY)
			local k = view._k
			run(w, view, 0.05)
			t.expect(hideOf(k.Left)).toBeCloseTo(0.7, 1e-3)
			view:Activate(k.Left)
			t.expect(w.Values.GraphicsQuality).toBe("Auto")
			run(w, view, 0.1)
			view:Activate(k.Right)
			t.expect(w.Values.GraphicsQuality).toBe("Low")
			t.expect(#inkOf(w, "Flick")).toBe(1)
			run(w, view, 0.4)
			t.expect(hideOf(k.Left)).toBe(0)
			local label = boxOf(view, k.Labels[2].Label)
			t.expect(label.X + label.W / 2).toBeCloseTo(k.Inner.X + k.Inner.W / 2, 0.01)
			view:Adjust(1)
			run(w, view, 0.1)
			view:Adjust(1)
			run(w, view, 0.1)
			view:Adjust(1)
			t.expect(w.Values.GraphicsQuality).toBe("High")
			run(w, view, 0.1)
			view:Activate(nil)
			t.expect(w.Values.GraphicsQuality).toBe("Auto")
			destroy(w)
		end)
	end)

	t.describe("key", function()
		t.it("shows the key in force; a click listens with PRESS A KEY and the glow pulse (E4) until a key comes", function()
			local w = world({ Controller = true })
			local view = build(w, "Key", JUMP)
			local k = view._k
			t.expect(view:Inspect().Label).toBe("SPACE")
			t.expect(hideOf(k.Hint)).toBe(1)
			t.expect(view:Activate(nil)).toBe(true)
			t.expect(w.Controller.Pending).never.toBeNil()
			run(w, view, 0.71) -- one 1.4 Hz pulse later: the hint is at its brightest
			t.expect(view:Inspect().Listening).toBe(true)
			t.expect(hideOf(k.Hint) < 0.1).toBe(true)
			run(w, view, 0.36) -- half a pulse: dim
			t.expect(hideOf(k.Hint) > 0.5).toBe(true)
			t.expect(hideOf(k.Label)).toBe(1)
			t.expect(view:Step(w.Clock)).toBe(true) -- the pulse keeps it stepping
			w.Controller.Press("V")
			t.expect(view:Inspect().Listening).toBe(false)
			t.expect(view:Inspect().Label).toBe("V")
			t.expect(w.Controller:Get("Jump")[1]).toBe("V")
			t.expect(#inkOf(w, "Land")).toBe(1)
			run(w, view, 0.5)
			t.expect(hideOf(k.Label)).toBe(0)
			t.expect(view:Step(w.Clock)).toBe(false) -- idle again: nothing loops
			destroy(w)
		end)
		t.it("a reserved key shakes red and keeps listening (M10, E5)", function()
			local w = world({ Controller = true })
			local view = build(w, "Key", JUMP)
			view:Activate(nil)
			local captures = w.Controller.Captures
			local base = boxOf(view, view._k.Cap).X
			w.Controller.Press("W")
			t.expect(view:Inspect().Listening).toBe(true)
			t.expect(w.Controller.Captures).toBe(captures + 1)
			t.expect(table.find(w.Sounds, "Error")).never.toBeNil()
			local burst = inkOf(w, "Press")
			t.expect(#burst).toBe(1)
			t.expect(burst[1].Color).toEqual(RED)
			run(w, view, 0.016) -- the first swing (+-7 px, 3 swings over 0.3 s)
			t.expect(math.abs(boxOf(view, view._k.Cap).X - base) > 3).toBe(true)
			run(w, view, 0.5)
			t.expect(boxOf(view, view._k.Cap).X).toBeCloseTo(base, 1e-3)
			t.expect(w.Controller:Get("Jump")[1]).toBe("Space")
			destroy(w)
		end)
		t.it("a key another action has: that cap shakes with the key, then shows its spare (D8)", function()
			local w = world({ Controller = true })
			local jump = build(w, "Key", JUMP)
			local slide = build(w, "Key", SLIDE)
			t.expect(slide:Inspect().Label).toBe("C")
			jump:Activate(nil)
			w.Controller.Press("C")
			t.expect(jump:Inspect().Label).toBe("C")
			t.expect(slide:Inspect().Label).toBe("C") -- still shaking with the key it lost
			run(w, slide, 0.2)
			t.expect(slide:Inspect().Label).toBe("C")
			run(w, slide, 0.4)
			t.expect(slide:Inspect().Label).toBe("LCTRL")
			t.expect(w.Controller:Get("Slide")[1]).toBe("LeftControl")
			destroy(w)
		end)
		t.it("stops listening on Escape / the timeout (the capture answers nil)", function()
			local w = world({ Controller = true })
			local view = build(w, "Key", JUMP)
			view:Activate(nil)
			w.Controller.Press(nil)
			t.expect(view:Inspect().Listening).toBe(false)
			t.expect(w.Controller:Get("Jump")[1]).toBe("Space")
			destroy(w)
		end)
		t.it("on a pad: the fixed button glyph, read-only (a press shakes, nothing listens)", function()
			local w = world({ Controller = true, Device = "Gamepad" })
			local jump = build(w, "Key", JUMP)
			t.expect(jump:Inspect().Label).toBe("A")
			local cap = boxOf(jump, jump._k.Cap)
			t.expect(cap.W).toBeCloseTo(cap.H, 1e-3) -- a round face button
			local face = jump._k.Face:FindFirstChildOfClass("UICorner") :: UICorner
			t.expect(face.CornerRadius.Scale).toBe(0.5)
			local lobby = build(w, "Key", LOBBY)
			t.expect(lobby:Inspect().Label).toBe("—") -- no pad button: a grey dash, no cap
			t.expect(lobby._k.Face.Visible).toBe(false)
			jump:Activate(nil)
			t.expect(w.Controller.Pending).toBeNil()
			t.expect(table.find(w.Sounds, "Error")).never.toBeNil()
			-- the device changes back: the key returns
			w.Ctx.Device = "KeyboardMouse"
			jump:Refresh()
			t.expect(jump:Inspect().Label).toBe("SPACE")
			t.expect(face.CornerRadius.Scale < 0.5).toBe(true)
			destroy(w)
		end)
		t.it("RESET gives the action its default keys back", function()
			local w = world({ Controller = true })
			local view = build(w, "Key", JUMP)
			w.Controller:Set("Jump", 1, "V")
			t.expect(view:Inspect().Label).toBe("V")
			view:ResetToDefault(0)
			t.expect(view:Inspect().Label).toBe("SPACE")
			destroy(w)
		end)
	end)

	t.describe("header and preview", function()
		t.it("the header shows the hint for the device and the rule runs between the label and the hint", function()
			local w = world()
			local view = build(w, "Header", BINDS)
			local k = view._k
			t.expect((k.Hint :: TextLabel).Text).toBe("Click a key, then press a new one")
			local label, rule = boxOf(view, k.Label), boxOf(view, k.Rule)
			t.expect(rule.X > label.X + 40).toBe(true)
			t.expect(rule.X + rule.W < view._dw - 22 - 100).toBe(true)
			destroy(w)
			local pad = world({ Device = "Gamepad" })
			local padView = build(pad, "Header", BINDS)
			t.expect((padView._k.Hint :: TextLabel).Text).toBe("Fixed on a controller")
			destroy(pad)
		end)
		t.it("the drawn crosshair follows the crosshair settings", function()
			local w = world()
			local view = build(w, "Preview", PREVIEW)
			local parts = view._k.Parts
			local before = boxOf(view, parts.Left.Front).W
			w.Binding:SetValue("CrosshairLength", 20)
			t.expect(boxOf(view, parts.Left.Front).W > before * 2).toBe(true)
			w.Binding:SetValue("CrosshairR", 0)
			t.expect(parts.Left.Front.BackgroundColor3.R).toBeCloseTo(0, 1e-3)
			w.Binding:SetValue("CrosshairOutline", false)
			t.expect(parts.Left.Stroke.Enabled).toBe(false)
			run(w, view, 0.05)
			t.expect(view._k.Scale.Scale.Scale > 1).toBe(true) -- the box flashes
			destroy(w)
		end)
	end)

	t.describe("import-shaped prototypes", function()
		t.it("buttons inside a row (Keycap, Option) are not pad targets, and options hold pictures, no nested buttons", function()
			local w = world({ Controller = true })
			local picker = FinalRows.build("Picker", importShaped("Picker"), QUALITY, w.Binding, w.Ctx)
			picker.Gui.Parent = w.Gui
			table.insert(w.Views, picker)
			local key = FinalRows.build("Key", importShaped("Key"), JUMP, w.Binding, w.Ctx)
			key.Gui.Parent = w.Gui
			table.insert(w.Views, key)
			for _, view in { picker, key } do
				for _, d in view.Gui:GetDescendants() do
					if d:IsA("GuiButton") and d ~= view.Hit then
						t.expect(d.Selectable).toBe(false)
					end
				end
			end
			for _, o in picker._k.Opts do
				for _, d in o.Holder:GetDescendants() do
					t.expect(d:IsA("GuiButton")).toBe(false)
				end
				t.expect(o.Dark:IsA("ImageLabel")).toBe(true)
			end
			t.expect(picker._k.Opts[1].Glow).never.toBeNil()
			picker:Activate(picker._k.Opts[3].Holder)
			t.expect(w.Values.GraphicsQuality).toBe("Medium")
			run(w, picker, 0.5)
			local last = boxOf(picker, picker._k.Opts[4].Holder)
			t.expect(last.X + last.W).toBeCloseTo(1311.2, 0.01) -- the controls' edge, not the samples'
			t.expect(key:Inspect().Label).toBe("SPACE")
			destroy(w)
		end)
		t.it("the toggle shows the template's hidden OFF label, and its glow sits behind the pill", function()
			local w = world()
			local view = FinalRows.build("Toggle", importShaped("Toggle"), FPS, w.Binding, w.Ctx)
			view.Gui.Parent = w.Gui
			table.insert(w.Views, view)
			local k = view._k
			t.expect(k.Off.Visible).toBe(true)
			t.expect(hideOf(k.Off)).toBe(0) -- OFF: the OFF label shows
			local glow = k.Holder:FindFirstChild("Glow") :: GuiObject
			t.expect(glow).never.toBeNil()
			t.expect(glow.ZIndex < k.Pill.ZIndex).toBe(true)
			destroy(w)
		end)
	end)

	t.describe("the screen's ctx (SettingsFinal)", function()
		t.it("steps on the screen's clock: ctx.Wake is called instead of a Heartbeat, Step says when it is done", function()
			local w = world()
			local woken = {}
			w.Ctx.Manual = nil
			w.Ctx.Clock = nil
			w.Ctx.Now = function(): number
				return w.Clock
			end
			w.Ctx.Wake = function(view: any)
				table.insert(woken, view)
			end
			local view = build(w, "Toggle", FPS)
			view:Activate(nil)
			t.expect(#woken > 0).toBe(true)
			t.expect(woken[1]).toBe(view)
			t.expect(view._beat).toBeNil()
			t.expect(view:IsBusy()).toBe(true)
			w.Clock += 0.1
			t.expect(view:Step(w.Clock)).toBe(true)
			w.Clock += 1
			t.expect(view:Step(w.Clock)).toBe(false)
			t.expect(view:IsBusy()).toBe(false)
			t.expect(view:Inspect().On).toBe(true)
			destroy(w)
		end)
		t.it("FinalLayout's displays: Decimal2 shows 1.00, Opacity runs CrosshairOutlineT backwards", function()
			local w = world()
			local sens = build(w, "Slider", { Kind = "Setting", Key = "AimSensitivity", Label = "AIM SENSITIVITY", Desc = "x", Display = "Decimal2" })
			t.expect(sens:Inspect().Shown).toBe("1.00")
			sens:Adjust(1)
			t.expect(w.Values.AimSensitivity).toBeCloseTo(1.05, 1e-6)
			local opacity = build(w, "Slider", { Kind = "Setting", Key = "CrosshairOutlineT", Label = "OUTLINE OPACITY", Desc = "x", Display = "Opacity" })
			t.expect(opacity:Inspect().Shown).toBe("80")
			opacity:Adjust(1)
			t.expect(w.Values.CrosshairOutlineT).toBeCloseTo(0.15, 1e-6)
			run(w, opacity, 0.3)
			t.expect(opacity:Inspect().Shown).toBe("85")
			destroy(w)
		end)
		t.it("per-device keys and descriptions under the screen's device names (Mouse / Gamepad / Touch)", function()
			local w = world({ Device = "Mouse" })
			local item = {
				Kind = "Setting",
				Key = "MouseSensitivity",
				DeviceKeys = { Mouse = "MouseSensitivity", Gamepad = "GamepadSensitivity", Touch = "TouchSensitivity" },
				Label = "SENSITIVITY",
				Desc = "How fast the camera turns",
				DeviceDesc = { Gamepad = "How fast the right stick turns the camera" },
				Display = "Decimal2",
			}
			local view = build(w, "Slider", item)
			local desc = view.Gui:FindFirstChild("Desc") :: TextLabel
			t.expect(view:Inspect().Key).toBe("MouseSensitivity")
			t.expect(desc.Text).toBe("How fast the camera turns")
			w.Ctx.Device = "Gamepad"
			view:Refresh()
			t.expect(view:Inspect().Key).toBe("GamepadSensitivity")
			t.expect(desc.Text).toBe("How fast the right stick turns the camera")
			view:Adjust(1)
			t.expect(w.Values.GamepadSensitivity).toBeCloseTo(1.05, 1e-6)
			t.expect(w.Values.MouseSensitivity).toBe(1)
			destroy(w)
		end)
		t.it("pad rows draw FinalLayout's PadGlyph: A / B / X / Y round, the rest dark, — bare", function()
			local w = world({ Device = "Gamepad", Controller = true })
			local rt = build(w, "Key", { Kind = "Bind", Action = "Fire", Label = "SHOOT", Desc = "x", PadGlyph = "RT" })
			t.expect(rt:Inspect().Label).toBe("RT")
			local cap = boxOf(rt, rt._k.Cap)
			t.expect(cap.W > cap.H * 1.5).toBe(true)
			local y = build(w, "Key", { Kind = "Bind", Action = "Special", Label = "SPECIAL", Desc = "x", PadGlyph = "Y" })
			local ycap = boxOf(y, y._k.Cap)
			t.expect(ycap.W).toBeCloseTo(ycap.H, 1e-3)
			t.expect((y._k.Face :: Frame).BackgroundColor3:ToHex()).toBe("e6b621")
			local none = build(w, "Key", { Kind = "Bind", Action = "Lobby", Label = "LOBBY", Desc = "x", PadGlyph = "—" })
			t.expect(none._k.Face.Visible).toBe(false)
			destroy(w)
		end)
		t.it("HideDesc shows the title only, centred (phones under 1000 px); TenFoot grows descriptions 15 -> 18 px (D14)", function()
			local w = world({ Device = "Touch" })
			w.Ctx.Layout = "Phone"
			w.Ctx.Width = 600
			w.Ctx.RowHeight = 72
			w.Ctx.HideDesc = true
			local narrow = build(w, "Toggle", FPS)
			t.expect((narrow.Gui:FindFirstChild("Desc") :: GuiObject).Visible).toBe(false)
			local title = boxOf(narrow, narrow.Gui:FindFirstChild("Title") :: GuiObject)
			t.expect(title.Y + title.H / 2).toBeCloseTo(36, 0.01)
			destroy(w)
			local tv = world({ Device = "Gamepad" })
			local plain = build(tv, "Toggle", FPS)
			tv.Ctx.TenFoot = true
			local big = build(tv, "Toggle", FPS)
			local d0 = boxOf(plain, plain.Gui:FindFirstChild("Desc") :: GuiObject)
			local d1 = boxOf(big, big.Gui:FindFirstChild("Desc") :: GuiObject)
			t.expect(d1.H).toBeCloseTo(d0.H * 1.2, 1e-3)
			t.expect(d1.Y).toBeCloseTo(d0.Y, 1e-3)
			t.expect((big.Gui:FindFirstChild("Desc") :: GuiObject).Visible).toBe(true)
			destroy(tv)
		end)
		t.it("phone rows (Layout Phone, Width, RowHeight 72) take the touch geometry, not a stretched board row", function()
			local w = world({ Device = "Touch" })
			w.Ctx.Layout = "Phone"
			w.Ctx.Width = 729
			w.Ctx.RowHeight = 72
			local right = 729 - 18
			local slider = build(w, "Slider", MUSIC)
			t.expect(slider.Height).toBe(72)
			local track = boxOf(slider, slider._k.Track)
			t.expect(track.W).toBeCloseTo(190, 1e-3)
			t.expect(track.X + track.W).toBeCloseTo(right - 77.56 * 0.82, 0.05)
			local title = boxOf(slider, slider.Gui:FindFirstChild("Title") :: GuiObject)
			t.expect(title.X).toBeCloseTo(18, 1e-3)
			t.expect(title.H).toBeCloseTo(22 * 1.155, 1e-3)
			t.expect(boxOf(slider, slider._k.Knob).W).toBeCloseTo(19.07 * 0.82, 0.01)
			local toggle = build(w, "Toggle", FPS)
			local pill = boxOf(toggle, toggle._k.Pill)
			t.expect(pill.X + pill.W).toBeCloseTo(right, 0.01)
			t.expect(pill.W).toBeCloseTo(102.48 * 0.82, 0.01)
			local stepper = build(w, "Stepper", QUALITY)
			local box = boxOf(stepper, stepper._k.Holder)
			t.expect(box.W).toBeCloseTo(232 * 0.82, 0.01)
			t.expect(box.X + box.W).toBeCloseTo(right, 0.01)
			local header = build(w, "Header", BINDS)
			t.expect(header.Height).toBe(40)
			t.expect(boxOf(header, header._k.Label).X).toBeCloseTo(18, 1e-3)
			local preview = build(w, "Preview", PREVIEW)
			t.expect(preview.Height).toBe(120)
			local pbox = boxOf(preview, preview._k.Box)
			t.expect(pbox.W).toBeCloseTo(320 * 0.82, 0.01)
			t.expect(pbox.X + pbox.W).toBeCloseTo(right, 0.01)
			t.expect(pbox.Y + pbox.H / 2).toBeCloseTo(60, 0.01)
			destroy(w)
		end)
	end)

	t.describe("the new settings (fs-systems' SettingsConfig fields + SettingsLayout rows)", function()
		t.it("a HitSounds toggle and the UiScale slider stick through SettingsBinding", function()
			local w = world()
			local hit = build(w, "Toggle", { Kind = "Setting", Key = "HitSounds", Label = "HIT SOUNDS", Desc = "Play a sound when your shots land" })
			t.expect(hit:Inspect().On).toBe(true)
			t.expect(hit:Activate(nil)).toBe(true)
			t.expect(w.Values.HitSounds).toBe(false)
			t.expect(w.Binding:Value("HitSounds")).toBe(false)
			run(w, hit, 0.5)
			t.expect(hit:Inspect().On).toBe(false) -- stuck: the write was not refused and reverted
			local scale = build(w, "Slider", { Kind = "Setting", Key = "UiScale", Label = "UI SCALE", Desc = "Make menus and the HUD bigger or smaller", Display = "Percent" })
			t.expect(scale:Inspect().Shown).toBe("100")
			t.expect(scale:Adjust(1)).toBe(true)
			t.expect(w.Values.UiScale).toBeCloseTo(1.05, 1e-6)
			t.expect(w.Binding:Value("UiScale")).toBeCloseTo(1.05, 1e-6)
			run(w, scale, 0.3)
			t.expect(scale:Inspect().Shown).toBe("105")
			w.Binding:SetValue("UiScale", 1.2)
			scale:Adjust(1) -- 120 % is the end
			t.expect(w.Values.UiScale).toBeCloseTo(1.2, 1e-6)
			destroy(w)
		end)
		t.it("Shadows / Mute In Background toggles and the Particles picker stick too", function()
			local w = world()
			local shadows = build(w, "Toggle", { Kind = "Setting", Key = "Shadows", Label = "SHADOWS", Desc = "Turn off for a big FPS boost" })
			shadows:Activate(nil)
			t.expect(w.Values.Shadows).toBe(false)
			local mute = build(w, "Toggle", { Kind = "Setting", Key = "MuteInBackground", Label = "MUTE IN BACKGROUND", Desc = "Silence the game when you tab out" })
			mute:Activate(nil)
			t.expect(w.Values.MuteInBackground).toBe(true)
			local particles = build(w, "Picker", { Kind = "Setting", Key = "Particles", Label = "PARTICLES", Desc = "Sparks, smoke and splash effects", OptionLabels = { "LOW", "MEDIUM", "HIGH" } })
			t.expect(particles:Inspect().Options).toBe(3)
			particles:Activate(particles._k.Opts[1].Holder)
			t.expect(w.Values.Particles).toBe("Low")
			run(w, shadows, 0.5)
			run(w, mute, 0.5)
			run(w, particles, 0.5)
			t.expect(shadows:Inspect().On).toBe(false)
			t.expect(mute:Inspect().On).toBe(true)
			t.expect(particles:Inspect().Index).toBe(1)
			destroy(w)
		end)
	end)

	t.describe("the imported template", function()
		local prototypes = templatePrototypes()
		if prototypes == nil then
			t.it("builds from Drafts.SettingsScreen_Final's prototypes (skipped: not imported yet)", function() end)
			return
		end
		t.it("every FitLine label keeps BaseSize = Size (UiScale's live re-fit never snaps a row label back)", function()
			local function check(views: { any }): { string }
				local bad = {}
				for _, view in views do
					for _, d in view.Gui:GetDescendants() do
						if d:IsA("TextLabel") and d:GetAttribute("FitLine") == true and d:FindFirstChild("BigText") == nil then
							local base = d:GetAttribute("BaseSize")
							if base ~= nil and base ~= d.Size then
								table.insert(bad, d:GetFullName())
							end
						end
					end
				end
				return bad
			end
			-- phone rows (every part re-placed) and board rows mid-motion (labels growing, labels moved into holders)
			local phone = world({ Device = "Touch" })
			phone.Ctx.Layout = "Phone"
			phone.Ctx.Width = 729
			phone.Ctx.RowHeight = 72
			local phoneViews = {}
			for _, entry in { { "Slider", MUSIC }, { "Toggle", FPS }, { "Stepper", QUALITY }, { "Header", BINDS }, { "Preview", PREVIEW } } do
				local proto = (prototypes :: Instance):FindFirstChild(FinalRows.PrototypeName[entry[1]]) :: GuiObject?
				local view = FinalRows.build(entry[1], proto, entry[2], phone.Binding, phone.Ctx)
				view.Gui.Parent = phone.Gui
				table.insert(phone.Views, view)
				table.insert(phoneViews, view)
			end
			t.expect(check(phoneViews)).toEqual({})
			local board = world({ Controller = true })
			local boardViews = {}
			for _, entry in { { "Picker", QUALITY }, { "Toggle", FPS }, { "Key", JUMP } } do
				local proto = (prototypes :: Instance):FindFirstChild(FinalRows.PrototypeName[entry[1]]) :: GuiObject?
				local view = FinalRows.build(entry[1], proto, entry[2], board.Binding, board.Ctx)
				view.Gui.Parent = board.Gui
				table.insert(board.Views, view)
				table.insert(boardViews, view)
			end
			boardViews[1]:Activate(boardViews[1]._k.Opts[3].Holder)
			boardViews[2]:Activate(nil)
			boardViews[3]:Activate(nil)
			for _, view in boardViews do
				run(board, view, 0.1) -- mid-motion
			end
			t.expect(check(boardViews)).toEqual({})
			destroy(phone)
			destroy(board)
		end)
		t.it("builds every kind from the imported prototypes on a phone too", function()
			local w = world({ Device = "Touch" })
			w.Ctx.Layout = "Phone"
			w.Ctx.Width = 729
			w.Ctx.RowHeight = 72
			for _, entry in { { "Slider", MUSIC }, { "Toggle", FPS }, { "Stepper", QUALITY }, { "Header", BINDS }, { "Preview", PREVIEW } } do
				local proto = (prototypes :: Instance):FindFirstChild(FinalRows.PrototypeName[entry[1]]) :: GuiObject?
				local view = FinalRows.build(entry[1], proto, entry[2], w.Binding, w.Ctx)
				view.Gui.Parent = w.Gui
				table.insert(w.Views, view)
				t.expect(view._dw).toBe(729)
				view:Activate(nil)
				run(w, view, 0.5)
			end
			t.expect(w.Values.ShowFps).toBe(true)
			t.expect(w.Values.GraphicsQuality).toBe("Low")
			destroy(w)
		end)
		t.it("builds every kind from the imported prototypes and drives it", function()
			local w = world({ Controller = true })
			local items = {
				{ "Slider", MUSIC },
				{ "Toggle", FPS },
				{ "Picker", QUALITY },
				{ "Stepper", QUALITY },
				{ "Key", JUMP },
				{ "Header", BINDS },
				{ "Preview", PREVIEW },
			}
			for _, entry in items do
				local proto = (prototypes :: Instance):FindFirstChild(FinalRows.PrototypeName[entry[1]]) :: GuiObject?
				t.expect(proto).never.toBeNil()
				local view = FinalRows.build(entry[1], proto, entry[2], w.Binding, w.Ctx)
				view.Gui.Parent = w.Gui
				table.insert(w.Views, view)
				view:Hover(true)
				if entry[1] ~= "Header" and entry[1] ~= "Preview" then
					view:Activate(nil)
				end
				run(w, view, 0.6)
				w.Controller.Press("V")
			end
			t.expect(w.Values.ShowFps).toBe(true)
			t.expect(w.Controller:Get("Jump")[1]).toBe("V")
			destroy(w)
		end)
	end)

	t.describe("hover, ink and the rules", function()
		t.it("hover lightens the row #262626 -> #303030, flicks 2 droplets (I4) and ticks, once per hover", function()
			local w = world()
			local view = build(w, "Toggle", FPS)
			view:Hover(true)
			run(w, view, 0.2)
			local bg = view.Gui:FindFirstChild("Bg") :: Frame
			t.expect(bg.BackgroundColor3:ToHex()).toBe("303030")
			t.expect(#inkOf(w, "Flick")).toBe(1)
			t.expect(inkOf(w, "Flick")[1].Target).toBe(view._k.Pill) -- SettingsInk's own count and colour
			t.expect(table.find(w.Sounds, "Hover")).never.toBeNil()
			view:Hover(true)
			t.expect(#inkOf(w, "Flick")).toBe(1)
			view:Hover(false)
			run(w, view, 0.2)
			t.expect(bg.BackgroundColor3:ToHex()).toBe("262626")
			destroy(w)
		end)
		t.it("works with no ink (ctx.Ink nil)", function()
			local w = world({ NoInk = true, Controller = true })
			local toggle = build(w, "Toggle", FPS)
			local picker = build(w, "Picker", QUALITY)
			local key = build(w, "Key", JUMP)
			toggle:Activate(nil)
			picker:Adjust(1)
			key:Activate(nil)
			w.Controller.Press("W")
			w.Controller.Press("V")
			run(w, toggle, 0.5)
			run(w, picker, 0.5)
			run(w, key, 0.5)
			t.expect(w.Values.ShowFps).toBe(true)
			t.expect(w.Values.GraphicsQuality).toBe("Low")
			t.expect(w.Controller:Get("Jump")[1]).toBe("V")
			destroy(w)
		end)
		t.it("never writes Background / Image / Text / UIStroke transparency after build (the fades own them)", function()
			local w = world({ Controller = true })
			local views = {
				build(w, "Slider", MUSIC),
				build(w, "Toggle", FPS),
				build(w, "Picker", QUALITY),
				build(w, "Key", JUMP),
				build(w, "Preview", PREVIEW),
			}
			local function snapshot(): { [Instance]: string }
				local out = {}
				for _, view in views do
					for _, d in view.Gui:GetDescendants() do
						if d:IsA("GuiObject") then
							local text = if d:IsA("TextLabel") or d:IsA("TextButton") then (d :: any).TextTransparency else -1
							local image = if d:IsA("ImageLabel") or d:IsA("ImageButton") then (d :: any).ImageTransparency else -1
							out[d] = string.format("%.3f %.3f %.3f", d.BackgroundTransparency, text, image)
						elseif d:IsA("UIStroke") then
							out[d] = string.format("%.3f", d.Transparency)
						end
					end
				end
				return out
			end
			local before = snapshot()
			for _, view in views do
				view:Hover(true)
				view:Activate(nil)
				view:Adjust(1)
			end
			w.Controller.Press("V")
			w.Binding:SetValue("CrosshairLength", 12)
			for _, view in views do
				run(w, view, 0.3)
			end
			local after = snapshot()
			local changed = {}
			for object, value in before do
				if after[object] ~= value then
					table.insert(changed, object:GetFullName())
				end
			end
			t.expect(changed).toEqual({})
			destroy(w)
		end)
		t.it("steps itself only while something moves (one Heartbeat, gone when idle)", function()
			local w = world()
			w.Ctx.Manual = false
			w.Ctx.Clock = nil
			local view = build(w, "Toggle", FPS)
			t.expect(view:IsBusy()).toBe(false)
			view:Activate(nil)
			t.expect(view:IsBusy()).toBe(true)
			-- Studio in the background may not run Heartbeat in Edit mode: only time it when frames come
			local beats = 0
			local probe = game:GetService("RunService").Heartbeat:Connect(function()
				beats += 1
			end)
			local deadline = os.clock() + 3
			while view:IsBusy() and os.clock() < deadline do
				task.wait(0.05)
			end
			probe:Disconnect()
			if beats >= 3 then
				t.expect(view:IsBusy()).toBe(false)
			end
			t.expect(view:Inspect().On).toBe(true)
			destroy(w)
			t.expect(view:IsBusy()).toBe(false) -- Destroy drops the Heartbeat in any case
		end)
	end)
end
