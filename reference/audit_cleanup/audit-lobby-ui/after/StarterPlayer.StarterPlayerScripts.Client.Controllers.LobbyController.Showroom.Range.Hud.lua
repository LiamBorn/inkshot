--!strict
--[[
	Showroom.Range.Hud — the Test Range HUD (FinalWeapons PLAN §5f "The HUD", R2, R9, R10, R11, D20; wf-range
	2026-11-04): the `Range` frame inside PlayerGui.GunPreviewScreen (built by reference/final_weapons/build/range/hud_build.lua),
	so no 26th screen. While the range is up it hides the PREVIEW HUD's own `Screen` frame and shows `Range`; Hide puts
	them back (`Screen` visible again, `Range` hidden), so the bundle room's HUD is exactly as before.
	  TEST RANGE (top-left) + a chip in the item's rarity colour + your cyan name tag; the status line "TRY BEFORE YOU BUY"
	  (locked) or "YOURS · range kills don't count"; the DPS meter (Panel Right + three ribbons: DAMAGE PER SECOND,
	  TOTAL DAMAGE, HEADSHOTS, counting 0.30 Quad Out); the key bar for the device; EXIT (your red BACK shape) and BUY
	  (locked items; one press, D8) with their splats at the left end in their own colour (holds 0.35 s, dries 0.20);
	  the class crosshair with the sniper's charge ring (24 dots); the scope view (a dark ring) while the sniper zooms;
	  touch buttons on touch devices. Everything fades in together (R2: 0.22 Quad Out).
	Without a GunPreviewScreen (specs, Edit) every call is a no-op and Inspect().Shown is false.

	  Hud.new(gui?) -> Hud
	  hud:Show(info)   hud:FadeIn(delay?)   hud:Hide()   hud:Step(dt, state)   hud:SetOwned(owned, price?)
	  hud:Press(name)   hud:Deny(text)   hud:Notice(text?)   hud:Celebrate(color)   hud:Bind(handlers)   hud:Inspect()
	  hud:Destroy()
	Pure: Hud.statusText(owned), Hud.formatCoins(n), Hud.chargeDots(charge), Hud.scopeAlpha(zoom).
	Owner: wf-range (FinalWeapons build).
]]

local TweenService = game:GetService("TweenService")

export type Info = {
	ItemName: string,
	TierLabel: string, -- "EPIC"
	Color: Color3, -- the tier's face colour (the chip, the wipe, D18)
	Owned: boolean,
	Price: number?,
	-- (2026-11-08) FiringRangeUI
	Description: string?, -- the line under the rarity pill
	TypeLabel: string?, -- "WEAPON" | "UTILITY" | "ABILITY"
	CanFavorite: boolean?, -- FAVORITE applies (an owned gun / utility)
	CanEdit: boolean?, -- EDIT applies
	Favorite: boolean?,
	Coins: number?,
	Gems: number?,
}

export type State = {
	Meter: { Dps: number, Total: number, Heads: number },
	Charge: number?, -- 0..1 while a charger charges
	Charger: boolean,
	Zoom: number, -- 0..1
	Scope: boolean,
	Device: string,
	CursorFree: boolean?,
	Stick: { Origin: Vector2, Offset: Vector2 }?,
}

export type Handlers = {
	Exit: () -> (),
	Buy: () -> (),
	Touch: (name: string, down: boolean) -> (),
	Favorite: (() -> ())?, -- (2026-11-08) FiringRangeUI
	Edit: (() -> ())?,
	Plus: ((key: string) -> ())?, -- the coins' / gems' + button
}

export type Hud = {
	Show: (self: Hud, info: Info) -> (),
	FadeIn: (self: Hud, delay: number?) -> (),
	Hide: (self: Hud) -> (),
	Step: (self: Hud, dt: number, state: State) -> (),
	SetOwned: (self: Hud, owned: boolean, price: number?) -> (),
	SetFavorite: (self: Hud, on: boolean) -> (),
	SetCurrency: (self: Hud, coins: number?, gems: number?) -> (),
	Press: (self: Hud, name: string) -> (),
	Deny: (self: Hud, text: string) -> (),
	Notice: (self: Hud, text: string?) -> (),
	Celebrate: (self: Hud, color: Color3) -> (),
	Bind: (self: Hud, handlers: Handlers) -> (),
	Inspect: (self: Hud) -> { [string]: any },
	Destroy: (self: Hud) -> (),
}

local Hud = {}

Hud.FrameName = "Range"
Hud.Status = table.freeze({ Try = "TRY BEFORE YOU BUY", Own = "YOURS · range kills don't count" })
Hud.FadeTime = 0.22 -- R2
Hud.CountTime = 0.3 -- R9
Hud.SplatHold = 0.35
Hud.SplatDry = 0.2
Hud.NoticeHold = 1.6
Hud.ConsoleScale = 0.92 -- (2026-11-08, FiringRangeUI) on a pad: title-safe, as the Weapons screen
Hud.Dark = Color3.fromHex("171513") -- the frame's button colour
Hud.Sections = table.freeze({ "BackBtn", "FavoriteBtn", "EditBtn", "BuyBtn", "Coins", "Gems", "Info" })

-- (2026-11-08) FiringRangeUI on touch, in canvas px (507 tall, as the Weapons screen's phone canvas): BACK bottom-left, FAVORITE / EDIT
-- next to it (the coin pill in their place on a locked gun), the coins and gems top-right, the weapon's info in the free band
-- between Roblox's top-left buttons and the coins. Every button at least 44 pt tall; the aspect locks are kept.
function Hud.touchLayout(viewport: Vector2): { [string]: { x: number, y: number, w: number, h: number } }
	local unit = math.min(viewport.Y / 507, viewport.X / 901)
	if not (unit > 0) then
		unit = 1
	end
	local W, H = viewport.X / unit, viewport.Y / unit
	local height = math.max(58, 44 / unit)
	local backBox = { x = 14, y = H - 12 - height, w = height * (265.3 / 83.5), h = height }
	local buttonW = height * (144 / 55)
	local favorite = { x = backBox.x + backBox.w + 12, y = backBox.y, w = buttonW, h = height }
	local edit = { x = favorite.x + buttonW + 10, y = backBox.y, w = buttonW, h = height }
	local buyBox = { x = favorite.x, y = backBox.y, w = buttonW, h = height }
	local cs = 36 / 43
	local middle = 26
	local gems = { x = W - 10 - 224 * cs, y = middle - (9.1 + 43.1 / 2) * cs, w = 224 * cs, h = 61 * cs }
	local coins = { x = gems.x - 12 - 218 * cs, y = middle - (3.3 + 42.9 / 2) * cs, w = 218 * cs, h = 49.5 * cs }
	-- the rarity word stays >= 14 pt: the block is at least this wide (24 of its 470 px are that word's height)
	local left = 240
	local room = coins.x - 8 - left
	local minW = (14 / 24) * 470 / unit
	local info: { x: number, y: number, w: number, h: number }
	if room >= minW then
		local infoW = math.clamp(room, minW, math.max(minW, 360))
		info = { x = left + (room - infoW) / 2, y = 6, w = infoW, h = infoW / (470 / 148) }
	else
		-- a narrow phone: under Roblox's top-left buttons at the left (the touch buttons sit on the right)
		info = { x = 10, y = 46 / unit, w = minW, h = minW / (470 / 148) }
	end
	return { BackBtn = backBox, FavoriteBtn = favorite, EditBtn = edit, BuyBtn = buyBox, Coins = coins, Gems = gems, Info = info }
end

function Hud.statusText(owned: boolean): string
	return if owned then Hud.Status.Own else Hud.Status.Try
end

function Hud.formatCoins(n: number): string
	local whole = tostring(math.floor(math.max(0, n) + 0.5))
	local out = whole:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

function Hud.chargeDots(charge: number?): number
	if charge == nil then
		return 0
	end
	return math.clamp(math.floor(charge * 24 + 0.5), 0, 24)
end

-- the scope view's opacity at zoom 0..1 (the preview: from 0.4 to 0.8)
function Hud.scopeAlpha(zoom: number): number
	return math.clamp((zoom - 0.4) / 0.4, 0, 1)
end

type Counter = { From: number, To: number, At: number, Label: TextLabel?, Shadow: TextLabel?, Decimals: number }

local function find(root: Instance?, path: string): Instance?
	local node = root
	for _, name in string.split(path, ".") do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
end


function Hud.new(gui: ScreenGui?): Hud
	local root = if gui ~= nil then gui:FindFirstChild(Hud.FrameName) else nil
	local screen = if gui ~= nil then gui:FindFirstChild("Screen") else nil
	-- (2026-11-08) FiringRangeUI: the `Firing` frame when the template has one (reference/final_weapons/build_v2), else the 11-04 Board
	local firing = if root ~= nil then root:FindFirstChild("Firing") else nil
	local PATH = if firing ~= nil
		then { Exit = "Firing.BackBtn", Buy = "Firing.BuyBtn", Notice = "Firing.NoticeHost.Notice", Keys = "Firing.Keys", Favorite = "Firing.FavoriteBtn", Edit = "Firing.EditBtn" }
		else { Exit = "Board.Exit", Buy = "Board.Buy", Notice = "Board.Notice", Keys = "Board.Keys", Favorite = "Board.Favorite", Edit = "Board.Edit" }
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the paths Step and rescale read every frame, joined once
	-- (three strings and two small tables a frame before)
	local FAVORITE_SHAPE = PATH.Favorite .. ".Shape"
	local FAVORITE_LABEL = PATH.Favorite .. ".Label"
	local FAVORITE_SPLAT = PATH.Favorite .. ".Splat"
	local SCALE_PATHS = { "Firing.Keys.Scale", "Firing.NoticeHost.Scale" }
	local SCOPE_LINES = { "Scope.Hole.LineH", "Scope.Hole.LineV" }
	local favoriteOn = false
	local favoriteA = 0
	local favoriteAllowed = false
	local editAllowed = false
	local authored: { [GuiObject]: { Position: UDim2, Size: UDim2 } } = {}
	local lastViewport: Vector2? = nil
	local lastDevice: string? = nil
	local shown = false
	local alpha = 0
	local alphaTween: Tween? = nil
	local fadeValue = Instance.new("NumberValue")
	-- every authored transparency, remembered the first time an object is seen (so a fade never captures a faded value)
	local rests: { [Instance]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
	local counters: { Counter } = {}
	local owned = false
	local price: number? = nil
	local keysFor: string? = nil
	local handlers: Handlers? = nil
	local connections: { RBXScriptConnection } = {}
	local noticeUntil = 0
	local clock = 0
	local smoothedDps = 0
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) what Step last drew on the charge dots and FAVORITE (nil:
	-- draw on the next Step)
	local dotsLit: number? = nil
	local dotsAlpha: number? = nil
	local dotsFor: Instance? = nil
	local favoriteDrawn: number? = nil
	local favoriteAlpha: number? = nil

	local self = {} :: Hud

	-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) each path is looked up once and kept while what it found
	-- is still in the tree (Step split and searched 15 to 20 paths a frame); a path not found is searched again on
	-- the next call, as before
	local resolved: { [string]: Instance? } = {}

	local function part(path: string): any
		local known = resolved[path]
		if known ~= nil and known.Parent ~= nil then
			return known
		end
		local found = find(root, path)
		resolved[path] = found
		return found
	end

	local function setText(path: string, value: string)
		local label = part(path)
		if label ~= nil and label:IsA("TextLabel") then
			label.Text = value
		end
		local shadow = part(path .. "Shadow")
		if shadow ~= nil and shadow:IsA("TextLabel") then
			shadow.Text = value
		end
	end

	local function paint(piece: Instance?, color: Color3)
		if piece == nil then
			return
		end
		if piece:IsA("ImageLabel") or piece:IsA("ImageButton") then
			piece.ImageColor3 = color
		elseif piece:IsA("GuiObject") then
			piece.BackgroundColor3 = color
		end
	end

	-- the board's scale (min(W / 1920, H / 1080)) and the crosshair's (min(1, that x 1.2))
	local function rescale()
		if root == nil then
			return
		end
		local size = (root :: GuiObject).AbsoluteSize
		local k = if size.X > 0 and size.Y > 0 then math.min(size.X / 1920, size.Y / 1080) else 1
		local scale = part("Board.Scale")
		if scale ~= nil then
			scale.Scale = k
		end
		local crossScale = part("Crosshair.Scale")
		if crossScale ~= nil then
			crossScale.Scale = math.clamp(k * 1.1, 0.6, 1.2)
		end
		-- (2026-11-08) FiringRangeUI: the key bar and the notice line keep their px sizes, the description its max text size
		for _, path in SCALE_PATHS do -- (2026-11-13, round 4 perf, audit client_ui_lobby#32) made once
			local s = part(path)
			if s ~= nil then
				s.Scale = k
			end
		end
		local infoFrame = part("Firing.Info")
		local maxText = part("Firing.Info.Description.Max")
		if infoFrame ~= nil and maxText ~= nil then
			maxText.MaxTextSize = math.max(14, math.floor(17 * (infoFrame :: GuiObject).AbsoluteSize.Y / 148 + 0.5))
		end
	end

	-- (2026-11-08) FiringRangeUI: PC / wide screens are the template's own Scale; a pad shrinks the frame to the title-safe area; touch moves the sections
	local function applyLayout(device: string)
		if firing == nil or root == nil then
			return
		end
		local size = (root :: GuiObject).AbsoluteSize
		if size.X < 1 or size.Y < 1 or (lastViewport == size and lastDevice == device) then
			return
		end
		lastViewport, lastDevice = size, device
		local frame = firing :: Frame
		frame.Size = if device == "Gamepad" then UDim2.fromScale(Hud.ConsoleScale, Hud.ConsoleScale) else UDim2.fromScale(1, 1)
		local boxes = if device == "Touch" then Hud.touchLayout(size) else nil
		local unit = math.min(size.Y / 507, size.X / 901)
		for _, name in Hud.Sections do
			local section = frame:FindFirstChild(name)
			if section ~= nil and section:IsA("GuiObject") then
				local record = authored[section]
				if record == nil then
					record = { Position = section.Position, Size = section.Size }
					authored[section] = record
				end
				local b = if boxes ~= nil then boxes[name] else nil
				if b ~= nil then
					local W, H = size.X / unit, size.Y / unit
					section.Position = UDim2.fromScale((b.x + b.w / 2) / W, (b.y + b.h / 2) / H)
					section.Size = UDim2.fromScale(b.w / W, b.h / H)
				else
					section.Position, section.Size = record.Position, record.Size
				end
			end
		end
		local keys = part("Firing.Keys")
		if keys ~= nil then
			keys.Visible = device ~= "Touch"
		end
	end

	local function collectFades()
		if root == nil then
			return
		end
		local function keep(object: Instance, property: string)
			local entry = rests[object]
			if entry == nil then
				entry = {}
				rests[object] = entry
			end
			if entry[property] == nil then
				entry[property] = (object :: any)[property]
			end
		end
		local scopeFrame = part("Scope")
		local template = part(PATH.Keys .. ".KeyTemplate")
		local charge = part("Crosshair.Charge")
		for _, d in (root :: Instance):GetDescendants() do
			-- the scope, the click splats, the charge dots and the flash keep their own transparency; the key template stays as authored
			if scopeFrame ~= nil and (d == scopeFrame or d:IsDescendantOf(scopeFrame)) then
				continue
			end
			if template ~= nil and (d == template or d:IsDescendantOf(template)) then
				continue
			end
			if charge ~= nil and d:IsDescendantOf(charge) then
				continue
			end
			if d.Name == "Splat" or d.Name == "Flash" then
				continue
			end
			if d:IsA("TextLabel") or d:IsA("TextButton") then
				keep(d, "TextTransparency")
				keep(d, "BackgroundTransparency")
			elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
				keep(d, "ImageTransparency")
				keep(d, "BackgroundTransparency")
			elseif d:IsA("Frame") then
				keep(d, "BackgroundTransparency")
			elseif d:IsA("UIStroke") then
				keep(d, "Transparency")
			end
		end
	end

	local function applyFade(a: number)
		for object, properties in rests do
			if object.Parent == nil then
				continue
			end
			for property, rest in properties do
				(object :: any)[property] = 1 - (1 - rest) * a
			end
		end
	end

	local function setCounter(index: number, value: number)
		local counter = counters[index]
		if counter == nil or counter.To == value then
			return
		end
		local u = math.clamp((clock - counter.At) / Hud.CountTime, 0, 1)
		local eased = TweenService:GetValue(u, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		counter.From = counter.From + (counter.To - counter.From) * eased
		counter.To = value
		counter.At = clock
	end

	local function stepCounters()
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the meter's rows are on the old Board, which Show
		-- hides while the Firing frame is up: then none of them can show and nothing reads their texts back, so no
		-- easing, formatting or six text writes a frame (setCounter still moves the values; a Board shown again gets
		-- them on its next frame)
		if firing ~= nil then
			local board = part("Board")
			if board ~= nil and not board.Visible then
				return
			end
		end
		for _, counter in counters do
			local u = math.clamp((clock - counter.At) / Hud.CountTime, 0, 1)
			local eased = TweenService:GetValue(u, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			local value = counter.From + (counter.To - counter.From) * eased
			local text = if counter.Decimals > 0 then string.format("%.1f", value) else Hud.formatCoins(value)
			if counter.Label ~= nil then
				(counter.Label :: TextLabel).Text = text
			end
			if counter.Shadow ~= nil then
				(counter.Shadow :: TextLabel).Text = text
			end
		end
	end

	local function fillKeys(device: string)
		if keysFor == device then
			return
		end
		keysFor = device
		local holder = part(PATH.Keys)
		local template = part(PATH.Keys .. ".KeyTemplate")
		if holder == nil or template == nil then
			return
		end
		for _, child in holder:GetChildren() do
			if child:GetAttribute("KeyChip") == true then
				child:Destroy()
			end
		end
		local Input = require(script.Parent.Input) :: any
		for order, entry in Input.keysFor(device) do
			local chip = template:Clone()
			chip.Name = "Key" .. order
			chip.LayoutOrder = order
			chip.Visible = true
			chip:SetAttribute("KeyChip", true)
			chip.Key.Text = entry.Key
			chip.Label.Text = entry.Label
			chip.Parent = holder
		end
		collectFades()
		applyFade(alpha)
	end

	local function splat(button: Instance?)
		local s = if button ~= nil then button:FindFirstChild("Splat") else nil
		if s == nil or not s:IsA("ImageLabel") then
			return
		end
		local label = s :: ImageLabel
		local size = label.Size
		label.ImageTransparency = 0
		label.Size = UDim2.fromOffset(size.X.Offset * 0.4, size.Y.Offset * 0.4)
		TweenService:Create(label, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = size }):Play()
		TweenService:Create(label, TweenInfo.new(Hud.SplatDry, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, Hud.SplatHold), { ImageTransparency = 1 }):Play()
	end

	local function squash(button: Instance?)
		local pop = if button ~= nil then button:FindFirstChild("Pop") else nil
		if pop ~= nil and pop:IsA("UIScale") then
			pop.Scale = 0.94
			TweenService:Create(pop, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end

	-- (2026-11-08) FiringRangeUI: the weapon's name, rarity pill (its colour, wider for longer words), kind and description
	local function fillInfo(info: Info)
		setText("Firing.Info.ItemName", string.upper(info.ItemName))
		setText("Firing.Info.ItemType", info.TypeLabel or "WEAPON")
		setText("Firing.Info.Pill.Rarity", info.TierLabel)
		local description = part("Firing.Info.Description")
		if description ~= nil and description:IsA("TextLabel") then
			description.Text = info.Description or ""
			description.Visible = (info.Description or "") ~= ""
		end
		local pill = part("Firing.Info.Pill")
		if pill ~= nil and pill:IsA("Frame") then
			local c = info.Color
			local gradient = pill:FindFirstChildOfClass("UIGradient")
			if gradient ~= nil then
				gradient.Color = ColorSequence.new(Color3.new(c.R * 0.78, c.G * 0.78, c.B * 0.78), Color3.new(c.R * 0.67, c.G * 0.67, c.B * 0.67))
			end
			local width = 153 + math.max(0, #info.TierLabel - 6) * 19
			local IW, IH = 470, 148
			local centre = 219.5
			pill.Position = UDim2.fromScale(centre / IW, (55.5 + 15.5) / IH)
			pill.Size = UDim2.fromScale(width / IW, 31 / IH)
			local icon, rarity = pill:FindFirstChild("Icon"), pill:FindFirstChild("Rarity")
			if icon ~= nil and rarity ~= nil then
				(icon :: GuiObject).Position = UDim2.fromScale((17.5 + 9) / width, 16.5 / 31);
				(icon :: GuiObject).Size = UDim2.fromScale(18 / width, 18 / 31);
				(rarity :: GuiObject).Position = UDim2.fromScale((36.7 + (width - 51) / 2) / width, 15.4 / 31);
				(rarity :: GuiObject).Size = UDim2.fromScale((width - 51) / width, 24 / 31)
			end
			local kind = part("Firing.Info.ItemType")
			if kind ~= nil then
				(kind :: GuiObject).Position = UDim2.fromScale((centre + width / 2 + 15.8 + 40.5) / IW, (60.2 + 11.5) / IH)
			end
		end
	end

	local function refreshButtons()
		for _, pair in { { PATH.Favorite, favoriteAllowed }, { PATH.Edit, editAllowed } } do
			local button = part(pair[1])
			if button ~= nil then
				button.Visible = pair[2] and owned
			end
		end
	end

	function self.Show(_self: Hud, info: Info)
		if root == nil then
			return
		end
		shown = true
		if screen ~= nil and screen:IsA("GuiObject") then
			(screen :: GuiObject).Visible = false
		end
		;(root :: GuiObject).Visible = true
		setText("Board.Chip.Label", info.TierLabel)
		paint(part("Board.Chip.Fill"), info.Color)
		setText("Board.NameTag.Label", info.ItemName)
		if firing ~= nil then
			local board = part("Board")
			if board ~= nil then
				board.Visible = false -- (kept for rollback) the frame below takes over
			end
			(firing :: GuiObject).Visible = true
			fillInfo(info)
			favoriteAllowed = info.CanFavorite == true
			editAllowed = info.CanEdit == true
			favoriteOn = info.Favorite == true
			favoriteA = if favoriteOn then 1 else 0
			self:SetCurrency(info.Coins, info.Gems)
		end
		local dots = part("Crosshair.Charge")
		if dots ~= nil then
			for _, d in dots:GetChildren() do
				if d:IsA("Frame") then
					d.BackgroundTransparency = 1
				end
			end
		end
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) Show set the dots and FAVORITE's blend: the next Step
		-- draws them
		dotsLit, favoriteDrawn = nil, nil
		self:SetOwned(info.Owned, info.Price)
		setText(PATH.Notice, "")
		table.clear(counters)
		for j = 1, 3 do
			local label = part("Board.Meter.Row" .. j .. ".Value")
			local shadow = part("Board.Meter.Row" .. j .. ".ValueShadow")
			table.insert(counters, { From = 0, To = 0, At = 0, Label = label, Shadow = shadow, Decimals = if j == 1 then 1 else 0 })
		end
		smoothedDps = 0
		collectFades() -- the authored values (Hide put them back)
		alpha = 0
		fadeValue.Value = 0
		keysFor = nil
		fillKeys("KeyboardMouse") -- new chips are remembered, then faded with the rest
		rescale()
		applyFade(0)
		stepCounters()
	end

	function self.FadeIn(_self: Hud, delay: number?)
		if root == nil or not shown then
			return
		end
		local running = alphaTween
		if running ~= nil then
			running:Cancel()
		end
		fadeValue.Value = alpha
		local tween = TweenService:Create(fadeValue, TweenInfo.new(Hud.FadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, delay or 0), { Value = 1 })
		alphaTween = tween
		tween:Play()
	end

	function self.Hide(_self: Hud)
		local running = alphaTween
		alphaTween = nil
		if running ~= nil then
			running:Cancel()
		end
		if firing ~= nil then
			-- the template as authored again (the next Show lays it out afresh)
			for section, record in authored do
				section.Position, section.Size = record.Position, record.Size
			end
			table.clear(authored);
			(firing :: Frame).Size = UDim2.fromScale(1, 1)
			lastViewport, lastDevice = nil, nil
		end
		if root ~= nil then
			applyFade(1) -- the authored transparencies back (the next Show collects them again)
			;(root :: GuiObject).Visible = false
		end
		if screen ~= nil and screen:IsA("GuiObject") then
			(screen :: GuiObject).Visible = true
		end
		shown = false
		alpha = 0
	end

	function self.SetOwned(_self: Hud, isOwned: boolean, itemPrice: number?)
		owned = isOwned
		price = itemPrice
		setText("Board.Status", Hud.statusText(isOwned))
		refreshButtons()
		local buy = part(PATH.Buy)
		if buy ~= nil then
			local canBuy = not isOwned and type(itemPrice) == "number" and itemPrice > 0
			if buy.Visible and not canBuy then
				-- it shrinks out (M6)
				local pop = buy:FindFirstChild("Pop")
				if pop ~= nil then
					local tween = TweenService:Create(pop, TweenInfo.new(0.16, Enum.EasingStyle.Cubic, Enum.EasingDirection.In), { Scale = 0.6 })
					tween.Completed:Connect(function()
						buy.Visible = false
						pop.Scale = 1
					end)
					tween:Play()
				else
					buy.Visible = false
				end
			else
				buy.Visible = canBuy
			end
			if canBuy then
				local label = buy:FindFirstChild("Label")
				if label ~= nil and label:IsA("TextLabel") then
					label.Text = Hud.formatCoins(itemPrice :: number)
				end
			end
		end
	end

	function self.SetFavorite(_self: Hud, on: boolean)
		favoriteOn = on
	end

	function self.SetCurrency(_self: Hud, coins: number?, gems: number?)
		local function set(path: string, value: number?)
			local label = part(path)
			if label ~= nil and label:IsA("TextLabel") and type(value) == "number" then
				label.Text = Hud.formatCoins(value)
			end
		end
		set("Firing.Coins.Amount", coins)
		set("Firing.Gems.Amount", gems)
	end

	function self.Press(_self: Hud, name: string)
		local button = part((PATH :: any)[name] or ("Board." .. name))
		if name ~= "Favorite" then
			splat(button) -- FAVORITE wears its own splat while on
		end
		squash(button)
	end

	function self.Notice(_self: Hud, text: string?)
		setText(PATH.Notice, text or "")
		noticeUntil = if text ~= nil and text ~= "" then clock + Hud.NoticeHold else 0
	end

	function self.Deny(this: Hud, text: string)
		this:Notice(text)
		local buy = part(PATH.Buy)
		if buy ~= nil and buy:IsA("GuiObject") then
			local home = buy.Position
			local swings = { 7, -7, 5, -5, 0 }
			task.spawn(function()
				for _, dx in swings do
					buy.Position = home + UDim2.fromOffset(dx, 0)
					task.wait(0.05)
				end
				buy.Position = home
			end)
		end
	end

	function self.Celebrate(_self: Hud, color: Color3)
		local flash = part("Flash")
		if flash ~= nil and flash:IsA("Frame") then
			flash.BackgroundColor3 = color
			flash.BackgroundTransparency = 0.55
			TweenService:Create(flash, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		end
		local chip = part(if firing ~= nil then "Firing.Info.Pill" else "Board.Chip")
		if chip ~= nil and chip:IsA("GuiObject") then
			local scale = chip:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			scale.Parent = chip
			scale.Scale = 1.25
			TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end

	function self.Bind(_self: Hud, given: Handlers)
		handlers = given
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if root == nil then
			return
		end
		local exit = part(PATH.Exit)
		if exit ~= nil and exit:IsA("GuiButton") then
			table.insert(connections, exit.Activated:Connect(function()
				local h = handlers
				if h ~= nil and shown then
					h.Exit()
				end
			end))
		end
		local buy = part(PATH.Buy)
		if buy ~= nil and buy:IsA("GuiButton") then
			table.insert(connections, buy.Activated:Connect(function()
				local h = handlers
				if h ~= nil and shown then
					h.Buy()
				end
			end))
		end
		-- (2026-11-08) FiringRangeUI's FAVORITE and EDIT
		for _, pair in { { PATH.Favorite, "Favorite" }, { PATH.Edit, "Edit" } } do
			local button = part(pair[1])
			if button ~= nil and button:IsA("GuiButton") then
				table.insert(connections, button.Activated:Connect(function()
					local h = handlers
					local fn = if h ~= nil then (h :: any)[pair[2]] else nil
					if fn ~= nil and shown then
						fn()
					end
				end))
			end
		end
		for _, key in { "Coins", "Gems" } do
			local plus = part("Firing." .. key .. ".PlusBtn")
			if plus ~= nil and plus:IsA("GuiButton") then
				table.insert(connections, plus.Activated:Connect(function()
					local h = handlers
					if h ~= nil and h.Plus ~= nil and shown then
						h.Plus(key)
					end
				end))
			end
		end
		local touch = part("Touch")
		if touch ~= nil then
			local map = { FireBtn = "Fire", ZoomBtn = "Zoom", JumpBtn = "Jump", GrenadeBtn = "Grenade", AbilityBtn = "Ability", ReloadBtn = "Reload", ResetBtn = "Reset" }
			for name, action in map do
				local b = touch:FindFirstChild(name)
				if b ~= nil and b:IsA("GuiButton") then
					local function set(down: boolean)
						local h = handlers
						if h ~= nil then
							h.Touch(action, down)
						end
					end
					table.insert(connections, b.InputBegan:Connect(function(inputObject: InputObject)
						if inputObject.UserInputType == Enum.UserInputType.Touch or inputObject.UserInputType == Enum.UserInputType.MouseButton1 then
							set(true)
						end
					end))
					table.insert(connections, b.InputEnded:Connect(function(inputObject: InputObject)
						if inputObject.UserInputType == Enum.UserInputType.Touch or inputObject.UserInputType == Enum.UserInputType.MouseButton1 then
							set(false)
						end
					end))
				end
			end
		end
	end

	function self.Step(_self: Hud, dt: number, state: State)
		clock += math.max(0, dt)
		if root == nil or not shown then
			return
		end
		local a = fadeValue.Value
		if a ~= alpha then
			alpha = a
			applyFade(a)
		end
		applyLayout(state.Device)
		rescale()
		fillKeys(state.Device)
		-- (2026-11-08) FAVORITE: white + its splat while on (the splat fades with the HUD)
		if firing ~= nil then
			local target = if favoriteOn then 1 else 0
			favoriteA += (target - favoriteA) * (1 - math.exp(-math.max(0, dt) / 0.06))
			if math.abs(target - favoriteA) < 0.01 then
				favoriteA = target
			end
			-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) drawn when the blend or the HUD's fade moved: Step
			-- is the only writer of these three (applyFade writes other properties and skips the splat; Press gives
			-- FAVORITE no splat), so the same values went in again every frame
			if favoriteA ~= favoriteDrawn or alpha ~= favoriteAlpha then
				favoriteDrawn, favoriteAlpha = favoriteA, alpha
				local shape = part(FAVORITE_SHAPE)
				if shape ~= nil and shape:IsA("ImageLabel") then
					shape.ImageColor3 = Hud.Dark:Lerp(Color3.new(1, 1, 1), favoriteA)
				end
				local label = part(FAVORITE_LABEL)
				if label ~= nil and label:IsA("TextLabel") then
					label.TextColor3 = Color3.new(1, 1, 1):Lerp(Color3.new(0, 0, 0), favoriteA)
				end
				local splatImage = part(FAVORITE_SPLAT)
				if splatImage ~= nil and splatImage:IsA("ImageLabel") then
					splatImage.ImageTransparency = 1 - favoriteA * alpha
				end
			end
		end
		-- the meter (R9): DPS eases (it moves every frame), totals count
		local k = 1 - math.exp(-dt / 0.12)
		smoothedDps += (state.Meter.Dps - smoothedDps) * k
		if math.abs(state.Meter.Dps - smoothedDps) < 0.05 then
			smoothedDps = state.Meter.Dps
		end
		local dpsCounter = counters[1]
		if dpsCounter ~= nil then
			dpsCounter.From, dpsCounter.To, dpsCounter.At = smoothedDps, smoothedDps, clock
		end
		setCounter(2, state.Meter.Total)
		setCounter(3, state.Meter.Heads)
		stepCounters()
		-- the charge ring, the scope
		local dots = part("Crosshair.Charge")
		if dots ~= nil then
			dots.Visible = state.Charger
			local lit = Hud.chargeDots(state.Charge)
			-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the dots are drawn when what they show changes
			-- (the lit count or the HUD's fade): this module is their only writer (Show resets them, applyFade skips
			-- them), so a frame with the same two values wrote the same transparencies again (GetChildren and about
			-- 70 property calls a frame)
			if lit ~= dotsLit or alpha ~= dotsAlpha or dots ~= dotsFor then
				dotsLit, dotsAlpha, dotsFor = lit, alpha, dots
				for _, d in dots:GetChildren() do
					if d:IsA("Frame") then
						local index = tonumber(string.sub(d.Name, 4)) or 0
						d.BackgroundTransparency = if index <= lit then 1 - alpha else 1
					end
				end
			end
		end
		local scope = part("Scope")
		if scope ~= nil then
			local s = if state.Scope then Hud.scopeAlpha(state.Zoom) else 0
			scope.Visible = s > 0
			if s > 0 then
				local vignette = part("Scope.Hole.Vignette")
				if vignette ~= nil then
					vignette.Transparency = 1 - 0.92 * s
				end
				local rim = part("Scope.Hole.Rim")
				local rimStroke = if rim ~= nil then rim:FindFirstChildOfClass("UIStroke") else nil
				if rimStroke ~= nil then
					rimStroke.Transparency = 1 - s
				end
				for _, path in SCOPE_LINES do -- (2026-11-13, round 4 perf, audit client_ui_lobby#32) joined once
					local line = part(path)
					if line ~= nil then
						line.BackgroundTransparency = 1 - 0.75 * s
					end
				end
			end
		end
		-- touch
		local touch = part("Touch")
		if touch ~= nil then
			touch.Visible = state.Device == "Touch"
			local stick = part("Touch.Stick")
			if stick ~= nil then
				local given = state.Stick
				stick.Visible = given ~= nil
				if given ~= nil then
					stick.Position = UDim2.fromOffset(given.Origin.X, given.Origin.Y)
					local knob = stick:FindFirstChild("Knob")
					if knob ~= nil then
						knob.Position = UDim2.new(0.5, given.Offset.X, 0.5, given.Offset.Y)
					end
				end
			end
		end
		if noticeUntil > 0 and clock >= noticeUntil then
			noticeUntil = 0
			setText(PATH.Notice, "")
		end
	end

	function self.Inspect(_self: Hud): { [string]: any }
		local buy = part(PATH.Buy)
		local status = part("Board.Status")
		local keyTexts = {}
		local holder = part("Board.Keys")
		if holder ~= nil then
			local chips = {}
			for _, chip in holder:GetChildren() do
				if chip:GetAttribute("KeyChip") == true then
					table.insert(chips, chip)
				end
			end
			table.sort(chips, function(a, b)
				return a.LayoutOrder < b.LayoutOrder
			end)
			for _, chip in chips do
				table.insert(keyTexts, chip.Key.Text .. " " .. chip.Label.Text)
			end
		end
		return {
			Shown = shown and root ~= nil,
			Alpha = alpha,
			Buy = buy ~= nil and buy.Visible,
			Exit = part(PATH.Exit) ~= nil,
			Design = if firing ~= nil then "Firing" else "Board",
			Favorite = favoriteOn,
			FavoriteShown = (function()
				local b = part(PATH.Favorite)
				return b ~= nil and b.Visible
			end)(),
			EditShown = (function()
				local b = part(PATH.Edit)
				return b ~= nil and b.Visible
			end)(),
			Status = if status ~= nil then status.Text else nil,
			Keys = table.concat(keyTexts, " · "),
			Owned = owned,
			Price = price,
			Dps = if counters[1] ~= nil then counters[1].To else 0,
		}
	end

	function self.Destroy(this: Hud)
		if shown then
			this:Hide()
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		fadeValue:Destroy()
	end

	return self
end

return table.freeze(Hud)
