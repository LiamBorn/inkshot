# settings-crosshair (2026-10-15): the CrosshairRig hunks. Applies them (each old string must match exactly once, in
# order) to before/CrosshairRig.lua -> new/CrosshairRig.lua and writes new/rig_hunks.json (the same hunks, for multi_edit).
import json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

HUNKS = [
# H1 header
("""	CrosshairRig.Sim is the pure state (specs step it directly).
	Owner: crosshair redesign session (2026-10-12).
]]""",
"""	CrosshairRig.Sim is the pure state (specs step it directly).
	Owner: crosshair redesign session (2026-10-12).

	(2026-10-15, InkShot Settings: reference/settings_inkshot/build/crosshair/CHANGES.md) The player's crosshair settings
	(SettingsConfig Crosshair*) restyle every class and keep its shape: Dot -> every dot x (value / 3), Bar Thickness ->
	every line / ring width x (value / 3), Bar Length -> the cross styles' bars x (value / 8) (they grow outward: the gap
	stays), Red / Green / Blue -> the base colour (the hostile and splat reds still mix from it), Stroke -> the navy back
	layer (off = hidden) and its transparency. A 0 hides that part; the defaults draw today's crosshair exactly. A rig in a
	running client follows SettingsController by itself (GetValue + Changed); options.Settings gives it another source,
	or false for none (ApplySettings only: the Settings panel's CrosshairPreview). The hit ticks keep their sizes and
	colours (they follow the Stroke setting); the ink gauge keeps its own look.
	Switch: attribute UseSettings = false on this module (or on the Crosshair box) = today's fixed look.
]]"""),
# H2 requires
("""local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
""",
"""local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
"""),
# H3 StepInput.Style
("""	WeaponId: string?,
	Spread: number?,""",
"""	WeaponId: string?,
	Style: string?, -- (2026-10-15) forces a class (the Settings panel's CrosshairPreview); nil = the weapon's
	Spread: number?,"""),
# H4 Sim.step: the forced class
("""	local weaponId = input.WeaponId
	local style = styleFor(weaponId)
""",
"""	local weaponId = input.WeaponId
	local forced = input.Style -- (2026-10-15) the Settings panel's preview picks the class itself
	local style = if forced ~= nil and STYLES[forced] ~= nil then forced else styleFor(weaponId)
"""),
# H5 the settings section
("""	return s.Gap + s.Pop + kick
end
""",
"""	return s.Gap + s.Pop + kick
end

------------------------------------------------------------------------------------------------
-- (2026-10-15, InkShot Settings) The player's crosshair settings -> the look every class draws with
------------------------------------------------------------------------------------------------

-- The Settings fields the rig reads (SettingsConfig.Fields; FALLBACK keeps today's look if a field is missing there).
local SETTING_KEYS = { "CrosshairDot", "CrosshairWidth", "CrosshairLength", "CrosshairR", "CrosshairG", "CrosshairB", "CrosshairOutline", "CrosshairOutlineT" }
local FALLBACK: { [string]: any } = {
	CrosshairDot = { Default = 3, Min = 0, Max = 10 },
	CrosshairWidth = { Default = 3, Min = 0, Max = 10 },
	CrosshairLength = { Default = 8, Min = 0, Max = 30 },
	CrosshairR = { Default = 255, Min = 0, Max = 255 },
	CrosshairG = { Default = 255, Min = 0, Max = 255 },
	CrosshairB = { Default = 255, Min = 0, Max = 255 },
	CrosshairOutline = { Default = true },
	CrosshairOutlineT = { Default = LOOK.OutlineTransparency, Min = 0, Max = 1 },
}
local IS_SETTING: { [string]: boolean } = {}
for _, key in SETTING_KEYS do
	IS_SETTING[key] = true
end

-- Dot / Width / Length: x each class's own numbers (1 = today); Color: replaces LOOK.White; Outline / OutlineT: the navy
-- back layer shown and its transparency at full alpha; Custom: some value differs from its default.
export type Look = { Dot: number, Width: number, Length: number, Color: Color3, Outline: boolean, OutlineT: number, Custom: boolean }

local function fieldSpec(key: string): any
	local fields: any = SettingsConfig.Fields
	local spec = if type(fields) == "table" then fields[key] else nil
	return if type(spec) == "table" and spec.Default ~= nil then spec else FALLBACK[key]
end

-- A number setting clamped into its range (its default when missing or not a number), and that default.
local function numberSetting(values: { [string]: any }?, key: string): (number, number)
	local spec = fieldSpec(key)
	local default: number = if type(spec.Default) == "number" then spec.Default else FALLBACK[key].Default
	local value = if values ~= nil then values[key] else nil
	if type(value) ~= "number" or value ~= value then
		value = default
	end
	return clamp(value, spec.Min or -math.huge, spec.Max or math.huge), default
end

local function factor(value: number, default: number): number
	return if value == default then 1 elseif default > 0 then value / default else 1
end

-- The look for these Crosshair* values (nil or a missing key = its default; the defaults = today's crosshair).
local function lookFrom(values: { [string]: any }?): Look
	local dot, dotDefault = numberSetting(values, "CrosshairDot")
	local width, widthDefault = numberSetting(values, "CrosshairWidth")
	local length, lengthDefault = numberSetting(values, "CrosshairLength")
	local r, rDefault = numberSetting(values, "CrosshairR")
	local g, gDefault = numberSetting(values, "CrosshairG")
	local b, bDefault = numberSetting(values, "CrosshairB")
	local outlineT, outlineTDefault = numberSetting(values, "CrosshairOutlineT")
	local outlineDefault = fieldSpec("CrosshairOutline").Default ~= false
	local given = if values ~= nil then values.CrosshairOutline else nil
	local outline = if type(given) == "boolean" then given else outlineDefault
	r, g, b = math.floor(r + 0.5), math.floor(g + 0.5), math.floor(b + 0.5)
	local white = r == 255 and g == 255 and b == 255
	return {
		Dot = factor(dot, dotDefault),
		Width = factor(width, widthDefault),
		Length = factor(length, lengthDefault),
		Color = if white then LOOK.White else Color3.fromRGB(r, g, b),
		Outline = outline,
		OutlineT = outlineT,
		Custom = dot ~= dotDefault
			or width ~= widthDefault
			or length ~= lengthDefault
			or r ~= rDefault
			or g ~= gDefault
			or b ~= bDefault
			or outline ~= outlineDefault
			or outlineT ~= outlineTDefault,
	}
end

local DEFAULT_LOOK = lookFrom(nil)

-- The switch: UseSettings = false on this module or on the Crosshair box = today's fixed look (the settings are ignored).
local function settingsOn(crosshair: Instance?): boolean
	if script:GetAttribute("UseSettings") == false then
		return false
	end
	return crosshair == nil or crosshair:GetAttribute("UseSettings") ~= false
end

-- The client's SettingsController in a running game (nil in Edit mode, on the server, or when it can't be loaded).
local function liveSettings(): any
	if not RunService:IsRunning() or not RunService:IsClient() then
		return nil
	end
	local controllers = script:FindFirstAncestor("Controllers")
	local module = if controllers ~= nil then controllers:FindFirstChild("SettingsController") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, controller = pcall(function(): any
		return require(module :: any)
	end)
	return if ok and type(controller) == "table" and type(controller.GetValue) == "function" then controller else nil
end

-- The Crosshair* values of a settings source (its GetValue per key; a key it doesn't know keeps its default).
local function readSettings(source: any): { [string]: any }
	local values = {}
	for _, key in SETTING_KEYS do
		local ok, value = pcall(source.GetValue, source, key)
		if ok then
			values[key] = value
		end
	end
	return values
end
"""),
# H6 exports
("""CrosshairRig.minSpread = minSpread
""",
"""CrosshairRig.minSpread = minSpread
CrosshairRig.lookFrom = lookFrom -- (2026-10-15, InkShot Settings)
CrosshairRig.SettingKeys = SETTING_KEYS
CrosshairRig.DefaultLook = DEFAULT_LOOK
CrosshairRig.liveSettings = liveSettings -- (the Settings panel's CrosshairPreview reads the same source)
CrosshairRig.readSettings = readSettings
"""),
# H7 RigData fields
("""	_visible: boolean,
	_destroyed: boolean,
}""",
"""	_visible: boolean,
	_destroyed: boolean,
	_look: Look, -- (2026-10-15, InkShot Settings) the player's crosshair settings
	_boxSize: number?, -- (2026-10-15) the box's px when set (the Settings panel's preview), else its AbsoluteSize
	_settingsConnection: any,
}"""),
# H8 Options
("""export type Rig = typeof(setmetatable({} :: RigData, CrosshairRig))
""",
"""export type Rig = typeof(setmetatable({} :: RigData, CrosshairRig))

-- (2026-10-15, InkShot Settings) Settings: a settings source (GetValue + Changed); nil = SettingsController in a running
-- client (none in Edit mode); false = none (ApplySettings only).
export type Options = { Settings: any? }
"""),
# H9 new() signature
("""function CrosshairRig.new(crosshair: GuiObject): Rig
""",
"""function CrosshairRig.new(crosshair: GuiObject, options: Options?): Rig
"""),
# H10 data init
("""		_visible = true,
		_destroyed = false,
	}""",
"""		_visible = true,
		_destroyed = false,
		_look = DEFAULT_LOOK,
		_boxSize = nil,
		_settingsConnection = nil,
	}"""),
# H11 end of new(): bind the settings
("""	root.Parent = crosshair
	return setmetatable(data, CrosshairRig) :: any
end
""",
"""	root.Parent = crosshair
	local rig: Rig = setmetatable(data, CrosshairRig) :: any
	-- (2026-10-15, InkShot Settings) the player's crosshair settings: options.Settings, else SettingsController in a
	-- running client; false = none
	local source: any = if options ~= nil then options.Settings else nil
	if source == nil then
		source = liveSettings()
	end
	if type(source) == "table" then
		rig:BindSettings(source)
	end
	return rig
end
"""),
# H12 the settings methods
("""	self._red = clamp(red, 0, 1)
end
""",
"""	self._red = clamp(red, 0, 1)
end

-- (2026-10-15, InkShot Settings) The look from these Crosshair* values (nil = the defaults = today's crosshair), drawn by
-- the next Render. While the UseSettings switch is off it stays today's look.
function CrosshairRig.ApplySettings(self: Rig, values: { [string]: any }?)
	self._look = if settingsOn(self._crosshair) then lookFrom(values) else DEFAULT_LOOK
end

-- Follows a settings source (GetValue + Changed(key, value)): its Crosshair* values now and after every change of one.
function CrosshairRig.BindSettings(self: Rig, source: any)
	if self._settingsConnection ~= nil then
		pcall(function()
			self._settingsConnection:Disconnect()
		end)
		self._settingsConnection = nil
	end
	self:ApplySettings(readSettings(source))
	local changed = source.Changed
	if type(changed) == "table" or typeof(changed) == "RBXScriptSignal" then
		local ok, connection = pcall(function(): any
			return changed:Connect(function(key: any)
				if type(key) == "string" and IS_SETTING[key] == true and not self._destroyed then
					self:ApplySettings(readSettings(source))
				end
			end)
		end)
		if ok then
			self._settingsConnection = connection
		end
	end
end

-- The box's size in px (the Settings panel's preview: its layout size without the ancestors' UIScales); nil = the box's
-- AbsoluteSize, as in a match.
function CrosshairRig.SetBoxSize(self: Rig, px: number?)
	self._boxSize = if type(px) == "number" and px == px and px > 0 then px else nil
end
"""),
# H13 Draw fields
("""	ArmAlpha: number,
	Color: Color3,
}""",
"""	ArmAlpha: number,
	Color: Color3,
	Back: boolean, -- (2026-10-15, InkShot Settings) the navy back layers are drawn (the Stroke setting)
	BackT: number, -- their transparency at full alpha (LOOK.OutlineTransparency by default)
}"""),
# H14 stroke
("""-- A stroke from its centre (x, y), along `angle` degrees, `len` long (end caps included) and `w` wide.
local function stroke(seg: Seg, d: Draw, x: number, y: number, len: number, w: number, angle: number, alpha: number, color: Color3?)
	local k = d.K
	local px, py = rotate(x * k, y * k, d.Tilt)
	local ow = LOOK.OutlineWidth
	local L, W = math.max(len * k, w * k), w * k
	local a = d.Alpha * alpha
	put(seg.Back, d.Frame, px, py, L + 2 * ow, W + 2 * ow, angle + d.Tilt, 1 - (1 - LOOK.OutlineTransparency) * a, nil, d.Still)
	put(seg.Front, d.Frame, px, py, L, W, angle + d.Tilt, 1 - a, color or d.Color, d.Still)
end""",
"""-- A stroke from its centre (x, y), along `angle` degrees, `len` long (end caps included) and `w` wide. (2026-10-15,
-- InkShot Settings) A 0 length or width draws nothing (the part hides); the back layer follows the Stroke setting.
local function stroke(seg: Seg, d: Draw, x: number, y: number, len: number, w: number, angle: number, alpha: number, color: Color3?)
	if len <= 0 or w <= 0 then
		return
	end
	local k = d.K
	local px, py = rotate(x * k, y * k, d.Tilt)
	local ow = LOOK.OutlineWidth
	local L, W = math.max(len * k, w * k), w * k
	local a = d.Alpha * alpha
	if d.Back then
		put(seg.Back, d.Frame, px, py, L + 2 * ow, W + 2 * ow, angle + d.Tilt, 1 - (1 - d.BackT) * a, nil, d.Still)
	end
	put(seg.Front, d.Frame, px, py, L, W, angle + d.Tilt, 1 - a, color or d.Color, d.Still)
end"""),
# H15 ring
("""-- A full ring of centre-line radius r and width w (UIStrokes draw outside a Frame's edge).
local function ring(self: RigData, key: string, d: Draw, r: number, w: number, alpha: number)
	local ringData = self._rings[key]
	local k = d.K
	local ow = LOOK.OutlineWidth
	local inner = math.max(0, r * k - w * k / 2)
	local a = d.Alpha * alpha
	local frontPart, backPart = ringData.Part, ringData.BackPart
	frontPart.Used, backPart.Used = d.Frame, d.Frame
	if not ringData.Front.Visible then
		ringData.Front.Visible = true
		ringData.Back.Visible = true
	end
""",
"""-- A full ring of centre-line radius r and width w (UIStrokes draw outside a Frame's edge). (2026-10-15, InkShot
-- Settings) A 0 width draws nothing; the back ring follows the Stroke setting.
local function ring(self: RigData, key: string, d: Draw, r: number, w: number, alpha: number)
	if w <= 0 then
		return
	end
	local ringData = self._rings[key]
	local k = d.K
	local ow = LOOK.OutlineWidth
	local inner = math.max(0, r * k - w * k / 2)
	local a = d.Alpha * alpha
	local frontPart, backPart = ringData.Part, ringData.BackPart
	frontPart.Used = d.Frame
	if not ringData.Front.Visible then
		ringData.Front.Visible = true
	end
	if d.Back then
		backPart.Used = d.Frame
		if not ringData.Back.Visible then
			ringData.Back.Visible = true
		end
	end
"""),
("""	if not d.Still and math.abs(frontPart.T - (1 - a)) > 0.004 then
		frontPart.T = 1 - a
		ringData.FrontStroke.Transparency = 1 - a
		ringData.BackStroke.Transparency = 1 - (1 - LOOK.OutlineTransparency) * a
	end
end""",
"""	if not d.Still then
		if math.abs(frontPart.T - (1 - a)) > 0.004 then
			frontPart.T = 1 - a
			ringData.FrontStroke.Transparency = 1 - a
		end
		local backT = 1 - (1 - d.BackT) * a
		if d.Back and math.abs(backPart.T - backT) > 0.004 then
			backPart.T = backT
			ringData.BackStroke.Transparency = backT
		end
	end
end"""),
# H16 drawStyle: the sizes
("""	local kind = st.Kind
	if kind == "Cross" then
		local dist = st.Rest + spread + kick
		for q = 0, 3 do
			local a = math.rad(q * 90)
			stroke(segs[q + 1], d, math.cos(a) * dist, math.sin(a) * dist, st.Len, st.Width, q * 90, d.ArmAlpha)
		end
		dot(segs[5], d, st.Dot, 1)
	elseif kind == "Arcs" then""",
"""	local kind = st.Kind
	-- (2026-10-15, InkShot Settings) the player's sizes: every dot, every line / ring width, the cross bars' length
	local look = self._look
	local width = st.Width * look.Width
	local dotSize = st.Dot * look.Dot
	if kind == "Cross" then
		-- the bars grow outward: their inner end (the gap) stays where it is today
		local len = st.Len * look.Length
		local dist = st.Rest + (len - st.Len) / 2 + spread + kick
		for q = 0, 3 do
			local a = math.rad(q * 90)
			stroke(segs[q + 1], d, math.cos(a) * dist, math.sin(a) * dist, len, width, q * 90, d.ArmAlpha)
		end
		dot(segs[5], d, dotSize, 1)
	elseif kind == "Arcs" then"""),
("""mid + st.Arc / 2, st.Width, d.ArmAlpha)
		end
		dot(segs[index], d, st.Dot, 1)""",
"""mid + st.Arc / 2, width, d.ArmAlpha)
		end
		dot(segs[index], d, dotSize, 1)"""),
("""base - half, base + half, st.Width, d.ArmAlpha)""",
"""base - half, base + half, width, d.ArmAlpha)"""),
("""		local tickLen = 2 * rr * math.sin(math.pi / count) * 0.6 + st.RingWidth * 0.5
""",
"""		local ringWidth = st.RingWidth * look.Width
		local tickLen = 2 * rr * math.sin(math.pi / count) * 0.6 + ringWidth * 0.5
"""),
("""tickLen, st.RingWidth, a + 90, 1, tickColor)
		end
		dot(segs[index + count], d, st.Dot, 1)""",
"""tickLen, ringWidth, a + 90, 1, tickColor)
		end
		dot(segs[index + count], d, dotSize, 1)"""),
("""		ring(self, "Explosive", d, r, st.Width, ringAlpha)""",
"""		ring(self, "Explosive", d, r, width, ringAlpha)"""),
("""st.Notch + st.Width, st.Width, a, ringAlpha)""",
"""st.Notch + width, width, a, ringAlpha)"""),
("""2 * ro * math.sin(halfArc) + st.DashWidth, st.DashWidth, m + 90""",
"""2 * ro * math.sin(halfArc) + st.DashWidth * look.Width, st.DashWidth * look.Width, m + 90"""),
("""		dot(segs[5 + st.Dashes], d, st.Dot, 1)""",
"""		dot(segs[5 + st.Dashes], d, dotSize, 1)"""),
("""		ring(self, "Shotgun", d, r, st.Width, d.ArmAlpha)""",
"""		ring(self, "Shotgun", d, r, width, d.ArmAlpha)"""),
("""			local c = r + st.TickGap + st.Tick / 2
			stroke(segs[q + 1], d, math.cos(rad) * c, math.sin(rad) * c, st.Tick + st.Width, st.Width, a, d.ArmAlpha)
		end
		dot(segs[5], d, st.Dot, 1)""",
"""			local c = r + st.TickGap + st.Tick / 2 + (width - st.Width) -- a thicker ring pushes its ticks out (same gap)
			stroke(segs[q + 1], d, math.cos(rad) * c, math.sin(rad) * c, st.Tick + width, width, a, d.ArmAlpha)
		end
		dot(segs[5], d, dotSize, 1)"""),
# H17 Render
("""	local box = self._crosshair.AbsoluteSize.X
""",
"""	local box = self._boxSize or self._crosshair.AbsoluteSize.X -- (2026-10-15) the Settings preview sets its own
"""),
("""	local color = LOOK.White:Lerp(LOOK.Hostile, s.Hostile)
""",
"""	local look = self._look -- (2026-10-15, InkShot Settings) the player's colour and stroke
	local color = look.Color:Lerp(LOOK.Hostile, s.Hostile)
"""),
("""		Color = color,
	}""",
"""		Color = color,
		Back = look.Outline,
		BackT = look.OutlineT,
	}"""),
# H18 Inspect
("""		Root = self._root,
	}""",
"""		Look = table.clone(self._look), -- (2026-10-15, InkShot Settings)
		Root = self._root,
	}"""),
# H19 Destroy
("""	self._destroyed = true
	self._root:Destroy()""",
"""	self._destroyed = true
	if self._settingsConnection ~= nil then
		pcall(function()
			self._settingsConnection:Disconnect()
		end)
		self._settingsConnection = nil
	end
	self._root:Destroy()"""),
# second pass (same day): UDim offsets are whole px (2.7 draws as 2), so a changed size keeps at least 1 design px
("""local function factor(value: number, default: number): number
	return if value == default then 1 elseif default > 0 then value / default else 1
end
""",
"""local function factor(value: number, default: number): number
	return if value == default then 1 elseif default > 0 then value / default else 1
end

-- A class's size x a setting's factor. Frame offsets are whole px (UDim offsets truncate: 2.7 draws as 2), so a changed
-- size keeps at least 1 design px unless its setting is 0 (hidden); at the default (factor 1) it is today's number.
local function sized(base: number, f: number): number
	return if f == 1 then base elseif f <= 0 then 0 else math.max(1, base * f)
end
"""),
("""	local width = st.Width * look.Width
	local dotSize = st.Dot * look.Dot
""",
"""	local width = sized(st.Width, look.Width)
	local dotSize = sized(st.Dot, look.Dot)
"""),
("""		local len = st.Len * look.Length
""",
"""		local len = sized(st.Len, look.Length)
"""),
("""		local ringWidth = st.RingWidth * look.Width
""",
"""		local ringWidth = sized(st.RingWidth, look.Width)
"""),
("""			local halfArc = math.rad(st.DashArc / 2)
""",
"""			local halfArc = math.rad(st.DashArc / 2)
			local dashWidth = sized(st.DashWidth, look.Width)
"""),
("""2 * ro * math.sin(halfArc) + st.DashWidth * look.Width, st.DashWidth * look.Width, m + 90""",
"""2 * ro * math.sin(halfArc) + dashWidth, dashWidth, m + 90"""),

]


def main():
    src = open(os.path.join(ROOT, "before", "CrosshairRig.lua"), encoding="utf-8", newline="").read()
    for i, (old, new) in enumerate(HUNKS):
        n = src.count(old)
        if n != 1:
            sys.exit("hunk %d matches %d times: %r" % (i, n, old[:80]))
        src = src.replace(old, new)
    open(os.path.join(ROOT, "new", "CrosshairRig.lua"), "w", encoding="utf-8", newline="").write(src)
    json.dump([{"old_string": o, "new_string": n} for o, n in HUNKS], open(os.path.join(ROOT, "new", "rig_hunks.json"), "w"), indent=1)
    h = 0
    for b in src.encode("utf-8"):
        h = (h * 31 + b) % 4294967296
    print("ok", len(HUNKS), "hunks; new length", len(src.encode("utf-8")), "checksum", h)


main()
