--!strict
--[[
	WeaponsScreenV2 — the InkShot Loadout (Figma InkShotLoadout / InkShotLoadoutSelect / InkShotLoadoutLocked, built
	from the "InkShotLoadout · Build" copy 938:147; reference/loadout_inkshot/PLAN.md, the user's decisions: every
	recommendation). Bound by the dispatcher LobbyController.Screens.WeaponsScreen when the template carries
	Version = "LoadoutV2"; WeaponsScreenV1 (the temporary frame's binder) is the rollback. Same API as V1:
	  new(gui, ctx, actions) -> binder:Refresh(view) / PlayIntro() / SetCategory(name) / CycleTab(dir) /
	  Select(itemId, skinId?) / GetSelection() / SetCurrency(coins, gems?) / Step(dt) / Notice(text, kind) /
	  SetInkColor(color) / GetDefault() / Inspect() / Destroy(), the field .Preview (the stage's WeaponPreview), plus
	  HandleBack() (Esc / B: search -> skins -> list -> Home before the controller closes the screen) and Design = "V2".
	Pages (one screen): Home = the slot cards + ability tiles; Select = the list for one slot (the locked look is the
	same page showing something you don't own). Every number, text and button state comes from LoadoutModel (pure);
	the big gun and the small pictures come from LoadoutStage. Motion (PLAN §6 M1-M15, no ink / slime): the open
	"list dropdown" (title drops, kills pill stretches, the card unrolls and its six rows drop in one by one, gun
	rises, ability tiles pop, slot cards rise), the sideways page hand-off from the user's recording, tile picks that
	flip the card picture and count the stats, toasts stacking at the top centre, hovers that lift and grow.
	All motion is Size / Position / UIScale / Rotation / Visible from one clock (Step), never transparency in the
	first Step (UiScreens.Transitions writes those back).
]]

local GuiService = game:GetService("GuiService")
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local LobbyController = script.Parent.Parent
local Client = LobbyController.Parent.Parent
local UiFx = require(Client.UI.UiFx) :: any
local WeaponsModel = require(LobbyController.WeaponsModel) :: any
local LoadoutModel = require(LobbyController.LoadoutModel) :: any
local LoadoutStage = require(LobbyController.LoadoutStage) :: any

local WeaponsScreenV2 = {}
WeaponsScreenV2.Design = "V2"
WeaponsScreenV2.RuntimeAttribute = "LoadoutRuntime"
WeaponsScreenV2.Slots = { "Primary", "Secondary", "Utility" }
WeaponsScreenV2.AbilityKeys = { "Ability1", "Ability2", "Ability3" }
WeaponsScreenV2.TabOrder = { "Primary", "Secondary", "Utility", "Ability1" }
WeaponsScreenV2.PhoneHeight = 500

local RUNTIME = WeaponsScreenV2.RuntimeAttribute
local TIER_INK = {
	Common = Color3.fromRGB(205, 205, 205), Uncommon = Color3.fromRGB(125, 240, 90), Rare = Color3.fromRGB(70, 225, 255),
	Epic = Color3.fromRGB(235, 120, 255), Legendary = Color3.fromRGB(255, 225, 80),
}
local TOAST_INK = {
	Gold = Color3.fromRGB(255, 240, 150), Green = Color3.fromRGB(190, 255, 175), Red = Color3.fromRGB(255, 200, 200), White = Color3.new(1, 1, 1),
}
local ARROW_UP, ARROW_DOWN = "#7DFF5A", "#FF5A5A"

------------------------------------------------------------------------------------------------
-- Motion (pure: every pose is a function of the time since its moment; PLAN §6 timings)
------------------------------------------------------------------------------------------------
local Motion = {}
WeaponsScreenV2.Motion = Motion
local function clamp01(u: number): number
	return if u ~= u then 0 else math.clamp(u, 0, 1)
end
function Motion.seg(t: number, start: number, duration: number): number
	return clamp01((t - start) / duration)
end
function Motion.outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end
function Motion.inCubic(u: number): number
	return u * u * u
end
function Motion.outBack(u: number, s: number?): number
	local k = s or 1.70158
	return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end
-- a press: quick squash, overshoot, settle (1 when idle)
function Motion.punch(age: number, squash: number?, peak: number?): number
	local sq, pk = squash or 0.92, peak or 1.06
	if age < 0 or age > 0.26 then
		return 1
	elseif age < 0.06 then
		return 1 + (sq - 1) * Motion.outCubic(age / 0.06)
	elseif age < 0.14 then
		return sq + (pk - sq) * Motion.outCubic((age - 0.06) / 0.08)
	end
	return pk + (1 - pk) * Motion.outCubic((age - 0.14) / 0.12)
end
-- M1: the open dropdown. Each part's progress: 0 (not in yet) .. 1 (in place), outBack for the bouncy ones
Motion.Intro = {
	Title = { 0.05, 0.36, 1.6 }, Kills = { 0.16, 0.26, 0 }, Coin = { 0.10, 0.30, 1.2 }, Gem = { 0.17, 0.30, 1.2 },
	Card = { 0.06, 0.32, 0 }, Picture = { 0.18, 0.34, 1.5 }, Render = { 0.20, 0.40, 1.3 }, Back = { 0.45, 0.30, 0 },
	Version = { 0.60, 0.30, 0 },
}
Motion.RowDelay, Motion.RowStep, Motion.RowTime = 0.30, 0.05, 0.22
Motion.AbilityDelay, Motion.AbilityStep, Motion.AbilityTime = 0.36, 0.06, 0.32
Motion.CardDelay, Motion.CardStep, Motion.CardTime = 0.40, 0.07, 0.36
function Motion.intro(age: number, spec: { number }): number
	local u = Motion.seg(age, spec[1], spec[2])
	return if spec[3] > 0 then Motion.outBack(u, spec[3]) else Motion.outCubic(u)
end
-- M2 / M3: the page hand-off (fraction of the board width the outgoing row travels)
Motion.PageShift = 1300 / 1920
function Motion.homeShift(page: string, age: number): number
	if page == "Select" then
		return Motion.PageShift * Motion.inCubic(Motion.seg(age, 0, 0.22))
	end
	return Motion.PageShift * (1 - Motion.outBack(Motion.seg(age, 0.05, 0.32), 0.9))
end
function Motion.selectShift(page: string, age: number): number
	if page == "Select" then
		return -Motion.PageShift * (1 - Motion.outBack(Motion.seg(age, 0.06, 0.32), 0.9))
	end
	return -Motion.PageShift * Motion.inCubic(Motion.seg(age, 0, 0.22))
end
-- the big gun area: one 1000x500 frame on both pages since the 2026-10-15 resize (the RIVALS reference's bench gun);
-- WeaponPreview's "Side" fit makes the gun fill its width
function Motion.renderMix(page: string, age: number): number
	local u = Motion.outCubic(Motion.seg(age, 0, 0.3))
	return if page == "Select" then u else 1 - u
end
-- M4: the card picture flips round in 0.24 s (horizontal size factor; the face swaps at the half)
function Motion.flip(age: number): (number, boolean)
	if age < 0 or age >= 0.24 then
		return 1, true
	end
	local u = age / 0.24
	return math.abs(math.cos(u * math.pi)), u >= 0.5
end
-- M10: toasts pop from 30 %, last 2.6 s, then shrink away in 0.3 s
Motion.ToastLife = 2.9
function Motion.toast(age: number): (number, boolean)
	local inn = Motion.outBack(Motion.seg(age, 0, 0.16), 2)
	local out = Motion.seg(age, 2.6, 0.3)
	return (0.3 + 0.7 * inn) * (1 - out * 0.6), age < Motion.ToastLife
end
-- tiles land 30 ms apart on a fresh list
function Motion.tileIn(age: number, index: number): number
	return Motion.outBack(Motion.seg(age, index * 0.03, 0.28), 1.8)
end

------------------------------------------------------------------------------------------------
-- Instance helpers
------------------------------------------------------------------------------------------------
local function find(root: Instance?, path: string): Instance?
	local current = root
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(part)
	end
	return current
end
local function need(root: Instance?, path: string): GuiObject
	local found = find(root, path)
	if found == nil or not found:IsA("GuiObject") then
		error("WeaponsScreenV2: the template has no " .. path, 3)
	end
	return found :: GuiObject
end
-- a label: a TextLabel, or an imported Frame{Shadow, Text}
local function labels(root: Instance?): (TextLabel?, TextLabel?)
	if root == nil then
		return nil, nil
	end
	if root:IsA("TextLabel") then
		return root, nil
	end
	local text = root:FindFirstChild("Text")
	local shadow = root:FindFirstChild("Shadow")
	return if text ~= nil and text:IsA("TextLabel") then text else nil, if shadow ~= nil and shadow:IsA("TextLabel") then shadow else nil
end
local function setText(root: Instance?, text: string, rich: string?)
	local main, shadow = labels(root)
	if main ~= nil then
		if rich ~= nil then
			main.RichText = true
			if main.Text ~= rich then
				main.Text = rich
			end
		elseif main.Text ~= text then
			main.RichText = false
			UiFx.SetText(main, text)
		end
	end
	if shadow ~= nil and shadow.Text ~= text then
		shadow.Text = text
	end
end
local function textOf(root: Instance?): string
	local main = labels(root)
	return if main ~= nil then main.ContentText else ""
end
local function setColor(root: Instance?, color: Color3)
	local main = labels(root)
	if main ~= nil and main.TextColor3 ~= color then
		main.TextColor3 = color
	end
end
local function setVisible(object: Instance?, visible: boolean)
	if object ~= nil and object:IsA("GuiObject") and object.Visible ~= visible then
		object.Visible = visible
	end
end
local function mark(instance: Instance): Instance
	instance:SetAttribute(RUNTIME, true)
	return instance
end
local function poseOf(object: GuiObject): UIScale
	local existing = object:FindFirstChild("Pose")
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local s = Instance.new("UIScale")
	s.Name = "Pose"
	mark(s)
	s.Parent = object
	return s
end
local function setScale(object: GuiObject?, value: number)
	if object == nil then
		return
	end
	local s = poseOf(object)
	local v = math.max(value, 0.001)
	if math.abs(s.Scale - v) > 1e-4 then
		s.Scale = v
	end
end
local function setPosition(object: GuiObject?, position: UDim2)
	if object ~= nil and object.Position ~= position then
		object.Position = position
	end
end
local function setSize(object: GuiObject?, size: UDim2)
	if object ~= nil and object.Size ~= size then
		object.Size = size
	end
end
local function setImage(object: Instance?, image: string?)
	if object ~= nil and (object:IsA("ImageLabel") or object:IsA("ImageButton")) and image ~= nil and (object :: any).Image ~= image then
		(object :: any).Image = image
	end
end
local function lerpUDim2(a: UDim2, b: UDim2, u: number): UDim2
	return UDim2.new(a.X.Scale + (b.X.Scale - a.X.Scale) * u, a.X.Offset + (b.X.Offset - a.X.Offset) * u, a.Y.Scale + (b.Y.Scale - a.Y.Scale) * u, a.Y.Offset + (b.Y.Offset - a.Y.Offset) * u)
end
local function safe(fn: any, ...: any): ...any
	if type(fn) ~= "function" then
		return nil
	end
	local result = table.pack(pcall(fn, ...))
	if not result[1] then
		warn("[WeaponsScreenV2] " .. tostring(result[2]))
		return nil
	end
	return table.unpack(result, 2, result.n) -- every value (toast text + colour)
end
local function fmtCoins(n: number): string
	return WeaponsModel.formatCoins(math.max(0, math.floor(n + 0.5)))
end

------------------------------------------------------------------------------------------------
-- The binder
------------------------------------------------------------------------------------------------
type Base = { Position: UDim2, Size: UDim2 }

function WeaponsScreenV2.new(gui: ScreenGui, ctx: any, actions: any): any
	local self: any = { Gui = gui, Design = "V2", Preview = nil }
	local screen = need(gui, "Screen")
	local board = need(screen, "Board")
	local P: any = {
		Title = need(board, "Title"), Kills = need(board, "KillsPill"), KillsCount = need(board, "KillsPill.Count"),
		Currency = need(board, "Currency"), CoinCounter = need(board, "Currency.CoinCounter"), GemCounter = need(board, "Currency.GemCounter"),
		CoinAdd = need(board, "Currency.CoinAddBtn"), GemAdd = need(board, "Currency.GemAddBtn"),
		Card = need(board, "WeaponCard"), Picture = need(board, "WeaponCard.Picture"), PictureFace = need(board, "WeaponCard.Picture.Face"),
		PictureName = need(board, "WeaponCard.Picture.ItemName"), PictureIcon = need(board, "WeaponCard.Picture.Icon"),
		Passives = need(board, "WeaponCard.Picture.Passives"),
		Render = need(board, "Render"), BigLock = need(board, "BigLock"),
		Home = need(board, "Home"), Select = need(board, "Select"),
		Buttons = need(board, "Select.Buttons"), Search = need(board, "Select.SearchBar"), Input = need(board, "Select.SearchBar.Input"),
		Placeholder = need(board, "Select.SearchBar.Placeholder"), SearchCount = need(board, "Select.SearchBar.Count"), Ring = need(board, "Select.SearchBar.Ring"),
		List = need(board, "Select.List"), Scroll = need(board, "Select.List.Scroll"), Empty = need(board, "Select.List.Empty"),
		Back = need(board, "BackBtn"), Version = need(board, "Version"), Toasts = need(board, "Toasts"),
		Templates = need(board, "Templates"), TileProto = need(board, "Templates.Tile"), ToastProto = need(board, "Templates.Toast"),
		PassiveProto = need(board, "Templates.Passive"),
	}
	P.Rows = {}
	for i = 1, 6 do
		P.Rows[i] = { Frame = need(P.Card, "Row" .. i), Label = need(P.Card, "Row" .. i .. ".Label"), Value = need(P.Card, "Row" .. i .. ".Value") }
	end
	P.Cards = {}
	for _, key in WeaponsScreenV2.Slots do
		local b = need(board, "Home.Cards." .. key .. "Card")
		P.Cards[key] = { Button = b, Icon = need(b, "Icon"), Name = need(b, "ItemName") }
	end
	P.Abilities = {}
	for i, key in WeaponsScreenV2.AbilityKeys do
		local b = need(board, "Home.Abilities.Ability" .. i)
		P.Abilities[key] = { Button = b, Icon = need(b, "Icon"), Name = need(b, "ItemName") }
	end
	P.Btn = {
		Equip = need(P.Buttons, "EquipBtn"), Grey = need(P.Buttons, "GreyBtn"), Buy = need(P.Buttons, "BuyBtn"),
		Preview = need(P.Buttons, "PreviewBtn"), Skins = need(P.Buttons, "SkinsBtn"),
	}
	self._p = P
	local input = P.Input :: TextBox
	P.Templates.Visible = false
	P.Select.Visible = false
	P.BigLock.Visible = false

	-- base geometry of everything the motion moves (design-time values; the motion adds to them)
	local base: { [any]: Base } = {}
	local function remember(o: GuiObject)
		base[o] = { Position = o.Position, Size = o.Size }
	end
	for _, o in { P.Title, P.Kills, P.Currency, P.Card, P.Picture, P.Render, P.Home, P.Select, P.Back, P.Version, P.CoinCounter, P.GemCounter, P.Buttons } do
		remember(o)
	end
	for _, r in P.Rows do
		remember(r.Frame)
	end
	for _, c in P.Cards do
		remember(c.Button)
	end
	for _, a in P.Abilities do
		remember(a.Button)
	end
	for _, b in P.Btn do
		remember(b)
	end
	local renderHomeSize = base[P.Render].Size -- (2026-10-15) was 368x347 on Home, smaller than the list page's
	local renderSelectSize = base[P.Render].Size

	-- tier faces (template attributes)
	local tileFaces: { [string]: string } = {}
	local pictureFaces: { [string]: string } = {}
	for _, tier in { "Common", "Uncommon", "Rare", "Epic", "Legendary" } do
		tileFaces[tier] = P.TileProto:GetAttribute("Face_" .. tier) or ""
		pictureFaces[tier] = P.Picture:GetAttribute("Face_" .. tier) or ""
	end

	-- stage (big gun) + small pictures
	-- (2026-10-15, the RIVALS reference's bench gun) a near-side view (-12 deg, swaying 6 deg) that fills the 1000 x 500
	-- frame: AK ~900 px, Sniper / RPG ~940 px wide
	local stage = LoadoutStage.new(P.Render, {
		LockImage = (P.BigLock :: any).Image,
		Layout = { Fit = "Side", Heading = math.rad(-12), Sway = math.rad(6) },
	})
	self.Preview = stage.Preview
	local cardPicture = LoadoutStage.picture(P.PictureIcon, nil, nil)
	local slotPictures: { [string]: any } = {}
	for key, c in P.Cards do
		slotPictures[key] = LoadoutStage.picture(c.Icon, nil, nil)
	end
	for key, a in P.Abilities do
		slotPictures[key] = LoadoutStage.picture(a.Icon, nil, nil)
	end

	-- state
	local t = 0
	local view: any = nil
	local page = "Home"
	local pageAt = -10
	local slotKey = "Primary"
	local lastSlot = "Primary"
	local listMode = "Items" -- "Items" | "Skins"
	local query = ""
	local focused = false
	local item: string? = nil
	local skin: string? = nil
	local prevCard: any = nil
	local viewAt = -10
	local introAt = -10
	local listAt = -10
	local statFrom: { string }? = nil
	local coinShown, coinFrom, coinTo, coinAt = 0, 0, 0, -10
	local gemsShown = 0
	local killsFrom, killsTo, killsAt = 0, 0, -10
	local presses: { [any]: number } = {}
	local hover: any = nil
	local fails = -10
	local ownedSeen: { [string]: boolean } = {}
	local tiles: { [string]: any } = {}
	local tileOrder: { string } = {}
	local toasts: { any } = {}
	local buttonsShown: { any } = {}
	local buttonsAt = -10
	local passiveTiles: { any } = {}
	local connections: { RBXScriptConnection } = {}
	local country = "United States"
	local ping = 0
	local pingAt = -10
	local destroyed = false

	local function data(): any
		return if view ~= nil then view.Data else { Coins = 0, Owned = {}, Loadouts = {}, Selected = 1 }
	end
	local function loadout(): any
		return if view ~= nil then view.Loadout else {}
	end
	local function category(key: string): string
		return if string.sub(key, 1, 7) == "Ability" then "Ability" else key
	end
	local function slotItem(key: string): string?
		return safe(LoadoutModel.slotItem, key, loadout(), ctx)
	end
	local function cardOf(id: string, skinId: string?): any
		return safe(LoadoutModel.card, id, skinId, data(), loadout(), ctx) or { Title = id, Kills = 0, ShowKills = false, Tier = "Common", Kind = "Gun", Rows = {} }
	end

	------------------------------------------------------------------------------------------------
	-- Toasts (M10)
	------------------------------------------------------------------------------------------------
	local function toast(text: string, colour: string?)
		if text == "" then
			return
		end
		local frame = P.ToastProto:Clone() :: GuiObject
		frame.Name = "Toast"
		mark(frame)
		setText(frame, text)
		setColor(frame, TOAST_INK[colour or "White"] or TOAST_INK.White)
		frame.Visible = true
		frame.Size = UDim2.fromScale(1, 40 / 200)
		frame.Position = UDim2.fromScale(0.5, 20 / 200)
		frame.Parent = P.Toasts
		table.insert(toasts, 1, { Frame = frame, At = t })
		while #toasts > 6 do
			local old = table.remove(toasts)
			if old ~= nil then
				old.Frame:Destroy()
			end
		end
	end
	local function toastKind(kind: string, info: any?)
		local text, colour = safe(LoadoutModel.toast, kind, info)
		if type(text) == "string" then
			toast(text, colour)
		end
	end

	------------------------------------------------------------------------------------------------
	-- The card, title, kills, stage
	------------------------------------------------------------------------------------------------
	local function viewEntry(): (string?, string?)
		return item, if listMode == "Skins" then skin else nil
	end
	local function paintCard(animate: boolean)
		local id, skinId = viewEntry()
		if id == nil then
			return
		end
		local c = cardOf(id, skinId)
		setText(P.Title, c.Title)
		local kills = tonumber(c.Kills) or 0
		if animate then
			killsFrom, killsTo, killsAt = killsFrom + (killsTo - killsFrom) * Motion.outCubic(Motion.seg(t, killsAt, 0.4)), kills, t
		else
			killsFrom, killsTo, killsAt = kills, kills, -10
		end
		-- abilities count no kills of their own yet: no "Total Kills: 0" pill for them
		setVisible(P.Kills, c.ShowKills == true and (c.Kind ~= "Ability" or kills > 0))
		prevCard = prevCard or c
		-- stat rows: label now, value counted in Step (M4)
		for i, r in P.Rows do
			local row = c.Rows[i] or { Label = "", Value = "" }
			setText(r.Label, row.Label or "")
		end
		statFrom = nil
		if animate and prevCard ~= nil and prevCard.Kind == c.Kind then
			statFrom = {}
			for i = 1, 6 do
				local row = prevCard.Rows[i]
				statFrom[i] = if row ~= nil then tostring(row.Value) else ""
			end
		end
		self._card = c
		local soon = c.Soon == true or c.Kind == "Soon"
		safe(function()
			stage:Show(id, skinId, { Locked = c.Locked == true and not soon, Soon = soon, Kind = c.Kind }, if animate then "Swap" else "Instant")
		end)
		self.Preview = stage.Preview
		safe(function()
			cardPicture:Set(id, if skinId == WeaponsModel.DefaultSkin then nil else skinId) -- icons take nil for the default look
		end)
		viewAt = if animate then t else -10
	end
	local function paintPicture()
		local c = self._card
		if c == nil then
			return
		end
		local flipAge = t - viewAt
		local k, swapped = Motion.flip(flipAge)
		local shown = if swapped or prevCard == nil then c else prevCard
		setImage(P.PictureFace, pictureFaces[shown.Tier or "Common"] or pictureFaces.Common)
		setText(P.PictureName, shown.Title or "")
		local b = base[P.Picture]
		setSize(P.Picture, UDim2.new(b.Size.X.Scale * k, 0, b.Size.Y.Scale, 0))
		if swapped then
			prevCard = c
		end
	end
	local function paintRows()
		local c = self._card
		if c == nil then
			return
		end
		for i, r in P.Rows do
			local row = c.Rows[i] or { Value = "" }
			local value = tostring(row.Value or "")
			local u = Motion.outCubic(Motion.seg(t, viewAt + (i - 1) * 0.03, 0.32))
			local shown = value
			if statFrom ~= nil and u < 1 then
				local a, b = tonumber((string.match(statFrom[i] or "", "^[%d%.]+"))), tonumber((string.match(value, "^[%d%.]+")))
				if a ~= nil and b ~= nil then
					local rest = string.gsub(value, "^[%d%.]+", "")
					shown = tostring(math.floor(a + (b - a) * u + 0.5)) .. rest
				end
			end
			local rich = nil
			if row.Arrow == "Up" or row.Arrow == "Down" then
				rich = string.format('%s <font color="%s">%s</font>', shown, if row.Arrow == "Up" then ARROW_UP else ARROW_DOWN, if row.Arrow == "Up" then "▲" else "▼")
			end
			setText(r.Value, shown, rich)
		end
	end

	------------------------------------------------------------------------------------------------
	-- The list (tiles) and search
	------------------------------------------------------------------------------------------------
	local function clearTiles()
		for _, rec in tiles do
			if rec.Connection ~= nil then
				rec.Connection:Disconnect()
			end
			safe(function()
				rec.Picture:Destroy()
			end)
			rec.Button:Destroy()
		end
		table.clear(tiles)
		table.clear(tileOrder)
	end
	local pick: (key: string) -> ()
	local function entries(): { any }
		if listMode == "Skins" and item ~= nil then
			return safe(LoadoutModel.skinList, item, query, data(), loadout(), ctx) or {}
		end
		return safe(LoadoutModel.list, slotKey, query, data(), ctx, loadout()) or {}
	end
	local function keyOf(e: any): string
		return if listMode == "Skins" then e.SkinId else e.Id
	end
	local function canvasLayout(count: number)
		local w = math.max(1066, 22 + count * 127)
		P.Scroll.CanvasSize = UDim2.fromScale(w / 1109, 150 / 161) -- scale is relative to the List (its parent)
		local scrolls = w > 1066
		P.Scroll.ScrollingEnabled = scrolls
		return w
	end
	local function buildList()
		clearTiles()
		local list = entries()
		local all = list
		if listMode == "Items" then
			-- every item of every slot exists as a tile; search shows / hides them (other slots only while a search
			-- matches), so a hit from another slot (e.g. "rpg" on the Primary list) has a tile to show
			all = safe(LoadoutModel.list, slotKey, "", data(), ctx, loadout()) or {}
			local seen = {}
			for _, e in all do
				seen[e.Id] = true
			end
			for _, other in WeaponsScreenV2.TabOrder do
				if other ~= slotKey then
					for _, e in safe(LoadoutModel.list, other, "", data(), ctx, loadout()) or {} do
						if not seen[e.Id] then
							seen[e.Id] = true
							table.insert(all, e)
						end
					end
				end
			end
			for _, e in list do
				if not seen[e.Id] then
					table.insert(all, e)
				end
			end
		end
		for index, e in all do
			local key = keyOf(e)
			local b = P.TileProto:Clone() :: GuiButton
			b.Name = "Tile_" .. key
			mark(b)
			local hit = b:FindFirstChild("UiFxHitArea")
			if hit ~= nil then
				hit:Destroy()
			end
			b.Visible = false
			b.Parent = P.Scroll
			local rec = {
				Key = key, Entry = e, Button = b, Face = need(b, "Face"), Icon = need(b, "Icon"), Name = need(b, "ItemName"),
				Locked = need(b, "Locked"), Lock = need(b, "Lock"), Price = need(b, "Price"), Selected = need(b, "Selected"),
				Equipped = need(b, "Equipped"), Chip = need(b, "Chip"), Sheen = need(b, "Sheen"),
				X = 0, TargetX = 0, Vis = 0, TargetVis = 0, MoveAt = -10, MoveFrom = 0, Born = index - 1, Picture = nil :: any,
			}
			local tileSkin = if listMode == "Skins" and e.SkinId ~= WeaponsModel.DefaultSkin then e.SkinId else nil
			rec.Picture = LoadoutStage.picture(rec.Icon, if listMode == "Skins" then item else e.Id, tileSkin)
			local handle = UiFx.Button(b, { HoverScale = 1, PressScale = 1 })
			rec.Connection = handle.Activated:Connect(function()
				pick(key)
			end)
			b.MouseEnter:Connect(function()
				hover = rec
			end)
			b.MouseLeave:Connect(function()
				if hover == rec then
					hover = nil
				end
			end)
			tiles[key] = rec
			table.insert(tileOrder, key)
		end
		listAt = t
		self:_layoutTiles(true)
	end
	function self._layoutTiles(_self: any, instant: boolean)
		local list = entries()
		local visible: { [string]: number } = {}
		for n, e in list do
			visible[keyOf(e)] = n
		end
		local count = 0
		for _ in visible do
			count += 1
		end
		local w = canvasLayout(count)
		for _, key in tileOrder do
			local rec = tiles[key]
			local n = visible[key]
			for _, e in list do
				if keyOf(e) == key then
					rec.Entry = e -- fresh flags (owned, equipped, price) after every refresh
				end
			end
			local x = if n ~= nil then (11 + (n - 1) * 127 + 57.5) else rec.TargetX
			if instant then
				rec.X, rec.TargetX, rec.MoveAt = x, x, -10
				rec.Vis, rec.TargetVis = if n ~= nil then 1 else 0, if n ~= nil then 1 else 0
			elseif n ~= nil and rec.TargetVis == 0 then
				rec.X, rec.TargetX, rec.MoveAt = x, x, -10 -- a tile coming back pops in at its place (no slide)
				rec.TargetVis = 1
			else
				if x ~= rec.TargetX then
					rec.MoveFrom, rec.TargetX, rec.MoveAt = rec.X, x, t
				end
				rec.TargetVis = if n ~= nil then 1 else 0
			end
			rec.W = w
		end
		setVisible(P.Empty, count == 0 and query ~= "")
		if count == 0 and query ~= "" then
			setText(P.Empty, string.format('Nothing matches "%s"', query))
		end
		setText(P.SearchCount, if query ~= "" then string.format("%d found", count) else "")
	end
	local function paintTiles(dt: number)
		local id, skinId = viewEntry()
		local current = if listMode == "Skins" then skinId else id
		for _, key in tileOrder do
			local rec = tiles[key]
			local e = rec.Entry
			-- position (slides to close gaps) and visibility (shrinks away / pops back)
			if rec.MoveAt > -5 then
				local u = Motion.outCubic(Motion.seg(t, rec.MoveAt, 0.22))
				rec.X = rec.MoveFrom + (rec.TargetX - rec.MoveFrom) * u
			else
				rec.X = rec.TargetX
			end
			local speed = if rec.TargetVis > rec.Vis then 6 else 9
			rec.Vis = math.clamp(rec.Vis + math.sign(rec.TargetVis - rec.Vis) * speed * dt, 0, 1)
			local appear = Motion.tileIn(t - listAt, rec.Born)
			local isHover = hover == rec
			local press = Motion.punch(t - (presses[rec.Button] or -10), 0.9, 1.08)
			local s = rec.Vis * appear * press * (if isHover then 1.06 else 1)
			local w = rec.W or 1066
			setVisible(rec.Button, rec.Vis > 0.01)
			setPosition(rec.Button, UDim2.fromScale(rec.X / w, (75 + (if isHover then -5 else 0)) / 150))
			setSize(rec.Button, UDim2.fromScale(115 * s / w, 115 * s / 150))
			-- face, name, states
			setImage(rec.Face, tileFaces[e.Tier or "Common"] or tileFaces.Common)
			local short = e.ShortName or e.Name or ""
			setText(rec.Name, short)
			local owned = e.Owned == true or e.Soon == true
			setVisible(rec.Locked, not owned)
			setVisible(rec.Lock, not owned and not e.Soon)
			local price = ""
			if not owned then
				if listMode == "Skins" then
					local src = e.Source or {}
					-- "COSMIC VAULT CRATE" -> "COSMIC VAULT" (fits one line on the 115 px tile); "KOI CRATE" stays
					local crate = string.upper(tostring(src.Name or "CRATE"))
					if #crate > 10 then
						crate = (string.gsub(crate, " CRATE$", ""))
					end
					price = if src.Kind == "Bundle" then "BUNDLE" elseif src.Kind == "Crate" then crate else ""
				elseif type(e.Price) == "number" and e.Price > 0 then
					price = fmtCoins(e.Price)
				end
			end
			if e.Soon then
				price = "SOON"
			end
			setVisible(rec.Price, price ~= "")
			setText(rec.Price, price)
			setVisible(rec.Selected, key == current)
			setVisible(rec.Equipped, e.Equipped == true and owned and not e.Soon)
			setVisible(rec.Chip, query ~= "" and listMode == "Items" and e.InSlot == false)
			if query ~= "" and e.InSlot == false then
				setText(find(rec.Chip, "Label"), string.upper(tostring(e.Category or "")))
			end
			setVisible(rec.Sheen, isHover)
		end
	end

	------------------------------------------------------------------------------------------------
	-- Action buttons (Select page)
	------------------------------------------------------------------------------------------------
	local BUTTON_X = { [1] = { 293.45 }, [2] = { 186.45, 396.45 }, [3] = { 87.45, 293.45, 499.45 } }
	local function paintButtons()
		local id, skinId = viewEntry()
		if id == nil or page ~= "Select" then
			return
		end
		local list = safe(LoadoutModel.buttons, id, skinId, view, ctx) or {}
		local signature = ""
		for _, b in list do
			signature ..= tostring(b.Role) .. tostring(b.Face) .. ";"
		end
		if signature ~= self._buttonSig then
			self._buttonSig = signature
			buttonsAt = t
		end
		buttonsShown = list
		local used: { [any]: boolean } = {}
		for i, b in list do
			local button = if b.Role == "Preview" then P.Btn.Preview
				elseif b.Role == "Skins" then P.Btn.Skins
				elseif b.Role == "Buy" and b.Face ~= "Grey" then P.Btn.Buy
				elseif b.Face == "Grey" then P.Btn.Grey
				else P.Btn.Equip
			used[button] = true
			local xs = BUTTON_X[math.clamp(#list, 1, 3)]
			local x = xs[math.min(i, #xs)]
			local appear = Motion.outBack(Motion.seg(t, buttonsAt, 0.24), 2)
			local press = Motion.punch(t - (presses[button] or -10), 0.9, 1.08)
			local shake = if b.Role == "Buy" and t - fails < 0.36 then math.sin((t - fails) * 52) * 9 * (1 - (t - fails) / 0.36) else 0
			local bs = base[button].Size
			local s = appear * press * (if hover == button then 1.05 else 1)
			setPosition(button, UDim2.fromScale((x + shake) / 587, 0.5))
			setSize(button, UDim2.fromScale(bs.X.Scale * s, bs.Y.Scale * s))
			setVisible(button, true)
			local label = find(button, "Label")
			setText(label, tostring(b.Text or ""))
			local coin = button:FindFirstChild("Coin")
			if coin ~= nil then
				setVisible(coin, b.Coin == true)
			end
			button:SetAttribute("Role", b.Role)
			button:SetAttribute("Kind", b.Kind)
			button:SetAttribute("Enabled", b.Enabled ~= false)
			button:SetAttribute("Need", tonumber(b.Need) or 0)
		end
		for _, button in P.Btn do
			if not used[button] then
				setVisible(button, false)
			end
		end
	end

	------------------------------------------------------------------------------------------------
	-- Passives strip (C15): three badges on the card picture for an owned gun
	------------------------------------------------------------------------------------------------
	local function clearPassives()
		for _, rec in passiveTiles do
			if rec.Connection ~= nil then
				rec.Connection:Disconnect()
			end
			rec.Frame:Destroy()
		end
		table.clear(passiveTiles)
	end
	local function paintPassives()
		local id = item
		local show = page == "Select" and listMode == "Items" and id ~= nil and WeaponsModel.owns(id, data(), ctx) and category(slotKey) ~= "Ability"
		local list = if show then (safe(WeaponsModel.passives, id, data(), ctx) or {}) else {}
		show = show and #list > 0
		setVisible(P.Passives, show)
		if not show then
			if #passiveTiles > 0 then
				clearPassives()
			end
			return
		end
		if #passiveTiles ~= #list or (passiveTiles[1] and passiveTiles[1].Item ~= id) then
			clearPassives()
			for i, p in list do
				local f = P.PassiveProto:Clone() :: GuiObject
				f.Name = "Passive" .. i
				mark(f)
				f.Visible = true
				f.Size = UDim2.fromScale(30 / 34, 30 / 120)
				f.Position = UDim2.fromScale(0.5, (20 + (i - 1) * 40) / 120)
				f.Parent = P.Passives
				local button = Instance.new("TextButton")
				button.Name = "Hit"
				button.AnchorPoint = Vector2.new(0.5, 0.5)
				button.Position = UDim2.fromScale(0.5, 0.5)
				button.Size = UDim2.fromScale(1, 1)
				button.BackgroundTransparency = 1
				button.Text = ""
				mark(button)
				button.Parent = f
				local rec = { Frame = f, Item = id, Index = i, Passive = p, Connection = nil :: RBXScriptConnection? }
				rec.Connection = button.Activated:Connect(function()
					local cur = rec.Passive
					if cur == nil or cur.Passive == nil then
						return
					end
					local newList, reason = WeaponsModel.toggle(id, cur.Passive.Id, data(), ctx)
					if newList ~= nil then
						safe(actions.SetPassives, id, newList)
						toast(string.format("%s %s: %s", cur.Passive.Name, if cur.Equipped then "off" else "on", tostring(cur.Passive.Detail or "")), "Green")
					elseif reason == "Locked" then
						toast(string.format("%s unlocks at %d kills with this gun", cur.Passive.Name, tonumber(cur.Need) or 0), "White")
					elseif reason == "Full" then
						toast("Two passives at a time: turn one off first", "Red")
					end
				end)
				table.insert(passiveTiles, rec)
			end
		end
		for i, rec in passiveTiles do
			local p = list[i]
			rec.Passive = p
			setText(find(rec.Frame, "Tier"), ({ "I", "II", "III" })[i] or tostring(i))
			rec.Frame.BackgroundColor3 = if p.Equipped then (TIER_INK.Uncommon) elseif p.Unlocked then Color3.fromRGB(46, 46, 52) else Color3.fromRGB(20, 20, 22)
			rec.Frame.BackgroundTransparency = if p.Unlocked then 0 else 0.35
		end
	end

	------------------------------------------------------------------------------------------------
	-- Page changes and picks
	------------------------------------------------------------------------------------------------
	local function equippedKey(key: string): string?
		return slotItem(key)
	end
	local function setItem(id: string?, skinId: string?, animate: boolean)
		if id == nil then
			return
		end
		if id == item and skinId == skin and self._card ~= nil then
			return
		end
		item, skin = id, skinId
		paintCard(animate)
	end
	local function goSelect(key: string)
		presses[if P.Cards[key] then P.Cards[key].Button else P.Abilities[key].Button] = t
		if page == "Select" and key == slotKey then
			return
		end
		slotKey, lastSlot = key, key
		page, pageAt = "Select", t
		listMode, query, focused = "Items", "", false
		input.Text = ""
		setItem(equippedKey(key), nil, true)
		buildList()
		listAt = t + 0.2
		P.Select.Visible = true
		UiFx.PlaySound(UiFx.Sounds.Click)
	end
	local function goHome()
		if page ~= "Select" then
			return
		end
		page, pageAt = "Home", t
		focused = false
		if query ~= "" then
			query = ""
			input.Text = ""
		end
		listMode = "Items"
		lastSlot = slotKey
		setItem(equippedKey(slotKey), nil, true)
		UiFx.PlaySound(UiFx.Sounds.Back)
	end
	pick = function(key: string)
		local rec = tiles[key]
		if rec == nil or rec.TargetVis == 0 then
			return -- hidden by the search (or another slot's tile)
		end
		presses[rec.Button] = t
		if listMode == "Skins" then
			setItem(item, key, true)
			return
		end
		local e = rec.Entry
		if e.InSlot == false and type(e.Category) == "string" then
			slotKey = if e.Category == "Ability" then "Ability1" else e.Category -- a search hit from another slot
			self:_layoutTiles(false)
		end
		setItem(key, nil, true)
	end
	local function toggleSkins()
		local id = item
		if id == nil then
			return
		end
		if listMode == "Items" then
			listMode = "Skins"
			local l = loadout()
			local field = slotKey
			local equippedSkin = if type(l.Skins) == "table" and l[field] == id then l.Skins[field] else nil
			skin = equippedSkin or WeaponsModel.DefaultSkin
		else
			listMode = "Items"
			skin = nil
		end
		query, focused = "", false
		input.Text = ""
		prevCard = self._card
		paintCard(true)
		buildList()
	end
	local function pressButton(button: GuiObject)
		presses[button] = t
		local role, kind = button:GetAttribute("Role"), button:GetAttribute("Kind")
		local id, skinId = viewEntry()
		if id == nil or not button.Visible or (button:GetAttribute("Enabled") == false and kind ~= "Soon") then
			return
		end
		if role == "Preview" then
			if type(actions.Preview) == "function" then
				safe(actions.Preview, id, skinId)
			else
				safe(actions.Soon, button, "Preview")
			end
		elseif role == "Skins" then
			toggleSkins()
		elseif role == "Buy" and kind ~= "Source" and kind ~= "Bundle" and kind ~= "Soon" then
			if kind == "Need" then
				fails = t
				UiFx.PlaySound(UiFx.Sounds.Error)
				toastKind("Poor", { Need = button:GetAttribute("Need") })
				return
			end
			safe(actions.Buy, { ItemId = id, SkinId = WeaponsModel.DefaultSkin, Group = "ForSale", Owned = false, Price = WeaponsModel.price(id, ctx) })
		elseif kind == "Equip" then
			local special = WeaponsModel.slotOf(id, ctx) == "Special"
			safe(actions.Equip, id, if special then nil else skinId)
			if skinId ~= nil and skinId ~= WeaponsModel.DefaultSkin then
				local rec = tiles[skinId]
				toastKind("SkinEquipped", { SkinName = if rec ~= nil then rec.Entry.Name else skinId, Name = WeaponsModel.name(id, ctx) })
			else
				toastKind("Equipped", { Slot = slotKey })
			end
		elseif kind == "Bundle" then
			safe(actions.Bundle, id)
		elseif kind == "Source" then
			local source = WeaponsModel.skinSource(skinId or "", ctx)
			toastKind("Source", { Source = source, SkinId = skinId })
		elseif kind == "Soon" then
			toastKind("Soon")
		end
	end

	------------------------------------------------------------------------------------------------
	-- Wiring
	------------------------------------------------------------------------------------------------
	local pressers: { [any]: () -> () } = {}
	local function wire(button: GuiObject, fn: () -> (), sound: any?)
		local handle = UiFx.Button(button, { HoverScale = 1, PressScale = 1, Sound = sound })
		pressers[button] = fn
		table.insert(connections, handle.Activated:Connect(fn))
		table.insert(connections, button.MouseEnter:Connect(function()
			hover = button
		end))
		table.insert(connections, button.MouseLeave:Connect(function()
			if hover == button then
				hover = nil
			end
		end))
	end
	for key, c in P.Cards do
		wire(c.Button, function()
			goSelect(key)
		end)
		table.insert(connections, c.Button.MouseEnter:Connect(function()
			if page == "Home" and lastSlot ~= key then
				lastSlot = key
				setItem(equippedKey(key), nil, true)
			end
		end))
	end
	for key, a in P.Abilities do
		wire(a.Button, function()
			local id = equippedKey(key)
			if id == nil or WeaponsModel.isSoon(id) then
				presses[a.Button] = t
				toastKind("SoonSlot")
				return
			end
			goSelect(key)
		end)
		table.insert(connections, a.Button.MouseEnter:Connect(function()
			if page == "Home" and lastSlot ~= key then
				lastSlot = key
				setItem(equippedKey(key), nil, true)
			end
		end))
	end
	for _, b in P.Btn do
		wire(b, function()
			pressButton(b)
		end)
	end
	wire(P.CoinAdd, function()
		presses[P.CoinAdd] = t
		safe(actions.Soon, P.CoinAdd, "Buying coins")
	end)
	wire(P.GemAdd, function()
		presses[P.GemAdd] = t
		safe(actions.Soon, P.GemAdd, "Gems")
	end)
	wire(P.Back, function()
		presses[P.Back] = t
		if not self:HandleBack() then
			safe(actions.Back)
		end
	end, UiFx.Sounds.Back)
	table.insert(connections, input:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.sub(input.Text, 1, 24)
		if q ~= query then
			query = q
			if listMode == "Items" and q == "" and item ~= nil then
				local cat = LoadoutModel.categoryOf(item, ctx)
				slotKey = if cat == "Ability" then "Ability1" else cat
			end
			self:_layoutTiles(false)
		end
	end))
	table.insert(connections, input.Focused:Connect(function()
		focused = true
	end))
	table.insert(connections, input.FocusLost:Connect(function()
		focused = false
	end))
	-- keys on the list page: ← / → step through the tiles, Enter presses the first button, "/" focuses search
	table.insert(connections, UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if processed or not gui.Enabled or page ~= "Select" or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		local k = io.KeyCode
		if k == Enum.KeyCode.Left or k == Enum.KeyCode.Right then
			local visible = {}
			for _, key in tileOrder do
				if tiles[key].TargetVis > 0 then
					table.insert(visible, key)
				end
			end
			table.sort(visible, function(a, b)
				return tiles[a].TargetX < tiles[b].TargetX
			end)
			local current = if listMode == "Skins" then skin else item
			local at = table.find(visible, current or "") or 1
			local nextKey = visible[math.clamp(at + (if k == Enum.KeyCode.Right then 1 else -1), 1, #visible)]
			if nextKey ~= nil then
				pick(nextKey)
			end
		elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter then
			local first = buttonsShown[1]
			if first ~= nil then
				local b = if first.Role == "Buy" and first.Face ~= "Grey" then P.Btn.Buy elseif first.Face == "Grey" then P.Btn.Grey else P.Btn.Equip
				pressButton(b)
			end
		elseif k == Enum.KeyCode.Slash then
			task.defer(function()
				input:CaptureFocus()
			end)
		end
	end))
	-- gamepad: the cards / abilities rows, the buttons row, the tiles row
	safe(function()
		local cards = {}
		for _, key in WeaponsScreenV2.Slots do
			table.insert(cards, P.Cards[key].Button)
		end
		UiFx.LinkSelection(cards, "Horizontal", false)
		local abilities = {}
		for _, key in WeaponsScreenV2.AbilityKeys do
			table.insert(abilities, P.Abilities[key].Button)
		end
		UiFx.LinkSelection(abilities, "Horizontal", false)
	end)
	task.spawn(function()
		local ok, code = pcall(function()
			return LocalizationService:GetCountryRegionForPlayerAsync(Players.LocalPlayer)
		end)
		if ok and type(code) == "string" then
			local names = { US = "United States", GB = "United Kingdom", CA = "Canada", AU = "Australia", DE = "Germany", FR = "France", BR = "Brazil", PH = "Philippines", MX = "Mexico", JP = "Japan", KR = "South Korea", IN = "India" }
			country = names[code] or code
		end
	end)

	------------------------------------------------------------------------------------------------
	-- API
	------------------------------------------------------------------------------------------------
	function self.Refresh(_self: any, newView: any)
		local first = view == nil
		view = newView
		local d = newView.Data
		-- a purchase landed while shown: the unlock moment (M6)
		if item ~= nil and not first and gui.Enabled and ownedSeen[item] == false and WeaponsModel.owns(item, d, ctx) then
			safe(function()
				stage:Unlock()
			end)
		end
		for _, name in WeaponsModel.Categories do
			for _, id in WeaponsModel.items(name, d, ctx) do
				ownedSeen[id] = WeaponsModel.owns(id, d, ctx)
			end
		end
		for key in P.Cards do
			local id = slotItem(key)
			setText(P.Cards[key].Name, if id ~= nil then WeaponsModel.name(id, ctx) else "")
			safe(function()
				slotPictures[key]:Set(id, if id ~= nil and type(newView.Loadout.Skins) == "table" then newView.Loadout.Skins[key] else nil)
			end)
		end
		for key in P.Abilities do
			local id = slotItem(key)
			local soon = id == nil or WeaponsModel.isSoon(id)
			setText(P.Abilities[key].Name, if soon then "SOON" else WeaponsModel.name(id :: string, ctx))
			safe(function()
				slotPictures[key]:Set(id, nil)
			end)
		end
		if first or item == nil then
			setItem(slotItem(if page == "Select" then slotKey else lastSlot), nil, false)
		else
			paintCard(false)
		end
		if page == "Select" then
			self:_layoutTiles(false)
		end
	end
	function self.PlayIntro(_self: any)
		-- a fresh open starts on Home with no search or skins list (playtest 2026-10-15: it reopened on the old "rpg"
		-- search); coming back from PREVIEW doesn't replay the intro, so the list stays as it was
		if page == "Select" or listMode ~= "Items" or query ~= "" then
			page, pageAt = "Home", -10
			listMode, query, focused = "Items", "", false
			input.Text = ""
			slotKey, lastSlot = "Primary", "Primary"
			skin = nil
			setItem(equippedKey("Primary"), nil, false)
		end
		introAt = t
		UiFx.PlaySound(UiFx.Sounds.Whoosh or UiFx.Sounds.Click)
	end
	function self.SetCategory(_self: any, name: string)
		local key = if name == "Abilities" or name == "Special" or name == "Ability" then "Ability1" else name
		if P.Cards[key] == nil and key ~= "Ability1" then
			return
		end
		if page == "Select" and slotKey ~= key then
			page = "Home"
		end
		goSelect(key)
	end
	function self.CycleTab(_self: any, direction: number)
		local order = WeaponsScreenV2.TabOrder
		local current = if page == "Select" then slotKey else lastSlot
		local at = table.find(order, current) or 1
		local nextKey = order[((at - 1 + direction) % #order) + 1]
		if page == "Select" then
			page = "Home" -- re-enter the list for the next slot (keeps one hand-off motion)
			goSelect(nextKey)
		else
			lastSlot = nextKey
			setItem(equippedKey(nextKey), nil, true)
		end
	end
	function self.Select(_self: any, itemId: string, skinId: string?)
		local cat = LoadoutModel.categoryOf(itemId, ctx)
		if cat == nil then
			return
		end
		local key = if cat == "Ability" then "Ability1" else cat
		if page ~= "Select" or slotKey ~= key then
			page = "Home"
			goSelect(key)
		end
		if skinId ~= nil and skinId ~= WeaponsModel.DefaultSkin then
			setItem(itemId, nil, false)
			if listMode ~= "Skins" then
				toggleSkins()
			end
			setItem(itemId, skinId, true)
		else
			setItem(itemId, nil, true)
		end
	end
	function self.GetSelection(_self: any): (string?, string?)
		return item, if skin ~= nil then skin else nil
	end
	function self.SetCurrency(_self: any, coins: number, gems: number?)
		local c = tonumber(coins) or 0
		if c ~= coinTo then
			coinFrom = coinShown
			coinTo, coinAt = c, t
			if self._currencySet == nil then
				coinFrom, coinShown, coinAt = c, c, -10
			end
		end
		self._currencySet = true
		gemsShown = tonumber(gems) or 0
	end
	function self.Notice(_self: any, text: string?, kind: string?)
		if text == nil or text == "" then
			return
		end
		local colour = if kind == "Good" then "Green" elseif kind == "Error" then "Red" else "White"
		if string.find(text, "unlocked!", 1, true) then
			colour = "Gold"
		end
		toast(text, colour)
	end
	function self.SetInkColor(_self: any, _color: Color3)
		-- no ink in this design (PLAN: no slime); kept for the API
	end
	function self.HandleBack(_self: any): boolean
		if focused then
			input:ReleaseFocus()
			return true
		end
		if query ~= "" then
			input.Text = ""
			return true
		end
		if page == "Select" and listMode == "Skins" then
			toggleSkins()
			return true
		end
		if page == "Select" then
			goHome()
			return true
		end
		return false
	end
	-- test hooks (specs / DevBridge): press a button the way a click does, pick a list tile
	function self._press(_self: any, name: string): boolean
		local button = P.Btn[name] or (P.Cards[name] and P.Cards[name].Button) or (P.Abilities[name] and P.Abilities[name].Button)
			or ({ CoinAdd = P.CoinAdd, GemAdd = P.GemAdd, Back = P.Back } :: any)[name]
		local fn = if button ~= nil then pressers[button] else nil
		if fn == nil then
			return false
		end
		fn()
		return true
	end
	function self._pick(_self: any, key: string): boolean
		if tiles[key] == nil or tiles[key].TargetVis == 0 then
			return false -- no tile, or hidden: a click can't reach it either
		end
		pick(key)
		return true
	end
	function self.GetDefault(_self: any): GuiObject?
		if page == "Select" then
			local current = if listMode == "Skins" then skin else item
			local rec = tiles[current or ""]
			return if rec ~= nil then rec.Button else P.Btn.Equip
		end
		return P.Cards[lastSlot] and P.Cards[lastSlot].Button or P.Cards.Primary.Button
	end

	------------------------------------------------------------------------------------------------
	-- Step: every pose from the one clock
	------------------------------------------------------------------------------------------------
	function self.Step(_self: any, dt: number)
		if destroyed then
			return
		end
		local d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)
		t += d
		safe(function()
			stage:Step(d)
		end)
		self.Preview = stage.Preview
		local intro = t - introAt
		local function introP(name: string): number
			return if introAt < -5 then 1 else Motion.intro(intro, Motion.Intro[name])
		end
		-- M1 dropdown: title, kills, currency, card, rows, picture, gun, back, version
		local b = base[P.Title]
		local tp = introP("Title")
		setPosition(P.Title, b.Position + UDim2.fromScale(0, -(1 - tp) * 70 / 1080))
		setScale(P.Title, Motion.punch(t - viewAt, 0.94, 1.07))
		setVisible(P.Title, introAt < -5 or intro >= Motion.Intro.Title[1])
		local kb = base[P.Kills]
		local kp = introP("Kills")
		setSize(P.Kills, UDim2.new(kb.Size.X.Scale * math.max(kp, 0.001), 0, kb.Size.Y.Scale, 0))
		local cb = base[P.Currency]
		local cp = math.min(introP("Coin"), introP("Gem"))
		setPosition(P.Currency, cb.Position + UDim2.fromScale((1 - cp) * 140 / 1920, 0))
		local card = base[P.Card]
		local up = introP("Card")
		setSize(P.Card, UDim2.new(card.Size.X.Scale, 0, card.Size.Y.Scale * math.max(up, 0.001), 0))
		setPosition(P.Card, card.Position + UDim2.fromScale(0, -(1 - up) * card.Size.Y.Scale * 0.5))
		for i, r in P.Rows do
			local rb = base[r.Frame]
			local rp = if introAt < -5 then 1 else Motion.outCubic(Motion.seg(intro, Motion.RowDelay + (i - 1) * Motion.RowStep, Motion.RowTime))
			setSize(r.Frame, UDim2.new(rb.Size.X.Scale, 0, rb.Size.Y.Scale * math.max(rp, 0.001), 0))
			setPosition(r.Frame, rb.Position + UDim2.fromScale(0, -(1 - rp) * 14 / 626))
			setVisible(r.Frame, rp > 0.01)
		end
		setScale(P.Picture, 0.82 + 0.18 * introP("Picture"))
		paintPicture()
		paintRows()
		-- the big gun: rises in, then Home <-> Select size
		local mix = Motion.renderMix(page, t - pageAt)
		local rp = introP("Render")
		local rs = lerpUDim2(renderHomeSize, renderSelectSize, mix)
		setSize(P.Render, rs)
		setPosition(P.Render, base[P.Render].Position + UDim2.fromScale(0, (1 - rp) * 40 / 1080))
		setScale(P.Render, 0.8 + 0.2 * rp)
		local bk = base[P.Back]
		local bp = introP("Back")
		setPosition(P.Back, bk.Position + UDim2.fromScale(-(1 - bp) * 280 / 1920, 0))
		setSize(P.Back, UDim2.new(bk.Size.X.Scale * Motion.punch(t - (presses[P.Back] or -10)) * (if hover == P.Back then 1.05 else 1), 0, bk.Size.Y.Scale * Motion.punch(t - (presses[P.Back] or -10)) * (if hover == P.Back then 1.05 else 1), 0))
		setVisible(P.Version, introAt < -5 or intro >= Motion.Intro.Version[1])
		-- M2 / M3 page hand-off
		local hb, sb = base[P.Home], base[P.Select]
		local hx, sx = Motion.homeShift(page, t - pageAt), Motion.selectShift(page, t - pageAt)
		setPosition(P.Home, hb.Position + UDim2.fromScale(hx * (1920 / 1228), 0))
		setVisible(P.Home, hx < Motion.PageShift * 0.999)
		setPosition(P.Select, sb.Position + UDim2.fromScale(sx * (1920 / 1112), 0))
		setVisible(P.Select, sx > -Motion.PageShift * 0.999)
		-- home row: abilities pop, cards rise, hovers lift
		for i, key in WeaponsScreenV2.AbilityKeys do
			local a = P.Abilities[key]
			local ab = base[a.Button]
			local p = if introAt < -5 then 1 else Motion.outBack(Motion.seg(intro, Motion.AbilityDelay + (i - 1) * Motion.AbilityStep, Motion.AbilityTime), 1.8)
			local s = math.max(p, 0.001) * Motion.punch(t - (presses[a.Button] or -10)) * (if hover == a.Button then 1.06 else 1)
			setSize(a.Button, UDim2.new(ab.Size.X.Scale * s, 0, ab.Size.Y.Scale * s, 0))
			setPosition(a.Button, ab.Position + UDim2.fromScale(0, if hover == a.Button then -6 / 120 * ab.Size.Y.Scale else 0))
		end
		for i, key in WeaponsScreenV2.Slots do
			local c = P.Cards[key]
			local cbs = base[c.Button]
			local p = if introAt < -5 then 1 else Motion.outBack(Motion.seg(intro, Motion.CardDelay + (i - 1) * Motion.CardStep, Motion.CardTime), 1.5)
			local s = Motion.punch(t - (presses[c.Button] or -10)) * (if hover == c.Button then 1.035 else 1)
			setSize(c.Button, UDim2.new(cbs.Size.X.Scale * s, 0, cbs.Size.Y.Scale * s, 0))
			setPosition(c.Button, cbs.Position + UDim2.fromScale(0, ((1 - p) * 120 + (if hover == c.Button then -10 else 0)) / 150 * cbs.Size.Y.Scale))
			setVisible(c.Button, introAt < -5 or intro >= Motion.CardDelay + (i - 1) * Motion.CardStep)
		end
		-- currency + kills counting
		coinShown = if coinAt < -5 then coinTo else coinFrom + (coinTo - coinFrom) * Motion.outCubic(Motion.seg(t, coinAt, 0.7))
		setText(P.CoinCounter, fmtCoins(coinShown))
		setColor(P.CoinCounter, if t - fails < 0.9 and math.floor((t - fails) * 8) % 2 == 0 then Color3.fromRGB(255, 90, 90) else Color3.new(1, 1, 1))
		setText(P.GemCounter, fmtCoins(gemsShown))
		local kills = if killsAt < -5 then killsTo else killsFrom + (killsTo - killsFrom) * Motion.outCubic(Motion.seg(t, killsAt, 0.4))
		setText(P.KillsCount, fmtCoins(kills))
		-- the list page
		if page == "Select" or P.Select.Visible then
			paintTiles(d)
			paintButtons()
			setVisible(P.Placeholder, query == "" and not focused)
			setVisible(P.Ring, focused)
			local placeholder = labels(P.Placeholder)
			if placeholder ~= nil then
				local want = if listMode == "Skins" then "Search skins..." else "Search..."
				if placeholder.Text ~= want then
					setText(P.Placeholder, want)
				end
			end
		end
		paintPassives()
		-- toasts stack (newer push older down 46 px)
		local y = 20
		for i = #toasts, 1, -1 do
			local q = toasts[i]
			local s, alive = Motion.toast(t - q.At)
			if not alive then
				q.Frame:Destroy()
				table.remove(toasts, i)
			end
		end
		for i, q in toasts do
			local s = Motion.toast(t - q.At)
			setScale(q.Frame, s)
			setPosition(q.Frame, UDim2.fromScale(0.5, y / 200))
			setVisible(q.Frame, i <= 4)
			y += 46 * Motion.outCubic(Motion.seg(t - q.At, 0, 0.14))
		end
		-- version line: live ping every second (D17)
		if t - pingAt >= 1 then
			pingAt = t
			local ok, value = pcall(function()
				return Players.LocalPlayer:GetNetworkPing() * 1000
			end)
			ping = if ok and type(value) == "number" then value else ping
			local line = safe(LoadoutModel.version, game.PlaceVersion, country, ping) or ""
			setText(P.Version, line)
		end
	end

	function self.Inspect(_self: any): { [string]: any }
		local rows = {}
		for i, r in P.Rows do
			rows[i] = { Label = textOf(r.Label), Value = textOf(r.Value) }
		end
		local tilesInfo = {}
		local list = entries()
		for _, e in list do
			table.insert(tilesInfo, keyOf(e))
		end
		local buttons = {}
		for _, b in buttonsShown do
			table.insert(buttons, { Role = b.Role, Face = b.Face, Text = b.Text, Kind = b.Kind, Enabled = b.Enabled })
		end
		local toastTexts = {}
		for _, q in toasts do
			table.insert(toastTexts, textOf(q.Frame))
		end
		return {
			Design = "V2",
			Page = page,
			Slot = slotKey,
			HoverSlot = lastSlot,
			Item = item,
			Skin = skin,
			ListMode = listMode,
			Search = query,
			Title = textOf(P.Title),
			Kills = if P.Kills.Visible then textOf(P.KillsCount) else nil,
			Rows = rows,
			Buttons = buttons,
			Tiles = tilesInfo,
			Toasts = toastTexts,
			Coins = textOf(P.CoinCounter),
			Version = textOf(P.Version),
			Passives = #passiveTiles,
			Stage = safe(function()
				return stage:Inspect()
			end),
			Selected = if view ~= nil then view.Data.Selected else nil,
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
		table.clear(connections)
		clearTiles()
		clearPassives()
		for _, q in toasts do
			q.Frame:Destroy()
		end
		table.clear(toasts)
		safe(function()
			stage:Destroy()
		end)
		safe(function()
			cardPicture:Destroy()
		end)
		for _, pic in slotPictures do
			safe(function()
				pic:Destroy()
			end)
		end
		for _, dsc in gui:GetDescendants() do
			if dsc:GetAttribute(RUNTIME) == true then
				dsc:Destroy()
			end
		end
	end

	return self
end

return table.freeze(WeaponsScreenV2)
