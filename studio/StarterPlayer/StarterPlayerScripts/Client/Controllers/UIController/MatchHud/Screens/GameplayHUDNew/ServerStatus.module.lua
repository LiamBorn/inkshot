--!strict
--[[
	GameplayHUDNew.ServerStatus (2026-11-09; the user: "Look "GameplayShowcase" and reimport & implement ... 4. Server Status",
	"Tween, Animate, and add effects to these frames", "Make sure its scaled correctly for all devices"; record
	reference/gameplay_showcase/build/CHANGES.md) - the Figma Server Status row (GameplayShowcase 1785:38 > 1903:156) on the match
	HUD: region, pin, ping, FPS, version, right-aligned at the top right above the kill counter. GameplayHUDNew makes one when
	the template has Screen.ServerStatus, and hides the old bottom line ("v12544 (BETA) - United States - 31ms") then.

	The values and colours are the lobby's status row (LobbyScreen.HudCorner M13, D9-D12), the same Figma frame: #C9CBCF at 55 %,
	FPS #1FB24A at 75 %; FPS green >= 50 / yellow 30-49 / red < 30; ping grey < 150 ms / yellow < 250 / red; ping every 1 s
	(GetNetworkPing), FPS averaged over 1 s; region = ReplicatedStorage attribute ServerRegion, else your country's name;
	"Version " .. game.PlaceVersion, then the Root's VersionSuffix attribute (the template: " (BETA)", from the old line).

	Layout: the row is measured from its words, right to left from the Root's right edge (Version |14| FPS |10| ping |22| pin |11|
	region). The Root is the kill counter's box and sits straight above it, so their right edges agree on every screen shape;
	the row runs out of the box's left side (nothing clips it). Phones (frame.Device "Touch", unless Root.PhoneCompact = false):
	ping + FPS only, x1.5 (ServerStatus.PhoneScale) from the box's top right corner. A pad and PC: the whole row.

	Motion (a function of the clock, no TweenService; transparencies are never written, so the HUD's own show / hide fade stays
	in charge):
	  S1 the HUD's Mode beat (HudMotion:Since): right to left, each item slides 40 px in from the right and pops (0.32 s,
	     0.05 s apart); the pin drops in from 12 px up with a little bounce
	  S2 a value crossing a level (FPS / ping good -> warn -> bad and back): its colour eases over about 0.2 s and it pops x1.18
	  S3 while a value is in the red it pulses (x1.06, 1.2 Hz) so a bad connection is noticed

		ServerStatus.new(options) -> ServerStatus     options { Root, Motion?, Country?, Live? } (Live = false: specs feed SetStats)
		:Step(frame)                                  frame { Now, Dt, Device }
		:SetStats({ PingMs?, Fps?, Region? })         :Frame() -> GuiObject      :Inspect()
	Pure (specs): fpsLevel, pingLevel, fpsText, pingText, versionText, regionText, layout, deviceScale, popCurve, Gaps, W, H
	(2026-11-18, FinalV5 D29; reference/gameplay_ui_build/hud/CHANGES.md) the words are measured in their labels' own font
	when it has an Enum.Font (Luckiest Guy on FinalV5); Montserrat ExtraBold (FinalV4) has none: MontserratBold, as before.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local ServerStatus = {}
ServerStatus.__index = ServerStatus

local RUNTIME = "HudNewRuntime" -- GameplayHUDNew.Destroy removes what carries it

ServerStatus.W, ServerStatus.H = 241, 26 -- the Root in design px (the kill counter's width: their right edges stay together)
ServerStatus.Gaps = table.freeze({ Version = 14, Fps = 10, Ping = 22, Pin = 11 }) -- HudCorner's, right to left
ServerStatus.PinW = 15 -- the pin's drawn width
ServerStatus.PhoneScale = 1.5 -- as the lobby's status row on a phone
ServerStatus.Colors = table.freeze({
	Grey = Color3.fromRGB(201, 203, 207),
	Green = Color3.fromRGB(31, 178, 74),
	Yellow = Color3.fromRGB(255, 196, 40),
	Red = Color3.fromRGB(255, 90, 72),
})

-- each text: its label's name, its TextSize (Figma px x1.219) and its middle in the 26 px tall box, as drawn
local TEXTS = table.freeze({
	Version = table.freeze({ Name = "Version", Ts = 22.9, Y = 14.4, Order = 0 }),
	Fps = table.freeze({ Name = "FPS", Ts = 25.7, Y = 12.8, Order = 1 }),
	Ping = table.freeze({ Name = "Ping", Ts = 25.7, Y = 12.8, Order = 2 }),
	Region = table.freeze({ Name = "Region", Ts = 19.9, Y = 11.9, Order = 4 }),
})
local PIN_ORDER = 3
local PIN_Y = 14.5
local INTRO_SLIDE, INTRO_LENGTH, INTRO_STAGGER, INTRO_DELAY = 40, 0.32, 0.05, 0.05
local PIN_DROP = 12
local LEVEL_POP, LEVEL_POP_LENGTH = 1.18, 0.24
local RED_PULSE, RED_HZ = 0.06, 1.2

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function finite(x: any): number?
	return if type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge then x else nil
end
local function outBack(u: number, s: number?): number
	local k = s or 1.70158
	local v = u - 1
	return 1 + (k + 1) * v * v * v + k * v * v
end
local function outBounce(u: number): number
	if u < 1 / 2.75 then
		return 7.5625 * u * u
	elseif u < 2 / 2.75 then
		local v = u - 1.5 / 2.75
		return 7.5625 * v * v + 0.75
	elseif u < 2.5 / 2.75 then
		local v = u - 2.25 / 2.75
		return 7.5625 * v * v + 0.9375
	end
	local v = u - 2.625 / 2.75
	return 7.5625 * v * v + 0.984375
end

function ServerStatus.fpsLevel(fps: number): string
	if fps >= 50 then
		return "Good"
	elseif fps >= 30 then
		return "Warn"
	end
	return "Bad"
end

function ServerStatus.pingLevel(ms: number): string
	if ms < 150 then
		return "Good"
	elseif ms < 250 then
		return "Warn"
	end
	return "Bad"
end

function ServerStatus.pingText(ms: number?): string
	local v = finite(ms)
	return if v ~= nil then tostring(math.max(0, math.round(v))) .. "ms" else "--ms"
end

function ServerStatus.fpsText(fps: number?): string
	local v = finite(fps)
	return if v ~= nil then tostring(math.max(0, math.round(v))) .. " FPS" else "-- FPS"
end

function ServerStatus.versionText(version: any, suffix: string?): string
	local v = finite(version)
	return "Version " .. tostring(if v ~= nil then math.max(0, math.floor(v)) else 0) .. (suffix or "")
end

-- LobbyController.LoadoutModel.Countries (the same names the lobby shows), loaded on first use: a missing lobby mustn't break the HUD
local countriesTried, countries: { [string]: string }? = false, nil
local function countryNames(): { [string]: string }?
	if not countriesTried then
		countriesTried = true
		local here: Instance? = script
		while here ~= nil and here.Name ~= "Controllers" do
			here = here.Parent
		end
		local lobby = if here ~= nil then here:FindFirstChild("LobbyController") else nil
		local module = if lobby ~= nil then lobby:FindFirstChild("LoadoutModel") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, value = pcall(require, module)
			if ok and type(value) == "table" and type((value :: any).Countries) == "table" then
				countries = (value :: any).Countries
			end
		end
	end
	return countries
end

-- A region: a two-letter country code becomes its name; anything else (a city from ServerRegion) as given.
function ServerStatus.regionText(region: any): string
	if type(region) ~= "string" then
		return ""
	end
	local trimmed = string.match(region, "^%s*(.-)%s*$") or ""
	if #trimmed == 2 then
		local names = countryNames()
		local name = if names ~= nil then names[string.upper(trimmed)] else nil
		if type(name) == "string" then
			return name
		end
	end
	return trimmed
end

export type Box = { X: number, W: number, On: boolean }

-- Every item's box in the Root's design px, right to left from its right edge (X = the item's centre). Compact (a phone):
-- FPS and ping only.
function ServerStatus.layout(widths: { [string]: number }, compact: boolean): { [string]: Box }
	local gaps = ServerStatus.Gaps
	local out: { [string]: Box } = {}
	local x = ServerStatus.W
	local function put(key: string, width: number, gap: number)
		out[key] = { X = x - width / 2, W = width, On = true }
		x -= width + gap
	end
	local function off(key: string)
		out[key] = { X = x, W = 0, On = false }
	end
	if compact then
		off("Version")
		put("Fps", widths.Fps, gaps.Fps)
		put("Ping", widths.Ping, 0)
		off("Pin")
		off("Region")
	else
		put("Version", widths.Version, gaps.Version)
		put("Fps", widths.Fps, gaps.Fps)
		put("Ping", widths.Ping, gaps.Ping)
		put("Pin", ServerStatus.PinW, gaps.Pin)
		put("Region", widths.Region, 0)
	end
	return out
end

function ServerStatus.deviceScale(device: string?, compactAllowed: boolean?): (number, boolean)
	local compact = device == "Touch" and compactAllowed ~= false
	return if compact then ServerStatus.PhoneScale else 1, compact
end

-- (S2) x1 outside the window, a swell to LEVEL_POP and back inside it
function ServerStatus.popCurve(age: number): number
	if age <= 0 or age >= LEVEL_POP_LENGTH then
		return 1
	end
	return 1 + (LEVEL_POP - 1) * math.sin(math.pi * age / LEVEL_POP_LENGTH)
end

local function textWidth(text: string, size: number, font: Enum.Font?): number
	-- MontserratBold is within 1 px of Figma's Montserrat ExtraBold over these words (measured 2026-11-09). (2026-11-18,
	-- FinalV5) in `font` when given: the label's own (fontOf)
	return TextService:GetTextSize(text, size, font or Enum.Font.MontserratBold, Vector2.new(4096, 4096)).X + 2
end
-- (2026-11-18, FinalV5) a label's font for measuring: its Enum.Font when it has one (Luckiest Guy on FinalV5), else nil
local function fontOf(label: TextLabel?): Enum.Font?
	if label ~= nil and label.Font ~= Enum.Font.Unknown then
		return label.Font
	end
	return nil
end

local function uiScale(parent: Instance, name: string): UIScale
	local found = parent:FindFirstChild(name)
	if found ~= nil and found:IsA("UIScale") then
		return found
	end
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale:SetAttribute(RUNTIME, true)
	scale.Parent = parent
	return scale
end

type Item = {
	Key: string,
	Part: GuiObject,
	Label: TextLabel?,
	Pop: UIScale,
	Order: number,
	Y: number,
	Ts: number,
	Text: string,
	Box: Box?,
	Color: Color3?,
	Target: Color3?,
	Level: string?,
	LevelAt: number,
}

type Fields = {
	_root: GuiObject,
	_home: UDim2,
	_scale: UIScale,
	_motion: any?,
	_country: (() -> string?)?,
	_live: boolean,
	_items: { [string]: Item },
	_list: { Item },
	_stats: { Ping: number?, Fps: number?, Region: string? },
	_frames: number,
	_time: number,
	_pingAt: number,
	_compact: boolean?,
	_applied: Vector2,
	_inspect: { [string]: any },
}

export type ServerStatus = typeof(setmetatable({} :: Fields, ServerStatus))

function ServerStatus.new(options: { Root: GuiObject, Motion: any?, Country: (() -> string?)?, Live: boolean? }): ServerStatus
	local root = options.Root
	local items: { [string]: Item } = {}
	local list: { Item } = {}
	for key, spec in TEXTS do
		local part = root:FindFirstChild(spec.Name)
		if part ~= nil and part:IsA("TextLabel") then
			local item: Item = {
				Key = key,
				Part = part,
				Label = part,
				Pop = uiScale(part, "Pop"),
				Order = spec.Order,
				Y = spec.Y,
				Ts = spec.Ts,
				Text = "",
				Box = nil,
				Color = part.TextColor3,
				Target = part.TextColor3,
				Level = nil,
				LevelAt = -math.huge,
			}
			items[key] = item
			table.insert(list, item)
		end
	end
	local pin = root:FindFirstChild("Pin")
	if pin ~= nil and pin:IsA("GuiObject") then
		local item: Item = {
			Key = "Pin",
			Part = pin,
			Label = nil,
			Pop = uiScale(pin, "Pop"),
			Order = PIN_ORDER,
			Y = PIN_Y,
			Ts = 0,
			Text = "",
			Box = nil,
			Color = nil,
			Target = nil,
			Level = nil,
			LevelAt = -math.huge,
		}
		items.Pin = item
		table.insert(list, item)
	end
	local self = setmetatable({
		_root = root,
		_home = root.Position,
		_scale = uiScale(root, "DeviceScale"),
		_motion = options.Motion,
		_country = options.Country,
		_live = options.Live ~= false,
		_items = items,
		_list = list,
		_stats = { Ping = nil, Fps = nil, Region = nil },
		_frames = 0,
		_time = 0,
		_pingAt = -math.huge,
		_compact = nil,
		_applied = Vector2.new(-1, -1),
		_inspect = {},
	} :: Fields, ServerStatus)
	return self
end

function ServerStatus.Frame(self: ServerStatus): GuiObject
	return self._root
end

function ServerStatus.SetStats(self: ServerStatus, values: { PingMs: number?, Fps: number?, Region: string? })
	if values.PingMs ~= nil then
		self._stats.Ping = finite(values.PingMs)
	end
	if values.Fps ~= nil then
		self._stats.Fps = finite(values.Fps)
	end
	if values.Region ~= nil then
		self._stats.Region = values.Region
	end
end

local function poll(self: ServerStatus, now: number, dt: number)
	if not self._live then
		return
	end
	local stats = self._stats
	self._frames += 1
	self._time += dt
	if self._time >= 1 or (stats.Fps == nil and self._time >= 0.25) then
		stats.Fps = self._frames / math.max(self._time, 1e-6)
		if self._time >= 1 then
			self._frames, self._time = 0, 0
		end
	end
	if now - self._pingAt >= 1 then
		self._pingAt = now
		local me = Players.LocalPlayer
		if me ~= nil then
			local ok, value = pcall(function(): number
				return me:GetNetworkPing() * 1000
			end)
			if ok and finite(value) ~= nil then
				stats.Ping = value
			end
		end
		local region = ReplicatedStorage:GetAttribute("ServerRegion")
		if type(region) ~= "string" or region == "" then
			region = if self._country ~= nil then self._country() else nil
		end
		stats.Region = if type(region) == "string" and region ~= "" then region else nil
	end
end

-- (S2) a text's colour target and level
local function setLevel(item: Item?, level: string?, color: Color3, now: number, shown: boolean)
	if item == nil then
		return
	end
	item.Target = color
	if level ~= item.Level then
		if item.Level ~= nil and shown then
			item.LevelAt = now
		end
		item.Level = level
	end
end

local function step(self: ServerStatus, frame: any)
	local now = frame.Now :: number
	local dt = math.clamp(tonumber(frame.Dt) or 0, 0, 0.5)
	local device = frame.Device :: string?
	poll(self, now, dt)
	local root, items, stats = self._root, self._items, self._stats
	local colors = ServerStatus.Colors
	-- the words
	local suffix = root:GetAttribute("VersionSuffix")
	local texts = {
		Version = ServerStatus.versionText(game.PlaceVersion, if type(suffix) == "string" then suffix else nil),
		Fps = ServerStatus.fpsText(stats.Fps),
		Ping = ServerStatus.pingText(stats.Ping),
		Region = ServerStatus.regionText(stats.Region),
	}
	local changed = false
	for key, text in texts do
		local item = items[key]
		if item ~= nil and item.Text ~= text then
			item.Text = text
			if item.Label ~= nil then
				(item.Label :: TextLabel).Text = text
			end
			changed = true
		end
	end
	-- the colours
	local fps, ping = finite(stats.Fps), finite(stats.Ping)
	local fpsLevel = if fps ~= nil then ServerStatus.fpsLevel(fps) else nil
	local pingLevel = if ping ~= nil then ServerStatus.pingLevel(ping) else nil
	setLevel(items.Fps, fpsLevel, if fpsLevel == "Warn" then colors.Yellow elseif fpsLevel == "Bad" then colors.Red else colors.Green, now, true)
	setLevel(items.Ping, pingLevel, if pingLevel == "Warn" then colors.Yellow elseif pingLevel == "Bad" then colors.Red else colors.Grey, now, true)
	-- the device: a phone shows ping + FPS only, x1.5 from the box's top right corner
	local scale, compact = ServerStatus.deviceScale(device, root:GetAttribute("PhoneCompact") ~= false)
	if compact ~= self._compact then
		self._compact = compact
		changed = true
	end
	if math.abs(self._scale.Scale - scale) > 1e-3 then
		self._scale.Scale = scale
	end
	local parent = root.Parent
	if parent ~= nil and parent:IsA("GuiObject") and scale ~= 1 then
		local px, py = root.AbsoluteSize.X / scale, root.AbsoluteSize.Y / scale
		local home = self._home
		-- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) the home's offsets stay (a TopBarClear push; today's
		-- template has none, so the place is the same)
		local position = UDim2.new(
			home.X.Scale - (scale - 1) * px / 2 / math.max(parent.AbsoluteSize.X, 1),
			home.X.Offset,
			home.Y.Scale + (scale - 1) * py / 2 / math.max(parent.AbsoluteSize.Y, 1),
			home.Y.Offset
		)
		if root.Position ~= position then
			root.Position = position
		end
	elseif root.Position ~= self._home then
		root.Position = self._home
	end
	-- the row, measured from its words
	if changed then
		local widths: { [string]: number } = {}
		for key, item in items do
			if item.Label ~= nil then
				-- (digits measured as 0s: the row doesn't jitter each second as 59 becomes 60)
				widths[key] = textWidth((string.gsub(item.Text, "%d", "0")), item.Ts, fontOf(item.Label)) -- (2026-11-18, FinalV5) its own font
			end
		end
		for _, key in { "Version", "Fps", "Ping", "Region" } do
			if widths[key] == nil then
				widths[key] = 0
			end
		end
		local boxes = ServerStatus.layout(widths, compact)
		for key, item in items do
			item.Box = boxes[key]
		end
	end
	-- the motion
	local motion = self._motion
	local beat: number? = nil
	if motion ~= nil and type(motion.Since) == "function" then
		local ok, value = pcall(motion.Since, motion, "Mode", now)
		beat = if ok and type(value) == "number" then value else nil
	end
	local W, H = ServerStatus.W, ServerStatus.H
	local ease = 1 - math.exp(-dt * 14)
	for _, item in self._list do
		local box = item.Box
		local on = box ~= nil and (box :: Box).On
		local local_t = if beat ~= nil then (beat :: number) - INTRO_DELAY - item.Order * INTRO_STAGGER else math.huge
		local shown = on and local_t > 0
		if item.Part.Visible ~= shown then
			item.Part.Visible = shown
		end
		if shown then
			local b = box :: Box
			local u = clamp01(local_t / INTRO_LENGTH)
			local dx, dy = 0, 0
			if u < 1 then
				if item.Key == "Pin" then
					local v = clamp01(local_t / (INTRO_LENGTH * 1.5))
					dy = -PIN_DROP * (1 - outBounce(v))
					dx = 0
				else
					dx = INTRO_SLIDE * (1 - outBack(u, 1.4))
				end
			end
			local height = if item.Key == "Pin" then 23 else item.Ts
			local width = if item.Key == "Pin" then 17 else b.W
			local position = UDim2.fromScale((b.X + dx) / W, (item.Y + dy) / H)
			if item.Part.Position ~= position then
				item.Part.Position = position
			end
			local size = UDim2.fromScale(width / W, height / H)
			if item.Part.Size ~= size then
				item.Part.Size = size
			end
			local pop = ServerStatus.popCurve(now - item.LevelAt)
			if item.Level == "Bad" then
				pop *= 1 + RED_PULSE * (0.5 + 0.5 * math.sin(now * 2 * math.pi * RED_HZ))
			end
			if u < 1 and item.Key ~= "Pin" then
				pop *= 0.8 + 0.2 * outBack(u, 2)
			end
			if math.abs(item.Pop.Scale - pop) > 1e-3 then
				item.Pop.Scale = pop
			end
			local label, target = item.Label, item.Target
			if label ~= nil and target ~= nil and item.Color ~= nil then
				local color = (item.Color :: Color3):Lerp(target, ease)
				if (color.R - target.R) ^ 2 + (color.G - target.G) ^ 2 + (color.B - target.B) ^ 2 < 1e-5 then
					color = target
				end
				if color ~= item.Color then
					item.Color = color;
					(label :: TextLabel).TextColor3 = color
				end
			end
		end
	end
	self._inspect = {
		Compact = compact,
		Scale = scale,
		Texts = texts,
		Levels = { Fps = fpsLevel, Ping = pingLevel },
	}
end

function ServerStatus.Step(self: ServerStatus, frame: any)
	local ok, err = pcall(step, self, frame)
	if not ok then
		warn("[GameplayHUDNew.ServerStatus] " .. tostring(err))
	end
end

function ServerStatus.Inspect(self: ServerStatus): { [string]: any }
	local out = table.clone(self._inspect)
	local boxes = {}
	for key, item in self._items do
		boxes[key] = {
			Visible = item.Part.Visible,
			Text = if item.Label ~= nil then (item.Label :: TextLabel).Text else nil,
			Color = if item.Label ~= nil then (item.Label :: TextLabel).TextColor3 else nil,
			Pop = item.Pop.Scale,
			Box = item.Box,
		}
	end
	out.Items = boxes
	return out
end

return ServerStatus
