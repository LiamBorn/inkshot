--!strict
-- Hud/CrosshairSettings (2026-10-15, InkShot Settings: reference/settings_inkshot/build/crosshair/CHANGES.md) — the
-- player's crosshair settings (SettingsConfig CrosshairDot / Width / Length / R / G / B / Outline / OutlineT) in
-- UIController.MatchHud.Screens.CrosshairRig, and the Settings panel's live preview (Screens.CrosshairPreview), on
-- DETACHED frames (ScreenGuis that are never parented: the place is only read) with a synthetic clock (1/240 s frames).
-- Pinned: the fields and their defaults; at the defaults every class draws today's CrosshairConfig numbers (the same
-- parts as without settings); Dot / Bar Thickness / Bar Length scaling per class (shapes kept, 0 hides, a changed size
-- keeps 1 design px); the colour (hostile red still mixes in); the stroke on / off and its transparency; following a
-- settings source; the UseSettings switch; the preview (idle, Apply merges, SetStyle, Pop, sizing, Destroy).
-- (2026-10-28, old HUD cleanup stage 1: reference/final_gameplay_hud/build/cleanup) The preview draws what the match
-- draws: the live HUD template's Crosshair CrosshairStyle (NewCrossHair on the FinalV2 template), "New" without a
-- template. Its cases run on NewCrossHair through a detached templates folder saying "New"; one per-class case keeps the
-- per-class rig a template saying anything else gets (it goes with the per-class rig in a later stage).
-- (2026-10-28, old HUD cleanup stage 3) NewCrossHair is the only crosshair (the per-class rig is gone): the settings
-- cases run on it (Dot x the dot, Bar Length x the lines, the colour; Bar Thickness, Stroke and Stroke Transparency on
-- the sniper's and the rocket's charge ticks), benches settle past its 0.44 s land (SETTLE), and the preview reads no
-- template any more (its template case and the per-class SetStyle case went).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Screens = Controllers.UIController.MatchHud.Screens
local CrosshairRig = require(Screens.CrosshairRig)
local CrosshairPreview = require(Screens.CrosshairPreview)

local DT = 1 / 240
local SETTLE = 0.6 -- (2026-10-28) s: past NewCrossHair's land (H1: the ring, the dot's pop and the lines take 0.44 s)
local LOOK: any = CrosshairConfig.Look
local NEW: any = CrosshairConfig.New -- (2026-10-28) the preview's NewCrossHair
local SIGNS = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } -- NewCrossHair's lines TL, TR, BR, BL
local OW = LOOK.OutlineWidth
-- (2026-10-16, GameplayHUDNew D23) the back layers draw the Stroke Transparency setting through the soft edge's mapping
-- (its 0.2 default = the reference video's faint ~26 % edge; 0 solid, 1 none): CrosshairRig.edgeTransparency
local function edge(value: number): number
	return CrosshairRig.edgeTransparency(value, CrosshairRig.switchOn(nil, "SoftEdge"))
end
local ORDER = { "Rifle", "SMG", "Sniper", "Explosive", "Shotgun", "Pistol" }
local GUNS: { [string]: string } = {
	Rifle = "InkAK",
	SMG = "GyreSplatling", -- no live SMG yet: the retired GyreSplatling resolves to it (Hud/CrosshairRig does the same)
	Sniper = "InkSniper",
	Explosive = "InkRPG",
	Shotgun = "InkShotgun",
	Pistol = "InkPistol",
}
local DEFAULTS: { [string]: any } = {
	CrosshairDot = 3,
	CrosshairWidth = 3,
	CrosshairLength = 8,
	CrosshairR = 255,
	CrosshairG = 255,
	CrosshairB = 255,
	CrosshairOutline = true,
	CrosshairOutlineT = 0.2,
}

type Bench = { Rig: any, Host: ScreenGui, Crosshair: Frame, Now: number, Input: { [string]: any } }

-- A rig in a 200 x 200 "Crosshair" frame of a never-parented ScreenGui, `style`'s gun in hand at its first-shot cone.
local function bench(style: string, options: any?): Bench
	local host = Instance.new("ScreenGui")
	host.Name = "CrosshairSettingsSpec"
	local crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.BackgroundTransparency = 1
	crosshair.Size = UDim2.fromOffset(200, 200)
	crosshair.Parent = host
	local id = GUNS[style]
	return {
		Rig = CrosshairRig.new(crosshair, options),
		Host = host,
		Crosshair = crosshair,
		Now = 10,
		Input = {
			WeaponId = id,
			Spread = CrosshairRig.minSpread(id),
			Charge = 0,
			Zoom = 0,
			Hostile = false,
			Squid = false,
			Swim = 1,
			Lateral = 0,
			YawRate = 0,
			Reloading = false,
			Ammo = 30,
			Reduced = false,
		},
	}
end

-- Steps and renders `seconds` of frames after applying `changes` to the input; returns the last Inspect().
local function run(b: Bench, seconds: number, changes: { [string]: any }?): any
	for key, value in changes or {} do
		b.Input[key] = value
	end
	local frames = math.max(1, math.ceil(seconds / DT - 1e-6))
	for _ = 1, frames do
		b.Now += DT
		b.Rig:Step(b.Now, DT, table.clone(b.Input))
		b.Rig:Render(b.Now, false)
	end
	return b.Rig:Inspect()
end

-- The rig at rest with these settings (nil: none applied).
local function settled(style: string, values: { [string]: any }?): Bench
	local b = bench(style)
	if values ~= nil then
		b.Rig:ApplySettings(values)
	end
	run(b, SETTLE)
	return b
end

local function close(b: Bench)
	b.Rig:Destroy()
	b.Host:Destroy()
end

local function part(b: Bench, name: string): any
	return b.Rig:Inspect().Root:FindFirstChild(name)
end

local function shown(object: any): boolean
	return object ~= nil and object.Visible == true
end

-- Every drawn property of the rig's parts, by name (the same string = the same pixels).
local function snapshot(root: Instance): { [string]: string }
	local out = {}
	for _, item in root:GetDescendants() do
		if item:IsA("GuiObject") then
			local transparency = if item:IsA("ImageLabel") then item.ImageTransparency else item.BackgroundTransparency
			local color = if item:IsA("ImageLabel") then item.ImageColor3 else item.BackgroundColor3
			out[item.Name] = string.format("%s|%s|%s|%.3f|%.4f|%s", tostring(item.Visible), tostring(item.Size), tostring(item.Position), item.Rotation, transparency, tostring(color))
		elseif item:IsA("UIStroke") and item.Parent ~= nil then
			out[item.Parent.Name .. ".Stroke"] = string.format("%.4f|%.4f|%s", item.Thickness, item.Transparency, tostring(item.Color))
		end
	end
	return out
end

local function sameSnapshot(t: TestKit.Context, a: { [string]: string }, b: { [string]: string }, label: string)
	local diffs = {}
	for key, value in a do
		if b[key] ~= value and #diffs < 3 then
			table.insert(diffs, key .. ": " .. value .. " vs " .. tostring(b[key]))
		end
	end
	for key in b do
		if a[key] == nil and #diffs < 3 then
			table.insert(diffs, "only in the second: " .. key)
		end
	end
	t.expect(label .. (if #diffs == 0 then ": same" else ": " .. table.concat(diffs, "; "))).toBe(label .. ": same")
end

local function colorNear(a: Color3, b: Color3, epsilon: number): boolean
	return math.abs(a.R - b.R) <= epsilon and math.abs(a.G - b.G) <= epsilon and math.abs(a.B - b.B) <= epsilon
end

-- A settings source like SettingsController: GetValue + Changed(key, value).
local function source(values: { [string]: any }): any
	local data = { Values = table.clone(values), Changed = Signal.new() }
	function data.GetValue(self: any, key: string): any
		return self.Values[key]
	end
	return data
end

-- A frame the size of the Figma Preview box (395.52 x 269.76 design px) in a never-parented ScreenGui.
local function previewFrame(): (ScreenGui, Frame)
	local host = Instance.new("ScreenGui")
	host.Name = "CrosshairPreviewSpec"
	local frame = Instance.new("Frame")
	frame.Name = "Preview"
	frame.Size = UDim2.fromOffset(395, 270)
	frame.Parent = host
	return host, frame
end

-- (2026-10-28) A part's centre and size in design px from the rig's centre (NewCrossHair places with Scale of the 200 px
-- root, plus any offset).
local function spot(item: GuiObject): (Vector2, Vector2)
	local p, s = item.Position, item.Size
	return Vector2.new((p.X.Scale - 0.5) * 200 + p.X.Offset, (p.Y.Scale - 0.5) * 200 + p.Y.Offset),
		Vector2.new(s.X.Scale * 200 + s.X.Offset, s.Y.Scale * 200 + s.Y.Offset)
end

-- Is a part whose name starts with `prefix` shown under `root`?
local function anyShown(root: Instance, prefix: string): boolean
	for _, item in root:GetChildren() do
		if item:IsA("GuiObject") and item.Visible and string.sub(item.Name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

-- (2026-10-28) NewCrossHair at rest for a class whose rest spread is `rest`: the ring, the dot and the four lines at the
-- import's spots, nothing landing, flashing, dimmed or bloomed (the preview's idle), no per-class part.
local function newIdle(t: TestKit.Context, view: any, rest: number)
	t.expect(view.New).never.toBeNil()
	if view.New == nil then
		return
	end
	local root = view.Root
	t.expect(view.New.Land).toBe(1) -- no land: at rest at once
	t.expect(view.New.K).toBeCloseTo(rest, 1e-6)
	t.expect(view.New.RingOpacity).toBeCloseTo(NEW.RingOpacity, 1e-6) -- no hostile 75 %, no flash
	t.expect(view.New.Alpha).toBeCloseTo(1, 1e-6)
	t.expect(view.New.Ticks).toBe(0)
	for _, name in { "NewRing", "NewDot", "NewLineTL", "NewLineTR", "NewLineBR", "NewLineBL" } do
		t.expect(name .. " " .. tostring(shown(root:FindFirstChild(name)))).toBe(name .. " true")
	end
	t.expect(anyShown(root, "NewRingHalf")).toBe(false) -- no clockwise draw
	t.expect(shown(root:FindFirstChild("NewRingBoost"))).toBe(false)
	t.expect(anyShown(root, "Rifle")).toBe(false)
	local spread: Vector2 = NEW.Spread
	local art: Vector2 = NEW.LineArt
	for index, line in view.New.Lines do
		local signs = SIGNS[index]
		local centre, size = spot(root:FindFirstChild("NewLine" .. line.Name))
		local want = Vector2.new(signs[1] * spread.X * rest + art.X, signs[2] * spread.Y * rest + art.Y)
		t.expect(line.Name .. " " .. tostring((centre - want).Magnitude < 0.01)).toBe(line.Name .. " true")
		t.expect((size - Vector2.new(NEW.LineBox, NEW.LineBox)).Magnitude < 0.01).toBe(true)
		t.expect(line.Alpha).toBeCloseTo(1, 1e-6)
	end
	local ring, ringSize = spot(root:FindFirstChild("NewRing"))
	t.expect((ring - NEW.RingArt).Magnitude < 0.01).toBe(true)
	t.expect(ringSize.X).toBeCloseTo(NEW.RingBox, 0.01)
	t.expect(root:FindFirstChild("NewRing").ImageTransparency).toBeCloseTo(0, 1e-3)
	local dot, dotSize = spot(root:FindFirstChild("NewDot"))
	t.expect((dot - NEW.DotArt).Magnitude < 0.01).toBe(true)
	t.expect(dotSize.X).toBeCloseTo(NEW.DotBox, 0.01)
end

return function(t: TestKit.Context)
	t.describe("Crosshair settings: the fields and the look", function()
		t.it("SettingsConfig has the 8 Crosshair fields; their defaults are today's crosshair (Dot 3, Bar 3, Length 8, white, stroke on at 0.2)", function()
			local fields: any = SettingsConfig.Fields
			local ranges: { [string]: { number } } = {
				CrosshairDot = { 0, 10 },
				CrosshairWidth = { 0, 10 },
				CrosshairLength = { 0, 30 },
				CrosshairR = { 0, 255 },
				CrosshairG = { 0, 255 },
				CrosshairB = { 0, 255 },
				CrosshairOutlineT = { 0, 1 },
			}
			t.expect(#CrosshairRig.SettingKeys).toBe(8)
			for _, key in CrosshairRig.SettingKeys do
				local spec = fields[key]
				t.expect(if type(spec) == "table" then key else key .. " missing").toBe(key)
				if type(spec) == "table" then
					t.expect(spec.Default).toBe(DEFAULTS[key])
					local range = ranges[key]
					if range ~= nil then
						t.expect(spec.Kind).toBe("number")
						t.expect(spec.Min).toBe(range[1])
						t.expect(spec.Max).toBe(range[2])
					else
						t.expect(spec.Kind).toBe("boolean")
					end
				end
			end
			t.expect(DEFAULTS.CrosshairOutlineT).toBeCloseTo(LOOK.OutlineTransparency, 1e-9)
		end)

		t.it("lookFrom: nil, {} and every default given are today's look (factors 1, LOOK.White, the 0.2 navy stroke)", function()
			for index = 1, 3 do
				local values: any = if index == 1 then nil elseif index == 2 then {} else DEFAULTS
				local look = CrosshairRig.lookFrom(values)
				t.expect(look.Dot).toBe(1)
				t.expect(look.Width).toBe(1)
				t.expect(look.Length).toBe(1)
				t.expect(look.Color).toBe(LOOK.White)
				t.expect(look.Outline).toBe(true)
				t.expect(look.OutlineT).toBeCloseTo(LOOK.OutlineTransparency, 1e-9)
				t.expect(look.Custom).toBe(false)
			end
			t.expect(CrosshairRig.DefaultLook.Custom).toBe(false)
		end)

		t.it("lookFrom scales by value / default, clamps into the ranges and ignores junk", function()
			t.expect(CrosshairRig.lookFrom({ CrosshairDot = 6 }).Dot).toBeCloseTo(2, 1e-9)
			t.expect(CrosshairRig.lookFrom({ CrosshairWidth = 1.5 }).Width).toBeCloseTo(0.5, 1e-9)
			t.expect(CrosshairRig.lookFrom({ CrosshairLength = 16 }).Length).toBeCloseTo(2, 1e-9)
			t.expect(CrosshairRig.lookFrom({ CrosshairLength = 0 }).Length).toBe(0)
			t.expect(CrosshairRig.lookFrom({ CrosshairDot = 99 }).Dot).toBeCloseTo(10 / 3, 1e-9)
			t.expect(CrosshairRig.lookFrom({ CrosshairDot = -5 }).Dot).toBe(0)
			t.expect(CrosshairRig.lookFrom({ CrosshairDot = "big" :: any }).Dot).toBe(1)
			t.expect(CrosshairRig.lookFrom({ CrosshairDot = 0 / 0 }).Dot).toBe(1)
			local look = CrosshairRig.lookFrom({ CrosshairR = 0, CrosshairG = 128.4, CrosshairB = 300, CrosshairOutline = false, CrosshairOutlineT = 2 })
			t.expect(look.Color).toBe(Color3.fromRGB(0, 128, 255))
			t.expect(look.Outline).toBe(false)
			t.expect(look.OutlineT).toBe(1)
			t.expect(look.Custom).toBe(true)
			t.expect(CrosshairRig.lookFrom({ CrosshairOutline = "no" :: any }).Outline).toBe(true)
			t.expect(CrosshairRig.lookFrom({ CrosshairB = 254 }).Custom).toBe(true)
		end)
	end)

	t.describe("CrosshairRig at the default settings draws today's crosshair", function()
		-- (2026-10-28, old HUD cleanup stage 3) the per-class shapes are gone: every class draws NewCrossHair
		t.it("every class draws NewCrossHair at the design's spots and sizes in white; the charge ticks keep the default back layer (D23: the faint soft edge)", function()
			for _, style in ORDER do
				local b = settled(style, DEFAULTS)
				local view = b.Rig:Inspect()
				local rest: number = NEW.Classes[style].Rest
				for index, line in view.New.Lines do
					local signs = SIGNS[index]
					local item = part(b, "NewLine" .. line.Name)
					local centre, size = spot(item)
					local want = Vector2.new(signs[1] * NEW.Spread.X * rest + NEW.LineArt.X, signs[2] * NEW.Spread.Y * rest + NEW.LineArt.Y)
					local label = style .. " " .. line.Name
					t.expect(label .. " " .. tostring((centre - want).Magnitude < 0.01)).toBe(label .. " true")
					t.expect((size - Vector2.new(NEW.LineBox, NEW.LineBox)).Magnitude < 0.01).toBe(true)
					t.expect(item.ImageColor3).toBe(LOOK.White)
				end
				local _, dotSize = spot(part(b, "NewDot"))
				t.expect(dotSize.X).toBeCloseTo(NEW.DotBox, 0.01)
				t.expect(part(b, "NewDot").ImageColor3).toBe(LOOK.White)
				local _, ringSize = spot(part(b, "NewRing"))
				t.expect(ringSize.X).toBeCloseTo(NEW.RingBox, 0.01)
				close(b)
			end
			-- the sniper's charge ticks: white fronts over the faint soft edge, OutlineWidth wider each side
			local b = settled("Sniper", DEFAULTS)
			run(b, 0.05, { Charge = 0.5 })
			local tick, back = part(b, "NewTick1"), part(b, "NewTick1Back")
			t.expect(shown(tick) and shown(back)).toBe(true)
			t.expect(tick.BackgroundColor3).toBe(LOOK.White)
			t.expect(tick.BackgroundTransparency).toBeCloseTo(0, 1e-6)
			t.expect(back.BackgroundColor3).toBe(LOOK.Outline)
			t.expect(back.BackgroundTransparency).toBeCloseTo(edge(LOOK.OutlineTransparency), 1e-6)
			local _, size = spot(tick)
			local _, backSize = spot(back)
			t.expect(size.Y).toBeCloseTo(NEW.Ticks.Width, 1e-3)
			t.expect((backSize - size - Vector2.new(2 * OW, 2 * OW)).Magnitude < 1e-3).toBe(true)
			close(b)
		end)

		t.it("draws exactly the same parts with no settings, with every default applied, and with a source at its defaults", function()
			for _, style in ORDER do
				local plain = settled(style, nil)
				local given = settled(style, DEFAULTS)
				local followed = bench(style, { Settings = source(DEFAULTS) })
				run(followed, SETTLE)
				local base = snapshot(plain.Rig:Inspect().Root)
				sameSnapshot(t, base, snapshot(given.Rig:Inspect().Root), style .. " (defaults applied)")
				sameSnapshot(t, base, snapshot(followed.Rig:Inspect().Root), style .. " (a source at its defaults)")
				close(plain)
				close(given)
				close(followed)
			end
		end)
	end)

	t.describe("Crosshair settings restyle every class (the shapes stay)", function()
		-- (2026-10-28, old HUD cleanup stage 3) NewCrossHair's dot (one picture for every class)
		t.it("Dot scales NewCrossHair's dot for every class (x value / 3); 0 hides it and leaves the rest", function()
			for _, style in ORDER do
				local b = settled(style, { CrosshairDot = 6 })
				local _, size = spot(part(b, "NewDot"))
				t.expect(style .. " " .. string.format("%.2f", size.X)).toBe(style .. " " .. string.format("%.2f", NEW.DotBox * 2))
				b.Rig:ApplySettings({ CrosshairDot = 0 })
				run(b, DT)
				t.expect(shown(part(b, "NewDot"))).toBe(false)
				t.expect(shown(part(b, "NewLineTR"))).toBe(true)
				t.expect(shown(part(b, "NewRing"))).toBe(true)
				close(b)
			end
		end)

		-- (2026-10-28, old HUD cleanup stage 3) on NewCrossHair Bar Thickness only reaches the charge ticks (the ring, the
		-- dot and the lines have their strokes baked)
		t.it("Bar Thickness scales the sniper's and the rocket's charge ticks (x value / 3); 0 hides them; the ring, dot and lines stay", function()
			local plain = settled("Sniper", nil)
			local thick = settled("Sniper", { CrosshairWidth = 6 })
			run(plain, 0.05, { Charge = 0.5 })
			run(thick, 0.05, { Charge = 0.5 })
			local _, size = spot(part(thick, "NewTick1"))
			t.expect(size.Y).toBeCloseTo(NEW.Ticks.Width * 2, 1e-3)
			for _, name in { "NewRing", "NewDot", "NewLineTL", "NewLineTR", "NewLineBR", "NewLineBL" } do
				local _, plainSize = spot(part(plain, name))
				local _, thickSize = spot(part(thick, name))
				t.expect(name .. " " .. tostring((plainSize - thickSize).Magnitude < 1e-6)).toBe(name .. " true")
			end
			thick.Rig:ApplySettings({ CrosshairWidth = 0 })
			run(thick, DT)
			t.expect(shown(part(thick, "NewTick1"))).toBe(false)
			t.expect(shown(part(thick, "NewTick1Back"))).toBe(false)
			t.expect(shown(part(thick, "NewRing"))).toBe(true)
			t.expect(shown(part(thick, "NewDot"))).toBe(true)
			close(plain)
			close(thick)
			-- the rocket's re-arm ticks too
			local rocket = settled("Explosive", { CrosshairWidth = 6 })
			run(rocket, 0.2, { Ammo = 0 })
			run(rocket, 0.1, { Ammo = 1 })
			t.expect(shown(part(rocket, "NewTick1"))).toBe(true)
			local _, rocketSize = spot(part(rocket, "NewTick1"))
			t.expect(rocketSize.Y).toBeCloseTo(NEW.Ticks.Width * 2, 1e-3)
			close(rocket)
		end)

		-- (2026-10-28, old HUD cleanup stage 3) NewCrossHair's lines: each picture scales about its spot (the per-class bars
		-- grew outward)
		t.it("Bar Length scales NewCrossHair's four lines for every class (x value / 8, about their spots); 0 hides them and leaves the ring and dot", function()
			for _, style in ORDER do
				local plain = settled(style, nil)
				local long = settled(style, { CrosshairLength = 16 })
				for _, key in { "TL", "TR", "BR", "BL" } do
					local name = "NewLine" .. key
					local at, size = spot(part(plain, name))
					local longAt, longSize = spot(part(long, name))
					local label = style .. " " .. name
					t.expect(label .. " " .. string.format("%.2f", longSize.X)).toBe(label .. " " .. string.format("%.2f", size.X * 2))
					t.expect(label .. " " .. tostring((longAt - at).Magnitude < 0.01)).toBe(label .. " true") -- the spot stays
				end
				long.Rig:ApplySettings({ CrosshairLength = 0 })
				run(long, DT)
				t.expect(anyShown(long.Rig:Inspect().Root, "NewLine")).toBe(false)
				t.expect(shown(part(long, "NewRing"))).toBe(true)
				t.expect(shown(part(long, "NewDot"))).toBe(true)
				close(plain)
				close(long)
			end
		end)

		t.it("Red / Green / Blue colour NewCrossHair for every class; the hostile red still mixes in; the charge ticks fill in it over their dark back", function()
			local custom = Color3.fromRGB(0, 200, 90)
			for _, style in ORDER do
				local b = settled(style, { CrosshairR = 0, CrosshairG = 200, CrosshairB = 90 })
				for _, name in { "NewRing", "NewDot", "NewLineTL", "NewLineBR" } do
					t.expect(style .. " " .. name .. " " .. tostring(part(b, name).ImageColor3 == custom)).toBe(style .. " " .. name .. " true")
				end
				run(b, 0.3, { Hostile = true })
				t.expect(colorNear(part(b, "NewDot").ImageColor3, LOOK.Hostile, 0.02)).toBe(true)
				run(b, 0.4, { Hostile = false })
				t.expect(colorNear(part(b, "NewDot").ImageColor3, custom, 0.01)).toBe(true)
				close(b)
			end
			-- the sniper's charge ticks fill in the same colour; their back layer stays dark
			local b = settled("Sniper", { CrosshairR = 0, CrosshairG = 200, CrosshairB = 90 })
			run(b, 0.05, { Charge = 0.5 })
			t.expect(shown(part(b, "NewTick8"))).toBe(true)
			t.expect(part(b, "NewTick8").BackgroundColor3).toBe(custom)
			t.expect(part(b, "NewTick8Back").BackgroundColor3).toBe(LOOK.Outline)
			close(b)
		end)

		-- (2026-10-28, old HUD cleanup stage 3) NewCrossHair's only back layers are its charge ticks' (the pictures' dark
		-- edge is baked; the per-class rings and hit ticks are gone)
		t.it("Stroke off hides the charge ticks' back layers (the sniper's and the rocket's); Stroke Transparency sets theirs", function()
			for _, style in { "Sniper", "Explosive" } do
				local b = settled(style, { CrosshairOutline = false })
				if style == "Sniper" then
					run(b, 0.05, { Charge = 0.5 })
				else
					run(b, 0.2, { Ammo = 0 })
					run(b, 0.1, { Ammo = 1 })
				end
				local backs, fronts = 0, 0
				for _, item in b.Rig:Inspect().Root:GetChildren() do
					if item:IsA("GuiObject") and item.Visible then
						if string.sub(item.Name, -4) == "Back" then
							backs += 1
						else
							fronts += 1
						end
					end
				end
				t.expect(style .. " backs shown: " .. backs).toBe(style .. " backs shown: 0")
				t.expect(fronts > 0).toBe(true)
				t.expect(shown(part(b, "NewTick1"))).toBe(true)
				-- on again at 0.5
				b.Rig:ApplySettings({ CrosshairOutline = true, CrosshairOutlineT = 0.5 })
				run(b, DT)
				t.expect(shown(part(b, "NewTick1Back"))).toBe(true)
				t.expect(part(b, "NewTick1Back").BackgroundTransparency).toBeCloseTo(edge(0.5), 1e-4)
				b.Rig:ApplySettings({ CrosshairOutlineT = 1 })
				run(b, DT)
				t.expect(part(b, "NewTick1Back").BackgroundTransparency).toBeCloseTo(1, 1e-4)
				b.Rig:ApplySettings({ CrosshairOutlineT = 0 })
				run(b, DT)
				t.expect(part(b, "NewTick1Back").BackgroundTransparency).toBeCloseTo(0, 1e-4)
				close(b)
			end
		end)

		t.it("draws every class through its states at the extremes (all 0, all max) without errors", function()
			local extremes = {
				{ CrosshairDot = 0, CrosshairWidth = 0, CrosshairLength = 0, CrosshairR = 0, CrosshairG = 0, CrosshairB = 0, CrosshairOutline = false, CrosshairOutlineT = 0 },
				{ CrosshairDot = 10, CrosshairWidth = 10, CrosshairLength = 30, CrosshairR = 255, CrosshairG = 0, CrosshairB = 255, CrosshairOutline = true, CrosshairOutlineT = 1 },
			}
			for _, values in extremes do
				for _, style in ORDER do
					local ok, err = pcall(function()
						local b = settled(style, values)
						b.Rig:Shot(b.Now)
						run(b, 0.1, { Spread = (b.Input.Spread :: number) + 4, Hostile = true })
						run(b, 0.1, { Charge = 1, Zoom = 1 })
						run(b, 0.1, { Charge = 0, Zoom = 0, Reloading = true, Ammo = 0 })
						run(b, 0.2, { Reloading = false, Ammo = 30, Lateral = 1, Squid = true })
						b.Rig:Hit(b.Now, "kill")
						run(b, 0.2, { Squid = false, Lateral = 0 })
						b.Rig:Render(b.Now, true)
						close(b)
					end)
					t.expect(if ok then "drawn" else style .. ": " .. tostring(err)).toBe("drawn")
				end
			end
		end)
	end)

	t.describe("CrosshairRig follows the settings", function()
		t.it("reads a source at once, follows its Changed for Crosshair keys only, and lets go on Destroy", function()
			local settings = source({ CrosshairDot = 6 })
			local b = bench("Rifle", { Settings = settings })
			t.expect(b.Rig:Inspect().Look.Dot).toBeCloseTo(2, 1e-9)
			settings.Values.CrosshairDot = 9
			settings.Changed:Fire("CrosshairDot", 9)
			t.expect(b.Rig:Inspect().Look.Dot).toBeCloseTo(3, 1e-9)
			run(b, SETTLE)
			local _, dotSize = spot(part(b, "NewDot"))
			t.expect(dotSize.X).toBeCloseTo(NEW.DotBox * 3, 0.01) -- (2026-10-28) NewCrossHair's dot (its pop's tail: +0.002 px at x3)
			settings.Values.CrosshairWidth = 6
			settings.Changed:Fire("MasterVolume", 0.5) -- not a crosshair key: nothing re-read
			t.expect(b.Rig:Inspect().Look.Width).toBe(1)
			settings.Changed:Fire("CrosshairWidth", 6)
			t.expect(b.Rig:Inspect().Look.Width).toBeCloseTo(2, 1e-9)
			close(b)
			local ok = pcall(function()
				settings.Changed:Fire("CrosshairDot", 3)
			end)
			t.expect(ok).toBe(true)
		end)

		t.it("binds no SettingsController in Edit mode (the defaults); Settings = false binds nothing", function()
			if not RunService:IsRunning() then
				t.expect(CrosshairRig.liveSettings()).toBeNil()
			end
			local b = bench("Rifle", { Settings = false })
			t.expect(b.Rig:Inspect().Look.Custom).toBe(false)
			b.Rig:ApplySettings({ CrosshairDot = 6 })
			t.expect(b.Rig:Inspect().Look.Dot).toBeCloseTo(2, 1e-9)
			close(b)
		end)

		t.it("the switch: UseSettings = false on the Crosshair box keeps today's look; the place's module switch is on", function()
			t.expect(Screens.CrosshairRig:GetAttribute("UseSettings") ~= false).toBe(true)
			local b = bench("Rifle")
			b.Crosshair:SetAttribute("UseSettings", false)
			b.Rig:ApplySettings({ CrosshairDot = 9, CrosshairR = 0 })
			t.expect(b.Rig:Inspect().Look.Custom).toBe(false)
			run(b, SETTLE)
			local _, dotSize = spot(part(b, "NewDot"))
			t.expect(dotSize.X).toBeCloseTo(NEW.DotBox, 1e-3) -- (2026-10-28) NewCrossHair's dot at the design's size
			t.expect(part(b, "NewDot").ImageColor3).toBe(LOOK.White)
			b.Crosshair:SetAttribute("UseSettings", nil)
			b.Rig:ApplySettings({ CrosshairDot = 9, CrosshairR = 0 })
			t.expect(b.Rig:Inspect().Look.Custom).toBe(true)
			close(b)
		end)
	end)

	t.describe("CrosshairPreview (the Settings panel's info box)", function()
		-- (2026-10-28, old HUD cleanup stage 3) NewCrossHair, the match's only crosshair: no template is read any more
		t.it("draws NewCrossHair idle and centred in a detached frame (Rifle by default, no bloom / tilt / gauge / land)", function()
			local host, frame = previewFrame()
			local preview = CrosshairPreview.new(frame, { Settings = false })
			local holder = frame:FindFirstChild("CrosshairPreview") :: Frame?
			t.expect(holder).never.toBeNil()
			local view = preview:Inspect()
			t.expect(view.Holder).toBe(holder)
			t.expect(view.Root.Parent).toBe(holder)
			t.expect(view.Root.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
			t.expect(view.Root.Position).toBe(UDim2.fromScale(0.5, 0.5))
			t.expect(view.Style).toBe("Rifle")
			t.expect(view.Arms).toBeCloseTo(0, 1e-6)
			t.expect(view.Tilt).toBe(0)
			t.expect(view.Hostile).toBe(0)
			t.expect(view.Gauge.Shown).toBe(false)
			t.expect(anyShown(view.Root, "Arc")).toBe(false) -- no gauge
			t.expect(view.Pop).toBe(1)
			t.expect(view.Look.Custom).toBe(false)
			newIdle(t, view, NEW.Classes.Rifle.Rest)
			-- stage 1's template rule is gone: nothing read, nothing carried
			t.expect(if holder ~= nil then holder:GetAttribute("CrosshairStyle") else "no holder").toBeNil()
			t.expect(view.CrosshairStyle).toBeNil()
			t.expect((CrosshairPreview :: any).matchStyle).toBeNil()
			t.expect((CrosshairPreview :: any).FallbackStyle).toBeNil()
			preview:Destroy()
			host:Destroy()
		end)

		t.it("Apply changes only the keys given; a source's Changed redraws by itself; Apply() re-reads the source", function()
			-- (2026-10-28) on NewCrossHair: Dot x the dot, Length x the lines, the colour (Bar Thickness and the Stroke rows
			-- only reach the sniper's / rocket's charge ticks, which an idle preview never shows)
			local host, frame = previewFrame()
			local preview = CrosshairPreview.new(frame, { Settings = false })
			local function size(name: string): number
				local _, s = spot(preview:Inspect().Root:FindFirstChild(name))
				return s.X
			end
			preview:Apply({ CrosshairDot = 6 })
			t.expect(size("NewDot")).toBeCloseTo(NEW.DotBox * 2, 1e-3)
			preview:Apply({ CrosshairR = 0, MasterVolume = 0 })
			t.expect(size("NewDot")).toBeCloseTo(NEW.DotBox * 2, 1e-3) -- kept
			t.expect(preview:Inspect().Root:FindFirstChild("NewDot").ImageColor3).toBe(Color3.fromRGB(0, 255, 255))
			t.expect(preview:Inspect().Root:FindFirstChild("NewLineTR").ImageColor3).toBe(Color3.fromRGB(0, 255, 255))
			t.expect(preview:Inspect().Values.MasterVolume).toBeNil()
			preview:Destroy()
			local settings = source({ CrosshairLength = 16 })
			preview = CrosshairPreview.new(frame, { Settings = settings })
			t.expect(size("NewLineTR")).toBeCloseTo(NEW.LineBox * 2, 1e-3)
			settings.Values.CrosshairG = 0
			settings.Changed:Fire("CrosshairG", 0)
			t.expect(preview:Inspect().Root:FindFirstChild("NewRing").ImageColor3).toBe(Color3.fromRGB(255, 0, 255))
			preview:Apply({ CrosshairLength = 8 }) -- a drag value
			t.expect(size("NewLineTR")).toBeCloseTo(NEW.LineBox, 1e-3)
			preview:Apply() -- back to the source's values
			t.expect(size("NewLineTR")).toBeCloseTo(NEW.LineBox * 2, 1e-3)
			t.expect(preview:Inspect().Root:FindFirstChild("NewRing").ImageColor3).toBe(Color3.fromRGB(255, 0, 255))
			preview:Destroy()
			local ok = pcall(function()
				settings.Changed:Fire("CrosshairDot", 5)
			end)
			t.expect(ok).toBe(true)
			t.expect(frame:FindFirstChild("CrosshairPreview")).toBeNil()
			host:Destroy()
		end)

		t.it("SetStyle on NewCrossHair moves the lines to each class's rest at once (no ease, no swing-in); unknown names fall back on the Rifle", function()
			local host, frame = previewFrame()
			local preview = CrosshairPreview.new(frame, { Style = "Sniper", Settings = false })
			t.expect(preview:Inspect().Style).toBe("Sniper")
			newIdle(t, preview:Inspect(), NEW.Classes.Sniper.Rest)
			for _, style in ORDER do
				preview:SetStyle(style)
				local view = preview:Inspect()
				t.expect(view.Style).toBe(style)
				t.expect(view.Arms).toBeCloseTo(0, 1e-6)
				t.expect(view.New ~= nil and math.abs(view.New.Rest - NEW.Classes[style].Rest) < 1e-6).toBe(true)
				newIdle(t, view, NEW.Classes[style].Rest)
			end
			preview:SetStyle("NoSuchStyle")
			t.expect(preview:Inspect().Style).toBe("Rifle")
			newIdle(t, preview:Inspect(), NEW.Classes.Rifle.Rest)
			preview:Destroy()
			host:Destroy()
		end)

		t.it("Pop starts at x1.25 (tweening back to 1); Destroy twice is safe", function()
			local host, frame = previewFrame()
			local preview = CrosshairPreview.new(frame, { Settings = false })
			preview:Pop()
			t.expect(preview:Inspect().Pop).toBeCloseTo(1.25, 1e-6)
			preview:Pop()
			t.expect(preview:Inspect().Pop).toBeCloseTo(1.25, 1e-6)
			preview:Destroy()
			preview:Destroy()
			preview:Pop()
			preview:Apply({ CrosshairDot = 1 })
			host:Destroy()
		end)

		t.it("sizes the crosshair at match size: the 200 px design box = 200 / 269.76 of the frame's height, without its UIScales", function()
			t.expect(CrosshairPreview.boxFor(269.76) :: any).toBeCloseTo(200, 1e-6)
			t.expect(CrosshairPreview.boxFor(539.52) :: any).toBeCloseTo(400, 1e-6)
			t.expect(CrosshairPreview.boxFor(100, 50) :: any).toBeCloseTo(400, 1e-6)
			t.expect(CrosshairPreview.boxFor(269.76, nil, 1.5) :: any).toBeCloseTo(300, 1e-6)
			t.expect(CrosshairPreview.boxFor(0)).toBeNil()
			local host, frame = previewFrame()
			local outer = Instance.new("UIScale")
			outer.Scale = 2
			outer.Parent = frame
			local inner = Instance.new("Frame")
			inner.Parent = frame
			local innerScale = Instance.new("UIScale")
			innerScale.Scale = 0.25
			innerScale.Parent = inner
			t.expect(CrosshairPreview.uiScaleOf(inner)).toBeCloseTo(0.5, 1e-6)
			t.expect(CrosshairPreview.uiScaleOf(frame)).toBeCloseTo(2, 1e-6)
			-- a detached frame has no size yet: the rig draws at x1
			local preview = CrosshairPreview.new(inner, { Settings = false })
			t.expect(preview:Inspect().Scale).toBeCloseTo(1, 1e-6)
			preview:Destroy()
			host:Destroy()
		end)
	end)
end
