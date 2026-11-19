--!strict
--[[
	WeaponsScreenMin — the minimal Weapons screen (Lobby Minimal build, lm-weapons, 2026-10-30; plan
	reference/lobby_minimal/screens/weapons/NOTES.md, every ★ pick W1-W21; record
	reference/lobby_minimal/build/weapons/CHANGES.md). Bound by the dispatcher LobbyController.Screens.WeaponsScreen
	when MinimalStyle.isMinimal() and the ScreenGui holds a `Minimal` frame (built in Edit by
	build/weapons/template_min.lua with MinimalKit); today's V2 / V1 bind otherwise (rollback: MinimalStyle
	LobbyStyle = "Current", no code change). Same API as V2:
	  new(gui, ctx, actions) -> binder:Refresh(view) / PlayIntro() / SetCategory(name) / CycleTab(dir) /
	  Select(itemId, skinId?) / GetSelection() / SetCurrency(coins, gems?) / Step(dt) / Notice(text, kind) /
	  SetInkColor(color) / HandleBack() / GetDefault() / Inspect() / Destroy(), the field .Preview (the stage's
	  WeaponPreview), test hooks _press(name) / _pick(key), Design = "Minimal".
	One page (W1): slot tabs on top, the slot's weapons as a list on the left, the shown weapon on the right with a
	Stats · Skins · Passives switch (W5). No Equip anywhere (the user, 2026-10-29): rows say In loadout / Owned / 🔒
	price; a press on a skin you own wears it, per gun (W3, actions.WearSkin -> RequestWearSkin); buying takes two
	presses and says when you're short before you press (W6, W7); gems say Soon (W8); the 3D gun stays still unless
	dragged (W9, LoadoutStage Calm). Motion: only MinimalKit's K1-K10, from this binder's clock (Step).
	Layout is code (WeaponsScreenMin.Layout(refs, mode)): the template builder calls it with "Desktop"; the binder
	again on every Fit mode change (Phone = 1097 x 507 under 500 pt tall).
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local LobbyController = script.Parent.Parent
local Client = LobbyController.Parent.Parent
local Kit = require(Client.UI.MinimalKit) :: any
local Style = require(ReplicatedStorage.Shared.Config.MinimalStyle) :: any
local Model = require(LobbyController.WeaponsMinModel) :: any
local LoadoutModel = require(LobbyController.LoadoutModel) :: any
local WeaponsModel = require(LobbyController.WeaponsModel) :: any
local LoadoutStage = require(LobbyController.LoadoutStage) :: any

local Min = {}
Min.Design = "Minimal"
Min.RuntimeAttribute = Kit.RuntimeAttribute
Min.Views = table.freeze({ "Stats", "Skins", "Passives" })
Min.WornHold = 5 -- seconds a worn skin shows before the profile must agree (a refusal or no answer puts it back)
Min.PassiveHold = 5

local C = Style.Color
local DOT = "·"

------------------------------------------------------------------------------------------------
-- helpers
------------------------------------------------------------------------------------------------
local function find(root: Instance?, path: string): Instance?
	local node = root
	for _, part in string.split(path, ".") do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(part)
	end
	return node
end

local function need(root: Instance?, path: string): any
	local node = find(root, path)
	if node == nil then
		error("WeaponsScreenMin: the template has no " .. path, 2)
	end
	return node
end

local function safe(fn: any, ...: any): ...any
	if type(fn) ~= "function" then
		return nil
	end
	local packed = table.pack(pcall(fn, ...))
	if not packed[1] then
		warn("[WeaponsScreenMin] " .. tostring(packed[2]))
		return nil
	end
	return table.unpack(packed, 2, packed.n)
end

local function place(obj: Instance?, box: { number }?)
	if obj ~= nil and box ~= nil then
		Kit.place(obj, box[1], box[2], box[3], box[4])
	end
end

local function show(obj: Instance?, on: boolean)
	if obj ~= nil and obj:IsA("GuiObject") then
		(obj :: GuiObject).Visible = on
	end
end

local function setText(obj: Instance?, text: string)
	if obj ~= nil then
		Kit.setText(obj, text)
	end
end

------------------------------------------------------------------------------------------------
-- refs + Layout (shared with the template builder)
------------------------------------------------------------------------------------------------

-- every static part of the template, by role
function Min.refs(root: Instance): { [string]: any }
	local canvas = need(root, "Canvas")
	local shellRoot = need(canvas, "Shell")
	local content = need(shellRoot, "Content")
	local list = need(content, "List")
	local det = need(content, "Details")
	local r: { [string]: any } = {
		Root = root, Canvas = canvas, ShellRoot = shellRoot, Content = content,
		Top = need(shellRoot, "Top"), Back = need(shellRoot, "Top.Back"), Title = need(shellRoot, "Top.Title"),
		Tabs = need(shellRoot, "Top.Tabs"), Currency = need(shellRoot, "Top.Currency"),
		Coins = need(shellRoot, "Top.Currency.Coins.Amount"), Gems = need(shellRoot, "Top.Currency.Gems.Amount"),
		Divider = need(shellRoot, "Divider"), Foot = need(shellRoot, "Foot"),
		List = list, Search = need(list, "Search"), Input = need(list, "Search.Input"), Placeholder = need(list, "Search.Placeholder"),
		SearchIcon = need(list, "Search.Icon"), SearchKey = need(list, "Search.Key"), Count = need(list, "Count"),
		Rows = need(list, "Rows"), Empty = need(list, "Empty"), EmptyText = need(list, "Empty.Text"), Clear = need(list, "Empty.Clear"),
		Note = need(list, "Note"), NoteIcon = need(list, "Note.Icon"), NoteText = need(list, "Note.Text"),
		Details = det, Name = need(det, "Name"), Meta = need(det, "Meta"), MetaDot = need(det, "Meta.Dot"), MetaText = need(det, "Meta.Text"),
		Chip = need(det, "Chip"), ChipDot = need(det, "Chip.Dot"), ChipLabel = need(det, "Chip.Label"),
		Stage = need(det, "Stage"), Lock = need(det, "Stage.Lock"), LockIcon = need(det, "Stage.Lock.Icon"),
		Spin = need(det, "Spin"), SpinIcon = need(det, "Spin.Icon"), SpinText = need(det, "Spin.Text"),
		ViewTabs = need(det, "ViewTabs"), ViewLine = need(det, "ViewLine"), Views = need(det, "Views"),
		Stats = need(det, "Views.Stats"), Caption = need(det, "Views.Stats.Caption"), CaptionDot = need(det, "Views.Stats.Caption.Dot"),
		CaptionText = need(det, "Views.Stats.Caption.Text"),
		Skins = need(det, "Views.Skins"), SkinGrid = need(det, "Views.Skins.Grid"), SkinsEmpty = need(det, "Views.Skins.Empty"),
		Passives = need(det, "Views.Passives"), Soon = need(det, "Views.Soon"),
		Action = need(det, "Action"), State = need(det, "Action.State"),
		Preview = need(det, "Action.Preview"), Gem = need(det, "Action.Gem"), Buy = need(det, "Action.Buy"),
		Toast = need(canvas, "Toast"), Focus = need(canvas, "Focus"),
		Templates = need(canvas, "Templates"), RowProto = need(canvas, "Templates.Row"), SkinProto = need(canvas, "Templates.SkinCard"),
	}
	r.Stat = {}
	for i = 1, 6 do
		local s = need(r.Stats, "Stat_" .. i)
		r.Stat[i] = { Frame = s, Label = need(s, "Label"), Value = need(s, "Value"), Delta = need(s, "Delta"),
			Bar = need(s, "Bar"), Fill = need(s, "Bar.Fill"), Tick = need(s, "Bar.Tick") }
	end
	r.Passive = {}
	for i = 1, 3 do
		local p = need(r.Passives, "Passive_" .. i)
		r.Passive[i] = { Frame = p, Tier = need(p, "Tier"), Roman = need(p, "Tier.Roman"), Name = need(p, "Name"), Text = need(p, "Text"),
			Switch = need(p, "Switch"), Knob = need(p, "Switch.Knob"), Lock = need(p, "Lock"), LockIcon = need(p, "Lock.Icon"),
			LockText = need(p, "Lock.Text"), LockBar = need(p, "Lock.Bar"), LockFill = need(p, "Lock.Bar.Fill"), Hit = need(p, "Hit") }
	end
	r.ViewTab = {}
	for i = 1, 3 do
		r.ViewTab[i] = need(r.ViewTabs, "Tab_" .. i)
	end
	r.ViewBar = need(r.ViewTabs, "Bar")
	return r
end

-- the shell table MinimalKit.layoutShell wants, from the refs
local function shellOf(r: { [string]: any }): any
	return {
		Root = r.ShellRoot, Top = r.Top, Back = r.Back, Title = r.Title, Tabs = r.Tabs, Currency = r.Currency, Coins = r.Coins,
		Gems = r.Gems, Divider = r.Divider, Content = r.Content, Foot = r.Foot, Mode = "Desktop",
	}
end
Min.shellOf = shellOf

-- one list row (a clone of Templates.Row) for a mode
function Min.layoutRow(row: Instance, mode: string)
	local L = Model.layout(mode).Row
	Kit.design(row, L.W, L.H)
	place(row:FindFirstChild("Hit"), { 0, 0, L.W, L.H })
	place(row:FindFirstChild("Ring"), { -5, -5, L.W + 10, L.H + 10 })
	place(row:FindFirstChild("Pic"), L.Pic)
	local name = row:FindFirstChild("RowName") :: TextLabel?
	place(name, L.Name)
	if name then
		name.TextSize = if mode == "Phone" then 18 else 22
	end
	local meta = row:FindFirstChild("Meta")
	show(meta, L.Meta ~= nil)
	place(meta, L.Meta)
	if meta and L.Meta then
		place(meta:FindFirstChild("Dot"), { 0, (L.Meta[4] - 8) / 2, 8, 8 })
		place(meta:FindFirstChild("Text"), { 16, 0, L.Meta[3] - 16, L.Meta[4] })
	end
	local status = row:FindFirstChild("Status")
	place(status, L.Status)
	place(row:FindFirstChild("New"), { L.W - 20, 12, 8, 8 })
	if status then
		local sw, sh = L.Status[3], L.Status[4]
		local chip = status:FindFirstChild("Chip")
		local text = status:FindFirstChild("Text") :: TextLabel?
		local price = status:FindFirstChild("Price") :: TextLabel?
		if mode == "Phone" then
			place(chip, { 0, (sh - 26) / 2, 130, 26 })
			place(text, { 0, 0, sw, sh })
			place(status:FindFirstChild("Lock"), { 0, (sh - 18) / 2, 18, 18 })
			place(status:FindFirstChild("Coin"), { 24, (sh - 22) / 2, 22, 22 })
			place(price, { 52, 0, sw - 52, sh })
			if price then
				price.TextXAlignment = Enum.TextXAlignment.Left
				price.TextSize = 18
			end
		else
			place(chip, { sw - 130, (sh - 26) / 2, 130, 26 })
			place(text, { 0, (sh - 22) / 2, sw, 22 })
			place(price, { sw - 80, (sh - 24) / 2, 80, 24 })
			place(status:FindFirstChild("Coin"), { sw - 80 - 28, (sh - 22) / 2, 22, 22 })
			place(status:FindFirstChild("Lock"), { sw - 80 - 28 - 26, (sh - 18) / 2, 18, 18 })
			if price then
				price.TextXAlignment = Enum.TextXAlignment.Right
				price.TextSize = 18
			end
		end
	end
	local edge = row:FindFirstChild("Edge")
	if edge then
		place(edge, { Style.Radius.Card - 2, 0, L.W - (Style.Radius.Card - 2) * 2, 3 })
	end
end

-- one skin card (a clone of Templates.SkinCard) for a mode
function Min.layoutSkin(card: Instance, mode: string)
	local S = Model.layout(mode).Skin
	Kit.design(card, S.W, S.H)
	place(card:FindFirstChild("Hit"), { 0, 0, S.W, S.H })
	place(card:FindFirstChild("Ring"), { -5, -5, S.W + 10, S.H + 10 })
	place(card:FindFirstChild("Edge"), { Style.Radius.Card - 2, 0, S.W - (Style.Radius.Card - 2) * 2, 3 })
	place(card:FindFirstChild("Pic"), { 8, 8, S.W - 16, S.PicH })
	local nm = card:FindFirstChild("SkinName")
	show(nm, S.Name)
	place(nm, { 12, S.H - 28, S.W - 24, 20 })
	place(card:FindFirstChild("Lock"), { S.W - 26, 8, 16, 16 })
	place(card:FindFirstChild("Check"), { S.W - 30, 8, 22, 22 })
	local check = card:FindFirstChild("Check")
	if check then
		place(check:FindFirstChild("Icon"), { 4, 4, 14, 14 })
	end
end

-- every static part for a mode ("Desktop" | "Phone"); runtime rows / skin cards are re-laid by the binder
function Min.Layout(r: { [string]: any }, mode: string)
	local L = Model.layout(mode)
	local phone = mode == "Phone"
	Kit.layoutShell(shellOf(r), mode)
	-- (phone) four tabs + both currency pills don't fit a 983 px top bar at the kit's 180 + 108 px pills: narrower pills
	local cur = r.Currency
	local coinsPill, gemsPill = cur:FindFirstChild("Coins"), cur:FindFirstChild("Gems")
	if coinsPill and gemsPill then
		local cw, gw = if phone then 120 else 180, if phone then 72 else 108
		local topW, th = Kit.size(r.Top)
		place(cur, { topW - (cw + 12 + gw), (th - 44) / 2, cw + 12 + gw, 44 })
		place(coinsPill, { 0, 0, cw, 44 })
		place(gemsPill, { cw + 12, 0, gw, 44 })
		for _, pill in { { coinsPill, cw }, { gemsPill, gw } } do
			place(pill[1]:FindFirstChild("Picture"), { 10, 9, 26, 26 })
			place(pill[1]:FindFirstChild("Amount"), { 44, 0, pill[2] - 56, 44 })
		end
	end
	-- the content follows the shell's Content design size
	place(r.List, L.List)
	show(r.Search, L.Search ~= nil)
	if L.Search then
		place(r.Search, L.Search)
		local w, h = L.Search[3], L.Search[4]
		place(r.SearchIcon, { 14, (h - 20) / 2, 20, 20 })
		place(r.Input, { 44, 0, w - 44 - 52, h })
		place(r.Placeholder, { 44, 0, w - 44 - 52, h })
		place(r.SearchKey, { w - 44, (h - 28) / 2, 30, 28 })
	end
	show(r.Count, L.Count ~= nil)
	place(r.Count, L.Count)
	place(r.Rows, L.Rows)
	place(r.Empty, L.Empty)
	if L.Empty then
		place(r.EmptyText, { 0, 20, L.Empty[3], 30 })
		place(r.Clear, { (L.Empty[3] - 200) / 2, 64, 200, 48 })
		local row = r.Clear:FindFirstChild("Row")
		place(row, { 0, 0, 200, 48 })
		local ring = r.Clear:FindFirstChild("Ring")
		place(ring, { -5, -5, 210, 58 })
	end
	show(r.Note, L.Note ~= nil)
	if L.Note then
		place(r.Note, L.Note)
		place(r.NoteIcon, { 0, (L.Note[4] - 20) / 2, 20, 20 })
		place(r.NoteText, { 30, 0, L.Note[3] - 30, L.Note[4] })
	end
	-- details
	place(r.Details, L.Details)
	local dw = L.Details[3]
	place(r.Name, L.Name)
	r.Name.TextSize = if phone then 22 else 28
	show(r.Meta, L.Meta ~= nil)
	if L.Meta then
		place(r.Meta, L.Meta)
		place(r.MetaDot, { 0, (L.Meta[4] - 8) / 2, 8, 8 })
		place(r.MetaText, { 16, 0, L.Meta[3] - 16, L.Meta[4] })
	end
	show(r.Chip, L.Chip ~= nil)
	if L.Chip then
		local cw = (r.Chip:GetAttribute("DesignW") :: number?) or 180
		place(r.Chip, { dw - L.Chip[1] - cw, L.Chip[2], cw, 26 })
	end
	place(r.Stage, L.Stage)
	local sw, sh = L.Stage[3], L.Stage[4]
	local ls = if phone then 52 else 72
	place(r.Lock, { (sw - ls) / 2, (sh - ls) / 2, ls, ls })
	place(r.LockIcon, { (ls - (if phone then 24 else 32)) / 2, (ls - (if phone then 24 else 32)) / 2, if phone then 24 else 32, if phone then 24 else 32 })
	show(r.Spin, L.Spin ~= nil)
	if L.Spin then
		place(r.Spin, L.Spin)
		place(r.SpinIcon, { 0, 3, 16, 16 })
		place(r.SpinText, { 22, 0, L.Spin[3] - 22, L.Spin[4] })
	end
	-- the view switch: three equal tabs (MinimalKit.fxTabs reads DesignX / DesignW and the Bar)
	local tw = L.ViewTabs[3]
	place(r.ViewTabs, { L.ViewTabs[1], L.ViewTabs[2], tw * 3 + 16, 48 })
	for i, tab in r.ViewTab do
		place(tab, { (i - 1) * (tw + 8), 0, tw, 48 })
		place(tab:FindFirstChild("Label"), { 0, 0, tw, 44 })
		place(tab:FindFirstChild("Ring"), { -5, -5, tw + 10, 58 })
	end
	place(r.ViewBar, { 16, 45, tw - 32, 3 })
	place(r.ViewLine, L.Line)
	place(r.Views, L.View)
	local vw, vh = L.View[3], L.View[4]
	for _, v in { r.Stats, r.Skins, r.Passives, r.Soon } do
		place(v, { 0, 0, vw, vh })
	end
	place(r.SkinGrid, { 0, 0, vw, vh })
	place(r.SkinsEmpty, { 0, 8, vw, 30 })
	-- stats: caption + 2 columns x 3 rows
	local S = L.Stat
	show(r.Caption, S.Caption)
	place(r.Caption, { 0, 0, vw, 20 })
	place(r.CaptionDot, { 0, 6, 8, 8 })
	place(r.CaptionText, { 16, 0, vw - 16, 20 })
	local colW = (vw - S.Gap) / 2
	for i, s in r.Stat do
		local cx = if i <= 3 then 0 else colW + S.Gap
		local cy = S.Y0 + ((i - 1) % 3) * S.Step
		place(s.Frame, { cx, cy, colW, S.H })
		place(s.Label, { 0, 0, colW * 0.6, 22 })
		s.Label.TextSize = S.LabelSize
		local deltaW = if S.Delta then 70 else 0
		place(s.Value, { colW * 0.4, -4, colW * 0.6 - deltaW - (if S.Delta then 6 else 0), 28 })
		s.Value.TextSize = if phone then 18 else 22
		show(s.Delta, S.Delta)
		place(s.Delta, { colW - 70, 0, 70, 22 })
		place(s.Bar, { 0, S.Bar, colW, S.BarH })
		place(s.Tick, { 0, -5, 3, S.BarH + 10 })
	end
	-- passives: 3 rows
	local PS = L.Passive
	for i, p in r.Passive do
		place(p.Frame, { 0, (i - 1) * PS.Step, vw, PS.H })
		place(p.Hit, { 0, 0, vw, PS.H })
		place(p.Tier, { 12, (PS.H - PS.Tier) / 2, PS.Tier, PS.Tier })
		place(p.Roman, { 0, 0, PS.Tier, PS.Tier })
		local nx = PS.Tier + 26
		place(p.Name, { nx, if PS.Text then 9 else (PS.H - 26) / 2, vw * 0.45, 26 })
		p.Name.TextSize = if phone then 18 else 22
		show(p.Text, PS.Text)
		place(p.Text, { nx, 37, vw * 0.55, 20 })
		place(p.Switch, { vw - 16 - 52, (PS.H - 30) / 2, 52, 30 })
		place(p.Knob, { 3, 3, 24, 24 })
		local lw = if phone then 200 else 340
		place(p.Lock, { vw - 16 - lw, 0, lw, PS.H })
		place(p.LockIcon, { 0, (PS.H - 16) / 2, 16, 16 })
		place(p.LockText, { 24, 0, lw - 24 - (if phone then 0 else 108), PS.H })
		p.LockText.TextSize = if phone then 18 else 15
		show(p.LockBar, not phone)
		place(p.LockBar, { lw - 96, (PS.H - 4) / 2, 96, 4 })
		place(p.LockFill, { 0, 0, 96, 4 })
	end
	place(r.Soon, { 0, 8, vw, 60 })
	-- the action row
	place(r.Action, L.Action)
	place(r.State, { 0, 0, L.LineW, L.Action[4] })
	r.State.TextSize = 18
	-- the toast (bottom 40 on desktop, 16 on phones) and the focus ring stay in canvas px
	local W = if phone then 1097 else 1920
	local H = if phone then 507 else 1080
	Kit.design(r.Canvas, W, H)
	place(r.Toast, { (W - 520) / 2, H - (if phone then 16 else 40) - 56, 520, 56 })
	place(r.Toast:FindFirstChild("Icon"), { 16, 17, 22, 22 })
	place(r.Toast:FindFirstChild("Message"), { 50, 0, 520 - 66, 56 })
	-- count + note + meta texts: >= 18 px on phones (≈ 14 pt)
	r.Count.TextSize = if phone then 18 else 13
	r.MetaText.TextSize = if phone then 18 else 15
end

------------------------------------------------------------------------------------------------
-- the binder
------------------------------------------------------------------------------------------------

function Min.new(gui: ScreenGui, ctx: any, actions: any): any
	local self: any = { Gui = gui, Design = "Minimal", Preview = nil }
	local root = need(gui, "Minimal") :: Frame
	local P = Min.refs(root)
	self._p = P
	local old = gui:FindFirstChild("Screen")
	if old ~= nil and old:IsA("GuiObject") then
		old.Visible = false
	end
	root.Visible = true
	P.Templates.Visible = false
	P.Focus.Visible = false

	local m = Kit.motion()
	self._m = m
	local connections: { RBXScriptConnection } = {}
	local wires: { any } = {}
	local destroyed = false
	local mode = "Desktop"

	-- state
	local view: any = nil
	local tab = 1
	local item: string? = nil
	local viewIndex = 1
	local query = ""
	local focused = false
	local shownSkin: string? = nil -- a skin pressed in the Skins view (locked ones show on the gun)
	local wornOverlay: { [string]: { Skin: string, Until: number } } = {}
	local passiveOverlay: { [string]: { List: { string }, Until: number } } = {}
	local ownedSeen: { [string]: boolean } = {}
	local focusIn = "List" -- "List" | "Details" (gamepad: where the focus is)
	local inputKind = "Keyboard"
	local seenSent: { [string]: boolean } = {}

	local function data(): any
		local d = if view ~= nil then view.Data else nil
		d = d or { Coins = 0, Owned = {}, Loadouts = {}, Selected = 1, Passives = {}, Seen = {} }
		-- the local overlays (a worn skin / passives shown at once, until the profile agrees or Hold runs out)
		local now = m.T
		local any = false
		for _, o in wornOverlay do
			if o.Until > now then
				any = true
			end
		end
		for _, o in passiveOverlay do
			if o.Until > now then
				any = true
			end
		end
		if not any then
			return d
		end
		local copy = table.clone(d)
		copy.SkinByGun = table.clone(if type(d.SkinByGun) == "table" then d.SkinByGun else {})
		for id, o in wornOverlay do
			if o.Until > now then
				copy.SkinByGun[id] = o.Skin
			end
		end
		copy.Passives = table.clone(if type(d.Passives) == "table" then d.Passives else {})
		for id, o in passiveOverlay do
			if o.Until > now then
				copy.Passives[id] = o.List
			end
		end
		return copy
	end
	local function loadout(): any
		return if view ~= nil and view.Loadout ~= nil then view.Loadout else {}
	end
	local function viewAll(): any
		return { Data = data(), Loadout = loadout(), Purchase = if view ~= nil then view.Purchase else nil }
	end

	-- fx
	local fxBack = Kit.fxButton(m, P.Back)
	local fxClear = Kit.fxButton(m, P.Clear)
	local fxPreview = Kit.fxButton(m, P.Preview)
	local fxGem = Kit.fxButton(m, P.Gem)
	local fxBuy = Kit.fxButton(m, P.Buy)
	local buyIcon = find(P.Buy, "Row.Icon")
	if buyIcon ~= nil and buyIcon:IsA("GuiObject") then
		Kit.fxSpinner(m, buyIcon)
	end
	local slotTabs: any = nil
	local viewTabs: any = nil
	local toast = Kit.fxToast(m, P.Toast)
	local coins = Kit.fxCount(m, P.Coins, 0)
	local stateDeny = Kit.denier(m, P.State)
	local blur = Kit.blur(m)
	local reveals = {
		Kit.reveal(m, P.Top, { Rise = -8 }),
		Kit.reveal(m, P.List),
		Kit.reveal(m, P.Details),
		Kit.reveal(m, P.Foot, { Rise = 8 }),
	}
	for _, rv in reveals do
		rv:Set(true)
	end
	local viewAlpha = { m:val(1), m:val(0), m:val(0) }
	local viewShift = { m:val(0), m:val(0), m:val(0) }
	local viewFaders = { Kit.fader(P.Stats), Kit.fader(P.Skins), Kit.fader(P.Passives) }
	local viewRoots = { P.Stats, P.Skins, P.Passives }
	local viewBase = { P.Stats.Position, P.Skins.Position, P.Passives.Position }
	local listAlpha, listShift = m:val(1), m:val(0)
	local rowsBase = P.Rows.Position
	local lockA = m:val(0)
	local statFill = {} :: { any }
	local statTick = {} :: { any }
	local statTickA = {} :: { any }
	local statNum = {} :: { any }
	local statText = {} :: { any }
	local statShown = {} :: { any } -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) each counter's last number, suffix, text
	for i = 1, 6 do
		statFill[i], statTick[i], statTickA[i], statNum[i] = m:val(0), m:val(0), m:val(0), m:val(0)
		statText[i] = { Text = "", Count = false, Suffix = "" }
		statShown[i] = { Text = "" }
	end
	local knob = { m:val(0), m:val(0), m:val(0) }
	local passiveDeny = {}
	for i = 1, 3 do
		passiveDeny[i] = Kit.denier(m, P.Passive[i].Frame)
	end
	local focusX, focusY, focusW, focusH, focusA = m:val(0), m:val(0), m:val(0), m:val(0), m:val(0)

	-- the stage: today's 3D gun, still (W9 Calm: no idle bob / sway / roll, no padlock drop or shard burst)
	local stage = LoadoutStage.new(P.Stage, {
		Calm = true,
		Layout = { Fit = "Side", Heading = math.rad(-12), Sway = 0 },
	})
	self.Preview = stage.Preview

	------------------------------------------------------------------------------------------------
	-- rows (one per item, built once; search shows / hides them)
	------------------------------------------------------------------------------------------------
	local rows: { [string]: any } = {}
	local rowOrder: { string } = {}
	local shownRows: { string } = {}
	local function makeRow(id: string): any
		local frame = P.RowProto:Clone() :: Frame
		frame.Name = "Row_" .. id
		Kit.mark(frame)
		frame.Visible = false
		frame.Parent = P.Rows
		Min.layoutRow(frame, mode)
		local rec: any = {
			Id = id, Frame = frame, Hit = need(frame, "Hit"), Name = need(frame, "RowName"), New = need(frame, "New"),
			Meta = need(frame, "Meta"), MetaDot = need(frame, "Meta.Dot"), MetaText = need(frame, "Meta.Text"),
			Status = need(frame, "Status"), Chip = need(frame, "Status.Chip"), StatusText = need(frame, "Status.Text"),
			StatusLock = need(frame, "Status.Lock"), StatusCoin = need(frame, "Status.Coin"), StatusPrice = need(frame, "Status.Price"),
			Edge = frame:FindFirstChild("Edge"), Fx = Kit.fxCard(m, frame), NewA = m:val(0), Pic = nil,
		}
		local host = need(frame, "Pic") :: GuiObject
		rec.Pic = safe(LoadoutStage.picture, host, nil, nil)
		m:each(function()
			rec.New.Visible = rec.NewA.V > 0.01
		end)
		rows[id] = rec
		table.insert(rowOrder, id)
		return rec
	end
	local function paintRow(rec: any, row: any)
		local phone = mode == "Phone"
		Kit.setText(rec.Name, row.Name)
		local edge = rec.Edge
		if edge ~= nil then
			edge.Visible = row.Rarity ~= nil
			edge.BackgroundColor3 = Style.rarity(row.Rarity)
		end
		rec.MetaDot.Visible = row.Rarity ~= nil
		rec.MetaDot.BackgroundColor3 = Style.rarity(row.Rarity)
		local meta = {}
		if row.Hit then
			table.insert(meta, string.upper(Model.TabLabels[row.Tab] or ""))
		end
		if row.Rarity then
			table.insert(meta, row.Rarity)
		end
		table.insert(meta, row.Class)
		Kit.setText(rec.MetaText, table.concat(meta, " " .. DOT .. " "))
		-- status
		local status = row.Status
		rec.Chip.Visible = status == "InLoadout" and not phone
		rec.StatusText.Visible = status == "Owned" or status == "Soon" or (status == "InLoadout" and phone)
		rec.StatusText.TextColor3 = if status == "InLoadout" then C.T1 else C.T3
		rec.StatusText.TextSize = if phone then 18 else 15
		Kit.setText(rec.StatusText, if status == "Soon" then "Soon" elseif status == "InLoadout" then "● In loadout" else "Owned")
		rec.StatusText.TextXAlignment = if phone then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
		local locked = status == "Locked"
		rec.StatusLock.Visible = locked
		rec.StatusCoin.Visible = locked
		rec.StatusPrice.Visible = locked
		if locked then
			Kit.setText(rec.StatusPrice, Kit.fmt(row.Price))
		end
		rec.Frame:SetAttribute("Status", status)
		rec.NewA:to(if row.New then 1 else 0, Style.Motion.K6.Select, "outQuad")
		safe(function()
			local worn = safe(Model.wornSkin, row.Id, data(), loadout(), ctx)
			rec.Pic:Set(row.Id, if worn == Model.DefaultSkin then nil else worn)
		end)
	end
	local function layoutRows()
		local L = Model.layout(mode).Row
		local y = 0
		for i, id in shownRows do
			local rec = rows[id]
			rec.Frame.Size = UDim2.fromOffset(L.W, L.H)
			rec.Frame.Position = UDim2.fromOffset(L.W / 2, (i - 1) * L.Step + L.H / 2)
			y = (i - 1) * L.Step + L.H
		end
		P.Rows.CanvasSize = UDim2.fromOffset(0, y)
		local box = Model.layout(mode).Rows
		local scrolls = box ~= nil and y > box[4]
		P.Rows.ScrollingEnabled = scrolls
		P.Rows.ScrollBarThickness = if scrolls then 4 else 0
	end

	------------------------------------------------------------------------------------------------
	-- skin cards (one grid per gun, built on first use) and passive rows
	------------------------------------------------------------------------------------------------
	local grids: { [string]: { Frame: Instance, Cards: { [string]: any }, Order: { string } } } = {}
	local function grid(id: string): any
		if grids[id] ~= nil then
			return grids[id]
		end
		local holder = Kit.make("Frame", { Name = "Grid_" .. id, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, P.SkinGrid)
		Kit.mark(holder)
		local g = { Frame = holder, Cards = {}, Order = {} }
		for _, s in safe(Model.skins, id, data(), loadout(), ctx) or {} do
			local card = P.SkinProto:Clone() :: Frame
			card.Name = "Skin_" .. s.SkinId
			Kit.mark(card)
			card.Parent = holder
			Min.layoutSkin(card, mode)
			local rec: any = { Skin = s, Frame = card, Hit = need(card, "Hit"), Name = need(card, "SkinName"), Lock = need(card, "Lock"),
				Check = need(card, "Check"), Edge = card:FindFirstChild("Edge"), Fx = Kit.fxCard(m, card), CheckA = m:val(0) }
			local host = need(card, "Pic") :: GuiObject
			rec.Pic = safe(LoadoutStage.picture, host, id, if s.SkinId == Model.DefaultSkin then nil else s.SkinId)
			m:each(function()
				rec.Check.Visible = rec.CheckA.V > 0.01
			end)
			g.Cards[s.SkinId] = rec
			table.insert(g.Order, s.SkinId)
		end
		grids[id] = g
		return g
	end
	local function layoutGrid(g: any)
		local S = Model.layout(mode).Skin
		local vw = Model.layout(mode).View[3]
		local bottom = 0
		for i, sid in g.Order do
			local rec = g.Cards[sid]
			local col, rowN = (i - 1) % S.Cols, math.floor((i - 1) / S.Cols)
			local x, y = col * (S.W + S.Gx), rowN * (S.H + S.Gy)
			rec.Frame.Size = UDim2.fromOffset(S.W, S.H)
			rec.Frame.Position = UDim2.fromOffset(x + S.W / 2, y + S.H / 2)
			bottom = y + S.H
		end
		g.Frame.Size = UDim2.new(0, vw, 0, math.max(bottom, 1))
		g.Frame.Position = UDim2.fromOffset(vw / 2, math.max(bottom, 1) / 2)
		P.SkinGrid.CanvasSize = UDim2.fromOffset(0, bottom)
		local vh = Model.layout(mode).View[4]
		local scrolls = bottom > vh
		P.SkinGrid.ScrollingEnabled = scrolls
		P.SkinGrid.ScrollBarThickness = if scrolls then 4 else 0
	end

	------------------------------------------------------------------------------------------------
	-- painting the details
	------------------------------------------------------------------------------------------------
	local function current(): string
		return item or "InkAK"
	end
	local function kindOf(id: string): string
		return safe(LoadoutModel.kindOf, id, ctx) or "Gun"
	end
	local function paintChip(status: string)
		local text = if status == "InLoadout" then "In your loadout" elseif status == "Owned" then "Owned" elseif status == "Soon" then "Soon" else "Locked"
		Kit.setText(P.ChipLabel, string.upper(text))
		P.ChipDot.Visible = status == "InLoadout"
		P.ChipDot.BackgroundColor3 = C.Accent
		P.ChipLabel.TextColor3 = if status == "InLoadout" then C.T1 else C.T2
	end
	local function statusOf(id: string): string
		local d = data()
		if WeaponsModel.isSoon(id) then
			return "Soon"
		end
		local owned = safe(WeaponsModel.owns, id, d, ctx) == true
		if not owned then
			return "Locked"
		end
		return if safe(WeaponsModel.equipped, id, loadout(), ctx) == true then "InLoadout" else "Owned"
	end
	local function paintStats(animate: boolean)
		local id = current()
		local st = safe(Model.stats, id, data(), loadout(), ctx)
		if st == nil then
			return
		end
		Kit.setText(P.CaptionText, st.Caption)
		P.CaptionDot.Visible = st.CaptionDot
		P.CaptionDot.BackgroundColor3 = C.Accent
		for i, s in P.Stat do
			local row = st.Rows[i]
			s.Frame.Visible = row ~= nil and row.Label ~= ""
			if row ~= nil then
				Kit.setText(s.Label, if mode == "Phone" then row.Label else string.upper(row.Label))
				local hasBar = row.Bar ~= nil
				s.Bar.Visible = hasBar
				local n = Model.valueNumber(row.Text)
				local suffix = if n ~= nil then string.gsub(row.Text, "^[%d,%.]+", "") else ""
				local counts = hasBar and n ~= nil and not string.find(row.Text, "×", 1, true)
				statText[i] = { Text = row.Text, Count = counts, Suffix = suffix }
				if counts then
					if animate then
						statNum[i]:to(n :: number, Style.Motion.K8.Count, "outCubic")
					else
						statNum[i]:set(n :: number)
					end
				end
				if hasBar then
					statFill[i]:to(row.Bar, if animate then Style.Motion.K8.Count else 0, "outCubic")
				else
					statFill[i]:set(0)
				end
				if row.Tick ~= nil then
					statTick[i]:to(row.Tick, if animate then Style.Motion.K8.Count else 0, "outCubic")
					statTickA[i]:to(1, Style.Motion.K6.Select, "outQuad")
				else
					statTickA[i]:set(0)
				end
				Kit.setText(s.Delta, row.Delta or "")
				s.Delta.TextColor3 = C.T2
			end
		end
	end
	local function paintPassives()
		local id = current()
		local list = safe(Model.passives, id, data(), ctx) or {}
		for i, p in P.Passive do
			local row = list[i]
			p.Frame.Visible = row ~= nil
			if row ~= nil then
				Kit.setText(p.Roman, row.Roman)
				Kit.setText(p.Name, row.Name .. (if row.New then "  •" else ""))
				Kit.setText(p.Text, row.Text .. " " .. DOT .. " " .. row.Detail)
				p.Switch.Visible = row.Unlocked
				p.Lock.Visible = not row.Unlocked
				knob[i]:to(if row.On then 1 else 0, Style.Motion.K6.Select, "outQuad")
				if not row.Unlocked then
					local owned = safe(WeaponsModel.owns, id, data(), ctx) == true
					Kit.setText(p.LockText, if not owned then "Buy the gun to unlock"
						elseif mode == "Phone" then string.format("%d / %d kills", row.Have, row.Need)
						else string.format("Unlocks at %d kills %s %d / %d", row.Need, DOT, row.Have, row.Need))
					p.LockFill.Size = UDim2.fromScale(if row.Need > 0 then math.clamp(row.Have / row.Need, 0, 1) else 0, 1)
					p.LockFill.Position = UDim2.fromScale((if row.Need > 0 then math.clamp(row.Have / row.Need, 0, 1) else 0) / 2, 0.5)
				end
			end
		end
	end
	local function paintSkins()
		local id = current()
		for _, g in grids do
			g.Frame.Visible = false
		end
		local kind = kindOf(id)
		if kind ~= "Gun" and kind ~= "Utility" then
			P.SkinsEmpty.Visible = false
			return
		end
		local g = grid(id)
		g.Frame.Visible = true
		layoutGrid(g)
		local worn = safe(Model.wornSkin, id, data(), loadout(), ctx) or Model.DefaultSkin
		local owned = safe(WeaponsModel.owns, id, data(), ctx) == true
		local d = data()
		for sid, rec in g.Cards do
			local s = rec.Skin
			local ownSkin = sid == Model.DefaultSkin or (type(d.Owned) == "table" and type(d.Owned[id]) == "table" and d.Owned[id][sid] == true)
			rec.Owned = ownSkin
			rec.Fx:Select(sid == worn and owned)
			rec.CheckA:to(if sid == worn and owned then 1 else 0, Style.Motion.K6.Select, "outQuad")
			rec.Fx:Hover(sid == shownSkin and not ownSkin)
			rec.Lock.Visible = not ownSkin
			rec.Name.TextColor3 = if ownSkin then C.T1 else C.T3
			Kit.setText(rec.Name, s.Name)
			if rec.Edge then
				rec.Edge.Visible = true
				rec.Edge.BackgroundColor3 = Style.rarity(s.Rarity)
			end
			local pic = need(rec.Frame, "Pic")
			for _, d2 in pic:GetDescendants() do
				if d2:IsA("ViewportFrame") then
					d2.ImageTransparency = if ownSkin then 0 else 0.65
				elseif d2:IsA("ImageLabel") then
					d2.ImageTransparency = if ownSkin then 0 else 0.65
				end
			end
		end
		P.SkinsEmpty.Visible = #g.Order == 0
		Kit.setText(P.SkinsEmpty, "No skins for the " .. (safe(LoadoutModel.name, id, ctx) or id) .. " yet.")
	end
	local function paintActions()
		local id = current()
		local a = safe(Model.actions, id, viewAll(), ctx, Min.Views[viewIndex], shownSkin, mode == "Phone")
		if a == nil then
			return
		end
		Kit.setText(P.State, a.Line)
		P.State.TextColor3 = if a.Danger then C.Danger else C.T2
		stateDeny:Rebase()
		local byRole: { [string]: any } = {}
		for _, b in a.Buttons do
			byRole[b.Role] = b
		end
		local order = { { P.Preview, fxPreview, "Preview" }, { P.Gem, fxGem, "Gem" }, { P.Buy, fxBuy, "Buy" } }
		local x = Model.layout(mode).Action[3]
		local gap = 12
		for i = #order, 1, -1 do
			local btn, fx, role = order[i][1], order[i][2], order[i][3]
			local b = byRole[role]
			btn.Visible = b ~= nil
			if b ~= nil then
				local label = need(btn, "Row.Label")
				local coin = btn:FindFirstChild("Row") and btn.Row:FindFirstChild("Coin")
				local icon = btn:FindFirstChild("Row") and btn.Row:FindFirstChild("Icon")
				local text = b.Text
				if role == "Buy" and b.Coin then
					text = (if b.Armed then Model.ConfirmText .. " " .. DOT .. " " else "Buy ") .. Kit.fmt(b.Price or 0)
				elseif role == "Buy" and b.Armed then
					text = Model.ConfirmText .. " " .. DOT .. " " .. Kit.fmt(b.Price or 0)
				end
				Kit.setText(label, text)
				label.Visible = true
				if coin then
					coin.Visible = role == "Buy" and (b.Coin or b.Armed)
				end
				if icon then
					icon.Visible = role ~= "Buy" or b.Busy == true
				end
				fx:SetKind(b.Kind)
				local h = if b.Kind == "Primary" then 56 else 48
				local w = math.max(if role == "Gem" then 120 else 150, #text * 10 + 64 + (if coin and coin.Visible then 28 else 0))
				if mode == "Phone" then
					-- (phone) narrower Preview / Soon so three buttons and the state line share the 611 px row
					w = if role == "Preview" then 124 elseif role == "Gem" then 96 else math.max(150, #text * 9 + 52 + (if coin and coin.Visible then 26 else 0))
				end
				x -= w
				Kit.place(btn, x, (Model.layout(mode).Action[4] - h) / 2, w, h)
				Kit.place(need(btn, "Row"), 0, 0, w, h)
				local ring = btn:FindFirstChild("Ring")
				if ring then
					Kit.place(ring, -5, -5, w + 10, h + 10)
				end
				fx:Rebase()
				x -= gap
				btn:SetAttribute("Role", role)
				btn:SetAttribute("Busy", b.Busy == true)
				btn:SetAttribute("Need", b.Need or 0)
				btn:SetAttribute("Armed", b.Armed == true)
			end
		end
		-- the state line takes what the buttons leave (never under a button)
		local lineW = math.min(Model.layout(mode).LineW, math.max(0, x + gap - 12))
		Kit.place(P.State, 0, 0, if #a.Buttons > 0 then lineW else Model.layout(mode).Action[3], Model.layout(mode).Action[4])
		stateDeny:Rebase()
	end
	local function paintHeader()
		local id = current()
		Kit.setText(P.Name, safe(LoadoutModel.name, id, ctx) or id)
		local meta = safe(Model.meta, id, data(), ctx) or { Parts = {} }
		P.MetaDot.Visible = meta.Rarity ~= nil
		P.MetaDot.BackgroundColor3 = Style.rarity(meta.Rarity)
		Kit.setText(P.MetaText, table.concat(meta.Parts, " " .. DOT .. " "))
		paintChip(statusOf(id))
		local kind = kindOf(id)
		local soon = WeaponsModel.isSoon(id)
		P.Spin.Visible = mode ~= "Phone" and (kind == "Gun" or kind == "Utility")
		P.ViewTabs.Visible = not (kind == "Ability" or soon)
		P.ViewLine.Visible = P.ViewTabs.Visible
		Kit.setText(need(P.ViewTab[2], "Label"), string.format("Skins %d", #(safe(Model.skins, id, data(), loadout(), ctx) or {})))
		local owned = safe(WeaponsModel.owns, id, data(), ctx) == true
		Kit.setText(need(P.ViewTab[3], "Label"), if owned then string.format("Passives %d/2", safe(Model.passiveCount, id, data()) or 0) else "Passives")
		P.Soon.Visible = soon
		Kit.setText(P.Soon, "This slot opens when new abilities arrive. More abilities are on the way.")
	end
	local function paintStage(animate: boolean)
		local id = current()
		local kind = kindOf(id)
		local soon = WeaponsModel.isSoon(id)
		local status = statusOf(id)
		local skinId: string? = nil
		if not soon and kind ~= "Ability" then
			skinId = shownSkin or safe(Model.wornSkin, id, data(), loadout(), ctx)
		end
		local lockedSkin = false
		if shownSkin ~= nil and viewIndex == 2 then
			local d = data()
			lockedSkin = shownSkin ~= Model.DefaultSkin and not (type(d.Owned) == "table" and type(d.Owned[id]) == "table" and d.Owned[id][shownSkin] == true)
		end
		local locked = (status == "Locked") or lockedSkin
		safe(function()
			stage:Show(id, if skinId == Model.DefaultSkin then nil else skinId, { Locked = locked and not soon, Soon = soon, Kind = kind }, if animate then "Swap" else "Instant")
		end)
		self.Preview = stage.Preview
		lockA:to(if locked and not soon then 1 else 0, Style.Motion.K6.Select, "outQuad")
	end
	local function setViewVisible(i: number, instant: boolean, dir: number)
		for v = 1, 3 do
			local on = v == i
			if instant then
				viewAlpha[v]:set(if on then 1 else 0)
				viewShift[v]:set(0)
			elseif on then
				viewAlpha[v]:set(0)
				viewShift[v]:set(Style.Motion.K3.Shift * dir)
				viewAlpha[v]:to(1, Style.Motion.K3.Content, "outCubic", 0.06)
				viewShift[v]:to(0, Style.Motion.K3.Content, "outCubic", 0.06)
			else
				viewAlpha[v]:to(0, 0.1, "inCubic")
				viewShift[v]:to(-Style.Motion.K3.Shift * dir, 0.1, "inCubic")
			end
		end
	end
	local function paintDetails(animate: boolean)
		paintHeader()
		paintStats(animate)
		paintSkins()
		paintPassives()
		paintActions()
		paintStage(animate)
	end

	-- MarkSeen (W15): what lit the lobby's red "!" clears when the weapon shows
	local function markSeen(id: string)
		local keys = safe(WeaponsModel.newKeys, id, data(), ctx)
		if type(keys) ~= "table" or #keys == 0 then
			return
		end
		local fresh = {}
		for _, k in keys do
			if not seenSent[k] then
				seenSent[k] = true
				table.insert(fresh, k)
			end
		end
		if #fresh > 0 then
			safe(actions.MarkSeen, fresh)
		end
	end

	------------------------------------------------------------------------------------------------
	-- the list
	------------------------------------------------------------------------------------------------
	local function rebuildList(animateDir: number?)
		local list = safe(Model.list, tab, query, data(), ctx, loadout()) or {}
		table.clear(shownRows)
		for _, rec in rows do
			rec.Frame.Visible = false
		end
		for _, row in list do
			local rec = rows[row.Id] or makeRow(row.Id)
			rec.Row = row
			paintRow(rec, row)
			rec.Frame.Visible = true
			table.insert(shownRows, row.Id)
		end
		layoutRows()
		Kit.setText(P.Count, safe(Model.count, tab, list, query) or "")
		local empty = #list == 0
		P.Empty.Visible = empty
		if empty then
			Kit.setText(P.EmptyText, string.format('Nothing matches "%s"', query))
		end
		for id, rec in rows do
			rec.Fx:Select(id == item)
		end
		if animateDir ~= nil then
			listAlpha:set(0)
			listShift:set(Style.Motion.K3.Shift * animateDir)
			listAlpha:to(1, Style.Motion.K3.Content, "outCubic")
			listShift:to(0, Style.Motion.K3.Content, "outCubic")
		end
		-- gamepad: the rows go up / down, right goes into the details
		local prev: GuiObject? = nil
		for i, id in shownRows do
			local hit = rows[id].Hit :: GuiObject
			hit.NextSelectionUp = if i > 1 then rows[shownRows[i - 1]].Hit else (if P.Search.Visible then P.Input else nil)
			hit.NextSelectionDown = if i < #shownRows then rows[shownRows[i + 1]].Hit else nil
			hit.NextSelectionRight = if P.ViewTabs.Visible then P.ViewTab[viewIndex] else P.Preview
			prev = hit
		end
	end

	local function select(id: string, animate: boolean, dir: number?)
		local prev = item
		item = id
		shownSkin = nil
		for rid, rec in rows do
			rec.Fx:Select(rid == id)
			if rid == id then
				rec.Fx:Press()
			end
		end
		local kind = kindOf(id)
		if (kind == "Ability" or WeaponsModel.isSoon(id)) and viewIndex ~= 1 then
			viewIndex = 1
			if viewTabs then
				viewTabs:Set(1, true)
			end
			setViewVisible(1, true, 1)
		end
		paintDetails(animate and prev ~= nil and prev ~= id)
		if animate and prev ~= id then
			-- K3 cross-fade of the shown view
			viewAlpha[viewIndex]:set(0)
			viewShift[viewIndex]:set(8 * (dir or 1))
			viewAlpha[viewIndex]:to(1, Style.Motion.K3.Content, "outCubic")
			viewShift[viewIndex]:to(0, Style.Motion.K3.Content, "outCubic")
		end
		markSeen(id)
	end

	local function setTab(i: number, dir: number, keepItem: boolean?)
		tab = math.clamp(i, 1, #Model.Tabs)
		if query ~= "" then
			query = ""
			P.Input.Text = ""
		end
		rebuildList(dir)
		if not keepItem then
			local slotKey = Model.slotKeyOf(tab)
			local inSlot = safe(LoadoutModel.slotItem, slotKey, loadout(), ctx)
			local first = shownRows[1]
			local pick = if inSlot ~= nil and rows[inSlot] ~= nil and table.find(shownRows, inSlot) then inSlot else first
			if pick ~= nil then
				select(pick, true, dir)
			end
		end
	end

	local function setView(i: number, dir: number)
		if i == viewIndex then
			return
		end
		if i ~= 2 and shownSkin ~= nil then
			shownSkin = nil
			paintStage(true)
		end
		viewIndex = i
		setViewVisible(i, false, dir)
		paintSkins()
		paintActions()
	end

	------------------------------------------------------------------------------------------------
	-- presses
	------------------------------------------------------------------------------------------------
	local pressers: { [string]: () -> () } = {}
	local function say(kind: string, info: any?)
		local text, k = Model.toast(kind, info)
		if text ~= "" then
			toast:Show(text, if k == "Error" then "Error" else "Ok")
		end
	end

	local function pressBuy()
		local id = current()
		fxBuy:Press()
		if P.Buy:GetAttribute("Busy") then
			return
		end
		local needCoins = P.Buy:GetAttribute("Need") :: number?
		if (needCoins or 0) > 0 then
			fxBuy:Deny()
			stateDeny:Deny()
			say("Poor", { Need = needCoins })
			return
		end
		safe(actions.Buy, { ItemId = id, SkinId = Model.DefaultSkin }) -- (2026-11-13, audit Modular client_ui_lobby#37)
		paintActions()
	end
	local function pressPreview()
		local id = current()
		fxPreview:Press()
		local skin = safe(Model.wornSkin, id, data(), loadout(), ctx)
		if type(actions.Preview) == "function" then
			safe(actions.Preview, id, if skin == Model.DefaultSkin then nil else skin)
		else
			safe(actions.Soon, P.Preview, "Preview")
		end
	end
	local function pressGem()
		fxGem:Press()
		say("Gems")
	end
	local function pressBack()
		fxBack:Press()
		safe(actions.Back)
	end
	local function wear(sid: string)
		local id = current()
		local g = grid(id)
		local rec = g.Cards[sid]
		if rec == nil then
			return
		end
		rec.Fx:Press()
		local owned = safe(WeaponsModel.owns, id, data(), ctx) == true
		if not rec.Owned then
			shownSkin = sid
			paintStage(true)
			paintSkins()
			paintActions()
			local source = rec.Skin.Source
			if type(source) == "table" and source.Kind == "Bundle" and type(actions.Bundle) == "function" then
				safe(actions.Bundle, id)
			else
				say("Source", { Source = source })
			end
			return
		end
		if not owned then
			shownSkin = sid
			paintStage(true)
			say("BuyFirst", { Name = safe(LoadoutModel.name, id, ctx) })
			return
		end
		shownSkin = nil
		if type(actions.WearSkin) == "function" then
			-- (W3 A) worn per gun: RequestWearSkin (the server keeps SkinByGun and every loadout slot holding the gun)
			safe(actions.WearSkin, id, sid)
		elseif safe(WeaponsModel.equipped, id, loadout(), ctx) == true and type(actions.Equip) == "function" then
			-- (W3 B, no server work) the gun already sits in your loadout: the existing loadout save keeps the gun and
			-- sets that slot's skin (no Equip button: the gun doesn't change)
			safe(actions.Equip, id, sid)
		else
			shownSkin = sid
			paintStage(true)
			say("PickFirst", { Name = safe(LoadoutModel.name, id, ctx) })
			return
		end
		wornOverlay[id] = { Skin = sid, Until = m.T + Min.WornHold }
		paintSkins()
		paintStage(true)
		paintActions()
		if rows[id] and rows[id].Row then
			paintRow(rows[id], rows[id].Row)
		end
		say("Worn", { SkinId = sid, SkinName = rec.Skin.Name, Name = safe(LoadoutModel.name, id, ctx) })
	end
	local function togglePassive(i: number)
		local id = current()
		local list = safe(Model.passives, id, data(), ctx) or {}
		local row = list[i]
		if row == nil then
			return
		end
		if not row.Unlocked then
			passiveDeny[i]:Deny()
			say("PassiveLocked", { Name = row.Name, Need = row.Need })
			return
		end
		local newList, reason = safe(WeaponsModel.toggle, id, row.Id, data(), ctx)
		if newList == nil then
			passiveDeny[i]:Deny()
			if reason == "Full" then
				say("PassiveFull")
			end
			return
		end
		passiveOverlay[id] = { List = newList, Until = m.T + Min.PassiveHold }
		safe(actions.SetPassives, id, newList)
		paintPassives()
		paintHeader()
		paintStats(true)
		paintActions()
		say(if row.On then "PassiveOff" else "PassiveOn", { Name = row.Name, Detail = row.Detail })
	end

	pressers.Buy = pressBuy
	pressers.Preview = pressPreview
	pressers.Gem = pressGem
	pressers.Back = pressBack
	pressers.Clear = function()
		fxClear:Press()
		query = ""
		P.Input.Text = ""
		rebuildList(nil)
	end

	local function wire(button: GuiButton, fn: () -> (), sound: string?, onHover: ((boolean) -> ())?)
		local w = Kit.wire(button, fn, {
			Sound = sound,
			OnHover = onHover,
			OnFocus = function(on: boolean)
				if on then
					self:_focus(button)
				end
			end,
		})
		table.insert(wires, w)
	end
	wire(P.Back, pressBack, "UiBack", function(on) fxBack:Hover(on) end)
	wire(P.Clear, pressers.Clear, "UiClick", function(on) fxClear:Hover(on) end)
	wire(P.Preview, pressPreview, "UiClick", function(on) fxPreview:Hover(on) end)
	wire(P.Gem, pressGem, "UiClick", function(on) fxGem:Hover(on) end)
	wire(P.Buy, pressBuy, "UiClick", function(on) fxBuy:Hover(on) end)

	-- slot tabs (K3)
	slotTabs = Kit.fxTabs(m, P.Tabs, function(i: number, dir: number)
		setTab(i, dir)
	end)
	for i, t in slotTabs.Items do
		pressers["Tab" .. i] = function()
			slotTabs:Set(i)
		end
		wire(t, pressers["Tab" .. i], "UiClick")
	end
	-- the view switch (K3)
	viewTabs = Kit.fxTabs(m, P.ViewTabs, function(i: number, dir: number)
		setView(i, dir)
	end)
	for i, t in P.ViewTab do
		pressers["View" .. i] = function()
			viewTabs:Set(i)
		end
		wire(t, pressers["View" .. i], "UiClick")
	end
	-- passives
	for i, p in P.Passive do
		pressers["Passive" .. i] = function()
			togglePassive(i)
		end
		wire(p.Hit, pressers["Passive" .. i], "UiClick")
	end

	-- rows and skin cards are wired when they are made
	local function wireRow(rec: any)
		if rec.Wired then
			return
		end
		rec.Wired = true
		wire(rec.Hit, function()
			local row = rec.Row
			if row ~= nil and row.Hit then
				-- a search hit from another tab moves the tab there
				slotTabs:Set(row.Tab, true)
				tab = row.Tab
			end
			select(rec.Id, true, 1)
		end, "UiClick", function(on)
			if rec.Id ~= item then
				rec.Fx:Hover(on)
			end
		end)
	end
	local function wireSkins(g: any)
		for sid, rec in g.Cards do
			if not rec.Wired then
				rec.Wired = true
				wire(rec.Hit, function()
					wear(sid)
				end, "UiClick", function(on)
					if sid ~= shownSkin then
						rec.Fx:Hover(on)
					end
				end)
			end
		end
	end

	-- search box
	local input = P.Input :: TextBox
	table.insert(connections, input:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.sub(input.Text, 1, 24)
		P.Placeholder.Visible = q == "" and not focused
		if q ~= query then
			query = q
			rebuildList(nil)
			for _, id in shownRows do
				wireRow(rows[id])
			end
		end
	end))
	table.insert(connections, input.Focused:Connect(function()
		focused = true
		P.Placeholder.Visible = false
	end))
	table.insert(connections, input.FocusLost:Connect(function()
		focused = false
		P.Placeholder.Visible = query == ""
	end))

	-- keys: ↑ / ↓ rows, ← / → views, Enter the main button, "/" search; pad X = Preview, Y = next view
	table.insert(connections, UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if destroyed or processed or not gui.Enabled or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		local k = io.KeyCode
		if (k == Enum.KeyCode.Up or k == Enum.KeyCode.Down) and GuiService.SelectedObject == nil then
			if #shownRows == 0 then
				return -- (2026-11-12, audit client_ui_lobby#25) an empty search: math.clamp(x, 1, 0) threw here
			end
			local at = table.find(shownRows, item or "") or 1
			local nextId = shownRows[math.clamp(at + (if k == Enum.KeyCode.Down then 1 else -1), 1, #shownRows)]
			if nextId ~= nil and nextId ~= item then
				select(nextId, true, if k == Enum.KeyCode.Down then 1 else -1)
			end
		elseif (k == Enum.KeyCode.Left or k == Enum.KeyCode.Right) and GuiService.SelectedObject == nil and P.ViewTabs.Visible then
			viewTabs:Set(math.clamp(viewIndex + (if k == Enum.KeyCode.Right then 1 else -1), 1, 3))
		elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter then
			if GuiService.SelectedObject == nil then
				if P.Buy.Visible then
					pressBuy()
				elseif P.Preview.Visible then
					pressPreview()
				end
			end
		elseif k == Enum.KeyCode.Slash and P.Search.Visible then
			task.defer(function()
				input:CaptureFocus()
			end)
		elseif k == Enum.KeyCode.ButtonX then
			if P.Preview.Visible then
				pressPreview()
			end
		elseif k == Enum.KeyCode.ButtonY then
			if P.ViewTabs.Visible then
				viewTabs:Set(viewIndex % 3 + 1)
			end
		end
	end))

	-- the focus ring (K6) over whatever the gamepad selects in the details
	function self._focus(_self: any, obj: GuiObject?)
		self._focusObj = obj
		if obj == nil then
			focusA:to(0, Style.Motion.K6.Select, "outQuad")
			return
		end
		local isRow = false
		for _, rec in rows do
			if rec.Hit == obj then
				isRow = true
			end
		end
		focusIn = if isRow then "List" else "Details"
		-- one lime ring at a time: in the details the shown row keeps only its hover fill
		local shownRow = item and rows[item]
		if shownRow ~= nil then
			shownRow.Fx:Select(isRow)
			shownRow.Fx:Hover(not isRow)
		end
		if isRow then
			focusA:to(0, Style.Motion.K6.Select, "outQuad")
			return
		end
		-- the button's own ring when it has one (MinimalKit Ring), else the floating ring
		for _, fx in { { P.Preview, fxPreview }, { P.Gem, fxGem }, { P.Buy, fxBuy }, { P.Back, fxBack } } do
			fx[2]:Focus(fx[1] == obj)
		end
		local canvas = P.Canvas :: GuiObject
		local k = (canvas:FindFirstChild("Fit") :: UIScale?)
		local scale = if k then k.Scale else 1
		if scale <= 0 or canvas.AbsoluteSize.X <= 1 then
			return
		end
		local origin = canvas.AbsolutePosition
		local x = (obj.AbsolutePosition.X - origin.X) / scale
		local y = (obj.AbsolutePosition.Y - origin.Y) / scale
		local w, h = obj.AbsoluteSize.X / scale, obj.AbsoluteSize.Y / scale
		if focusA.V < 0.5 then
			focusX:set(x); focusY:set(y); focusW:set(w); focusH:set(h)
		else
			focusX:to(x, Style.Motion.K6.Select, "outQuad"); focusY:to(y, Style.Motion.K6.Select, "outQuad")
			focusW:to(w, Style.Motion.K6.Select, "outQuad"); focusH:to(h, Style.Motion.K6.Select, "outQuad")
		end
		focusA:to(1, Style.Motion.K6.Select, "outQuad")
	end

	------------------------------------------------------------------------------------------------
	-- every frame (K-motion writes)
	------------------------------------------------------------------------------------------------
	m:each(function()
		for v = 1, 3 do
			local root = viewRoots[v]
			root.Visible = viewAlpha[v].V > 0.01
			viewFaders[v]:Apply(viewAlpha[v].V)
			root.Position = viewBase[v] + UDim2.fromOffset(viewShift[v].V, 0)
		end
		P.Rows.Position = rowsBase + UDim2.fromOffset(listShift.V, 0)
		for i, s in P.Stat do
			local tx = statText[i]
			if tx.Count then
				-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) formatted again only when the number or its suffix changed (Kit.fmt
				-- is a pure function of it); Kit.setText still runs every frame, as before
				local n = statNum[i].V
				local shown = statShown[i]
				if shown.N ~= n or shown.Suffix ~= tx.Suffix then
					shown.N, shown.Suffix, shown.Text = n, tx.Suffix, Kit.fmt(n) .. tx.Suffix
				end
				Kit.setText(s.Value, shown.Text)
			else
				Kit.setText(s.Value, tx.Text)
			end
			s.Fill.Size = UDim2.fromScale(statFill[i].V, 1)
			s.Fill.Position = UDim2.fromScale(statFill[i].V / 2, 0.5)
			s.Tick.Position = UDim2.fromScale(statTick[i].V, 0.5)
			s.Tick.Visible = statTickA[i].V > 0.01
		end
		for i, p in P.Passive do
			local v = knob[i].V
			p.Switch.BackgroundColor3 = Kit.lerpColor(C.S3, C.Accent, v)
			p.Knob.BackgroundColor3 = Kit.lerpColor(C.T2, C.OnAccent, v)
			p.Knob.Position = UDim2.fromScale((3 + 12 + 22 * v) / 52, 0.5)
		end
		P.Lock.Visible = lockA.V > 0.01
		local fr = P.Focus :: Frame
		fr.Visible = focusA.V > 0.01
		local stroke = fr:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = 1 - focusA.V
		end
		if fr.Visible then
			local cw, chh = Kit.size(P.Canvas)
			if cw > 0 and chh > 0 then
				fr.Position = UDim2.fromScale((focusX.V + focusW.V / 2) / cw, (focusY.V + focusH.V / 2) / chh)
				fr.Size = UDim2.fromScale((focusW.V + 10) / cw, (focusH.V + 10) / chh)
			end
		end
	end)

	------------------------------------------------------------------------------------------------
	-- mode (Desktop / Phone) + hints by input kind
	------------------------------------------------------------------------------------------------
	local HINTS = {
		{ Keys = { "Q", "E" }, Pad = { "LB", "RB" }, Label = "Slot" },
		{ Keys = { "↑", "↓" }, Pad = { "A" }, Label = "Browse" },
		{ Keys = { "Enter" }, Pad = { "Y" }, Label = "Select" },
		{ Keys = { "/" }, Pad = { "X" }, Label = "Search" },
		{ Keys = { "Backspace" }, Pad = { "B" }, Label = "Back" },
	}
	local PAD_HINTS = {
		{ Keys = { "LB", "RB" }, Pad = { "LB", "RB" }, Label = "Slot" },
		{ Keys = { "A" }, Pad = { "A" }, Label = "Select" },
		{ Keys = { "Y" }, Pad = { "Y" }, Label = "View" },
		{ Keys = { "X" }, Pad = { "X" }, Label = "Preview" },
		{ Keys = { "B" }, Pad = { "B" }, Label = "Back" },
	}
	local function setHints(kind: string)
		inputKind = kind
		safe(Kit.setHints, shellOf(P), if kind == "Gamepad" then PAD_HINTS else HINTS, kind)
	end
	local function onMode(newMode: string)
		mode = newMode
		safe(Min.Layout, P, newMode)
		viewBase = { P.Stats.Position, P.Skins.Position, P.Passives.Position }
		rowsBase = P.Rows.Position
		for _, rec in rows do
			Min.layoutRow(rec.Frame, newMode)
		end
		for _, g in grids do
			for _, rec in g.Cards do
				Min.layoutSkin(rec.Frame, newMode)
			end
		end
		for _, fx in { fxBack, fxClear, fxPreview, fxGem, fxBuy } do
			fx:Rebase()
		end
		for _, rv in reveals do
			safe(function()
				rv:Rebase()
			end)
		end
		stateDeny:Rebase()
		for i = 1, 3 do
			passiveDeny[i]:Rebase()
		end
		if view ~= nil then
			rebuildList(nil)
			paintDetails(false)
		end
		setHints(inputKind)
		if self._focusObj ~= nil and self._focusObj.Parent ~= nil then
			-- the ring sits in canvas px of the old mode: aim it again (instantly) at the same part
			focusA:set(0)
			self:_focus(self._focusObj)
		end
	end
	local fitter = Kit.fit(root, P.Canvas, onMode)
	self._fit = fitter
	table.insert(connections, Kit.onInputKind(function(kind: string)
		setHints(kind)
	end))
	setHints(Kit.inputKind())

	------------------------------------------------------------------------------------------------
	-- the API
	------------------------------------------------------------------------------------------------
	function self.Refresh(_self: any, newView: any)
		if destroyed then
			return
		end
		view = newView
		local d = data()
		-- the profile agreed (or the overlay ran out): drop the overlays it now shows
		for id, o in wornOverlay do
			local raw = if view ~= nil and type(view.Data) == "table" then view.Data.SkinByGun else nil
			local stored = if type(raw) == "table" then raw[id] else nil
			if o.Until <= m.T or stored == o.Skin or (stored == nil and o.Skin == Model.DefaultSkin) then
				wornOverlay[id] = nil
			end
		end
		-- a gun bought while shown: the lock goes (no burst in the minimal look)
		local nowOwned: { [string]: boolean } = {}
		for _, id in rowOrder do
			nowOwned[id] = safe(WeaponsModel.owns, id, d, ctx) == true
		end
		local bought = item ~= nil and ownedSeen[item] == false and nowOwned[item] == true
		for id, v in nowOwned do
			ownedSeen[id] = v
		end
		if item == nil then
			local inSlot = safe(LoadoutModel.slotItem, Model.slotKeyOf(tab), loadout(), ctx)
			item = inSlot or "InkAK"
		end
		rebuildList(nil)
		for _, id in shownRows do
			wireRow(rows[id])
			ownedSeen[id] = if ownedSeen[id] == nil then safe(WeaponsModel.owns, id, d, ctx) == true else ownedSeen[id]
		end
		if rows[item :: string] == nil then
			makeRow(item :: string)
		end
		for _, g in grids do
			wireSkins(g)
		end
		paintDetails(bought)
		wireSkins(grid(current()))
		if bought and rows[current()] then
			rows[current()].Fx:Select(true)
		end
	end

	function self.SetCurrency(_self: any, coinCount: number, gems: number?)
		local c = tonumber(coinCount) or 0
		if self._currencySet == nil then
			coins:Set(c)
		else
			coins:To(c)
		end
		self._currencySet = true
		Kit.setText(P.Gems, Kit.fmt(tonumber(gems) or 0))
	end

	-- a fresh open (not the return from PREVIEW): Primary, your loadout's gun, Stats, no search (W16), then K1
	function self.PlayIntro(_self: any)
		if destroyed then
			return
		end
		shownSkin = nil
		if query ~= "" then
			query = ""
			input.Text = ""
		end
		if viewIndex ~= 1 then
			viewIndex = 1
			viewTabs:Set(1, true)
			setViewVisible(1, true, 1)
		end
		if slotTabs.Index ~= 1 then
			slotTabs:Set(1, true)
		end
		tab = 1
		item = nil
		local inSlot = safe(LoadoutModel.slotItem, "Primary", loadout(), ctx)
		rebuildList(nil)
		for _, id in shownRows do
			wireRow(rows[id])
		end
		local pick = if inSlot ~= nil and table.find(shownRows, inSlot) then inSlot else shownRows[1]
		if pick ~= nil then
			select(pick, false)
			wireSkins(grid(pick))
		end
		for _, rv in reveals do
			rv:Set(false)
		end
		Kit.open(m, reveals, blur)
		safe(function()
			local ui = Client.UI:FindFirstChild("UiFx")
			if ui then
				(require(ui) :: any).PlaySound("UiOpen")
			end
		end)
	end

	function self.SetCategory(_self: any, name: string)
		local key = if name == "Abilities" or name == "Special" or string.sub(name, 1, 7) == "Ability" then "Ability" else name
		local i = table.find(Model.Tabs, key)
		if i ~= nil then
			slotTabs:Set(i)
		end
	end

	function self.CycleTab(_self: any, direction: number)
		local n = #Model.Tabs
		local i = ((slotTabs.Index - 1 + (if direction < 0 then -1 else 1)) % n) + 1
		slotTabs:Set(i)
	end

	function self.Select(_self: any, itemId: string, skinId: string?)
		local t = safe(Model.tabOf, itemId, ctx)
		if t ~= nil and t ~= slotTabs.Index then
			slotTabs:Set(t, true)
			tab = t
			rebuildList(nil)
		end
		select(itemId, true)
		wireSkins(grid(itemId))
		if skinId ~= nil and skinId ~= Model.DefaultSkin then
			viewTabs:Set(2)
			shownSkin = skinId
			paintStage(true)
			paintSkins()
			paintActions()
		end
	end

	function self.GetSelection(_self: any): (string?, string?)
		return item, shownSkin
	end

	function self.Notice(_self: any, text: string?, kind: string?)
		if type(text) ~= "string" or text == "" then
			return
		end
		local msg, k = Model.notice(text, kind)
		toast:Show(msg, if k == "Error" then "Error" else "Ok")
	end

	function self.SetInkColor(_self: any, _color: Color3)
		-- no ink in the minimal look
	end

	-- Backspace / B in steps: search focus -> the query -> focus in the details -> close (false)
	function self.HandleBack(_self: any): boolean
		if focused then
			input:ReleaseFocus()
			return true
		end
		if query ~= "" then
			input.Text = ""
			return true
		end
		if focusIn == "Details" and GuiService.SelectedObject ~= nil and item ~= nil and rows[item] then
			focusIn = "List"
			self:_focus(nil)
			rows[item].Fx:Hover(false)
			rows[item].Fx:Select(true)
			Kit.select(rows[item].Hit)
			return true
		end
		return false
	end

	function self.GetDefault(_self: any): GuiObject?
		local rec = item and rows[item]
		return if rec then rec.Hit else P.Back
	end

	function self._press(_self: any, name: string): boolean
		local fn = pressers[name]
		if fn == nil then
			return false
		end
		local btn = ({ Buy = P.Buy, Preview = P.Preview, Gem = P.Gem } :: any)[name]
		if btn ~= nil and not btn.Visible then
			return false -- a hidden button can't be pressed by a click either
		end
		fn()
		return true
	end

	function self._pick(_self: any, key: string): boolean
		if viewIndex == 2 and item ~= nil then
			local g = grid(item)
			if g.Cards[key] ~= nil then
				wear(key)
				return true
			end
		end
		local rec = rows[key]
		if rec == nil or not rec.Frame.Visible then
			return false
		end
		local row = rec.Row
		if row ~= nil and row.Hit then
			slotTabs:Set(row.Tab, true)
			tab = row.Tab
		end
		select(key, true)
		wireSkins(grid(key))
		return true
	end

	function self._search(_self: any, q: string)
		input.Text = q
	end

	-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) Step's stage step, made once (a new closure every frame before)
	local stageDt = 0
	local function stepStage()
		stage:Step(stageDt)
	end

	function self.Step(_self: any, dt: number)
		if destroyed then
			return
		end
		local d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)
		m:Step(d)
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the same pcall and warning as safe(), without its closure and pack
		stageDt = d
		local stepped, problem = pcall(stepStage)
		if not stepped then
			warn("[WeaponsScreenMin] " .. tostring(problem))
		end
		self.Preview = stage.Preview
		-- an overlay that ran out without the profile agreeing: the profile wins again
		local changed = false
		for id, o in wornOverlay do
			if o.Until <= m.T then
				wornOverlay[id] = nil
				changed = true
			end
		end
		for id, o in passiveOverlay do
			if o.Until <= m.T then
				passiveOverlay[id] = nil
				changed = true
			end
		end
		if changed and view ~= nil then
			paintDetails(false)
		end
	end

	function self.Inspect(_self: any): { [string]: any }
		local statRows = {}
		for i, s in P.Stat do
			statRows[i] = { Label = s.Label.Text, Value = s.Value.Text, Delta = s.Delta.Text, Bar = s.Bar.Visible, Visible = s.Frame.Visible }
		end
		local buttons = {}
		for _, b in { P.Preview, P.Gem, P.Buy } do
			if b.Visible then
				table.insert(buttons, { Role = b:GetAttribute("Role"), Text = need(b, "Row.Label").Text, Kind = b:GetAttribute("Kind"),
					Need = b:GetAttribute("Need"), Armed = b:GetAttribute("Armed"), Busy = b:GetAttribute("Busy") })
			end
		end
		local statuses = {}
		for _, id in shownRows do
			statuses[id] = rows[id].Frame:GetAttribute("Status")
		end
		local skins = {}
		local worn = nil
		if item ~= nil and grids[item] ~= nil then
			for _, sid in grids[item].Order do
				local rec = grids[item].Cards[sid]
				table.insert(skins, { SkinId = sid, Owned = rec.Owned, Worn = rec.CheckA:rest() > 0.5 })
				if rec.CheckA:rest() > 0.5 then
					worn = sid
				end
			end
		end
		local passives = {}
		for i, p in P.Passive do
			passives[i] = { Visible = p.Frame.Visible, Name = p.Name.Text, Unlocked = p.Switch.Visible, On = knob[i]:rest() > 0.5 }
		end
		return {
			Design = "Minimal",
			Mode = mode,
			Tab = Model.Tabs[tab],
			Item = item,
			View = Min.Views[viewIndex],
			Query = query,
			Rows = table.clone(shownRows),
			Statuses = statuses,
			Count = P.Count.Text,
			Empty = P.Empty.Visible,
			Name = P.Name.Text,
			Meta = P.MetaText.Text,
			Chip = P.ChipLabel.Text,
			Caption = P.CaptionText.Text,
			Stats = statRows,
			Line = P.State.Text,
			Danger = P.State.TextColor3 == C.Danger,
			Buttons = buttons,
			Skins = skins,
			Worn = worn,
			ShownSkin = shownSkin,
			Passives = passives,
			Locked = lockA:rest() > 0.5,
			Toast = toast.Text,
			Coins = P.Coins.Text,
			Gems = P.Gems.Text,
			Focus = focusIn,
			Stage = safe(function()
				return stage:Inspect()
			end),
			Hints = P.Foot:GetAttribute("HintKind"),
			Scale = fitter.Scale,
		}
	end

	function self.Destroy(_self: any)
		if destroyed then
			return
		end
		destroyed = true
		for _, c in connections do
			c:Disconnect()
		end
		for _, w in wires do
			safe(w.Disconnect)
		end
		safe(function()
			fitter:Destroy()
		end)
		safe(function()
			blur:Destroy()
		end)
		safe(function()
			stage:Destroy()
		end)
		for _, rec in rows do
			safe(function()
				rec.Pic:Destroy()
			end)
		end
		for _, g in grids do
			for _, rec in g.Cards do
				safe(function()
					rec.Pic:Destroy()
				end)
			end
		end
		m:Clear()
		for _, d in root:GetDescendants() do
			if d:GetAttribute(Kit.RuntimeAttribute) == true then
				d:Destroy()
			end
		end
	end

	return self
end

return table.freeze(Min)
