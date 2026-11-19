local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("WL_Binder")
if not v then v = Instance.new("StringValue"); v.Name = "WL_Binder"; v.Archivable = true; v.Parent = f end
v.Value = v.Value .. [====[	-- from these values back to rest, after the delay
	local function enter(n: any, from: { [string]: number }, s: any, delay: number, fade: any?)
		for field, v in from do
			set(n, field, v)
			local rest = if field == "A" then n.RestA else REST[field]
			tw(n, field, v, rest, if field == "A" and fade ~= nil then fade else s, delay)
		end
	end
	local function bump(n: any, peak: number, time: number)
		n.BumpAt = m.t
		n.BumpPeak = peak
		n.BumpTime = time
		n.Dirty = true
	end
	local function shakeNode(n: any)
		n.ShakeAt = m.t
		n.Dirty = true
	end
	local function resetNode(n: any)
		for _, field in { "A", "Dx", "Dy", "S", "Sx", "Rot" } do
			m:cancel(n.Key .. field)
		end
		n.Dx, n.Dy, n.S, n.Sx, n.Rot, n.A = 0, 0, 1, 1, 0, n.RestA
		n.BumpAt, n.ShakeAt = nil, nil
		n.Dirty = true
	end

	local function applyNode(n: any, t: number)
		local s, dx = n.S, n.Dx
		local moving = false
		if n.BumpAt ~= nil then
			local u = (t - n.BumpAt) / n.BumpTime
			if u >= 1 then
				n.BumpAt = nil
				n.Dirty = true
			else
				s *= Motion.bump(u, n.BumpPeak)
				moving = true
			end
		end
		if n.ShakeAt ~= nil then
			local u = (t - n.ShakeAt) / T.Buy.ShakeTime
			if u >= 1 then
				n.ShakeAt = nil
				n.Dirty = true
			else
				dx += Motion.shake(u, T.Buy.Shake, T.Buy.ShakeSwings)
				moving = true
			end
		end
		if n.Dirty or moving then
			local bp, bs = n.BasePos, n.BaseSize
			local sx = s * n.Sx
			if n.GrowLeft then
				dx -= (1 - n.Sx) * bs.X.Scale * n.PW / 2
			end
			local obj = n.Obj
			obj.Position = UDim2.new(bp.X.Scale + dx / n.PW, bp.X.Offset, bp.Y.Scale + n.Dy / n.PH, bp.Y.Offset)
			obj.Size = UDim2.new(bs.X.Scale * sx, bs.X.Offset * sx, bs.Y.Scale * s, bs.Y.Offset * s)
			if n.Rot ~= 0 or n.Rotated then
				obj.Rotation = n.BaseRot + n.Rot
				n.Rotated = n.Rot ~= 0
			end
			n.Dirty = moving
		end
		local pe = if n.Parent ~= nil then math.max(n.Parent.Eff, 0) else screenAlpha
		local eff = math.clamp(n.A, 0, 1) * pe
		if eff ~= n.Eff then
			n.Eff = eff
			if n.Fader ~= nil then
				n.Fader:set(eff)
			end
		end
	end
	local function applyAll()
		local t = m.t
		for _, n in nodes do
			applyNode(n, t)
		end
	end

	------------------------------------------------------------------------------------------------
	-- the world behind: blur (live only: a clone in ServerStorage never blurs Studio) + scrim
	------------------------------------------------------------------------------------------------
	local blur: BlurEffect? = nil
	local blurSize = 0
	local function isLive(): boolean
		local player = Players.LocalPlayer
		if player == nil then
			return false
		end
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		return playerGui ~= nil and gui:IsDescendantOf(playerGui)
	end
	local function setBlur(_: any, v: number)
		blurSize = v
		local b = blur
		if b == nil or b.Parent == nil then
			if v <= 0 or not isLive() then
				return
			end
			local existing = Lighting:FindFirstChild(Binder.BlurName)
			if existing ~= nil and existing:IsA("BlurEffect") then
				b = existing
			else
				local made = Instance.new("BlurEffect")
				made.Name = Binder.BlurName
				made.Size = 0
				mark(made)
				made.Parent = Lighting
				b = made
			end
			blur = b
		end
		if b ~= nil then
			b.Size = v
		end
	end
	local function blurTo(to: number, s: any, delay: number?)
		m:tween("blur", nil, setBlur, blurSize, to, s, delay)
	end

	------------------------------------------------------------------------------------------------
	-- the 3-D gun and the slot pictures (the game's own models, skins on)
	------------------------------------------------------------------------------------------------
	local stage: any = LoadoutStage.new(P.Stage, {
		Calm = true,
		Layout = { Fit = "Side", Heading = math.rad(-12), Sway = 0 },
	})
	self.Preview = stage.Preview
	for _, d in P.Stage:GetChildren() do
		if not template[d] then
			mark(d)
		end
	end
	local stageShown: { Id: string?, Skin: string? } = {}
	local slotPics: { any } = {}
	for i = 1, 3 do
		slotPics[i] = safe(LoadoutStage.picture, P.Slots[i].Pic, nil, nil)
	end

	------------------------------------------------------------------------------------------------
	-- the template's moving parts
	------------------------------------------------------------------------------------------------
	local N: any = {} -- the nodes by part (one table: Binder.new stays far below Luau's 200 locals)
	N.Scrim = node(P.Scrim, nil)
	N.Title = node(P.Title, nil)
	N.Underline = node(P.Underline, nil)
	N.Close = node(P.Close, nil)
	N.Status = node(P.Status, nil)
	N.Tabs = {}
	for i = 1, 4 do
		N.Tabs[i] = node(P.Tabs[i].Button, nil)
	end
	N.Slots = {}
	N.SlotSels = {}
	for i = 1, 3 do
		N.Slots[i] = node(P.Slots[i].Button, nil)
		N.SlotSels[i] = node(P.Slots[i].Sel, N.Slots[i])
	end
	N.List = node(P.List, nil)
	N.Header = node(P.Header, N.List)
	N.Divider = node(P.Divider, N.List, { GrowLeft = true })
	N.Info = node(P.Info, nil)
	N.Card = node(P.TitleCard, N.Info)
	N.Name = node(P.Name, N.Card)
	N.Desc = node(P.Description, N.Card)
	N.Fav = node(P.Favorite, N.Card)
	N.Mastery = node(P.Mastery, N.Info)
	N.Ring = { node(P.Track, N.Mastery), node(P.ArcHolder, N.Mastery), node(P.Tier, N.Mastery) }
	N.Stats = {}
	N.Values = {}
	for j = 1, 5 do
		N.Stats[j] = node(P.Stat[j].Frame, N.Info)
		N.Values[j] = node(P.Stat[j].Value, N.Stats[j])
	end
	N.Action = node(P.Action, N.Info)
	N.ActionLabel = node(P.ActionLabel, N.Action)
	N.Bar = node(P.Bar, nil)
	N.BarButtons = {}
	N.Icons = {}
	for j, button in { P.Skins, P.Charms, P.Wraps } do
		N.BarButtons[j] = node(button, N.Bar)
		local icon = button:FindFirstChild("Icon")
		if icon ~= nil and icon:IsA("GuiObject") then
			N.Icons[j] = node(icon, N.BarButtons[j])
		end
	end
	N.Soon = {
		Charms = node(P.CharmsSoon, N.BarButtons[2], { RestA = 0 }),
		Wraps = node(P.WrapsSoon, N.BarButtons[3], { RestA = 0 }),
	}
	N.Stage = node(P.Stage, nil, { Fade = false })
	N.Preview = node(P.Preview, nil)
	N.Toast = node(P.Toast, nil, { RestA = 0 })

	------------------------------------------------------------------------------------------------
	-- state
	------------------------------------------------------------------------------------------------
	local view: any = nil
	local filled = false
	local loadoutIndex = 1
	local slot = 1
	local viewName = "Guns" -- "Guns" | "Skins"
	local list: { any } = {}
	local listKind = "Item" -- "Item" | "Skin"
	local sel = 1
	local gun: any = nil -- the gun whose skins show
	local openState = "Shown" -- "Shown" | "Opening" | "Closing" | "Closed"
	local closedAt: number? = nil
	local transition = 0
	local pendingSwap = false
	local busyUntil = 0
	local wornOverlay: { [string]: { Skin: string, Until: number } } = {}
	local favOverlay: { [string]: { On: boolean, Until: number } } = {}
	local seenSent: { [string]: boolean } = {}
	local slotShown: { [number]: { Id: string?, Skin: string? } } = {}
	local tabLook: { [number]: number } = {}
	local actionState: any = nil
	local actionInert: boolean? = nil
	local nameText, descText = "", ""
	local masteryFor: string? = nil
	local statsFor: string? = nil
	local arcV = 0
	local toastText = ""
	local pendingBought: any = nil
	local lastUnlockAt = -math.huge
	local equipPending: any = nil
	local coins = 0
	local gems = 0
	local mode = "Desktop"
	local forcedMode: string? = nil
	local lastViewport = Vector2.zero
	local favLit = false
	local rowsSpec: any = nil
	local rowPool: { any } = {}
	local shownRows = 0
	local rowsEffH = 1

	local function data(): any
		return if view ~= nil and type(view.Data) == "table" then view.Data else {}
	end
	local function loadout(): any
		return if view ~= nil then view.Loadout else nil
	end
	local function loadoutOf(d: any): number
		local i = tonumber(d.Selected) or 1
		return math.clamp(math.floor(i), 1, 4)
	end
	local function wornOf(id: string): string
		local o = wornOverlay[id]
		if o ~= nil and o.Until > m.t then
			return o.Skin
		end
		local ok, skin = pcall(FinalModel.wornSkin, id, data(), ctx, loadout())
		return if ok and type(skin) == "string" then skin else Model.DefaultSkin
	end
	local function favoriteOf(id: string): boolean
		local o = favOverlay[id]
		if o ~= nil and o.Until > m.t then
			return o.On
		end
		return FinalModel.isFavorite(id, data()) == true
	end
	local function itemsOf(s: number): { any }
		return Model.items(s, data(), ctx, loadout())
	end
	local function skinsOf(id: string): { any }
		local ok, l = pcall(FinalModel.skins, id, data(), ctx, loadout())
		local out = if ok and type(l) == "table" then l else {}
		local o = wornOverlay[id]
		if o ~= nil and o.Until > m.t then
			for _, s in out do
				s.Worn = s.SkinId == o.Skin
			end
		end
		return out
	end
	local function keyOf(e: any, kind: string): string
		return if kind == "Skin" then e.SkinId else e.Id
	end
	local function buildList(): ({ any }, string)
		if viewName == "Skins" and gun ~= nil then
			return skinsOf(gun.Id), "Skin"
		end
		return itemsOf(slot), "Item"
	end
	local function rowAt(i: number): any
		return if i >= 1 and i <= shownRows then rowPool[i] else nil
	end
	local function current(): any
		return list[sel]
	end
	-- the gun the info panel is about (the skins view keeps its gun)
	local function itemShown(): any
		if viewName == "Skins" then
			return gun
		end
		return list[sel]
	end
	local function interactive(): boolean
		return not destroyed and (openState == "Shown" or openState == "Opening") and m.t >= busyUntil
	end
	local function indexIn(l: { any }, kind: string, preferKey: string?): number
		if preferKey ~= nil then
			for i, e in l do
				if keyOf(e, kind) == preferKey then
					return i
				end
			end
		end
		if kind == "Skin" then
			for i, e in l do
				if e.Worn then
					return i
				end
			end
			return 1
		end
		local inSlot = Model.slotItem(loadout(), slot)
		for i, e in l do
			if e.Id == inSlot then
				return i
			end
		end
		return 1
	end

	------------------------------------------------------------------------------------------------
	-- small pieces: pictures, counters, the arc, rolls, the toast, SOON
	------------------------------------------------------------------------------------------------
	local function setPicture(pic: any, host: Instance, id: string?, skin: string?, tint: Color3?, faderNode: any?)
		if pic == nil then
			return
		end
		local s = if skin == Model.DefaultSkin then nil else skin
		safe(function()
			pic:Set(id, s)
		end)
		for _, c in host:GetChildren() do
			if not template[c] then
				if c:GetAttribute(RUNTIME) == nil then
					mark(c)
				end
				if c:IsA("ViewportFrame") or c:IsA("ImageLabel") then
					local f = if faderNode ~= nil then faderNode.Fader else nil
					if tint ~= nil then
						(c :: any).ImageColor3 = tint;
						(c :: any).ImageTransparency = 0.45 -- the gun as a dark silhouette (PLAN §3)
					end
					if f ~= nil then
						if f:base(c, "ImageTransparency") == nil then
							f:add(c)
						elseif tint ~= nil then
							f:rebase(c, "ImageTransparency", 0.45)
						end
						faderNode.Eff = -1
					end
				end
			end
		end
	end

	local function counter(target: Instance, commas: boolean): any
		local text = textOf(target)
		return { Target = target, V = 0, To = 0, Decimals = 0, Suffix = "", Final = text, Text = text, Commas = commas, Key = "count:" .. target:GetFullName() }
	end
	local function setCount(rec: any, v: number)
		rec.V = v
		local text = if math.abs(v - rec.To) < 1e-6 then rec.Final else fmtNum(v, rec.Decimals, rec.Commas) .. rec.Suffix
		if text ~= rec.Text then
			rec.Text = text
			setText(rec.Target, text)
		end
	end
	local function countTo(rec: any, value: string, number: number?, suffix: string?, animate: boolean, from: number?, s: any?, delay: number?)
		m:cancel(rec.Key)
		rec.Final = value
		if number == nil or not animate then
			rec.To = number or 0
			rec.V = number or 0
			rec.Text = value
			setText(rec.Target, value)
			return
		end
		rec.Decimals = decimalsOf(value)
		rec.Suffix = suffix or ""
		rec.To = number
		local start = from or 0
		setCount(rec, start)
		m:tween(rec.Key, rec, setCount, start, number, s, delay)
	end
	local killsRec = counter(P.KillsNow, true)
	local statRecs: { any } = {}
	for j = 1, 5 do
		statRecs[j] = counter(P.Stat[j].Value, false)
	end

	-- the mastery arc: two clipped half rings and the tip, from 12 o'clock clockwise (template_live.lua)
	local function setArc(_: any, v: number)
		arcV = v
		local p = math.clamp(v, 0, 1)
		edit(P.RightHalf, "Rotation", -180 + 360 * math.min(p, 0.5))
		edit(P.LeftHalf, "Rotation", if p <= 0.5 then 0 else -180 + 360 * p)
		edit(P.TipHolder, "Rotation", 360 * p)
		edit(P.Tip, "Visible", p > 0.02)
	end

	-- a label rolls up and out, the new words come up from below
	local function roll(n: any, apply: () -> (), outSpec: any, inSpec: any, dist: number)
		tw(n, "Dy", n.Dy, -dist, outSpec)
		tw(n, "A", n.A, 0, outSpec)
		m:at(outSpec.Time, function()
			apply()
			set(n, "Dy", dist)
			tw(n, "Dy", dist, 0, inSpec)
			tw(n, "A", 0, 1, inSpec)
		end, n.Key .. "roll")
	end
	local function stopRoll(n: any)
		m:cancel(n.Key .. "roll")
		set(n, "Dy", 0)
		set(n, "A", 1)
	end

	local function hideToast()
		m:cancel("toastOut")
		m:cancel("toastHide")
		set(N.Toast, "A", 0)
		set(N.Toast, "Dy", 0)
		edit(P.Toast, "Visible", false)
		toastText = ""
	end
	local function toast(text: string?, hold: number?)
		if type(text) ~= "string" or text == "" then
			return
		end
		local TT = T.Toast
		toastText = text
		setText(P.ToastLabel, text)
		edit(P.Toast, "Visible", true)
		tw(N.Toast, "A", N.Toast.A, 1, TT.In)
		set(N.Toast, "Dy", TT.Dy)
		tw(N.Toast, "Dy", TT.Dy, 0, TT.In)
		m:cancel("toastHide")
		m:at(TT.In.Time + (hold or TT.Hold), function()
			tw(N.Toast, "A", N.Toast.A, 0, TT.Out)
			m:at(TT.Out.Time, function()
				edit(P.Toast, "Visible", false)
				toastText = ""
			end, "toastHide")
		end, "toastOut")
	end

	local function hideSoon()
		for name, n in N.Soon do
			m:cancel("soon" .. name)
			m:cancel("soon" .. name .. "hide")
			resetNode(n)
			edit(n.Obj, "Visible", false)
		end
	end
	local function soon(name: string)
		local n = N.Soon[name]
		if n == nil then
			return
		end
		local key = "soon" .. name
		m:cancel(key .. "hide")
		edit(n.Obj, "Visible", true)
		set(n, "A", 1)
		set(n, "S", 0)
		tw(n, "S", 0, 1, T.Soon.In)
		m:at(T.Soon.In.Time + T.Soon.Hold, function()
			tw(n, "A", 1, 0, T.Soon.Out)
			tw(n, "S", 1, 0.7, T.Soon.Out)
			m:at(T.Soon.Out.Time, function()
				edit(n.Obj, "Visible", false)
				set(n, "S", 1)
				set(n, "A", 0)
			end, key .. "hide")
		end, key)
	end

	------------------------------------------------------------------------------------------------
	-- tabs (loadouts) and slots
	------------------------------------------------------------------------------------------------
	local function paintTab(i: number, v: number)
		tabLook[i] = v
		local t = P.Tabs[i]
		edit(t.Plate, "BackgroundColor3", C.TabClosed:Lerp(C.TabOpen, v))
		local text = t.Number:FindFirstChild("Text")
		local copy = t.Number:FindFirstChild("Shadow")
		if text ~= nil then
			edit(text, "TextColor3", C.TabClosedNumber:Lerp(C.TabOpenNumber, v))
		end
		if copy ~= nil then
			edit(copy, "TextColor3", C.TabClosedShadow:Lerp(C.TabOpenShadow, v))
		end
	end
	local function tabTo(i: number, on: boolean, instant: boolean)
		local key = "tab" .. i
		local to = if on then 1 else 0
		if instant then
			m:cancel(key)
			paintTab(i, to)
			return
		end
		m:tween(key, i, function(_: any, v: number)
			paintTab(i, v)
		end, tabLook[i] or (1 - to), to, T.Tab.Color)
	end

	local function slotLook(i: number, open: boolean)
		local s = P.Slots[i]
		edit(s.Rest, "Visible", not open)
		edit(s.RestStrip, "Visible", not open)
		edit(s.Sel, "Visible", open)
		edit(s.SelStrip, "Visible", open)
	end
	local function refreshSlotPicture(i: number, animate: boolean): (boolean, string?)
		local id = Model.slotItem(loadout(), i)
		local skin = if id ~= nil then wornOf(id) else nil
		if skin == Model.DefaultSkin then
]====]
return "WL_Binder part 2/6: " .. #v.Value
