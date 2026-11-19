import os, json
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'code'))
E = [
(r'''	Owned: boolean,
	Price: number?,
}

export type State = {
''', r'''	Owned: boolean,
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
'''),
(r'''export type Handlers = {
	Exit: () -> (),
	Buy: () -> (),
	Touch: (name: string, down: boolean) -> (),
}
''', r'''export type Handlers = {
	Exit: () -> (),
	Buy: () -> (),
	Touch: (name: string, down: boolean) -> (),
	Favorite: (() -> ())?, -- (2026-11-08) FiringRangeUI
	Edit: (() -> ())?,
	Plus: ((key: string) -> ())?, -- the coins' / gems' + button
}
'''),
(r'''	SetOwned: (self: Hud, owned: boolean, price: number?) -> (),
''', r'''	SetOwned: (self: Hud, owned: boolean, price: number?) -> (),
	SetFavorite: (self: Hud, on: boolean) -> (),
	SetCurrency: (self: Hud, coins: number?, gems: number?) -> (),
'''),
(r'''Hud.NoticeHold = 1.6
''', r'''Hud.NoticeHold = 1.6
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
	local left = 240
	local room = coins.x - 8 - left
	local infoW = math.clamp(room, 200, 360)
	local info = { x = left + math.max(0, room - infoW) / 2, y = 6, w = infoW, h = infoW / (470 / 148) }
	return { BackBtn = backBox, FavoriteBtn = favorite, EditBtn = edit, BuyBtn = buyBox, Coins = coins, Gems = gems, Info = info }
end
'''),
(r'''	local screen = if gui ~= nil then gui:FindFirstChild("Screen") else nil
''', r'''	local screen = if gui ~= nil then gui:FindFirstChild("Screen") else nil
	-- (2026-11-08) FiringRangeUI: the `Firing` frame when the template has one (reference/final_weapons/build_v2), else the 11-04 Board
	local firing = if root ~= nil then root:FindFirstChild("Firing") else nil
	local PATH = if firing ~= nil
		then { Exit = "Firing.BackBtn", Buy = "Firing.BuyBtn", Notice = "Firing.NoticeHost.Notice", Keys = "Firing.Keys", Favorite = "Firing.FavoriteBtn", Edit = "Firing.EditBtn" }
		else { Exit = "Board.Exit", Buy = "Board.Buy", Notice = "Board.Notice", Keys = "Board.Keys", Favorite = "Board.Favorite", Edit = "Board.Edit" }
	local favoriteOn = false
	local favoriteA = 0
	local favoriteAllowed = false
	local editAllowed = false
	local authored: { [GuiObject]: { Position: UDim2, Size: UDim2 } } = {}
	local lastViewport: Vector2? = nil
	local lastDevice: string? = nil
'''),
(r'''		local crossScale = part("Crosshair.Scale")
		if crossScale ~= nil then
			crossScale.Scale = math.clamp(k * 1.1, 0.6, 1.2)
		end
	end
''', r'''		local crossScale = part("Crosshair.Scale")
		if crossScale ~= nil then
			crossScale.Scale = math.clamp(k * 1.1, 0.6, 1.2)
		end
		-- (2026-11-08) FiringRangeUI: the key bar and the notice line keep their px sizes, the description its max text size
		for _, path in { "Firing.Keys.Scale", "Firing.NoticeHost.Scale" } do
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
'''),
(r'''		local scopeFrame = part("Scope")
		local template = part("Board.Keys.KeyTemplate")
''', r'''		local scopeFrame = part("Scope")
		local template = part(PATH.Keys .. ".KeyTemplate")
'''),
(r'''		local holder = part("Board.Keys")
		local template = part("Board.Keys.KeyTemplate")
''', r'''		local holder = part(PATH.Keys)
		local template = part(PATH.Keys .. ".KeyTemplate")
'''),
(r'''	function self.Show(_self: Hud, info: Info)
''', r'''	-- (2026-11-08) FiringRangeUI: the weapon's name, rarity pill (its colour, wider for longer words), kind and description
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
'''),
(r'''		setText("Board.NameTag.Label", info.ItemName)
''', r'''		setText("Board.NameTag.Label", info.ItemName)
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
'''),
(r'''		self:SetOwned(info.Owned, info.Price)
		setText("Board.Notice", "")
''', r'''		self:SetOwned(info.Owned, info.Price)
		setText(PATH.Notice, "")
'''),
(r'''		if root ~= nil then
			applyFade(1) -- the authored transparencies back (the next Show collects them again)
''', r'''		if firing ~= nil then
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
'''),
(r'''		setText("Board.Status", Hud.statusText(isOwned))
		local buy = part("Board.Buy")
''', r'''		setText("Board.Status", Hud.statusText(isOwned))
		refreshButtons()
		local buy = part(PATH.Buy)
'''),
(r'''	function self.Press(_self: Hud, name: string)
		local button = part("Board." .. name)
		splat(button)
		squash(button)
	end
''', r'''	function self.SetFavorite(_self: Hud, on: boolean)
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
'''),
(r'''		setText("Board.Notice", text or "")
''', r'''		setText(PATH.Notice, text or "")
'''),
(r'''		this:Notice(text)
		local buy = part("Board.Buy")
''', r'''		this:Notice(text)
		local buy = part(PATH.Buy)
'''),
(r'''		local chip = part("Board.Chip")
''', r'''		local chip = part(if firing ~= nil then "Firing.Info.Pill" else "Board.Chip")
'''),
(r'''		local exit = part("Board.Exit")
''', r'''		local exit = part(PATH.Exit)
'''),
(r'''		local buy = part("Board.Buy")
		if buy ~= nil and buy:IsA("GuiButton") then
			table.insert(connections, buy.Activated:Connect(function()
				local h = handlers
				if h ~= nil and shown then
					h.Buy()
				end
			end))
		end
''', r'''		local buy = part(PATH.Buy)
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
'''),
(r'''		rescale()
		fillKeys(state.Device)
''', r'''		applyLayout(state.Device)
		rescale()
		fillKeys(state.Device)
		-- (2026-11-08) FAVORITE: white + its splat while on (the splat fades with the HUD)
		if firing ~= nil then
			local target = if favoriteOn then 1 else 0
			favoriteA += (target - favoriteA) * (1 - math.exp(-math.max(0, dt) / 0.06))
			if math.abs(target - favoriteA) < 0.01 then
				favoriteA = target
			end
			local shape = part(PATH.Favorite .. ".Shape")
			if shape ~= nil and shape:IsA("ImageLabel") then
				shape.ImageColor3 = Hud.Dark:Lerp(Color3.new(1, 1, 1), favoriteA)
			end
			local label = part(PATH.Favorite .. ".Label")
			if label ~= nil and label:IsA("TextLabel") then
				label.TextColor3 = Color3.new(1, 1, 1):Lerp(Color3.new(0, 0, 0), favoriteA)
			end
			local splatImage = part(PATH.Favorite .. ".Splat")
			if splatImage ~= nil and splatImage:IsA("ImageLabel") then
				splatImage.ImageTransparency = 1 - favoriteA * alpha
			end
		end
'''),
(r'''			noticeUntil = 0
			setText("Board.Notice", "")
''', r'''			noticeUntil = 0
			setText(PATH.Notice, "")
'''),
(r'''		local buy = part("Board.Buy")
		local status = part("Board.Status")
''', r'''		local buy = part(PATH.Buy)
		local status = part("Board.Status")
'''),
(r'''			Exit = part("Board.Exit") ~= nil,
''', r'''			Exit = part(PATH.Exit) ~= nil,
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
'''),
]
name='Showroom.Range.Hud.lua'
s=open(name,encoding='utf-8').read()
bad=False
for i,(a,b) in enumerate(E):
    c=s.count(a)
    if c!=1:
        print('BAD',i,c,repr(a[:60])); bad=True
    else:
        s=s.replace(a,b)
if not bad:
    open(name,'w',encoding='utf-8').write(s)
    d=s.encode('utf-8'); h=0
    for x in d: h=(h*31+x)%4294967296
    print(name,len(d),h)
    json.dump(E,open('../patch3_hud.json','w'))
