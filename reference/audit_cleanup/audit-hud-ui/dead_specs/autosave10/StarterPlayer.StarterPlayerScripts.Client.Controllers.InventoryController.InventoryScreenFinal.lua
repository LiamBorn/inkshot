--!strict
--[[
	InventoryController.InventoryScreenFinal — the FinalInventory look (Figma Splatoon UI › InkShot, FInalInventory
	1606:1144; plan reference/final_inventory/PLAN.md with all 33 ★ picks; build contract
	reference/final_inventory/build/CONTRACT.md §4.1; record reference/final_inventory/build/binder/CHANGES.md).
	User request 2026-11-04: "Look at the entire plan and implement it into Studio ... Make sure all the features that
	are from the plan are working with Studio".

	The third look of StarterGui.UI.InventoryScreen: the frame `Final` (built from StarterGui.UI.Drafts.
	InventoryScreen_Final, CONTRACT §3), picked by InventoryController.InventoryScreen when the ScreenGui has
	Look = "Final" and a Final frame. While bound it hides gui.Screen (V2) and gui.Minimal (Lobby Minimal, the rollback),
	so UiScreens.showsMinimal is false and the SPAWN wipe plays on open (E1).

	API (the same as InventoryScreenMin, so InventoryController is unchanged)
	  InventoryScreenFinal.bind(gui, { Back, Open(id, n), Use(id, slot?), Seen(id) }) -> binder
	  binder:SetState(state) / :PlayEntrance() / :Step(dt) / :Reset() / :Destroy() / :GetDefault() / :Inspect()
	  binder:OpenCard(id) -> boolean (that item's pop-up)   :CloseCard()   :IsCardOpen()   :CardItem()
	  binder:HandleBack() -> boolean (Esc / B / Backspace after CloseCard: M13, then Back; 2026-11-05)
	  binder:SetTab() / :CycleTab() (no tabs: no-ops)   :Throw(id) -> 0   :Feedback(kind, id, text?)   :PunchCount(id)
	  binder:Refit() (re-lay for the viewport: Edit fires no AbsoluteSize signals)
	  binder:SetDevice("Mouse" | "Gamepad" | "Touch" | nil) (override for previews / specs)
	  binder:SetViewport(size: Vector2?) (test hook: lay out as if the screen were that size; nil = the gui's own)
	  test hooks: binder:_press(name) / binder:_hover(name, on) do what a click / a hover does and return false for a
	    hidden or unusable part. Names: "Card_<Id>", "Contents", "Open1".."Open3", "Close", "Back", "CoinsPlus",
	    "GemsPlus", "Shop", "Outside" (a tap outside the pop-up).
	Motion (PLAN §5; every number from InventoryController.InventoryMotion): M1 the cards drop in, M2 hover / pad focus,
	M3 press, M4 touch (no hover, the press starts on touch-down), M5 the pop-up grows out of its card, M6 SelectedBuy
	(turn 2°, halftone, +5 %), M7 the CONTENTS toggle, M8 the pop-up closes into its card, M9 Open xN (splat + spinner),
	M10 back from the crate frame with the pop-up still on that crate (InventoryController calls PlayEntrance and
	PunchCount in one frame), M11 a stack runs out (the card leaves, the rest slide, the corner splats follow), M12
	arrivals and the buttons' re-lay (a new amount pops in), M13 close (the cards fold, then UiScreens fades the screen),
	M14 scroll, M15 the focus ring.
	Helpers (each optional: a missing one falls back to something plain): InventoryInk (I1-I10) and InventoryFx (E5-E7,
	E11, "Soon!") from inv-ink, InventoryLayout (the device layouts, PLAN §6) and InventoryPad (the gamepad graph, D17)
	from inv-layout, InventoryModel's Final section (colours, subtitles, amounts, odds) from inv-specs.
	Everything the specs check runs on this binder's own clock (Step(dt)), never on TweenService.
	Transparency: UiScreens' Transitions own transparency while the screen fades. This binder writes a part's
	transparency only when its own value for it changes (and everything again once a fade has ended), and Reset waits
	for the fade-out to end (the gui turning Enabled = false) before it puts anything back, so the return from the crate
	frame fades in exactly what was on screen.
	Runtime instances carry the attribute InventoryRuntime and live only in the PlayerGui clone.
	Owner: FinalInventory build, inv-binder session (2026-11-04).
]]

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local IC = script.Parent
local Controllers = IC.Parent
local Client = Controllers.Parent

local InventoryModel = require(IC.InventoryModel) :: any
local Motion = require(IC.InventoryMotion) :: any
local CardShine = require(Client.UI.CardShine) :: any

local function optional(parent: Instance?, name: string): any
	local module = if parent ~= nil then parent:FindFirstChild(name) else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok then
		warn("[InventoryScreenFinal] " .. name .. " did not load: " .. tostring(result))
		return nil
	end
	return result
end

local LayoutModule = optional(IC, "InventoryLayout")
local PadModule = optional(IC, "InventoryPad")
local InkModule = optional(IC, "InventoryInk")
local FxModule = optional(IC, "InventoryFx")
local UiFolder = Client:FindFirstChild("UI")
local UiScaleModule = optional(UiFolder, "UiScale")
local UiFxModule = optional(UiFolder, "UiFx")
local Transitions = optional(Controllers:FindFirstChild("UiScreens"), "Transitions")

local InventoryScreenFinal = {}

InventoryScreenFinal.RuntimeAttribute = "InventoryRuntime"
InventoryScreenFinal.Version = "InventoryFinal"
InventoryScreenFinal.Design = "Final"
InventoryScreenFinal.UseGap = 1.05 -- s between USE calls from the 4th on (RequestUseItem: a burst of 3 at 1 / s)
InventoryScreenFinal.SoftEnd = { 22, 30 } -- phone strip: the soft ends' widths (E8), canvas px

local RUNTIME = InventoryScreenFinal.RuntimeAttribute
local T = Motion.T
local C = Motion.C
local BOX_W, BOX_H = 635.52, 308.16
local CARD_W, CARD_H = 270, 335
local ROW_Y = 229.48
-- (2026-11-05, the user: "Yes, move it") the pop-up's xN sits UNDER its picture. Every game picture reached into the
-- count's spot (the Figma sample crate was flatter). Two changes:
-- - the count drops OWNED_DROP Popup px into the gap above the row;
-- - each picture is drawn at the size that ends its visible bottom on ART_LINE (a fraction of the Art box, top kept).
-- ART_BOTTOM is where each picture's opaque pixels end in its Fit box, measured from the uploaded PNGs (alpha > 40).
-- An unknown picture counts as full height.
local OWNED_DROP = 13
local ART_LINE = 0.786
local ART_BOTTOM: { [string]: number } = {
	["rbxassetid://84947905280829"] = 0.789, -- Koi Crate (R2)
	["rbxassetid://103735045190258"] = 0.967, -- Neon Arcade Crate
	["rbxassetid://103799298909626"] = 0.966, -- Street Paint Crate
	["rbxassetid://78237156454492"] = 0.975, -- Cosmic Vault Crate
	["rbxassetid://101572024976062"] = 0.889, -- 2x XP Boost
	["rbxassetid://76431255525009"] = 0.852, -- 2x Coin Boost
	["rbxassetid://135136708363230"] = 0.873, -- Quest Reroll
}
local function artFit(image: string?): number
	local bottom = if type(image) == "string" then ART_BOTTOM[image] else nil
	return math.min(1, ART_LINE / (bottom or 1))
end
InventoryScreenFinal.ArtBottom = ART_BOTTOM
InventoryScreenFinal.ArtLine = ART_LINE
InventoryScreenFinal.OwnedDrop = OWNED_DROP

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[InventoryScreenFinal] " .. message)
	end
end

local function find(root: Instance?, path: string): any
	local current: any = root
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(part)
	end
	return current
end
local function need(root: Instance?, path: string): any
	local found = find(root, path)
	if found == nil then
		error("InventoryScreenFinal: the template has no " .. path, 3)
	end
	return found
end
local function mark(inst: Instance): Instance
	inst:SetAttribute(RUNTIME, true)
	return inst
end
local function setText(label: any, text: string)
	if label ~= nil and label.Text ~= text then
		label.Text = text
	end
end
local function setVisible(obj: any, on: boolean)
	if obj ~= nil and obj.Visible ~= on then
		obj.Visible = on
	end
end
local function setProp(obj: any, prop: string, value: any)
	if obj ~= nil and obj[prop] ~= value then
		obj[prop] = value
	end
end
local function safeCall(fn: any, ...: any): any
	if type(fn) ~= "function" then
		return nil
	end
	local ok, result = pcall(fn, ...)
	if not ok then
		warnOnce("action:" .. tostring(result), "action failed: " .. tostring(result))
		return nil
	end
	return result
end
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function clamp01(x: number): number
	return if x < 0 then 0 elseif x > 1 then 1 else x
end

local styles: { [string]: any } = {}
local dirs: { [string]: any } = {}
local function ease(style: string?, dir: string?, u: number): number
	if u <= 0 then
		return 0
	elseif u >= 1 then
		return 1
	end
	local sname = style or "Linear"
	local dname = dir or "Out"
	local s = styles[sname]
	if s == nil then
		s = (Enum.EasingStyle :: any)[sname]
		styles[sname] = s
	end
	local d = dirs[dname]
	if d == nil then
		d = (Enum.EasingDirection :: any)[dname]
		dirs[dname] = d
	end
	return TweenService:GetValue(u, s, d)
end
local function bump(q: number): number
	if q <= 0 or q >= 1 then
		return 0
	end
	return math.sin(math.pi * q)
end
-- a pop's extra scale `e` s after it started: (Peak - 1) x sin(pi x eased progress)
local function popAt(spec: any, e: number): number
	if e < 0 or e >= spec.Time then
		return 0
	end
	return ((spec.Peak or 1.08) - 1) * bump(ease(spec.Style, spec.Dir, e / spec.Time))
end
-- M3: squash to `to` over Press.Down (0.06 Quad In), back over Press.Up (0.14 Back Out); 1 when idle
local function pressScale(e: number, to: number): number
	if e < 0 then
		return 1
	end
	local down, up = T.Press.Down, T.Press.Up
	if e < down.Time then
		return 1 - (1 - to) * ease(down.Style, down.Dir, e / down.Time)
	end
	local u = (e - down.Time) / up.Time
	if u >= 1 then
		return 1
	end
	return to + (1 - to) * ease(up.Style, up.Dir, u)
end

------------------------------------------------------------------------------------------------
-- The model's Final section (inv-specs, CONTRACT §4.6), with plain fallbacks until it is there
------------------------------------------------------------------------------------------------

local FINAL_COLOR = { StreetPaint = "Grey", NeonArcade = "Green", CosmicVault = "Purple", KoiCrate = "Orange" }
local TIER_COLOR = { Legendary = "Orange", Epic = "Purple", Rare = "Blue", Uncommon = "Green", Common = "Grey" }

local function modelCall(name: string, ...: any): (boolean, any)
	local fn = InventoryModel[name]
	if type(fn) ~= "function" then
		return false, nil
	end
	return pcall(fn, ...)
end

local function colorOf(item: any): any
	local ok, c = modelCall("finalColor", item)
	if ok and type(c) == "table" and typeof(c.Face) == "Color3" and typeof(c.Plate) == "Color3" then
		return c
	end
	local name = FINAL_COLOR[item.Id] or (if item.Kind == "Crate" then "Grey" else "Blue")
	local pair = Motion.Card[name]
	return { Name = name, Face = pair.Face, Plate = pair.Plate }
end

local function subtitleOf(item: any): string
	local ok, s = modelCall("finalSubtitle", item)
	if ok and type(s) == "string" then
		return s
	end
	if item.Kind == "Crate" then
		return "Weapon Skin Crate"
	elseif item.Boost == "Xp" then
		return "Doubles XP for " .. tostring(item.Minutes or 30) .. " min"
	elseif item.Boost == "Coins" then
		return "Doubles coins for " .. tostring(item.Minutes or 30) .. " min"
	end
	return "Swaps a weekly quest"
end

local function descOf(item: any): { string }
	local ok, d = modelCall("finalDesc", item)
	if ok and type(d) == "table" then
		return { tostring(d[1] or ""), tostring(d[2] or "") }
	end
	if item.Boost == "Xp" then
		return { "Doubles XP", tostring(item.Minutes or 30) .. " min each use" }
	elseif item.Boost == "Coins" then
		return { "Doubles coins", tostring(item.Minutes or 30) .. " min each use" }
	end
	return { "Swaps one", "weekly quest" }
end

-- the pop-up's amounts (D8: only what you can use; HideUnusable = false: x1 x5 x10, the unusable ones dark)
local function amountsOf(item: any, have: number, state: any): ({ number }, boolean)
	local isReroll = item.Kind ~= "Crate" and item.Boost == nil
	if Motion.HideUnusable == false and not isReroll and have > 0 then
		return { 1, 5, 10 }, true
	end
	local ok, list = modelCall("finalAmounts", item, have, { Boosts = state.Boosts, Now = state.Now })
	if ok and type(list) == "table" then
		return list, false
	end
	if have < 1 then
		return {}, false
	end
	if isReroll then
		return { 1 }, false
	end
	return InventoryModel.useCounts(nil, have), false
end

local function tiersOf(crateId: string, owned: any): { any }
	local ok, list = modelCall("finalTiers", crateId, owned)
	if ok and type(list) == "table" then
		return list
	end
	local out = {}
	local okMin, tiers = modelCall("minTiers", crateId)
	if okMin and type(tiers) == "table" then
		local top = 0
		for _, row in tiers do
			top = math.max(top, row.Percent)
		end
		for _, row in tiers do
			local pair = Motion.Card[TIER_COLOR[row.Tier] or "Grey"]
			table.insert(out, {
				Tier = row.Tier,
				Label = string.upper(row.Tier),
				Color = pair.Face,
				Skins = row.Skins,
				Owned = 0,
				Chance = row.Percent,
				Text = row.Text,
				SkinsText = row.Skins .. (if row.Skins == 1 then " skin" else " skins"),
				Fill = if top > 0 then row.Percent / top else 0,
			})
		end
	end
	return out
end

local function iconOf(item: any): string
	local ok, icon = modelCall("finalIcon", item)
	if ok and type(icon) == "string" then
		return icon
	end
	if item.Kind == "Crate" then
		local id = InventoryModel.CrateIcons[item.Id]
		return if type(id) == "string" then id else ""
	end
	return if type(item.Icon) == "string" then item.Icon else ""
end

local function countText(n: number): string
	local ok, s = modelCall("finalCountText", n)
	if ok and type(s) == "string" then
		return s
	end
	return "x" .. tostring(math.max(0, math.floor(n + 0.5)))
end

local function commas(n: number): string
	local ok, s = modelCall("commas", math.floor(n + 0.5))
	return if ok and type(s) == "string" then s else tostring(math.floor(n + 0.5))
end

------------------------------------------------------------------------------------------------
-- Layout: InventoryLayout (inv-layout, CONTRACT §4.4), else the plain board (PC numbers) as a fallback.
-- Boxes are { X, Y, W, H }: top-left + size in canvas px.
------------------------------------------------------------------------------------------------

local LocalLayout = {}
local function bx(x: number, y: number, w: number, h: number): any
	return { X = x, Y = y, W = w, H = h }
end
function LocalLayout.mode(viewport: Vector2?, device: string?): string
	local v = if viewport ~= nil and viewport.X > 1 and viewport.Y > 1 then viewport else Vector2.new(1920, 1080)
	if device == "Touch" then
		return if math.min(v.X, v.Y) < 500 then "Phone" else "Tablet"
	elseif device == "Gamepad" then
		return "Console"
	end
	return if v.X / v.Y > 16 / 9 + 0.01 then "Wide" else "PC"
end
local SPLAT_SIZES = { { 120, 120, 12, "TopRight" }, { 159, 150, 10, "BottomRight" }, { 130, 130, -18, "BottomLeft" } }
local SPLAT_OFF = { { -6, 8 }, { -4, -8 }, { 2, -25 } }
function LocalLayout.geometry(mode: string, n: number, viewport: Vector2?): any
	local vp = if viewport ~= nil and viewport.X > 1 and viewport.Y > 1 then viewport else Vector2.new(1920, 1080)
	local W, H = 1920, 1080
	local boardScale = if mode == "Console" then 0.92 else 1
	local fit = math.min(vp.X / W, vp.Y / H)
	local ext = if mode == "Wide" then math.max(0, (vp.X / fit - W) / 2) else 0
	local g: any = {
		Mode = mode,
		Touch = false,
		Count = n,
		Viewport = vp,
		Canvas = { W = W, H = H },
		Aspect = W / H,
		BoardScale = boardScale,
		Scale = fit * boardScale,
		Pins = { Left = -ext, Right = ext },
		CardK = 1,
		PerRow = 5,
	}
	local rows = math.max(1, math.ceil(n / 5))
	g.Rows, g.Cols = rows, math.clamp(n, 1, 5)
	local gx, gy, gw, gh = 196, 150, 1530, 800
	local contentH = math.max(gh, 205 + 381 * (rows - 1) + 335 + 24 - gy)
	g.Grid = {
		X = gx,
		Y = gy,
		W = gw,
		H = gh,
		ContentW = gw,
		ContentH = contentH,
		Axis = if contentH > gh + 0.5 then "Y" else "None",
		MaxScroll = math.max(0, contentH - gh),
		Step = 381,
	}
	local function slot(i: number): (number, number)
		return 260 + 294 * (i % 5), 205 + 381 * (i // 5)
	end
	g.Cards = {}
	for i = 1, n do
		local s = i - 1
		local x, y = slot(s)
		g.Cards[i] = { X = x, Y = y, W = CARD_W, H = CARD_H, K = 1, GX = x - gx, GY = y - gy, Slot = s, Row = s // 5, Col = s % 5 }
	end
	g.Splats = {}
	if n > 0 then
		local last = n - 1
		local trx, try = slot(math.min(4, last))
		local brx, bry = slot(last)
		local blx, bly = slot(5 * (last // 5))
		local centres = {
			{ trx + CARD_W + SPLAT_OFF[1][1], try + SPLAT_OFF[1][2] },
			{ brx + CARD_W + SPLAT_OFF[2][1], bry + CARD_H + SPLAT_OFF[2][2] },
			{ blx + SPLAT_OFF[3][1], bly + CARD_H + SPLAT_OFF[3][2] },
		}
		for j, c in centres do
			local s = SPLAT_SIZES[j]
			g.Splats[j] = {
				Name = s[4],
				X = c[1] - s[1] / 2,
				Y = c[2] - s[2] / 2,
				W = s[1],
				H = s[2],
				CX = c[1],
				CY = c[2],
				GX = c[1] - gx,
				GY = c[2] - gy,
				Rotation = -s[3],
				Turn = s[3],
			}
		end
	end
	g.Popup = { X = 656, Y = 395, W = BOX_W, H = BOX_H, K = 1, CX = 656 + BOX_W / 2, CY = 395 + BOX_H / 2 }
	g.Back = bx(17, 970, 265.29, 83.47)
	g.Coins = {
		Hold = bx(1439.6, 34.3, 192.4, 42.9),
		Plus = bx(1593.3, 38.2, 34.7, 34.7),
		Amount = bx(1463.4, 34.3, 121.9, 42.8),
		Icon = bx(1414, 31, 49.5, 49.5),
	}
	g.Gems = {
		Hold = bx(1670.7, 33.1, 193.3, 43.1),
		Plus = bx(1823.2, 36.9, 34.4, 34.4),
		Amount = bx(1705.2, 36.1, 101, 36),
		Icon = bx(1640, 24, 61, 61),
	}
	g.Empty = bx(260, 420, 1446, 200)
	return g
end
function LocalLayout.popupRow(amounts: { number }, kind: string, k: number?): any
	local kk = k or 1
	local n = #amounts
	local total = 159 + (if n > 0 then 64 + n * 75 + (n - 1) * 24 else 0)
	local x0 = 304 - total / 2
	local out: any = { Open = {} }
	local first = bx(x0 * kk, ROW_Y * kk, 159 * kk, 50 * kk)
	if kind == "Consumable" then
		out.Desc = first
	else
		out.Contents = first
	end
	for j = 1, n do
		out.Open[j] = bx((x0 + 159 + 64 + (j - 1) * 99) * kk, ROW_Y * kk, 75 * kk, 50 * kk)
	end
	return out
end
function LocalLayout.reflow(n: number, removed: number): { any }
	local out = {}
	for i = removed + 1, n do
		table.insert(out, { From = i, To = i - 1, Order = i - removed })
	end
	return out
end

local function layoutCall(name: string, ...: any): any
	local module = LayoutModule
	if module ~= nil and type(module[name]) == "function" then
		local ok, result = pcall(module[name], ...)
		if ok and result ~= nil then
			return result
		end
		warnOnce("layout:" .. name, "InventoryLayout." .. name .. " failed: " .. tostring(result))
	end
	return (LocalLayout :: any)[name](...)
end

-- a box (canvas px) as an AnchorPoint 0.5 child's Position + Size in a parent of pw x ph px whose top-left is (ox, oy)
local function udim(b: any, pw: number, ph: number, ox: number?, oy: number?): (UDim2, UDim2)
	local x = b.X - (ox or 0)
	local y = b.Y - (oy or 0)
	return UDim2.fromScale((x + b.W / 2) / pw, (y + b.H / 2) / ph), UDim2.fromScale(b.W / pw, b.H / ph)
end
local function place(obj: any, b: any, pw: number, ph: number, ox: number?, oy: number?)
	if obj == nil or b == nil then
		return
	end
	local pos, size = udim(b, pw, ph, ox, oy)
	setProp(obj, "Position", pos)
	setProp(obj, "Size", size)
end
local function union(boxes: { any }): any
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, b in boxes do
		if b ~= nil and b.W ~= nil then
			x0, y0 = math.min(x0, b.X), math.min(y0, b.Y)
			x1, y1 = math.max(x1, b.X + b.W), math.max(y1, b.Y + b.H)
		end
	end
	if x0 == math.huge then
		return nil
	end
	return bx(x0, y0, x1 - x0, y1 - y0)
end

------------------------------------------------------------------------------------------------
-- Values on the binder's own clock (deterministic: tweens never move in Edit)
------------------------------------------------------------------------------------------------

local Val = {}
Val.__index = Val

local function newVal(clock: any, v: number): any
	return setmetatable({ V = v, A = v, B = v, T0 = 0, D = 0, St = "Linear", Dr = "Out", K = clock }, Val)
end
function Val.set(self: any, v: number)
	self.V, self.A, self.B, self.D = v, v, v, 0
	self.K.live[self] = nil
end
-- to `v` with `spec`'s Time / Style / Dir, starting spec.Delay + `delay` s from now
function Val.to(self: any, v: number, spec: any, delay: number?)
	local clock = self.K
	self.A = self.V
	self.B = v
	self.T0 = clock.t + (spec.Delay or 0) + (delay or 0)
	self.D = math.max(spec.Time or 0, 1e-3)
	self.St = spec.Style or "Linear"
	self.Dr = spec.Dir or "Out"
	clock.live[self] = true
end
function Val.step(self: any, t: number): boolean
	if t < self.T0 then
		self.V = self.A
		return true
	end
	local u = (t - self.T0) / self.D
	if u >= 1 then
		self.V = self.B
		return false
	end
	self.V = self.A + (self.B - self.A) * ease(self.St, self.Dr, u)
	return true
end

------------------------------------------------------------------------------------------------
-- Fading (no CanvasGroups): every part's authored transparency x the alpha of its group
------------------------------------------------------------------------------------------------

local FADE_PROPS: { [string]: { string } } = {
	Frame = { "BackgroundTransparency" },
	ScrollingFrame = { "BackgroundTransparency" },
	TextLabel = { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency" },
	TextButton = { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency" },
	ImageLabel = { "BackgroundTransparency", "ImageTransparency" },
	ImageButton = { "BackgroundTransparency", "ImageTransparency" },
	UIStroke = { "Transparency" },
}

-- every fadable property under `root` (root included) authored below 1; `skip(inst)` leaves a subtree out
local function capture(root: Instance, skip: ((Instance) -> boolean)?): { any }
	local parts: { any } = {}
	local function visit(inst: Instance)
		if skip ~= nil and inst ~= root and skip(inst) then
			return
		end
		if inst:GetAttribute(RUNTIME) == true and inst ~= root then
			return
		end
		local props = FADE_PROPS[inst.ClassName]
		if props ~= nil then
			local any_: any = inst
			for _, p in props do
				local v = any_[p]
				if type(v) == "number" and v < 1 then
					table.insert(parts, { I = inst, P = p, B = v, L = -1 })
				end
			end
		end
		for _, child in inst:GetChildren() do
			visit(child)
		end
	end
	visit(root)
	return parts
end

local function fade(parts: { any }?, alpha: number, force: boolean?)
	if parts == nil then
		return
	end
	local a = clamp01(alpha)
	for _, part in parts do
		local v = 1 - (1 - part.B) * a
		if force or math.abs(v - part.L) > 1e-4 then
			part.L = v
			local inst: any = part.I
			inst[part.P] = v
		end
	end
end

local function restoreParts(parts: { any }?)
	if parts == nil then
		return
	end
	for _, part in parts do
		local inst: any = part.I
		if inst.Parent ~= nil then
			inst[part.P] = part.B
		end
		part.L = part.B
	end
end

-- a card clone's parts from the template's (the clone may have been made while a screen fade dimmed the template)
local function cloneParts(templateParts: { any }, template: Instance, clone: Instance): { any }
	local map: { [Instance]: Instance } = { [template] = clone }
	local a, b = template:GetDescendants(), clone:GetDescendants()
	for i, inst in a do
		local other = b[i]
		if other ~= nil and other.ClassName == inst.ClassName and other.Name == inst.Name then
			map[inst] = other
		end
	end
	local out = {}
	for _, part in templateParts do
		local inst = map[part.I]
		if inst ~= nil then
			table.insert(out, { I = inst, P = part.P, B = part.B, L = -1 })
		end
	end
	return out
end

local function within(inst: Instance, root: Instance?): boolean
	return root ~= nil and (inst == root or inst:IsDescendantOf(root))
end

------------------------------------------------------------------------------------------------
-- Plain stand-ins for the ink and the effects (used only while InventoryInk / InventoryFx are missing)
------------------------------------------------------------------------------------------------

local LocalInk = {}
LocalInk.__index = LocalInk
function LocalInk.new(): any
	return setmetatable({ t = 0, items = {} }, LocalInk)
end
function LocalInk.Press(self: any, button: GuiObject, color: Color3?, opts: any?)
	local splat = button:FindFirstChild("Splat")
	if splat == nil or not splat:IsA("ImageLabel") then
		return
	end
	local held = type(opts) == "table" and opts.Held == true
	local rec = self.items[splat] or { Base = splat.ImageTransparency, Color = splat.ImageColor3 }
	rec.At, rec.Held, rec.Dry = self.t, held, nil
	self.items[splat] = rec
	if color ~= nil then
		splat.ImageColor3 = color
	end
	splat.Visible = true
	splat.ImageTransparency = rec.Base
end
function LocalInk.Release(self: any, button: GuiObject, opts: any?)
	local splat = button:FindFirstChild("Splat")
	local rec = if splat ~= nil then self.items[splat] else nil
	if rec == nil then
		return
	end
	if type(opts) == "table" and opts.Now then
		self:_finish(splat, rec)
	else
		rec.Held, rec.Dry = false, self.t
	end
end
function LocalInk._finish(self: any, splat: any, rec: any)
	splat.Visible = false
	splat.ImageTransparency = rec.Base
	splat.ImageColor3 = rec.Color
	self.items[splat] = nil
end
function LocalInk.Stamp(self: any, splat: GuiObject, opts: any?)
	local delay = if type(opts) == "table" and type(opts.Delay) == "number" then opts.Delay else 0
	if delay <= 0 then
		splat.Visible = true
	else
		self.items[splat] = { Show = self.t + delay, Stamp = true }
	end
end
function LocalInk.Dry(self: any, splat: GuiObject, _opts: any?)
	if splat:IsA("ImageLabel") then
		self.items[splat] = { Base = splat.ImageTransparency, Color = splat.ImageColor3, Dry = self.t, Hide = true }
	end
end
function LocalInk.OpenFlash(_self: any) end
function LocalInk.Dot(_self: any) end
function LocalInk.Close(self: any)
	self:Clear()
end
function LocalInk.Clear(self: any)
	for splat, rec in self.items do
		if not rec.Stamp then
			self:_finish(splat, rec)
		end
	end
	table.clear(self.items)
end
function LocalInk.Step(self: any, dt: number)
	self.t += dt
	for splat, rec in self.items do
		if rec.Stamp then
			if self.t >= rec.Show then
				splat.Visible = true
				self.items[splat] = nil
			end
		elseif rec.Dry ~= nil then
			local u = (self.t - rec.Dry) / T.Press.Dry.Time
			if u >= 1 then
				if rec.Hide then
					splat.Visible = false
					splat.ImageTransparency = rec.Base
					self.items[splat] = nil
				else
					self:_finish(splat, rec)
				end
			else
				splat.ImageTransparency = 1 - (1 - rec.Base) * (1 - ease("Quad", "In", u))
			end
		elseif not rec.Held and self.t - rec.At >= T.Press.Hold then
			rec.Dry = self.t
		end
	end
end
function LocalInk.Count(self: any): number
	local n = 0
	for _ in self.items do
		n += 1
	end
	return n
end
function LocalInk.Destroy(self: any)
	self:Clear()
end

local LocalFx = {}
LocalFx.__index = LocalFx
function LocalFx.new(): any
	return setmetatable({ t = 0, counts = {}, spins = {}, gains = {} }, LocalFx)
end
function LocalFx.Roll(_self: any, holder: Instance, _from: string, to: string)
	local label = if holder:IsA("TextLabel") then holder else holder:FindFirstChild("Label")
	setText(label, to)
end
function LocalFx.CountUp(self: any, label: TextLabel, from: number, to: number, _opts: any?)
	self.counts[label] = { From = from, To = to, At = self.t }
end
function LocalFx.Gain(self: any, label: TextLabel, text: string)
	label.Text = text
	label.Visible = true
	self.gains[label] = self.t
end
function LocalFx.Deny(_self: any) end
function LocalFx.Soon(_self: any) end
function LocalFx.Bump(_self: any) end
function LocalFx.Spin(self: any, spinner: GuiObject, on: boolean)
	spinner.Visible = on
	local label = if spinner.Parent ~= nil then spinner.Parent:FindFirstChild("Label") else nil
	if label ~= nil and label:IsA("TextLabel") then
		label.Visible = not on
	end
	self.spins[spinner] = if on then true else nil
end
function LocalFx.Step(self: any, dt: number)
	self.t += dt
	for label, c in self.counts do
		local spec = T.Coins.CountUp
		local u = (self.t - c.At) / spec.Time
		local v = lerp(c.From, c.To, ease(spec.Style, spec.Dir, u))
		label.Text = commas(v)
		if u >= 1 then
			self.counts[label] = nil
		end
	end
	for spinner in self.spins do
		spinner.Rotation = (spinner.Rotation + T.OpenN.SpinRate * dt) % 360
	end
	for label, at in self.gains do
		if self.t - at >= T.Coins.Gain.Time then
			label.Visible = false
			self.gains[label] = nil
		end
	end
end
function LocalFx.Clear(self: any)
	for label, c in self.counts do
		label.Text = commas(c.To)
	end
	table.clear(self.counts)
	for spinner in self.spins do
		self:Spin(spinner, false)
	end
	for label in self.gains do
		label.Visible = false
	end
	table.clear(self.gains)
end
function LocalFx.Count(self: any): number
	local n = 0
	for _ in self.counts do
		n += 1
	end
	for _ in self.spins do
		n += 1
	end
	return n
end
function LocalFx.Destroy(self: any)
	self:Clear()
end

------------------------------------------------------------------------------------------------
-- Template refs (CONTRACT §3)
------------------------------------------------------------------------------------------------

local function currency(frame: Instance): any
	return {
		Frame = frame,
		Holder = find(frame, "Holder"),
		Icon = find(frame, "Icon"),
		Amount = need(frame, "Amount"),
		Plus = find(frame, "PlusBtn"),
		Gain = find(frame, "Gain"),
	}
end

function InventoryScreenFinal.refs(root: Instance): any
	local board = need(root, "Board")
	local P: any = {
		Root = root,
		Board = board,
		Background = find(root, "Background"),
		Templates = need(root, "Templates"),
	}
	P.CardTemplate = need(P.Templates, "Card")
	P.SplatsBehind = find(board, "SplatsBehind")
	P.Corners = {}
	for j, name in { "TopRight", "BottomRight", "BottomLeft" } do
		P.Corners[j] = find(P.SplatsBehind, name)
	end
	P.Grid = need(board, "Grid")
	P.Left = need(board, "Left")
	P.Back = need(P.Left, "BackBtn")
	P.Right = need(board, "Right")
	P.Coins = currency(need(P.Right, "Coins"))
	P.Gems = currency(need(P.Right, "Gems"))
	P.Popup = need(board, "Popup")
	P.PopPose = find(P.Popup, "Pose")
	P.Flash = find(P.Popup, "Flash")
	P.Box = need(P.Popup, "Box")
	P.BorderSplat = find(P.Popup, "BorderSplat")
	P.Close = need(P.Popup, "CloseBtn")
	P.Title = need(P.Popup, "Title")
	P.Art = need(P.Popup, "Art")
	P.Owned = need(P.Popup, "Owned")
	P.Desc = need(P.Popup, "Desc")
	P.List = need(P.Popup, "List")
	P.Rows = {}
	for j = 1, 5 do
		P.Rows[j] = need(P.List, "Row" .. j)
	end
	P.Contents = need(P.Popup, "ContentsBtn")
	P.Open = {}
	for j = 1, 3 do
		P.Open[j] = need(P.Popup, "Open" .. j)
	end
	P.Notice = find(P.Popup, "Notice")
	P.Empty = need(board, "Empty")
	P.Shop = find(P.Empty, "ShopBtn")
	P.FlyLayer = find(board, "FlyLayer")
	P.FocusRing = find(board, "FocusRing")
	return P
end

------------------------------------------------------------------------------------------------
-- Bind
------------------------------------------------------------------------------------------------

local Binder = {}
Binder.__index = Binder

local function poseOf(obj: Instance?): UIScale?
	local pose = if obj ~= nil then obj:FindFirstChild("Pose") else nil
	return if pose ~= nil and pose:IsA("UIScale") then pose else nil
end

-- the rest Position / Size of a template part (set again by every layout)
local function rest(self: any, obj: any): any
	local r = self._rest[obj]
	if r == nil then
		r = { P = obj.Position, S = obj.Size, R = obj.Rotation }
		self._rest[obj] = r
	end
	return r
end
local function rebase(self: any, obj: any)
	if obj ~= nil then
		self._rest[obj] = { P = obj.Position, S = obj.Size, R = obj.Rotation }
	end
end

-- the game's one device rule (Client.Controllers.InputController: GetDevice() "KeyboardMouse" | "Gamepad" | "Touch",
-- DeviceChanged; the 2026-11-03 phone flicker fix and its Studio switch DevHardware), required at bind, never at load
local function inputController(): any
	if not RunService:IsRunning() then
		return nil -- Edit (checks, specs, previews): no device to follow (SetDevice decides), and no controller tree to load
	end
	local module = Controllers:FindFirstChild("InputController")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, ctl = pcall(require, module)
	if ok and type(ctl) == "table" and type(ctl.GetDevice) == "function" then
		return ctl
	end
	return nil
end
local INPUT_OF = { KeyboardMouse = "Mouse", Gamepad = "Gamepad", Touch = "Touch" }

function InventoryScreenFinal.bind(gui: ScreenGui, actions: any): any
	local root = need(gui, "Final")
	local P = InventoryScreenFinal.refs(root)
	local self: any = setmetatable({}, Binder)
	self.Gui = gui
	self._root = root
	self._p = P
	self._actions = actions or {}
	self._k = { t = 0, live = {} }
	self._state = {}
	self._items = {}
	self._byId = {}
	self._cards = {} -- [id] = card record
	self._order = {} -- ids in slot order (cards leaving are already out of it)
	self._rest = {}
	self._own = {} -- [obj] = { Position, Size } this binder wrote last (see _placeOwn)
	self._after = {} -- { At, Fn } on the binder clock
	self._conns = {}
	self._destroyed = false
	self._entered = false
	self._everShown = false
	self._resetPending = false
	self._entrance = nil
	self._moment = "Rest"
	self._momentAt = 0
	self._busy = false
	self._sending = nil
	self._use = nil
	self._coinsShown = nil
	self._gemsShown = nil
	self._device = nil
	self._inputKind = "Mouse"
	self._needLayout = false
	self._fading = false
	self._closing = false
	self._scroll = Vector2.zero

	-- the other looks stay in the gui, hidden while this binder is bound
	self._oldLooks = {}
	for _, name in { "Screen", "Minimal" } do
		local look = gui:FindFirstChild(name)
		if look ~= nil and look:IsA("GuiObject") then
			self._oldLooks[look] = look.Visible
			look.Visible = false
		end
	end

	-- everything the binder may move, so Destroy can put the template back as it was
	self._snap = {}
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") and not d:IsDescendantOf(P.Templates) then
			self._snap[d] = { d.Position, d.Size, d.Rotation, d.Visible, d.ZIndex }
		end
	end
	self._snapText = {}
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") and not d:IsDescendantOf(P.Templates) then
			self._snapText[d] = d.Text
		end
	end
	local aspect = P.Board:FindFirstChildOfClass("UIAspectRatioConstraint")
	self._aspect = aspect
	self._aspectWas = if aspect ~= nil then aspect.AspectRatio else nil
	self._gridWas = { P.Grid.CanvasSize, P.Grid.ScrollingDirection, P.Grid.ScrollBarThickness, P.Grid.ScrollingEnabled }
	root.Visible = true

	-- the pop-up's insides in Box px: the Popup frame's size and the Box's top-left in it (from the PC template)
	local popScale = P.Popup.Size
	self._popPx = Vector2.new(popScale.X.Scale * 1920 + popScale.X.Offset, popScale.Y.Scale * 1080 + popScale.Y.Offset)
	local function inPop(obj: any): any
		local pw, ph = self._popPx.X, self._popPx.Y
		local cx = obj.Position.X.Scale * pw + obj.Position.X.Offset
		local cy = obj.Position.Y.Scale * ph + obj.Position.Y.Offset
		local w = obj.Size.X.Scale * pw + obj.Size.X.Offset
		local h = obj.Size.Y.Scale * ph + obj.Size.Y.Offset
		return bx(cx - w * obj.AnchorPoint.X, cy - h * obj.AnchorPoint.Y, w, h)
	end
	local boxIn = inPop(P.Box)
	-- the Box picture carries its shadow: its "Panel" attribute is the dark panel's rect inside it (the Box px origin)
	local panel = P.Box:GetAttribute("Panel")
	if typeof(panel) == "Rect" and panel.Width > 0 then
		self._boxK = panel.Width / BOX_W
		self._boxOff = Vector2.new(boxIn.X + panel.Min.X, boxIn.Y + panel.Min.Y)
		self._boxMeasured = bx(boxIn.X + panel.Min.X, boxIn.Y + panel.Min.Y, panel.Width, panel.Height)
	else
		self._boxK = if boxIn.W > 0 then boxIn.W / BOX_W else 1
		self._boxOff = Vector2.new(boxIn.X, boxIn.Y)
		self._boxMeasured = boxIn
	end

	self:_buildFaders()
	self:_buildRuntime()
	self:_buildHelpers()
	self:_wireAll()

	-- live signals: the viewport, the fade-out's end (Reset), the input kind
	table.insert(self._conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self._needLayout = true
	end))
	table.insert(self._conns, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not gui.Enabled and self._resetPending and not self._destroyed then
			self:_applyReset()
		end
	end))
	-- the input kind follows InputController (every other screen does; DevHardware = "Phone" emulates a phone in
	-- Studio), else the last input type
	self._inputCtl = inputController()
	local ctl = self._inputCtl
	if ctl ~= nil and type(ctl.DeviceChanged) == "table" and type(ctl.DeviceChanged.Connect) == "function" then
		table.insert(self._conns, ctl.DeviceChanged:Connect(function(device: string)
			self:_onGameDevice(device)
		end))
		self:_onGameDevice(self:_gameDevice())
	else
		table.insert(self._conns, UserInputService.LastInputTypeChanged:Connect(function(kind: Enum.UserInputType)
			self:_setInputKind(kind)
		end))
		self:_setInputKind(UserInputService:GetLastInputType())
	end

	self:_layout()
	self:SetState({})
	self:_popHideNow()
	self:_applyAll(true)
	return self
end

------------------------------------------------------------------------------------------------
-- Faders and runtime parts
------------------------------------------------------------------------------------------------

local function isSplat(inst: Instance): boolean
	return inst.Name == "Splat"
end

function Binder._buildFaders(self: any)
	local P = self._p
	-- card template: its parts by group (the Selected texture and the count are driven on their own)
	local card = P.CardTemplate
	local texture = card:FindFirstChild("Texture")
	local count = card:FindFirstChild("Count")
	local countLabel = if count ~= nil then count:FindFirstChild("Label") else nil
	local countSplat = if count ~= nil then count:FindFirstChild("Splat") else nil
	self._cardBody = capture(card, function(inst: Instance): boolean
		return inst == texture or inst == count
	end)
	self._cardLabel = if countLabel ~= nil then capture(countLabel) else {}
	self._cardSplat = if countSplat ~= nil then capture(countSplat) else {}

	-- the pop-up: Flash and every click Splat belong to the ink; the X's own splat is ours (pop-up alpha)
	local pop = P.Popup
	local own = { P.Title, P.Art, P.Owned, P.Desc, P.List, P.Contents, P.Notice, P.Flash }
	for j = 1, 3 do
		table.insert(own, P.Open[j])
	end
	self._popBody = capture(pop, function(inst: Instance): boolean
		for _, o in own do
			if o ~= nil and inst == o then
				return true
			end
		end
		return false
	end)
	self._popTitle = capture(P.Title)
	self._popArt = capture(P.Art)
	self._popOwnedParts = capture(P.Owned)
	self._popDesc = capture(P.Desc)
	self._popNotice = if P.Notice ~= nil then capture(P.Notice) else nil
	self._popRows = {}
	for j, row in P.Rows do
		self._popRows[j] = capture(row)
	end
	-- buttons: body (no Splat, Texture, Spinner, Label), the label alone (InventoryFx fades it while spinning)
	local function buttonParts(btn: Instance): (any, any)
		local label = btn:FindFirstChild("Label")
		local body = capture(btn, function(inst: Instance): boolean
			return isSplat(inst) or inst.Name == "Texture" or inst.Name == "Spinner" or inst == label
		end)
		return body, if label ~= nil then capture(label) else {}
	end
	self._btnParts = {}
	self._btnParts[P.Contents] = { buttonParts(P.Contents) }
	for j = 1, 3 do
		self._btnParts[P.Open[j]] = { buttonParts(P.Open[j]) }
	end
	-- the screen's own groups (M1 brings them in): BACK, the currency bars, the empty state
	self._backParts = capture(P.Back, isSplat)
	self._coinParts = capture(P.Coins.Frame, function(inst: Instance): boolean
		return isSplat(inst) or inst == P.Coins.Gain
	end)
	self._gemParts = capture(P.Gems.Frame, function(inst: Instance): boolean
		return isSplat(inst) or inst == P.Gems.Gain
	end)
	self._emptyParts = capture(P.Empty, isSplat)
end

function Binder._buildRuntime(self: any)
	local P = self._p
	local board = P.Board
	-- (the board's own motion scale, M10 0.985 -> 1, rides its Size with the console's 0.92: a second UIScale on a
	-- GuiObject is ignored by the engine, only the first child UIScale applies; probed 2026-11-04)
	-- a pop-up grow scale when the template has none
	if P.PopPose == nil then
		local pose = Instance.new("UIScale")
		pose.Name = "Pose"
		mark(pose)
		pose.Parent = P.Popup
		P.PopPose = pose
	end
	-- the tap-outside catcher (D32): under the pop-up, above everything else on the board, only while it is open
	local maxZ = 1
	for _, child in board:GetChildren() do
		if child:IsA("GuiObject") and child ~= P.Popup and child ~= P.FlyLayer and child ~= P.FocusRing then
			maxZ = math.max(maxZ, child.ZIndex)
		end
	end
	local catcher = Instance.new("TextButton")
	catcher.Name = "Catcher"
	catcher.Text = ""
	catcher.AutoButtonColor = false
	catcher.BackgroundTransparency = 1
	catcher.Selectable = false
	catcher.AnchorPoint = Vector2.new(0.5, 0.5)
	catcher.Position = UDim2.fromScale(0.5, 0.5)
	catcher.Size = UDim2.fromScale(4, 4)
	catcher.ZIndex = maxZ + 1
	catcher.Visible = false
	mark(catcher)
	catcher.Parent = board
	self._catcher = catcher
	self._zWas = {}
	local function above(obj: GuiObject?, z: number)
		if obj ~= nil and obj.ZIndex < z then
			self._zWas[obj] = obj.ZIndex
			obj.ZIndex = z
		end
	end
	above(P.Popup, maxZ + 2)
	above(P.FlyLayer, maxZ + 3)
	above(P.FocusRing, maxZ + 4)
	-- the phone strip's soft ends (E8): the background colour fading in at each end of the row
	self._soft = {}
	for j = 1, 2 do
		local edge = Instance.new("Frame")
		edge.Name = if j == 1 then "SoftStart" else "SoftEnd"
		edge.BackgroundColor3 = C.Background
		edge.BackgroundTransparency = 0
		edge.BorderSizePixel = 0
		edge.AnchorPoint = Vector2.new(0.5, 0.5)
		edge.Visible = false
		edge.ZIndex = P.Grid.ZIndex + 1
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = if j == 1 then 0 else 180
		gradient.Transparency = NumberSequence.new(0, 1)
		gradient.Parent = edge
		mark(edge)
		edge.Parent = board
		self._soft[j] = edge
	end
	-- the FlyLayer tells the ink its canvas height (InventoryInk: Pixel = height / DesignHeight)
	if P.FlyLayer ~= nil then
		self._flyHeightWas = P.FlyLayer:GetAttribute("DesignHeight")
	end
end

function Binder._buildHelpers(self: any)
	local P = self._p
	local layer = P.FlyLayer or P.Board
	self._inkReal = false
	if InkModule ~= nil and type(InkModule.new) == "function" then
		local ok, ink = pcall(InkModule.new, layer, {})
		if ok and ink ~= nil then
			self._ink = ink
			self._inkReal = true
		else
			warnOnce("ink", "InventoryInk.new failed: " .. tostring(ink))
		end
	end
	if self._ink == nil then
		self._ink = LocalInk.new()
	end
	if FxModule ~= nil and type(FxModule.new) == "function" then
		local ok, fx = pcall(FxModule.new, { Layer = layer })
		if ok and fx ~= nil then
			self._fx = fx
		else
			warnOnce("fx", "InventoryFx.new failed: " .. tostring(fx))
		end
	end
	if self._fx == nil then
		self._fx = LocalFx.new()
	end
	if PadModule ~= nil and type(PadModule.new) == "function" then
		local ok, pad = pcall(PadModule.new, {
			Ring = P.FocusRing,
			Layer = P.Board,
			Back = P.Back,
			GemPlus = P.Gems.Plus,
			CoinPlus = P.Coins.Plus,
			Shop = P.Shop,
			Pixel = function(): number
				return self:_px()
			end,
			OnFocus = function(obj: any, kind: string, index: number?)
				self:_padFocus(obj, kind, index)
			end,
			OnContents = function()
				self:_contents()
			end,
			Enabled = false,
		})
		if ok and pad ~= nil then
			self._pad = pad
		else
			warnOnce("pad", "InventoryPad.new failed: " .. tostring(pad))
		end
	end
end

function Binder._call(self: any, target: any, method: string, ...: any): any
	if target == nil then
		return nil
	end
	local fn = target[method]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, result = pcall(fn, target, ...)
	if not ok then
		warnOnce("call:" .. method, method .. " failed: " .. tostring(result))
		return nil
	end
	return result
end
-- (InventoryInk handles InventoryMotion.InkFx = false itself: no ink, Stamp only shows the splat at rest)
function Binder._inkDo(self: any, method: string, ...: any): any
	return self:_call(self._ink, method, ...)
end
function Binder._fxDo(self: any, method: string, ...: any): any
	return self:_call(self._fx, method, ...)
end

------------------------------------------------------------------------------------------------
-- Buttons
------------------------------------------------------------------------------------------------

-- wires a GuiButton: activation through UiFx when it is there (taps on its touch hit area count too), hover from the
-- mouse only (M4: no hover on touch), the press starting on touch-down (M4)
function Binder._wire(self: any, obj: GuiButton?, onClick: () -> (), opts: any?)
	if obj == nil then
		return
	end
	local o = opts or {}
	local handle: any = nil
	if UiFxModule ~= nil and type(UiFxModule.Button) == "function" then
		local fxOpts: any = { HoverScale = 1, PressScale = 1, SelectionRing = false }
		if o.Silent then
			fxOpts.Sound = false
			fxOpts.HoverSound = false
			fxOpts.MinTouchSize = 0
		end
		local ok, h = pcall(UiFxModule.Button, obj, fxOpts)
		if ok then
			handle = h
		end
	end
	local fire = function()
		if not self._destroyed then
			onClick()
		end
	end
	if handle ~= nil and handle.Activated ~= nil and type(handle.Activated.Connect) == "function" then
		table.insert(self._conns, handle.Activated:Connect(fire))
	else
		table.insert(self._conns, obj.Activated:Connect(fire))
	end
	if o.OnHover ~= nil then
		table.insert(self._conns, obj.MouseEnter:Connect(function()
			if self._inputKind ~= "Touch" and not self._destroyed then
				o.OnHover(true)
			end
		end))
		table.insert(self._conns, obj.MouseLeave:Connect(function()
			if not self._destroyed then
				o.OnHover(false)
			end
		end))
	end
	if o.OnTouchDown ~= nil then
		table.insert(self._conns, obj.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch and not self._destroyed then
				o.OnTouchDown()
			end
		end))
	end
end

function Binder._wireAll(self: any)
	local P = self._p
	self._btn = {}
	local function btn(obj: any, color: Color3, kind: string): any
		local rec = {
			Obj = obj,
			Pose = poseOf(obj),
			Art = obj:FindFirstChild("Art"),
			Texture = obj:FindFirstChild("Texture"),
			Splat = obj:FindFirstChild("Splat"),
			Label = obj:FindFirstChild("Label"),
			Spinner = obj:FindFirstChild("Spinner"),
			Color = color,
			Kind = kind,
			A = newVal(self._k, 1),
			S = newVal(self._k, 1),
			X = newVal(self._k, 0),
			Sel = newVal(self._k, 0),
			Hov = newVal(self._k, 0),
			PressAt = -1e9,
			TouchAt = -1e9,
			Shown = true,
			Wait = false,
			Amount = nil,
			Dark = false,
			Hover = false,
			Focus = false,
		}
		local parts = self._btnParts[obj]
		if parts ~= nil then
			rec.Body, rec.LabelParts = parts[1], parts[2]
		end
		self._btn[obj] = rec
		return rec
	end
	-- the pop-up's row
	local contents = btn(P.Contents, C.Contents, "Contents")
	self._wire(self, P.Contents, function()
		self:_contents()
	end, {
		OnHover = function(on: boolean)
			contents.Hover = on
			self:_btnLook(contents)
		end,
		OnTouchDown = function()
			self:_touchPress(contents)
		end,
	})
	self._openBtns = {}
	for j = 1, 3 do
		local b = btn(P.Open[j], C.Buy, "Open")
		b.Index = j
		self._openBtns[j] = b
		self._wire(self, P.Open[j], function()
			self:_amount(j)
		end, {
			OnHover = function(on: boolean)
				b.Hover = on
				self:_btnLook(b)
			end,
			OnTouchDown = function()
				self:_touchPress(b)
			end,
		})
	end
	-- the X, BACK, the "+" squares, SHOP: grow on hover (5 %), squash on press
	local close = btn(P.Close, C.X, "Close")
	self._wire(self, P.Close, function()
		self:_closePop("X")
	end, {
		OnHover = function(on: boolean)
			close.Hover = on
			self:_btnLook(close)
		end,
		OnTouchDown = function()
			self:_touchPress(close)
		end,
	})
	local back = btn(P.Back, C.Back, "Back")
	back.A:set(1)
	back.DX = newVal(self._k, 0)
	self._wire(self, P.Back, function()
		self:_back()
	end, {
		OnHover = function(on: boolean)
			back.Hover = on
			self:_btnLook(back)
		end,
		OnTouchDown = function()
			self:_touchPress(back)
		end,
	})
	for _, cur in { P.Coins, P.Gems } do
		if cur.Plus ~= nil then
			local plus = btn(cur.Plus, if cur == P.Coins then C.Gold else C.Blue, "Plus")
			self._wire(self, cur.Plus, function()
				self:_soon(plus)
			end, {
				OnHover = function(on: boolean)
					plus.Hover = on
					self:_btnLook(plus)
				end,
				OnTouchDown = function()
					self:_touchPress(plus)
				end,
			})
		end
	end
	if P.Shop ~= nil then
		local shop = btn(P.Shop, C.Buy, "Shop")
		self._wire(self, P.Shop, function()
			self:_soon(shop)
		end, {
			OnHover = function(on: boolean)
				shop.Hover = on
				self:_btnLook(shop)
			end,
			OnTouchDown = function()
				self:_touchPress(shop)
			end,
		})
	end
	self._wire(self, self._catcher, function()
		self:_closePop("Outside")
	end, { Silent = true })

	-- the pop-up's own values
	local pop: any = {
		Open = false,
		Item = nil,
		Kind = nil,
		Closing = false,
		ListOn = false,
		A = newVal(self._k, 0),
		S = newVal(self._k, 1),
		DX = newVal(self._k, 0),
		DY = newVal(self._k, 0),
		TitleA = newVal(self._k, 1),
		TitleDY = newVal(self._k, 0),
		OwnedA = newVal(self._k, 1),
		OwnedDY = newVal(self._k, 0),
		OwnedPopAt = -1e9,
		ArtA = newVal(self._k, 1),
		ArtS = newVal(self._k, 1),
		ArtFit = 1, -- the picture's size so it ends above the count (artFit)
		Show = newVal(self._k, 1),
		DescA = newVal(self._k, 0),
		DescS = newVal(self._k, 1),
		NoticeA = newVal(self._k, 0),
		NoticeUntil = -1e9,
		Rows = {},
		Amounts = {},
		Shown = 0,
		HidesAt = nil,
	}
	for j = 1, 5 do
		pop.Rows[j] = { A = newVal(self._k, 0), DY = newVal(self._k, 0), Fill = newVal(self._k, 0), Share = 0, Used = false }
	end
	self._pop = pop
	-- the screen's groups (M1)
	self._g = {
		Back = back,
		Coins = { A = newVal(self._k, 1), DY = newVal(self._k, 0), Parts = self._coinParts, Frame = P.Coins.Frame },
		Gems = { A = newVal(self._k, 1), DY = newVal(self._k, 0), Parts = self._gemParts, Frame = P.Gems.Frame },
		Empty = { A = newVal(self._k, 1), DY = newVal(self._k, 0), Parts = self._emptyParts, Frame = P.Empty },
	}
	-- the corner splats (D31): their centres follow the grid's corner cards
	self._corners = {}
	for j = 1, 3 do
		local obj = P.Corners[j]
		if obj ~= nil then
			self._corners[j] = { Obj = obj, X = newVal(self._k, 0), Y = newVal(self._k, 0), W = 0, H = 0, Shown = false }
		end
	end
	self._boardS = newVal(self._k, 1)
	self._scrollV = nil
end

------------------------------------------------------------------------------------------------
-- Clock, device, layout
------------------------------------------------------------------------------------------------

function Binder._now(self: any): number
	return self._k.t
end
function Binder._at(self: any, delay: number, fn: () -> ())
	table.insert(self._after, { At = self._k.t + delay, Fn = fn })
end
function Binder._shown(self: any): boolean
	return self.Gui.Enabled and self.Gui.Parent ~= nil
end
function Binder._fadeRunning(self: any): boolean
	if Transitions == nil or type(Transitions.IsRunning) ~= "function" then
		return false
	end
	local ok, running = pcall(Transitions.IsRunning, self.Gui)
	return ok and running == true
end
-- (no InputController) the last input type decides the input kind
function Binder._setInputKind(self: any, kind: Enum.UserInputType)
	local name = if kind == Enum.UserInputType.Touch
		then "Touch"
		elseif string.sub(kind.Name, 1, 7) == "Gamepad" then "Gamepad"
		elseif kind == Enum.UserInputType.Keyboard or string.sub(kind.Name, 1, 5) == "Mouse" then "Mouse"
		else self._inputKind
	self:_setInput(name)
end
-- InputController's device ("KeyboardMouse" | "Gamepad" | "Touch") or nil
function Binder._gameDevice(self: any): string?
	local ctl = self._inputCtl
	if ctl == nil then
		return nil
	end
	local ok, device = pcall(ctl.GetDevice, ctl)
	return if ok and INPUT_OF[device] ~= nil then device else nil
end
function Binder._onGameDevice(self: any, device: string?)
	if device == nil or INPUT_OF[device] == nil or self._device ~= nil then
		return
	end
	local wasTouch = self._inputKind == "Touch"
	self:_setInput(INPUT_OF[device])
	if (device == "Touch") ~= wasTouch then
		self._needLayout = true -- touch <-> board layouts
	end
end
-- "Mouse" | "Gamepad" | "Touch": hover on / off, the pad ring on gamepad
function Binder._setInput(self: any, name: string)
	if name == self._inputKind then
		return
	end
	self._inputKind = name
	if self._pad ~= nil then
		self:_call(self._pad, "SetEnabled", name == "Gamepad")
	end
	-- the looks follow the input (M2, M6): pad focus counts only on a gamepad (InventoryPad keeps tracking it while
	-- disabled), so a pad shows the ring's item at once and a mouse / touch clears it; no hover on touch
	for _, rec in self._cards do
		if name == "Touch" then
			rec.Hover = false
		end
		self:_cardLook(rec)
	end
	for _, b in self._btn do
		if name == "Touch" then
			b.Hover = false
		end
		self:_btnLook(b)
	end
end
-- the layout's device: SetDevice's override, else InputController's (touch = the touch layouts), else the old rule;
-- the console layout (board x0.92, title-safe) only on a ten-foot screen: a PC gamepad keeps the PC layout and gets
-- the pad ring / graph
function Binder._deviceNow(self: any): string
	if self._device ~= nil then
		return self._device
	end
	local game_ = self:_gameDevice()
	if game_ == "Touch" then
		return "Touch"
	elseif game_ == nil and UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		return "Touch"
	end
	local ok, tenFoot = pcall(function(): boolean
		return GuiService:IsTenFootInterface()
	end)
	if ok and tenFoot then
		return "Gamepad"
	end
	return "Mouse"
end
function Binder._viewport(self: any): Vector2
	if self._viewportOverride ~= nil then
		return self._viewportOverride
	end
	local size = self.Gui.AbsoluteSize
	if size.X > 1 and size.Y > 1 then
		return size
	end
	return Vector2.zero
end
-- screen px per canvas px (0 while nothing is laid out: Edit / ServerStorage)
function Binder._px(self: any): number
	local h = self._p.Board.AbsoluteSize.Y
	local geo = self._geo
	if h <= 0 or geo == nil then
		return 0
	end
	return h / geo.Canvas.H
end

function Binder._geoFor(self: any, n: number): any
	return layoutCall("geometry", self._mode, n, self._vpUsed)
end

-- a new geometry for another card count: the grid's box / content follow when they change
function Binder._setGeo(self: any, geo: any)
	local old = self._geo
	self._geo = geo
	if old == nil or geo.Grid.ContentW ~= old.Grid.ContentW or geo.Grid.ContentH ~= old.Grid.ContentH
		or geo.Grid.Axis ~= old.Grid.Axis or geo.Grid.W ~= old.Grid.W or geo.Grid.H ~= old.Grid.H then
		self:_layoutStatic(geo)
	end
end

-- the whole layout for the current viewport, device and card count (instant)
function Binder._layout(self: any)
	local vp = self:_viewport()
	self._vpUsed = if vp.X > 1 then vp else nil
	self._mode = layoutCall("mode", self._vpUsed, self:_deviceNow())
	local geo = self:_geoFor(#self._order)
	self._geo = geo
	self:_layoutStatic(geo)
	self:_placeCards(false)
	self:_placeCorners(geo, false)
	self:_fitLabels()
	self._needLayout = false
end

-- a part's template box (the bind-time snapshot) in its parent's design px
function Binder._tbox(self: any, obj: any, pw: number, ph: number): any
	local s = self._snap[obj]
	local pos: UDim2 = if s ~= nil then s[1] else obj.Position
	local size: UDim2 = if s ~= nil then s[2] else obj.Size
	local w = size.X.Scale * pw + size.X.Offset
	local h = size.Y.Scale * ph + size.Y.Offset
	local cx = pos.X.Scale * pw + pos.X.Offset
	local cy = pos.Y.Scale * ph + pos.Y.Offset
	return bx(cx - w * obj.AnchorPoint.X, cy - h * obj.AnchorPoint.Y, w, h)
end

-- `tb` scaled uniformly to fit `gb` (centred, or against its left / right side)
local function fitBox(tb: any, gb: any, align: string?): any
	local s = math.min(gb.W / math.max(tb.W, 1e-3), gb.H / math.max(tb.H, 1e-3))
	local w, h = tb.W * s, tb.H * s
	local x = if align == "Right" then gb.X + gb.W - w elseif align == "Left" then gb.X else gb.X + (gb.W - w) / 2
	return bx(x, gb.Y + (gb.H - h) / 2, w, h)
end

function Binder._layoutStatic(self: any, geo: any)
	local P = self._p
	local W, H = geo.Canvas.W, geo.Canvas.H
	-- the board: the canvas's aspect, x0.92 on a TV (centred)
	if self._aspect ~= nil then
		setProp(self._aspect, "AspectRatio", geo.Aspect or W / H)
	end
	local bs = (geo.BoardScale or 1) * self._boardS.V
	setProp(P.Board, "Size", UDim2.fromScale(bs, bs))
	-- the corner splats' layer covers the canvas
	if P.SplatsBehind ~= nil then
		place(P.SplatsBehind, bx(0, 0, W, H), W, H)
	end
	-- BACK, the coin / gem bars and the empty state keep the template's own layout (the Figma frame): on a wide screen
	-- Left / Right slide to the screen's edges (D16), on touch each group is fitted (uniformly) into its touch box
	local pins = geo.Pins or { Left = 0, Right = 0 }
	local leftT = self:_tbox(P.Left, 1920, 1080)
	local rightT = self:_tbox(P.Right, 1920, 1080)
	local emptyT = self:_tbox(P.Empty, 1920, 1080)
	local leftB, rightB, emptyB = leftT, rightT, emptyT
	if geo.Touch then
		if geo.Back ~= nil then
			leftB = fitBox(leftT, geo.Back, "Left")
		end
		local bars = if geo.Coins ~= nil and geo.Gems ~= nil
			then union({ geo.Coins.Hold, geo.Coins.Plus, geo.Coins.Amount, geo.Coins.Icon, geo.Gems.Hold, geo.Gems.Plus, geo.Gems.Amount, geo.Gems.Icon })
			else nil
		if bars ~= nil then
			rightB = fitBox(rightT, bars, "Right")
		end
		if geo.Empty ~= nil then
			emptyB = fitBox(emptyT, geo.Empty)
		end
	else
		leftB = bx(leftT.X + (pins.Left or 0), leftT.Y, leftT.W, leftT.H)
		rightB = bx(rightT.X + (pins.Right or 0), rightT.Y, rightT.W, rightT.H)
	end
	place(P.Left, leftB, W, H)
	place(P.Right, rightB, W, H)
	place(P.Empty, emptyB, W, H)
	for _, obj in { P.Back, P.Coins.Frame, P.Gems.Frame } do
		local s = self._snap[obj]
		if s ~= nil then
			setProp(obj, "Position", s[1])
			setProp(obj, "Size", s[2])
		end
		rebase(self, obj)
	end
	rebase(self, P.Empty)
	self._leftBox, self._rightBox, self._emptyBox = leftB, rightB, emptyB
	-- the grid: its box, the content (one row that scrolls on a phone, rows past 10 cards), its bar
	local G = geo.Grid
	place(P.Grid, G, W, H)
	local grid: ScrollingFrame = P.Grid
	setProp(grid, "CanvasSize", UDim2.fromScale(G.ContentW / W, G.ContentH / H)) -- relative to the grid's parent
	local axis = G.Axis or "None"
	setProp(grid, "ScrollingEnabled", axis ~= "None")
	setProp(grid, "ScrollingDirection", if axis == "X" then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y)
	setProp(grid, "ScrollBarThickness", if axis == "None" then 0 else 6)
	setProp(grid, "ScrollBarImageColor3", Color3.new(1, 1, 1))
	setProp(grid, "ScrollBarImageTransparency", 1 - (T.Scroll.BarAlpha or 0.8))
	if axis == "None" then
		setProp(grid, "CanvasPosition", Vector2.zero)
	end
	-- the soft ends (E8) on the phone strip
	for j, edge in self._soft do
		local w = InventoryScreenFinal.SoftEnd[j]
		local soft = if j == 1 then G.SoftStart else G.SoftEnd
		w = if type(soft) == "number" then soft else w
		if axis == "X" then
			place(edge, bx(if j == 1 then G.X else G.X + G.W - w, G.Y, w, G.H), W, H)
		end
		edge.Visible = axis == "X"
	end
	-- the corner splats: in the scrolling strip on a phone (they scroll and clip with the cards), else behind it
	self:_cornerHome(axis == "X")
	-- the pop-up: its Box at geo.Popup, the whole group x K
	local pk = geo.Popup.K or 1
	local popBox = bx(
		geo.Popup.X - self._boxOff.X * pk / self._boxK,
		geo.Popup.Y - self._boxOff.Y * pk / self._boxK,
		self._popPx.X * pk / self._boxK,
		self._popPx.Y * pk / self._boxK
	)
	place(P.Popup, popBox, W, H)
	rebase(self, P.Popup)
	self._popCentre = Vector2.new(popBox.X + popBox.W / 2, popBox.Y + popBox.H / 2)
	-- the fly layer and the ring cover the canvas
	if P.FlyLayer ~= nil then
		place(P.FlyLayer, bx(0, 0, W, H), W, H)
		P.FlyLayer:SetAttribute("DesignHeight", H)
	end
	if self._catcher ~= nil then
		self._catcher.Size = UDim2.fromScale(4, 4)
	end
	-- rest positions of what the motion moves
	for _, obj in { P.Title, P.Art, P.Owned, P.Desc, P.Notice } do
		if obj ~= nil and self._rest[obj] == nil then
			rebase(self, obj)
		end
	end
	for _, row in P.Rows do
		if self._rest[row] == nil then
			rebase(self, row)
		end
	end
end

-- FitLine labels whose parent changed size keep their text height (Edit previews; live, UiScale.Attach does it)
function Binder._fitLabels(self: any)
	if UiScaleModule == nil or type(UiScaleModule.FitLine) ~= "function" or self:_px() <= 0 then
		return
	end
	for _, d in self._root:GetDescendants() do
		if d:IsA("TextLabel") and d:GetAttribute("FitLine") == true and not d:IsDescendantOf(self._p.Templates) then
			pcall(UiScaleModule.FitLine, d)
		end
	end
end

function Binder._cornerHome(self: any, strip: boolean)
	local P = self._p
	for j, corner in self._corners do
		local original = P.Corners[j]
		if strip then
			if corner.Strip == nil then
				local copy = original:Clone()
				copy.Name = "Corner" .. j
				mark(copy)
				copy.ZIndex = math.max(1, P.Grid.ZIndex)
				copy.Parent = P.Grid
				corner.Strip = copy
			end
			corner.Obj = corner.Strip
			original.Visible = false
		else
			if corner.Strip ~= nil then
				corner.Strip:Destroy()
				corner.Strip = nil
			end
			corner.Obj = original
		end
	end
	self._cornersInStrip = strip
end

-- the corner splats on THIS geometry's corner cards (D31); `animate` = M11's follow
function Binder._placeCorners(self: any, geo: any, animate: boolean, delay: number?)
	local splats = geo.Splats or {}
	local on = Motion.CornerSplats ~= false and #splats > 0
	for j, corner in self._corners do
		local s = splats[j]
		corner.Shown = on and s ~= nil
		if s ~= nil then
			corner.W, corner.H = s.W, s.H
			if type(s.Rotation) == "number" then
				setProp(corner.Obj, "Rotation", s.Rotation)
			end
			-- grid-content centres (they ride the scroll), canvas centres otherwise
			local x = s.GX or (s.CX - geo.Grid.X)
			local y = s.GY or (s.CY - geo.Grid.Y)
			if animate then
				corner.X:to(x, T.Leave.Corners, delay)
				corner.Y:to(y, T.Leave.Corners, delay)
			else
				corner.X:set(x)
				corner.Y:set(y)
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- State
------------------------------------------------------------------------------------------------

function Binder.SetState(self: any, state: any)
	if self._destroyed then
		return
	end
	local s = if type(state) == "table" then state else {}
	self._state = s
	self._busy = s.Busy == true
	local items = InventoryModel.items(s)
	local byId = {}
	for _, item in items do
		byId[item.Id] = item
	end
	self._items = items
	self._byId = byId
	-- data now; what the screen shows changes only on screen (M12), at the next entrance (M1 / M10) otherwise (on
	-- screen = between PlayEntrance and Reset: the controller only calls those while the screen shows)
	local live = self._entered and self._entrance == nil and not self._holdCounts
	self:_sync(if live then "Live" elseif self._everShown then "Hidden" else "Rest")
	if self._pop.Open then
		self:_popData(false)
	end
end

-- reconciles the cards with the items. kind:
--   "Rest"   never shown yet: everything at its value at once
--   "Hidden" off screen: new cards wait at rest, cards that ran out stay (the return rolls them to x0 and lets
--            them leave), the shown counts / coins stay
--   "Open"   M1: what ran out goes at once, every count / coin shows its value
--   "Live" / "Return"   on screen (M12): counts roll, new cards pop in, cards that ran out leave (M11)
function Binder._sync(self: any, kind: string)
	local items = self._items
	local byId = self._byId
	local animate = kind == "Live" or kind == "Return"
	local structural = false
	-- new cards
	for _, item in items do
		local rec = self._cards[item.Id]
		if rec == nil then
			rec = self:_makeCard(item)
			self._cards[item.Id] = rec
			structural = true
			if animate then
				rec.A:set(0)
				rec.S:set(T.Arrive.Pop.From or 0)
				rec.S:to(1, T.Arrive.Pop, T.Arrive.PopDelay)
				rec.A:to(1, T.Arrive.PopFade, T.Arrive.PopDelay)
			end
		elseif rec.Leaving then
			-- it came back while leaving: keep it
			rec.Leaving = false
			rec.A:to(1, T.Arrive.PopFade)
			rec.S:to(1, T.Arrive.Pop)
			structural = true
		end
		rec.Item = item
		rec.Gone = false
	end
	-- cards whose item ran out (now, or while the screen was away: the return rolls them to x0 and lets them leave)
	for id, rec in self._cards do
		if byId[id] == nil and not rec.Leaving then
			if not rec.Gone then
				rec.Gone = true
				if rec.Item ~= nil then
					rec.Item = table.clone(rec.Item)
					rec.Item.Count = 0
				end
			end
			if kind == "Rest" or kind == "Open" then
				self:_dropCard(rec)
				structural = true
			elseif animate then
				self:_runOut(rec)
			end
		end
	end
	-- the slot order: items order, cards still waiting to roll out keep their place
	if structural then
		self:_reorder(animate)
	end
	-- counts and coins
	local s = self._state
	local coins = if type(s.Coins) == "number" then s.Coins else 0
	local gems = if type(s.Gems) == "number" then s.Gems else 0
	if kind == "Rest" or kind == "Open" or self._coinsShown == nil then
		for _, rec in self._cards do
			self:_showCount(rec, rec.Item.Count, false)
		end
		self:_showCoins(coins, gems, false)
	elseif animate then
		for _, rec in self._cards do
			if not rec.Leaving and rec.Shown ~= rec.Item.Count then
				self:_showCount(rec, rec.Item.Count, true)
			end
		end
		if kind == "Return" then
			-- M10: a refund counts up 0.10 s after the counts roll (whatever the latest state says then)
			self:_at(T.Return.CoinsAfter or 0.10, function()
				local now = self._state
				self:_showCoins(if type(now.Coins) == "number" then now.Coins else 0, if type(now.Gems) == "number" then now.Gems else 0, true)
			end)
		else
			self:_showCoins(coins, gems, true)
		end
	end
	self:_emptyLook(animate)
end

function Binder._reorder(self: any, animate: boolean)
	local order = {}
	local placed: { [string]: boolean } = {}
	for _, item in self._items do
		local rec = self._cards[item.Id]
		if rec ~= nil and not rec.Leaving then
			table.insert(order, item.Id)
			placed[item.Id] = true
		end
	end
	-- cards that ran out while hidden keep their slot until the return rolls them out
	for _, id in self._order do
		local rec = self._cards[id]
		if rec ~= nil and rec.Gone and not rec.Leaving and not placed[id] then
			local at = math.min(#order + 1, table.find(self._order, id) or (#order + 1))
			table.insert(order, at, id)
			placed[id] = true
		end
	end
	local changed = #order ~= #self._order
	if not changed then
		for i, id in order do
			if self._order[i] ~= id then
				changed = true
				break
			end
		end
	end
	self._order = order
	if changed then
		self:_setGeo(self:_geoFor(#order))
		local geo = self._geo
		self:_placeCards(animate)
		self:_placeCorners(geo, animate, if animate then 0 else nil)
		self:_padGrid()
	end
end

------------------------------------------------------------------------------------------------
-- Cards
------------------------------------------------------------------------------------------------

function Binder._makeCard(self: any, item: any): any
	local P = self._p
	local template = P.CardTemplate
	local card = template:Clone()
	card.Name = "Card_" .. item.Id
	mark(card)
	-- UiFx's hit area and selection image came with the template's copy: UiFx adopts the clone itself
	for _, d in card:GetDescendants() do
		if d.Name == "UiFxHitArea" then
			d:Destroy()
		end
	end
	card.Visible = true
	card.AutoButtonColor = false
	card.Selectable = true
	local rec: any = {
		Id = item.Id,
		Item = item,
		Card = card,
		Pose = poseOf(card),
		Shadow = card:FindFirstChild("Lift"), -- M2: the deeper hover shadow (0, 8, r 12), 50 % at full hover
		Plate = card:FindFirstChild("Plate"),
		Face = card:FindFirstChild("Face"),
		Texture = card:FindFirstChild("Texture"),
		Art = card:FindFirstChild("Art"),
		Name = card:FindFirstChild("ItemName"),
		Sub = card:FindFirstChild("Subtitle"),
		Count = card:FindFirstChild("Count"),
		A = newVal(self._k, 1),
		DY = newVal(self._k, 0),
		S = newVal(self._k, 1),
		X = newVal(self._k, 0),
		Y = newVal(self._k, 0),
		Hov = newVal(self._k, 0),
		Lift = newVal(self._k, 0),
		Sel = newVal(self._k, 0),
		CntA = newVal(self._k, 1),
		CntS = newVal(self._k, 1),
		PressAt = -1e9,
		TouchAt = -1e9,
		BumpAt = -1e9,
		Shown = item.Count,
		Hover = false,
		Focus = false,
		Gone = false,
		Leaving = false,
		Dried = false,
		Placed = false,
	}
	rec.CountLabel = if rec.Count ~= nil then rec.Count:FindFirstChild("Label") else nil
	rec.CountSplat = if rec.Count ~= nil then rec.Count:FindFirstChild("Splat") else nil
	rec.Body = cloneParts(self._cardBody, template, card)
	rec.LabelParts = cloneParts(self._cardLabel, template, card)
	rec.SplatParts = cloneParts(self._cardSplat, template, card)
	-- authored transparencies, whatever a screen fade left on the template
	for _, list in { rec.Body, rec.LabelParts, rec.SplatParts } do
		for _, part in list do
			local inst: any = part.I
			inst[part.P] = part.B
			part.L = part.B
		end
	end
	if rec.Texture ~= nil then
		rec.Texture.ImageTransparency = 1
	end
	if rec.Shadow ~= nil and rec.Shadow:IsA("ImageLabel") then
		rec.Shadow.ImageTransparency = 1
	end
	rec.ArtRest = if rec.Art ~= nil then rec.Art.Position else nil
	rec.LabelRest = if rec.CountLabel ~= nil then rec.CountLabel.Size else nil
	rec.SplatRest = if rec.CountSplat ~= nil then rec.CountSplat.Size else nil
	-- colours, picture, words (D2-D5)
	local color = colorOf(item)
	rec.Color = color
	-- (2026-11-08) the Legendary colour: the lobby PLAY button's band flowing through the card (the template's LegendaryShine)
	rec.Shine = if color.Name == TIER_COLOR.Legendary then card:FindFirstChild("LegendaryShine") else nil
	if rec.Plate ~= nil then
		rec.Plate.ImageColor3 = color.Plate
	end
	if rec.Face ~= nil then
		rec.Face.ImageColor3 = color.Face
	end
	if rec.Art ~= nil then
		rec.Art.Image = iconOf(item)
	end
	setText(rec.Name, item.Name)
	setText(rec.Sub, subtitleOf(item))
	setText(rec.CountLabel, countText(item.Count))
	if rec.CountSplat ~= nil and Motion.CornerSplats == false then
		rec.CountSplat.Visible = true
	end
	card.Parent = P.Grid
	-- input: a click / tap opens its pop-up (M5); hover / pad focus = M2
	self:_wire(card, function()
		self:_cardClick(rec)
	end, {
		OnHover = function(on: boolean)
			rec.Hover = on
			self:_cardLook(rec)
		end,
		OnTouchDown = function()
			rec.TouchAt = self._k.t
			rec.PressAt = self._k.t
		end,
	})
	return rec
end

function Binder._dropCard(self: any, rec: any)
	if self._cards[rec.Id] == rec then
		self._cards[rec.Id] = nil
	end
	local idx = table.find(self._order, rec.Id)
	if idx ~= nil then
		table.remove(self._order, idx)
	end
	if self._pop.Item == rec.Id and not self._pop.Open then
		self._pop.Item = nil
	end
	if rec.Card.Parent ~= nil then
		rec.Card:Destroy()
	end
end

-- every card at its slot of the current geometry (animate: M11 / M12 slides, 30 ms apart)
function Binder._placeCards(self: any, animate: boolean)
	local geo = self._geo
	if geo == nil then
		return
	end
	local order = 0
	for i, id in self._order do
		local rec = self._cards[id]
		local slot = geo.Cards[i]
		if rec ~= nil and slot ~= nil then
			rec.K = slot.K or geo.CardK or 1
			local gx = slot.GX or (slot.X - geo.Grid.X)
			local gy = slot.GY or (slot.Y - geo.Grid.Y)
			if animate and rec.Placed and (math.abs(rec.X.B - gx) > 0.5 or math.abs(rec.Y.B - gy) > 0.5) then
				order += 1
				local delay = (T.Leave.Slide.Stagger or 0.03) * (order - 1)
				rec.X:to(gx, T.Leave.Slide, delay)
				rec.Y:to(gy, T.Leave.Slide, delay)
			elseif not animate or not rec.Placed then
				rec.X:set(gx)
				rec.Y:set(gy)
			end
			rec.Placed = true
			rec.Slot = i
		end
	end
	self._slid = order
end

function Binder._showCount(self: any, rec: any, n: number, animate: boolean)
	local old = rec.Shown
	rec.Shown = n
	if rec.CountLabel == nil then
		return
	end
	if animate and old ~= nil and old ~= n then
		-- E6: the old number slides up and out, the new one in; the splat bumps; arrivals drop a green dot (I7)
		self:_fxDo("Roll", rec.CountLabel, countText(old), countText(n))
		setText(rec.CountLabel, countText(n))
		rec.BumpAt = self._k.t
		local dotOn = rec.CountSplat or rec.Count
		if n > old and dotOn ~= nil then
			self:_inkDo("Dot", dotOn, C.Green, T.Arrive.Drops)
		end
	else
		setText(rec.CountLabel, countText(n))
	end
	if self._pop.Item == rec.Id and self._pop.Open then
		self:_popOwned(n, animate and old ~= n)
	end
end

function Binder._showCoins(self: any, coins: number, gems: number, animate: boolean)
	local P = self._p
	local oldCoins, oldGems = self._coinsShown, self._gemsShown
	self._coinsShown, self._gemsShown = coins, gems
	if not animate or oldCoins == nil then
		setText(P.Coins.Amount, commas(coins))
	elseif oldCoins ~= coins then
		-- E7: count up (0.60 Cubic Out), "+N" rises, the icon bumps twice, a gold dot (I9); an unchanged value leaves a
		-- running count-up alone
		self:_fxDo("CountUp", P.Coins.Amount, oldCoins, coins, { Icon = P.Coins.Icon })
		if coins > oldCoins then
			if P.Coins.Gain ~= nil then
				self:_fxDo("Gain", P.Coins.Gain, "+" .. commas(coins - oldCoins))
			end
			if P.Coins.Icon ~= nil then
				self:_inkDo("Dot", P.Coins.Icon, C.Gold, T.Coins.Drops)
			end
		end
	end
	if not animate or oldGems == nil then
		setText(P.Gems.Amount, commas(gems))
	elseif oldGems ~= gems then
		self:_fxDo("CountUp", P.Gems.Amount, oldGems, gems, { Icon = P.Gems.Icon })
		if gems > oldGems and P.Gems.Gain ~= nil then
			self:_fxDo("Gain", P.Gems.Gain, "+" .. commas(gems - oldGems))
		end
	end
end

-- M2: the card's hover / focus look (grow, lift, Selected halftone); the halftone stays while its pop-up is open
function Binder._cardLook(self: any, rec: any)
	local pointer = (rec.Hover and self._inputKind ~= "Touch") or (rec.Focus and self._inputKind == "Gamepad")
	local popOn = self._pop.Open and self._pop.Item == rec.Id
	local hov = if pointer and not rec.Leaving then 1 else 0
	local sel = if (pointer or popOn) and not rec.Leaving then 1 else 0
	if rec.Hov.B ~= hov then
		rec.Hov:to(hov, if hov == 1 then T.Hover.Grow else T.Hover.Leave)
	end
	if rec.Lift.B ~= hov then
		rec.Lift:to(hov, if hov == 1 then T.Hover.Lift else T.Hover.LiftBack)
	end
	if rec.Sel.B ~= sel then
		rec.Sel:to(sel, if sel == 1 then T.Hover.Texture else T.Hover.Leave)
	end
end

function Binder._cardClick(self: any, rec: any)
	if self._closing or rec.Leaving or rec.Gone then
		return
	end
	if self._pop.Open then
		-- the catcher takes clicks outside the pop-up; a card under it never gets here except through _press
		self:_closePop("Outside")
		return
	end
	-- M3 (cards squash to 0.96; a touch already started it on touch-down)
	if self._k.t - rec.TouchAt > 0.3 then
		rec.PressAt = self._k.t
	end
	self:_popOpen(rec.Id, true)
end

-- M11: a stack ran out on screen (the pop-up on it closes first)
function Binder._runOut(self: any, rec: any)
	if rec.Leaving or rec.RunOut then
		return
	end
	rec.RunOut = true
	local onPop = self._pop.Open and self._pop.Item == rec.Id
	local closeAt = T.Return.EmptyClose - T.Return.CountsAt
	local leaveAt = T.Return.EmptyLeave - T.Return.CountsAt
	if onPop then
		self:_at(closeAt, function()
			if self._pop.Open and self._pop.Item == rec.Id then
				self:_closePop("Empty")
			end
		end)
	end
	self:_at(if onPop then leaveAt else T.Arrive.Roll.Time + 0.05, function()
		self:_leave(rec)
	end)
end

function Binder._leave(self: any, rec: any)
	if rec.Leaving or self._cards[rec.Id] ~= rec then
		return
	end
	rec.Leaving = true
	rec.Hover, rec.Focus = false, false
	-- the card shrinks and fades, its count fades, its splat dries (I8)
	rec.S:to(T.Leave.Card.To, T.Leave.Card)
	rec.A:to(0, T.Leave.Card)
	rec.CntA:to(0, T.Leave.CountFade)
	if rec.CountSplat ~= nil then
		rec.Dried = true
		self:_inkDo("Dry", rec.CountSplat)
	end
	self:_cardLook(rec)
	-- the rest slide one place back; the corner splats follow (D31)
	local idx = table.find(self._order, rec.Id)
	if idx ~= nil then
		table.remove(self._order, idx)
	end
	self:_setGeo(self:_geoFor(#self._order))
	local geo = self._geo
	self:_placeCards(true)
	local slid = math.max(1, self._slid or 1)
	self:_placeCorners(geo, true, (T.Leave.Slide.Stagger or 0.03) * (slid - 1))
	self:_padGrid()
	self:_emptyLook(true)
	self:_at(math.max(T.Leave.Card.Time, T.Leave.Slide.Delay + T.Leave.Slide.Time) + 0.05, function()
		if self._cards[rec.Id] == rec and rec.Leaving then
			self._cards[rec.Id] = nil
			rec.Card:Destroy()
			-- the content box may shrink now that nothing sits in the old last slot
			self:_layoutStatic(self._geo)
			self:_placeCards(false)
			self:_placeCorners(self._geo, false)
		end
	end)
end

function Binder._emptyLook(self: any, animate: boolean)
	local empty = #self._order == 0
	local g = self._g.Empty
	if empty and not g.On then
		g.On = true
		if animate then
			g.A:set(0)
			g.DY:set(T.Open.EmptyDrop.From)
			g.A:to(1, T.Open.EmptyFade)
			g.DY:to(0, T.Open.EmptyDrop)
		else
			g.A:set(1)
			g.DY:set(0)
		end
	elseif not empty and g.On then
		g.On = false
		g.A:set(0)
	end
end

------------------------------------------------------------------------------------------------
-- The pop-up (M5-M9, M12)
------------------------------------------------------------------------------------------------

function Binder._popItem(self: any): any
	local id = self._pop.Item
	if id == nil then
		return nil
	end
	local item = self._byId[id]
	if item ~= nil then
		return item
	end
	local rec = self._cards[id]
	return if rec ~= nil then rec.Item else nil
end

-- the pop-up's words, picture, list and amounts for its item (`fresh`: buttons at rest at their new spots)
function Binder._popData(self: any, fresh: boolean)
	local P = self._p
	local pop = self._pop
	local item = self:_popItem()
	if item == nil then
		return
	end
	local rec = self._cards[item.Id]
	pop.Kind = item.Kind
	setText(P.Title, item.Name)
	P.Art.Image = iconOf(item)
	pop.ArtFit = artFit(P.Art.Image)
	if fresh then
		pop.Shown = if rec ~= nil then rec.Shown else item.Count
		setText(P.Owned, countText(pop.Shown))
	end
	-- a consumable's description where CONTENTS is (D3); a crate's odds (D9, D20)
	local isCrate = item.Kind == "Crate"
	if isCrate then
		local tiers = tiersOf(item.Id, self._state.OwnedSkins)
		for j, row in P.Rows do
			local tier = tiers[j]
			local r = pop.Rows[j]
			r.Used = tier ~= nil
			if tier ~= nil then
				local tierLabel = row:FindFirstChild("Tier")
				setText(tierLabel, tier.Label or string.upper(tier.Tier))
				if tierLabel ~= nil then
					tierLabel.TextColor3 = tier.Color
				end
				setText(row:FindFirstChild("Skins"), tier.SkinsText or "")
				setText(row:FindFirstChild("Chance"), tier.Text or "")
				local bar = row:FindFirstChild("Bar")
				if bar ~= nil then
					bar.BackgroundColor3 = tier.Color
				end
				local fill = find(row, "Track.Fill")
				if fill ~= nil then
					fill.BackgroundColor3 = tier.Color
				end
				r.Share = clamp01(tier.Fill or 0)
			end
		end
	else
		local lines = descOf(item)
		setText(find(P.Desc, "Line1"), lines[1])
		setText(find(P.Desc, "Line2"), lines[2])
	end
	self:_popAmounts(fresh)
end

-- the buttons for the count the pop-up shows: CONTENTS / Desc, then the amounts you can use (D8); `fresh` = at
-- once (an open), else M12's re-lay (labels roll, gone ones shrink out, the row slides, new ones pop in)
function Binder._popAmounts(self: any, fresh: boolean)
	local pop = self._pop
	local item = self:_popItem()
	if item == nil then
		return
	end
	local have = pop.Shown or 0
	local amounts, dark = amountsOf(item, have, self._state)
	pop.Amounts = amounts
	local kind = if item.Kind == "Crate" then "Crate" else "Consumable"
	local row = layoutCall("popupRow", amounts, kind)
	pop.Row = row
	local contents = self._btn[self._p.Contents]
	local first = row.Contents or row.Desc
	if first ~= nil then
		if fresh then
			contents.X:set(first.X)
		else
			contents.X:to(first.X, T.Arrive.Slide)
		end
	end
	contents.Shown = kind == "Crate"
	if fresh then
		contents.A:set(if contents.Shown then 1 else 0)
		pop.DescA:set(if contents.Shown then 0 else 1)
	end
	for j, b in self._openBtns do
		local box = row.Open[j]
		local show = box ~= nil
		local label = "x" .. tostring(amounts[j] or 0)
		b.Dark = dark and show and (amounts[j] or 0) > have
		if fresh then
			b.Shown = show
			b.Amount = amounts[j]
			b.A:set(if show then 1 else 0)
			b.S:set(1)
			if show then
				b.X:set(box.X)
				setText(b.Label, label)
			end
		elseif show and b.Shown then
			if b.Amount ~= amounts[j] then
				local old = if b.Label ~= nil then b.Label.Text else label
				b.Amount = amounts[j]
				if b.Label ~= nil and old ~= label then
					self:_fxDo("Roll", b.Label, old, label)
					setText(b.Label, label)
				end
			end
			b.X:to(box.X, T.Arrive.Slide)
		elseif show and not b.Shown then
			-- a new amount pops up (the Missions M11 pattern: UIScale 0 -> 1, 0.28 Back Out)
			b.Shown = true
			b.Amount = amounts[j]
			setText(b.Label, label)
			b.X:set(box.X)
			b.S:set(T.Arrive.Pop.From or 0)
			b.A:set(0)
			b.S:to(1, T.Arrive.Pop, T.Arrive.PopDelay)
			b.A:to(1, T.Arrive.PopFade, T.Arrive.PopDelay)
		elseif not show and b.Shown then
			-- one you can no longer use shrinks out
			b.Shown = false
			b.Amount = nil
			b.S:to(T.Arrive.Shrink.To, T.Arrive.Shrink)
			b.A:to(0, T.Arrive.Shrink)
			b.Sel:to(0, T.Select.TurnBack)
			b.Hov:to(0, T.Select.TurnBack)
		end
	end
	if self._pad ~= nil and pop.Open then
		-- (2026-11-05, lead) Step writes the row's Visible a frame later and Roblox won't select a hidden button: write
		-- it before the pad focuses x1 (D17). After a pop-up that hid x1 (a stack that ran out) the selection went to
		-- CONTENTS instead (live playtest), and the pad, already on x1, never asked Roblox again.
		setVisible(self._p.Contents, contents.Shown or contents.A.V > 0.001)
		for _, ob in self._openBtns do
			setVisible(ob.Obj, ob.Shown or ob.A.V > 0.001)
		end
		self:_padPopup(false)
	end
end

-- the pop-up's "xN": the new number at once with a pop (the preview's cntN.popIt; the card's own count rolls), then
-- the buttons re-lay (M10 / M12)
function Binder._popOwned(self: any, n: number, animate: boolean)
	local pop = self._pop
	local old = pop.Shown
	pop.Shown = n
	if animate and old ~= n then
		pop.OwnedPopAt = self._k.t
		pop.OwnedPopSpec = if self._moment == "Return" then T.Return.OwnedPop else (T.Arrive.OwnedPop or T.Return.OwnedPop)
	end
	setText(self._p.Owned, countText(n))
	self:_popAmounts(not animate)
end

-- M5: the pop-up grows out of its card (PopFrom "Card") or drops in at the centre
function Binder._popOpen(self: any, id: string, animate: boolean): boolean
	local rec = self._cards[id]
	local item = self._byId[id] or (if rec ~= nil then rec.Item else nil)
	if item == nil then
		return false
	end
	local P = self._p
	local pop = self._pop
	local previous = pop.Item
	pop.Item = id
	pop.Open = true
	pop.Closing = false
	pop.HidesAt = nil
	pop.ListOn = false
	P.Popup.Visible = true
	self._catcher.Visible = true
	for _, b in self._btn do
		if b.Kind == "Contents" or b.Kind == "Open" then
			b.Sel:set(0)
			b.Hov:set(0)
			b.Hover, b.Focus = false, false
			b.PressAt = -1e9
			if b.Wait then
				self:_spin(b, false)
			end
		end
	end
	self:_popData(true)
	if previous ~= nil and previous ~= id and self._cards[previous] ~= nil then
		self:_cardLook(self._cards[previous])
	end
	if rec ~= nil then
		self:_cardLook(rec)
	end
	local t0 = 0
	if animate then
		pop.A:set(0)
		pop.A:to(1, T.Popup.Fade)
		if Motion.PopFrom ~= "Centre" and rec ~= nil then
			local from = self:_cardCentre(rec) - self._popCentre
			pop.DX:set(from.X)
			pop.DY:set(from.Y)
			pop.S:set(T.Popup.Grow.From)
			pop.DX:to(0, T.Popup.Grow)
			pop.DY:to(0, T.Popup.Grow)
			pop.S:to(1, T.Popup.Grow)
		else
			pop.DX:set(0)
			pop.DY:set(T.Popup.CentreDrop.From)
			pop.S:set(T.Popup.CentreDrop.Scale or 0.94)
			pop.DY:to(0, T.Popup.CentreDrop)
			pop.S:to(1, T.Popup.CentreDrop)
		end
		-- the insides stack in: title, the crate, its count, then the buttons 35 ms apart
		pop.TitleA:set(0)
		pop.TitleDY:set(T.Popup.TitleDrop.From)
		pop.TitleA:to(1, T.Popup.TitleFade)
		pop.TitleDY:to(0, T.Popup.TitleDrop)
		pop.OwnedA:set(0)
		pop.OwnedDY:set(T.Popup.OwnedDrop.From)
		pop.OwnedA:to(1, T.Popup.OwnedFade)
		pop.OwnedDY:to(0, T.Popup.OwnedDrop)
		pop.ArtA:set(0)
		pop.ArtS:set(T.Popup.ArtPop.From)
		pop.ArtA:to(1, T.Popup.ArtFade)
		pop.ArtS:to(1, T.Popup.ArtPop)
		pop.Show:set(1)
		local isCrate = item.Kind == "Crate"
		local jj = 0
		if isCrate then
			local c = self._btn[P.Contents]
			c.A:set(0)
			c.S:set(T.Popup.BtnPop.From)
			c.A:to(1, T.Popup.BtnFade, 0)
			c.S:to(1, T.Popup.BtnPop, 0)
			pop.DescA:set(0)
		else
			pop.DescA:set(0)
			pop.DescS:set(T.Popup.DescPop.From)
			pop.DescA:to(1, T.Popup.DescFade)
			pop.DescS:to(1, T.Popup.DescPop)
		end
		jj = 1
		for _, b in self._openBtns do
			if b.Shown then
				local stagger = (T.Popup.BtnFade.Stagger or 0.035) * jj
				b.A:set(0)
				b.S:set(T.Popup.BtnPop.From)
				b.A:to(1, T.Popup.BtnFade, stagger)
				b.S:to(1, T.Popup.BtnPop, stagger)
				jj += 1
			end
		end
		for _, r in pop.Rows do
			r.A:set(0)
			r.Fill:set(0)
		end
		-- I1: it lands on two splats in the card's colours; I5: the X stamps in
		local color = if rec ~= nil then rec.Color else colorOf(item)
		if P.Flash ~= nil then
			self:_inkDo("OpenFlash", P.Box, color.Plate, color.Face, P.Flash)
		end
		local xs = find(P.Close, "Splat")
		if xs ~= nil then
			self:_inkDo("Stamp", xs, { Drops = T.Popup.XStamp.Drops, Delay = T.Popup.XStamp.Delay, Color = C.X })
		end
		t0 = T.Popup.Grow.Time
	else
		pop.A:set(1)
		pop.S:set(1)
		pop.DX:set(0)
		pop.DY:set(0)
		pop.TitleA:set(1)
		pop.TitleDY:set(0)
		pop.OwnedA:set(1)
		pop.OwnedDY:set(0)
		pop.ArtA:set(1)
		pop.ArtS:set(1)
		pop.Show:set(1)
		pop.DescS:set(1)
		for _, r in pop.Rows do
			r.A:set(0)
			r.Fill:set(0)
		end
	end
	pop.NoticeA:set(0)
	pop.NoticeUntil = -1e9
	-- NEW is seen once its pop-up opens
	if item.New and self._actions.Seen ~= nil then
		safeCall(self._actions.Seen, id)
	end
	-- the pad: the ring moves to x1 (D17), the cards and the bars step out of the selection
	self:_padPopup(true)
	self._popOpenedFor = t0
	return true
end

-- shows the pop-up at rest on `id` (the return, M10, after the screen was away)
function Binder._popOpenNow(self: any, id: string)
	if not self._pop.Open or self._pop.Item ~= id then
		self:_popOpen(id, false)
	end
end

-- M8: X (its splat re-lands), B / Backspace / CloseCard, a tap outside, or a stack that ran out
function Binder._closePop(self: any, how: string)
	local P = self._p
	local pop = self._pop
	if not pop.Open then
		return
	end
	local rec = self._cards[pop.Item]
	local after = 0
	if how == "X" then
		local close = self._btn[P.Close]
		close.PressAt = self._k.t
		self:_inkDo("Press", P.Close, C.X, { Drops = T.Close.XDrops })
		after = T.Close.After
	end
	pop.Open = false
	pop.Closing = true
	self._catcher.Visible = false
	for _, b in self._btn do
		if b.Kind == "Contents" or b.Kind == "Open" then
			b.Hover, b.Focus = false, false
			self:_btnLook(b)
		end
	end
	if Motion.PopFrom ~= "Centre" and rec ~= nil and not rec.Leaving and rec.Card.Parent ~= nil then
		local to = self:_cardCentre(rec) - self._popCentre
		pop.DX:to(to.X, T.Close.Shrink, after)
		pop.DY:to(to.Y, T.Close.Shrink, after)
		pop.S:to(T.Close.Shrink.To, T.Close.Shrink, after)
	else
		pop.DY:to(T.Close.CentreUp.To, T.Close.CentreUp, after)
		pop.S:to(T.Close.CentreUp.Scale or 0.96, T.Close.CentreUp, after)
	end
	pop.A:to(0, T.Close.Fade, after)
	if P.Flash ~= nil then
		self:_inkDo("Dry", P.Flash)
	end
	pop.HidesAt = self._k.t + after + T.Close.Fade.Time
	if rec ~= nil then
		self:_cardLook(rec)
	end
	-- the pad: the row closes, the ring goes back to its card
	if self._pad ~= nil then
		self:_call(self._pad, "Popup", nil)
		if rec ~= nil and not rec.Leaving and self._inputKind == "Gamepad" then
			self:_call(self._pad, "Focus", rec.Card)
		end
	end
end

-- the pop-up gone at once (a fresh open, Reset)
function Binder._popHideNow(self: any)
	local pop = self._pop
	local wasOpen = pop.Open
	pop.Open = false
	pop.Closing = false
	pop.HidesAt = nil
	pop.ListOn = false
	pop.A:set(0)
	self._p.Popup.Visible = false
	self._catcher.Visible = false
	local rec = if pop.Item ~= nil then self._cards[pop.Item] else nil
	pop.Item = nil
	if rec ~= nil then
		self:_cardLook(rec)
	end
	if wasOpen and self._pad ~= nil then
		self:_call(self._pad, "Popup", nil)
	end
end

-- M7: CONTENTS, a toggle (the crate gives way to its odds, rows 35 ms apart, the bars fill; again = back)
function Binder._contents(self: any): boolean
	local P = self._p
	local pop = self._pop
	local b = self._btn[P.Contents]
	if not pop.Open or not b.Shown or pop.Kind ~= "Crate" then
		return false
	end
	b.PressAt = self._k.t
	self:_inkDo("Press", P.Contents, C.Contents)
	pop.ListOn = not pop.ListOn
	if pop.ListOn then
		pop.Show:to(0, T.Contents.ArtOut)
		local j = 0
		for _, r in pop.Rows do
			if r.Used then
				r.A:set(0)
				r.DY:set(T.Contents.RowDrop.From)
				r.Fill:set(0)
				r.A:to(1, T.Contents.RowFade, (T.Contents.RowFade.Stagger or 0.035) * j)
				r.DY:to(0, T.Contents.RowDrop, (T.Contents.RowDrop.Stagger or 0.035) * j)
				r.Fill:to(1, T.Contents.Fill, (T.Contents.Fill.Stagger or 0.035) * j)
				j += 1
			end
		end
	else
		for _, r in pop.Rows do
			r.A:to(0, T.Contents.RowsOut)
		end
		pop.Show:to(1, T.Contents.ArtBack)
		pop.ArtS:set(T.Contents.ArtPop.From)
		pop.ArtS:to(1, T.Contents.ArtPop)
	end
	self:_btnLook(b)
	return true
end

-- M9: an amount (Open xN for a crate, USE xN for a consumable)
function Binder._amount(self: any, j: number): boolean
	local pop = self._pop
	local b = self._openBtns[j]
	local item = self:_popItem()
	if not pop.Open or item == nil or not b.Shown or b.Amount == nil then
		return false
	end
	b.PressAt = self._k.t
	if self._sending ~= nil or self._use ~= nil then
		return false -- one request at a time (its spinner is up)
	end
	local n = b.Amount :: number
	local isCrate = item.Kind == "Crate"
	if b.Dark then
		self:_deny(b, "You need " .. tostring(n - (pop.Shown or 0)) .. " more.")
		return false
	end
	if isCrate and self._busy then
		self:_deny(b, "Wait for your crates to finish.")
		return false
	end
	-- I6: its green splat lands with 10 drops and holds through the hand-off; the spinner shows
	self:_inkDo("Press", b.Obj, C.Buy, { Held = true, Drops = T.OpenN.Drops })
	self:_at(T.OpenN.SpinnerIn.Delay or 0.06, function()
		local sending = self._sending or self._use
		if sending ~= nil and sending.Button == j then
			self:_spin(b, true)
		end
	end)
	if isCrate then
		self._sending = { Kind = "Open", Id = item.Id, N = n, Button = j, At = self._k.t }
		safeCall(self._actions.Open, item.Id, n)
	else
		-- a xN use = N RequestUseItem calls, each after the last one landed (CONTRACT §4.1)
		self._use = { Id = item.Id, N = n, Done = 0, Sent = 1, Button = j, At = self._k.t, LastAt = self._k.t, NextAt = nil }
		safeCall(self._actions.Use, item.Id, nil)
	end
	return true
end

function Binder._spin(self: any, b: any, on: boolean)
	if b.Wait == on then
		return
	end
	b.Wait = on
	if b.Spinner ~= nil then
		self:_fxDo("Spin", b.Spinner, on)
	end
	if not on and b.LabelParts ~= nil then
		for _, part in b.LabelParts do
			part.L = -1
		end
	end
end

-- frees the pressed amount (its spinner, its held splat)
function Binder._free(self: any, j: number?, now: boolean?)
	local b = if j ~= nil then self._openBtns[j] else nil
	if b == nil then
		return
	end
	self:_spin(b, false)
	self:_inkDo("Release", b.Obj, if now then { Now = true } else nil)
end

-- E5: a refused press shakes, flicks grey and says why under the buttons
function Binder._deny(self: any, b: any, text: string?)
	self:_fxDo("Deny", b.Obj)
	if text ~= nil then
		self:_notice(text)
	end
end

function Binder._notice(self: any, text: string)
	local P = self._p
	if P.Notice == nil then
		return
	end
	setText(P.Notice, text)
	local pop = self._pop
	pop.NoticeUntil = self._k.t + (T.Deny.NoticeFor or 3)
	pop.NoticeA:to(1, T.Popup.TitleFade, -(T.Popup.TitleFade.Delay or 0))
end

function Binder._soon(self: any, b: any)
	b.PressAt = self._k.t
	self:_inkDo("Press", b.Obj, b.Color)
	self:_fxDo("Soon", b.Obj)
end

function Binder._touchPress(self: any, b: any)
	b.TouchAt = self._k.t
	b.PressAt = self._k.t
end

-- M6 on the pop-up's buttons (turn, halftone, +5 %); M2-style grow on BACK / X / "+" / SHOP. No ink (D7).
function Binder._btnLook(self: any, b: any)
	local pointer = (b.Hover and self._inputKind ~= "Touch") or (b.Focus and self._inputKind == "Gamepad")
	local sel = 0
	if b.Kind == "Contents" then
		sel = if (pointer or self._pop.ListOn) and b.Shown then 1 else 0
	elseif b.Kind == "Open" then
		sel = if pointer and b.Shown then 1 else 0
	end
	local hov = if pointer then 1 else 0
	if b.Sel.B ~= sel then
		b.Sel:to(sel, if sel == 1 then T.Select.Turn else T.Select.TurnBack)
	end
	if b.Hov.B ~= hov then
		b.Hov:to(hov, if hov == 1 then T.Select.Grow else T.Select.TurnBack)
	end
	if Motion.SelectSplat == "Hover" and (b.Kind == "Contents" or b.Kind == "Open") and sel == 1 and b.Splat ~= nil then
		self:_inkDo("Press", b.Obj, b.Color, { Drops = 0 })
	end
end

------------------------------------------------------------------------------------------------
-- BACK (M13) and the pad
------------------------------------------------------------------------------------------------

function Binder._back(self: any): boolean
	if self._closing then
		return false
	end
	if self._pop.Open then
		self:_closePop("Outside")
		return true
	end
	self._closing = true
	self._moment = "Close"
	self._momentAt = self._k.t
	local back = self._g.Back
	back.PressAt = self._k.t
	self:_inkDo("Press", self._p.Back, C.Back)
	-- the cards fold up bottom-first, then UiScreens fades the screen (its transition owns transparency)
	local n = 0
	local spec = T.CloseScreen.CardFold
	for i = #self._order, 1, -1 do
		local rec = self._cards[self._order[i]]
		if rec ~= nil then
			local delay = (spec.Stagger or 0.02) * n
			rec.A:to(0, spec, delay)
			rec.DY:to(spec.To, spec, delay)
			n += 1
		end
	end
	local d = (spec.Stagger or 0.02) * n + (T.CloseScreen.AllAfter or 0.04)
	self:_at(d, function()
		if not self._closing then
			return
		end
		self:_inkDo("Close", T.CloseScreen.All.Time + (T.CloseScreen.AllAfter or 0.04))
		safeCall(self._actions.Back)
	end)
	-- nothing took the screen away (a lobby that refused): bring the cards back
	self:_at(d + 0.8, function()
		if self._closing and self._entered then
			self._closing = false
			self:_startOpen()
		end
	end)
	return true
end

-- (2026-11-05, lead) Esc / B / Backspace from LobbyController once its CloseCard found no card open: M13 plays and the
-- binder goes Back itself when the fold ends (PLAN §5 M13 "BACK, B, Backspace"; the live playtest found B / Backspace
-- going Back at once, without the fold). true = handled; false = not shown (LobbyController goes Back).
function Binder.HandleBack(self: any): boolean
	if self._closing then
		return true -- the fold is running; its Back follows
	end
	if not self:_shown() then
		return false
	end
	return self:_back()
end

function Binder._padGrid(self: any)
	local pad = self._pad
	if pad == nil then
		return
	end
	local list = {}
	for _, id in self._order do
		local rec = self._cards[id]
		if rec ~= nil and not rec.Leaving then
			table.insert(list, rec.Card)
		end
	end
	self:_call(pad, "Grid", list, if self._geo ~= nil then self._geo.PerRow else 5)
end

function Binder._padPopup(self: any, focus: boolean)
	local pad = self._pad
	if pad == nil then
		return
	end
	local row = {}
	local contents = self._btn[self._p.Contents]
	if contents.Shown then
		table.insert(row, contents.Obj)
	end
	local first = nil
	for _, b in self._openBtns do
		if b.Shown then
			table.insert(row, b.Obj)
			first = first or b.Obj
		end
	end
	local rec = if self._pop.Item ~= nil then self._cards[self._pop.Item] else nil
	local card = if rec ~= nil then rec.Card else nil
	self:_call(pad, "Popup", row, if focus then { Focus = first or row[1], Card = card } else { Card = card })
end

-- the pad's focus moved (gamepad): M2 on a card, M6 on a pop-up button; the grid scrolls the card into view
function Binder._padFocus(self: any, obj: any, kind: string, index: number?)
	for _, rec in self._cards do
		local on = kind == "Card" and rec.Card == obj
		if rec.Focus ~= on then
			rec.Focus = on
			self:_cardLook(rec)
		end
	end
	for _, b in self._btn do
		local on = (kind == "Button" or kind == "Back" or kind == "Plus" or kind == "Shop") and b.Obj == obj
		if b.Focus ~= on then
			b.Focus = on
			self:_btnLook(b)
		end
	end
	if kind == "Card" and index ~= nil and self._geo ~= nil and (self._geo.Grid.Axis or "None") ~= "None" then
		local px = self:_px()
		if px > 0 and LayoutModule ~= nil and type(LayoutModule.scrollFor) == "function" then
			local current = (if self._geo.Grid.Axis == "X" then self._p.Grid.CanvasPosition.X else self._p.Grid.CanvasPosition.Y) / px
			local ok, target = pcall(LayoutModule.scrollFor, self._geo, index, current)
			if ok and type(target) == "number" and math.abs(target - current) > 0.5 then
				self._scrollV = newVal(self._k, current)
				self._scrollV:to(target, T.Scroll)
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Entrances: M1 (a fresh open) and M10 (back from the crate frame)
------------------------------------------------------------------------------------------------

function Binder._startOpen(self: any)
	local t = self._k.t
	self._moment = "Open"
	self._momentAt = t
	self._closing = false
	self._holdCounts = false
	self:_popHideNow()
	self:_sync("Open")
	self:_layout()
	-- the cards drop in row by row, 35 ms apart; each count splat stamps in as its card lands (I2), its xN pops
	for i, id in self._order do
		local rec = self._cards[id]
		if rec ~= nil then
			local d = Motion.start(T.Open.CardFade, i)
			rec.A:set(0)
			rec.DY:set(T.Open.CardDrop.From)
			rec.S:set(1)
			rec.A:to(1, T.Open.CardFade, d - (T.Open.CardFade.Delay or 0))
			rec.DY:to(0, T.Open.CardDrop, d - (T.Open.CardDrop.Delay or 0))
			rec.CntA:set(0)
			rec.CntS:set(T.Open.CountPop.From)
			rec.CntA:to(1, T.Open.CountFade, d + (T.Open.CountFade.After or 0.10))
			rec.CntS:to(1, T.Open.CountPop, d + (T.Open.CountPop.After or 0.10))
			rec.Dried = false
			if rec.CountSplat ~= nil then
				-- hidden until its card lands; the Stamp shows it (I2, no droplets)
				rec.CountSplat.Visible = false
				self:_inkDo("Stamp", rec.CountSplat, { Delay = d + (T.Open.CountSplat.After or 0.08), Drops = 0 })
			end
			rec.Hover, rec.Focus = false, false
			rec.Hov:set(0)
			rec.Lift:set(0)
			rec.Sel:set(0)
			rec.PressAt = -1e9
		end
	end
	-- coins, gems, BACK, the empty state
	for i, key in { "Coins", "Gems" } do
		local g = self._g[key]
		g.A:set(0)
		g.DY:set(T.Open.CurDrop.From)
		g.A:to(1, T.Open.CurFade, (T.Open.CurFade.Stagger or 0.05) * (i - 1))
		g.DY:to(0, T.Open.CurDrop, (T.Open.CurDrop.Stagger or 0.05) * (i - 1))
	end
	local back = self._g.Back
	back.A:set(0)
	back.DX:set(T.Open.BackSlide.From)
	back.A:to(1, T.Open.BackFade)
	back.DX:to(0, T.Open.BackSlide)
	local empty = self._g.Empty
	empty.On = false
	self:_emptyLook(true)
	self._boardS:set(1)
	self._scrollV = nil
	self._p.Grid.CanvasPosition = Vector2.zero
	-- the ring starts on the first crate (D17)
	if self._pad ~= nil and self._inputKind == "Gamepad" then
		local first = self:_call(self._pad, "Default")
		if first ~= nil then
			self:_call(self._pad, "Focus", first)
		end
	end
	self:_applyAll(true)
end

function Binder._startReturn(self: any, id: string)
	local t = self._k.t
	self._moment = "Return"
	self._momentAt = t
	self._closing = false
	-- the screen as it was: no card drop-in, the pop-up at rest on that crate (D11); UiScreens' fade brings it in
	for _, rec in self._cards do
		if not rec.Leaving then
			rec.A:set(1)
			rec.DY:set(0)
			rec.S:set(1)
			rec.CntA:set(1)
			rec.CntS:set(1)
			if rec.CountSplat ~= nil and not rec.Dried then
				rec.CountSplat.Visible = true
			end
		end
	end
	for _, key in { "Coins", "Gems", "Empty" } do
		local g = self._g[key]
		g.A:set(if key == "Empty" and not g.On then 0 else 1)
		g.DY:set(0)
	end
	self._g.Back.A:set(1)
	self._g.Back.DX:set(0)
	if self._cards[id] ~= nil then
		self:_popOpenNow(id)
	end
	-- the board settles 0.985 -> 1 (position / scale only: the fade is UiScreens')
	self._boardS:set(T.Return.Scale.From)
	self._boardS:to(1, T.Return.Scale)
	-- +0.25: the counts roll, the buttons re-lay, a refund counts up (+0.10); a stack that ran out leaves (M11). Until
	-- then a SetState only updates the data (the controller's 1 s tick must not roll the counts early)
	self._holdCounts = true
	self:_at(T.Return.CountsAt, function()
		self._holdCounts = false
		if self._moment ~= "Return" then
			return
		end
		self:_sync("Return")
	end)
	self:_applyAll(true)
end

------------------------------------------------------------------------------------------------
-- The controller's API
------------------------------------------------------------------------------------------------

function Binder.PlayEntrance(self: any)
	if self._destroyed then
		return
	end
	if self._resetPending then
		self:_applyReset()
	end
	self._entered = true
	self._everShown = true
	self._entrance = { At = self._k.t, Punch = nil }
end

function Binder.PunchCount(self: any, itemId: string)
	if self._destroyed then
		return
	end
	local entrance = self._entrance
	if entrance ~= nil then
		entrance.Punch = itemId -- the return (M10): the next Step plays it
		return
	end
	if self._entered then
		self:_sync("Live")
	end
end

function Binder.Throw(self: any, _itemId: string): number
	-- an opening was accepted: today's crate frame (or the wipe) takes over; the button keeps its splat
	self._sending = nil
	return 0
end

function Binder.Feedback(self: any, kind: string, itemId: string, text: string?)
	if self._destroyed then
		return
	end
	if kind == "OpenRefused" then
		local sending = self._sending
		local j = if sending ~= nil then sending.Button else self:_firstAmount()
		self._sending = nil
		self:_free(j, true)
		local b = if j ~= nil then self._openBtns[j] else nil
		if b ~= nil then
			self:_deny(b, text or "Couldn't open it. Try again.")
		elseif text ~= nil then
			self:_notice(text)
		end
	elseif kind == "UseRefused" then
		local use = self._use
		local j = if use ~= nil then use.Button else self:_firstAmount()
		self._use = nil
		self:_free(j, true)
		local b = if j ~= nil then self._openBtns[j] else nil
		if b ~= nil then
			self:_deny(b, text or "Couldn't use it. Try again.")
		elseif text ~= nil then
			self:_notice(text)
		end
	elseif kind == "Used" then
		local use = self._use
		if use == nil or use.Id ~= itemId then
			return
		end
		use.Done += 1
		if use.Done >= use.N then
			self._use = nil
			self:_free(use.Button, false)
			self:_usedNotice(itemId, use.N)
		else
			-- the next call: at once for the first three, then 1.05 s apart (the server's burst of 3 at 1 / s)
			local now = self._k.t
			use.NextAt = if use.Sent >= 3 then math.max(now, use.LastAt + InventoryScreenFinal.UseGap) else now
		end
	end
end

function Binder._usedNotice(self: any, itemId: string, n: number)
	local item = self._byId[itemId] or (if self._cards[itemId] ~= nil then self._cards[itemId].Item else nil)
	if item == nil then
		return
	end
	if item.Boost ~= nil then
		self:_notice(item.Name .. " on: +" .. tostring((item.Minutes or 30) * n) .. " min")
	else
		self:_notice("Quest swapped for a new one")
	end
end

function Binder._firstAmount(self: any): number?
	for j, b in self._openBtns do
		if b.Shown then
			return j
		end
	end
	return nil
end

function Binder.OpenCard(self: any, itemId: string): boolean
	if self._destroyed or self._cards[itemId] == nil or self._cards[itemId].Gone then
		return false
	end
	if self._pop.Open and self._pop.Item == itemId then
		return true
	end
	if self._pop.Open then
		self:_popHideNow()
	end
	return self:_popOpen(itemId, self._entered)
end

function Binder.CloseCard(self: any)
	if self._pop.Open then
		self:_closePop("Key")
	end
end

function Binder.IsCardOpen(self: any): boolean
	return self._pop.Open == true
end

function Binder.CardItem(self: any): string?
	return if self._pop.Open then self._pop.Item else nil
end

function Binder.SetTab(_self: any, _tab: any) end
function Binder.CycleTab(_self: any, _direction: number) end

function Binder.Refit(self: any)
	if self._destroyed then
		return
	end
	self:_layout()
	self:_applyAll(true)
end

function Binder.SetDevice(self: any, device: string?)
	self._device = if device == "Mouse" or device == "Gamepad" or device == "Touch" then device else nil
	if self._device ~= nil then
		self:_setInput(self._device)
	else
		local game_ = self:_gameDevice()
		if game_ ~= nil then
			self:_setInput(INPUT_OF[game_])
		end
	end
	self:Refit()
end

-- test hook (specs, previews): lay out as if the screen were `size` GUI px (nil = the gui's own size); a parked gui
-- in ServerStorage has no size, so the phone / tablet / wide layouts need this in Edit
function Binder.SetViewport(self: any, size: Vector2?)
	self._viewportOverride = if typeof(size) == "Vector2" and size.X > 1 and size.Y > 1 then size else nil
	self:Refit()
end

function Binder.GetDefault(self: any): GuiObject?
	if self._pop.Open then
		for _, b in self._openBtns do
			if b.Shown then
				return b.Obj
			end
		end
		return self._p.Close
	end
	if self._pad ~= nil then
		local d = self:_call(self._pad, "Default")
		if d ~= nil then
			return d
		end
	end
	local first = self._order[1]
	if first ~= nil and self._cards[first] ~= nil then
		return self._cards[first].Card
	end
	if self._p.Shop ~= nil and self._p.Empty.Visible then
		return self._p.Shop
	end
	return self._p.Back
end

function Binder.Reset(self: any)
	if self._destroyed then
		return
	end
	-- the screen is going away (UiScreens' fade-out has just started): keep the look until it is over
	self._entered = false
	self._entrance = nil
	self._resetPending = true
	if not self:_shown() or not self:_fadeRunning() then
		self:_applyReset()
	end
end

-- after the fade-out: the request waits end, every look back at rest, the pop-up kept on its item for the return
function Binder._applyReset(self: any)
	self._resetPending = false
	table.clear(self._after)
	self._holdCounts = false
	self._closing = false
	self._sending = nil
	self._use = nil
	for j in self._openBtns do
		self:_free(j, true)
	end
	self:_inkDo("Clear")
	self:_fxDo("Clear")
	for _, rec in self._cards do
		rec.Hover, rec.Focus = false, false
		rec.PressAt = -1e9
		rec.Hov:set(0)
		rec.Lift:set(0)
		rec.Sel:set(0)
		if rec.Leaving then
			self._cards[rec.Id] = nil
			rec.Card:Destroy()
		else
			rec.A:set(1)
			rec.DY:set(0)
			rec.S:set(1)
			rec.CntA:set(1)
			rec.CntS:set(1)
		end
	end
	for _, b in self._btn do
		b.Hover, b.Focus = false, false
		b.PressAt = -1e9
		b.Sel:set(0)
		b.Hov:set(0)
	end
	local pop = self._pop
	if pop.Closing then
		self:_popHideNow()
	end
	if pop.Open then
		-- back to the crate view at rest (the return shows its count roll there)
		pop.ListOn = false
		pop.Show:set(1)
		pop.ArtS:set(1)
		pop.ArtA:set(1)
		pop.TitleA:set(1)
		pop.OwnedA:set(1)
		pop.TitleDY:set(0)
		pop.OwnedDY:set(0)
		pop.A:set(1)
		pop.S:set(1)
		pop.DX:set(0)
		pop.DY:set(0)
		for _, r in pop.Rows do
			r.A:set(0)
		end
		for _, b in self._openBtns do
			b.A:set(if b.Shown then 1 else 0)
			b.S:set(1)
		end
	end
	pop.NoticeA:set(0)
	pop.NoticeUntil = -1e9
	self._boardS:set(1)
	self._moment = "Rest"
	if self._pad ~= nil then
		self:_call(self._pad, "Focus", nil)
	end
	self:_applyAll(true)
end

------------------------------------------------------------------------------------------------
-- Step: the clock, scheduled moments, then every look
------------------------------------------------------------------------------------------------

function Binder.Step(self: any, dt: number)
	if self._destroyed then
		return
	end
	local d = if type(dt) == "number" and dt == dt then math.clamp(dt, 0, 0.25) else 0
	local clock = self._k
	clock.t += d
	local t = clock.t
	if self._needLayout then
		self:_layout()
	end
	-- an armed entrance plays now: M10 when PunchCount came with it, else M1
	local entrance = self._entrance
	if entrance ~= nil then
		self._entrance = nil
		local punch = entrance.Punch
		if punch ~= nil and self._cards[punch] ~= nil then
			self:_startReturn(punch)
		else
			self:_startOpen()
		end
	end
	for v in clock.live do
		if not v:step(t) then
			clock.live[v] = nil
		end
	end
	-- scheduled moments (in order)
	if #self._after > 0 then
		local due = {}
		local keep = {}
		for _, a in self._after do
			if t >= a.At then
				table.insert(due, a)
			else
				table.insert(keep, a)
			end
		end
		if #due > 0 then
			self._after = keep
			table.sort(due, function(x: any, y: any): boolean
				return x.At < y.At
			end)
			for _, a in due do
				local ok, err = pcall(a.Fn)
				if not ok then
					warnOnce("after:" .. tostring(err), "a scheduled moment failed: " .. tostring(err))
				end
			end
		end
	end
	-- requests: the Open spinner times out; a USE chain sends its next call
	local sending = self._sending
	if sending ~= nil and t - sending.At > T.OpenN.Timeout then
		self._sending = nil
		self:_free(sending.Button, false)
	end
	local use = self._use
	if use ~= nil then
		if use.NextAt ~= nil and t >= use.NextAt then
			use.NextAt = nil
			local item = self._byId[use.Id]
			if item ~= nil and item.Count > 0 then
				use.Sent += 1
				use.LastAt = t
				use.At = t
				safeCall(self._actions.Use, use.Id, nil)
			else
				self._use = nil
				self:_free(use.Button, false)
			end
		elseif use.NextAt == nil and t - use.At > T.OpenN.Timeout then
			self._use = nil
			self:_free(use.Button, false)
		end
	end
	-- the notice line fades after its time
	local pop = self._pop
	if pop.NoticeUntil > 0 and t >= pop.NoticeUntil and pop.NoticeA.B > 0 then
		pop.NoticeA:to(0, T.Close.Fade)
		pop.NoticeUntil = -1e9
	end
	if pop.HidesAt ~= nil and t >= pop.HidesAt then
		pop.HidesAt = nil
		pop.Closing = false
		if not pop.Open then
			self._p.Popup.Visible = false
			pop.Item = nil
		end
	end
	-- the eased pad scroll (M14)
	local sv = self._scrollV
	if sv ~= nil then
		local px = self:_px()
		if px > 0 then
			local axis = if self._geo ~= nil then self._geo.Grid.Axis else "None"
			local v = sv.V * px
			self._p.Grid.CanvasPosition = if axis == "X" then Vector2.new(v, 0) else Vector2.new(0, v)
		end
		if clock.live[sv] == nil then
			self._scrollV = nil
		end
	end
	-- a fade that just ended may have written back old values: everything once more
	local fading = self:_fadeRunning()
	local force = self._fading and not fading
	self._fading = fading
	self:_applyAll(force)
	self:_fxDo("Step", d)
	if self._pad ~= nil then
		self:_call(self._pad, "Step", d)
	end
	self:_inkDo("Step", d)
end

-- writes every look of the current values (`force`: every transparency too, not just the changed ones)
function Binder._applyAll(self: any, force: boolean?)
	local t = self._k.t
	local P = self._p
	local geo = self._geo
	if geo == nil then
		return
	end
	local W, H = geo.Canvas.W, geo.Canvas.H
	local Gd = geo.Grid
	local cw, ch = math.max(Gd.ContentW or Gd.W, 1), math.max(Gd.ContentH or Gd.H, 1)
	-- the board's own scale (M10) on its Size, with the console's 0.92
	local bs = (geo.BoardScale or 1) * self._boardS.V
	setProp(P.Board, "Size", UDim2.fromScale(bs, bs))
	-- a forced re-write waits while UiScreens fades the screen (it would flash full strength for a frame)
	if force and self:_fadeRunning() then
		force = false
		self._fading = true
	end
	-- scroll in canvas px (live only)
	local px = self:_px()
	local scroll = Vector2.zero
	if px > 0 then
		scroll = P.Grid.CanvasPosition / px
	end
	self._scroll = scroll
	-- cards
	local texOn = Motion.Textures ~= false
	for _, rec in self._cards do
		local k = rec.K or 1
		local w, h = CARD_W * k, CARD_H * k
		local pos = UDim2.fromScale((rec.X.V + w / 2) / cw, (rec.Y.V + rec.DY.V + h / 2) / ch)
		setProp(rec.Card, "Position", pos)
		setProp(rec.Card, "Size", UDim2.fromScale(w / cw, h / ch))
		local s = rec.S.V * (1 + ((T.Hover.Grow.Peak or 1.04) - 1) * rec.Hov.V) * pressScale(t - rec.PressAt, T.Press.CardTo)
		if rec.Pose ~= nil then
			setProp(rec.Pose, "Scale", math.max(0, s))
		end
		if rec.Art ~= nil and rec.ArtRest ~= nil then
			setProp(rec.Art, "Position", rec.ArtRest + UDim2.fromScale(0, (T.Hover.Lift.To or -8) * rec.Lift.V / CARD_H))
		end
		local a = rec.A.V
		fade(rec.Body, a, force)
		if rec.Shine ~= nil then
			CardShine.step(rec.Shine, t, a > 0.01)
		end
		fade(rec.LabelParts, a * rec.CntA.V, force)
		if not rec.Dried then
			fade(rec.SplatParts, a, force)
		end
		if rec.Texture ~= nil then
			local v = if texOn then 1 - (1 - (T.Hover.Texture.To or 0.75)) * clamp01(rec.Sel.V) * clamp01(a) else 1
			setProp(rec.Texture, "ImageTransparency", v)
		end
		if rec.Shadow ~= nil and rec.Shadow:IsA("ImageLabel") then
			setProp(rec.Shadow, "ImageTransparency", 1 - 0.5 * clamp01(rec.Hov.V) * clamp01(a))
		end
		if rec.CountLabel ~= nil and rec.LabelRest ~= nil then
			local cs = rec.CntS.V
			setProp(rec.CountLabel, "Size", UDim2.new(rec.LabelRest.X.Scale * cs, rec.LabelRest.X.Offset * cs, rec.LabelRest.Y.Scale * cs, rec.LabelRest.Y.Offset * cs))
		end
		if rec.CountSplat ~= nil and rec.SplatRest ~= nil then
			local b = 1 + popAt(T.Arrive.Bump, t - rec.BumpAt)
			setProp(rec.CountSplat, "Size", UDim2.new(rec.SplatRest.X.Scale * b, rec.SplatRest.X.Offset * b, rec.SplatRest.Y.Scale * b, rec.SplatRest.Y.Offset * b))
		end
	end
	-- the corner splats (still; M11 slides them); they ride the grid's scroll
	for _, corner in self._corners do
		local obj = corner.Obj
		setVisible(obj, corner.Shown)
		if corner.Shown then
			if self._cornersInStrip then
				place(obj, bx(corner.X.V - corner.W / 2, corner.Y.V - corner.H / 2, corner.W, corner.H), cw, ch)
			else
				local cx = Gd.X + corner.X.V - scroll.X
				local cy = Gd.Y + corner.Y.V - scroll.Y
				place(obj, bx(cx - corner.W / 2, cy - corner.H / 2, corner.W, corner.H), W, H)
			end
		end
	end
	-- BACK, coins, gems, the empty state (M1)
	-- (offsets are canvas px; BackBtn sits in Left, the bars in Right: their design boxes in canvas px)
	local back = self._g.Back
	local backRest = rest(self, P.Back)
	local leftW = if self._leftBox ~= nil then math.max(self._leftBox.W, 1) else W
	setProp(P.Back, "Position", backRest.P + UDim2.fromScale(back.DX.V / leftW, 0))
	fade(self._backParts, back.A.V, force)
	self:_applyButton(back, t, 1, force)
	local rightH = if self._rightBox ~= nil then math.max(self._rightBox.H, 1) else H
	for _, key in { "Coins", "Gems" } do
		local g = self._g[key]
		local r = rest(self, g.Frame)
		setProp(g.Frame, "Position", r.P + UDim2.fromScale(0, g.DY.V / rightH))
		fade(g.Parts, g.A.V, force)
	end
	for _, b in self._btn do
		if b.Kind == "Plus" or b.Kind == "Shop" then
			self:_applyButton(b, t, 1, force)
		end
	end
	local empty = self._g.Empty
	setVisible(P.Empty, empty.On or empty.A.V > 0.001)
	if P.Empty.Visible then
		local r = rest(self, P.Empty)
		setProp(P.Empty, "Position", r.P + UDim2.fromScale(0, empty.DY.V / H))
		fade(empty.Parts, empty.A.V, force)
	end
	-- the pop-up
	self:_applyPop(t, force)
end

-- a button's scale (press x hover grow x its own pop), turn and halftone (M3, M6)
function Binder._applyButton(self: any, b: any, t: number, popA: number, force: boolean?)
	local s = b.S.V * (1 + 0.05 * b.Hov.V) * pressScale(t - b.PressAt, T.Press.Down.To or 0.94)
	if b.Pose ~= nil then
		setProp(b.Pose, "Scale", math.max(0, s))
	end
	if b.Kind == "Contents" or b.Kind == "Open" then
		local dark = if b.Dark then 1 else 0
		local turn = (T.Select.Turn.To or -2) * b.Sel.V * (1 - dark)
		setProp(b.Obj, "Rotation", turn)
		if b.Texture ~= nil then
			local v = if Motion.Textures ~= false then 1 - 0.25 * clamp01(b.Sel.V) * (1 - dark) * clamp01(popA * b.A.V) else 1
			setProp(b.Texture, "ImageTransparency", v)
		end
		-- (HideUnusable = false) a dark amount; written only on a change, so InventoryFx's grey flick (E5) can run
		if b.Art ~= nil and b.Kind == "Open" and b.DarkApplied ~= b.Dark then
			b.DarkApplied = b.Dark
			b.Art.ImageColor3 = if b.Dark then C.Owned else b.Color
		end
	end
end

-- places `obj` at a box only when the box differs from the one this binder wrote last (not the live value), so an
-- effect that offsets it meanwhile (InventoryFx's Deny shake) is not undone every frame
function Binder._placeOwn(self: any, obj: any, b: any, pw: number, ph: number, force: boolean?)
	local pos, size = udim(b, pw, ph)
	local last = self._own[obj]
	if force or last == nil or last[1] ~= pos or last[2] ~= size then
		self._own[obj] = { pos, size }
		obj.Position = pos
		obj.Size = size
	end
end

function Binder._applyPop(self: any, t: number, force: boolean?)
	local P = self._p
	local pop = self._pop
	local geo = self._geo
	local visible = pop.Open or pop.Closing
	setVisible(P.Popup, visible)
	setVisible(self._catcher, pop.Open)
	if not visible then
		return
	end
	local W, H = geo.Canvas.W, geo.Canvas.H
	local popRest = rest(self, P.Popup)
	setProp(P.Popup, "Position", popRest.P + UDim2.fromScale(pop.DX.V / W, pop.DY.V / H))
	if P.PopPose ~= nil then
		setProp(P.PopPose, "Scale", math.max(0, pop.S.V))
	end
	local a = pop.A.V
	local pw, ph = self._popPx.X, self._popPx.Y
	local k = self._boxK
	fade(self._popBody, a, force)
	-- title, owned, the crate (the list crossfades with them)
	local show = clamp01(pop.Show.V)
	local tr = rest(self, P.Title)
	setProp(P.Title, "Position", tr.P + UDim2.fromScale(0, pop.TitleDY.V * k / ph))
	fade(self._popTitle, a * pop.TitleA.V, force)
	local orr = rest(self, P.Owned)
	-- the count sits OWNED_DROP Popup px lower, under its picture (2026-11-05)
	setProp(P.Owned, "Position", orr.P + UDim2.fromScale(0, (pop.OwnedDY.V * k + OWNED_DROP) / ph))
	local ownedPop = 1 + popAt(pop.OwnedPopSpec or T.Return.OwnedPop, t - pop.OwnedPopAt)
	setProp(P.Owned, "Size", UDim2.new(orr.S.X.Scale * ownedPop, orr.S.X.Offset, orr.S.Y.Scale * ownedPop, orr.S.Y.Offset))
	fade(self._popOwnedParts, a * pop.OwnedA.V * show, force)
	local ar = rest(self, P.Art)
	local fit = pop.ArtFit or 1
	local artS = pop.ArtS.V * fit
	setProp(P.Art, "Size", UDim2.new(ar.S.X.Scale * artS, ar.S.X.Offset, ar.S.Y.Scale * artS, ar.S.Y.Offset))
	-- a picture drawn smaller keeps its top edge: its centre moves up by half of what it lost (AnchorPoint 0.5, 0.5)
	setProp(P.Art, "Position", ar.P - UDim2.new(0, 0, ar.S.Y.Scale * (1 - fit) / 2, ar.S.Y.Offset * (1 - fit) / 2))
	fade(self._popArt, a * pop.ArtA.V * show, force)
	-- the odds list (M7)
	local listOn = false
	for j, row in P.Rows do
		local r = pop.Rows[j]
		local ra = if r.Used then r.A.V else 0
		if ra > 0.001 then
			listOn = true
		end
		setVisible(row, ra > 0.001)
		if ra > 0.001 then
			local rr = rest(self, row)
			setProp(row, "Position", rr.P + UDim2.fromScale(0, r.DY.V * k / ph))
			local fill = find(row, "Track.Fill")
			if fill ~= nil then
				local share = r.Share * clamp01(r.Fill.V)
				local fr = rest(self, fill)
				setProp(fill, "Size", UDim2.new(share, 0, fr.S.Y.Scale, fr.S.Y.Offset))
				setProp(fill, "Position", UDim2.new(share / 2, 0, fr.P.Y.Scale, fr.P.Y.Offset))
			end
		end
		fade(self._popRows[j], a * ra, force)
	end
	setVisible(P.List, listOn)
	-- the row: CONTENTS / Desc, the amounts (popupRow's Box px, x the Box's scale in the frame)
	local row = pop.Row
	local contents = self._btn[P.Contents]
	local first = if row ~= nil then (row.Contents or row.Desc) else nil
	-- a row box (Box px, left edge at x) in the Popup frame, scaled `s` about its centre
	local function placeRowBox(obj: any, x: number, box: any, s: number?)
		local sc = s or 1
		local w, h = box.W * k * sc, box.H * k * sc
		local cx = self._boxOff.X + (x + box.W / 2) * k
		local cy = self._boxOff.Y + (box.Y + box.H / 2) * k
		self:_placeOwn(obj, bx(cx - w / 2, cy - h / 2, w, h), pw, ph, force)
	end
	if first ~= nil and contents.Shown then
		placeRowBox(P.Contents, contents.X.V, first)
	end
	setVisible(P.Contents, contents.Shown or contents.A.V > 0.001)
	fade(contents.Body, a * contents.A.V, force)
	fade(contents.LabelParts, a * contents.A.V, force)
	self:_applyButton(contents, t, a, force)
	-- a consumable's description where CONTENTS is (D3): it rides CONTENTS' spot and pops in (0.8 -> 1)
	local isDesc = pop.Kind ~= nil and pop.Kind ~= "Crate"
	setVisible(P.Desc, isDesc and pop.DescA.V > 0.001)
	if isDesc then
		if first ~= nil then
			placeRowBox(P.Desc, contents.X.V, first, math.max(0, pop.DescS.V))
		end
		fade(self._popDesc, a * pop.DescA.V, force)
	end
	for j, b in self._openBtns do
		local box = if row ~= nil then row.Open[j] else nil
		local on = b.Shown or b.A.V > 0.001
		setVisible(b.Obj, on)
		if on then
			if box ~= nil then
				placeRowBox(b.Obj, b.X.V, box)
			elseif b.Box ~= nil then
				placeRowBox(b.Obj, b.X.V, b.Box)
			end
			if box ~= nil then
				b.Box = box
			end
			fade(b.Body, a * b.A.V, force)
			if not b.Wait then
				fade(b.LabelParts, a * b.A.V, force)
			end
			self:_applyButton(b, t, a, force)
		end
	end
	self:_applyButton(self._btn[P.Close], t, a, force)
	if P.Notice ~= nil then
		setVisible(P.Notice, pop.NoticeA.V > 0.001)
		fade(self._popNotice, a * pop.NoticeA.V, force)
	end
end

------------------------------------------------------------------------------------------------
-- Geometry lookups
------------------------------------------------------------------------------------------------

-- a card's centre in canvas px (with its slide, the grid's place and scroll)
function Binder._cardCentre(self: any, rec: any): Vector2
	local geo = self._geo
	local k = rec.K or 1
	local x = geo.Grid.X + rec.X.V + CARD_W * k / 2 - self._scroll.X
	local y = geo.Grid.Y + rec.Y.V + CARD_H * k / 2 - self._scroll.Y
	return Vector2.new(x, y)
end

------------------------------------------------------------------------------------------------
-- Test hooks (specs, previews): exactly what a click / a hover does; false for a hidden or unusable part
------------------------------------------------------------------------------------------------

function Binder._press(self: any, name: string): boolean
	local P = self._p
	local pop = self._pop
	if string.sub(name, 1, 5) == "Card_" then
		local rec = self._cards[string.sub(name, 6)]
		if rec == nil or rec.Leaving or rec.Gone or pop.Open then
			return false
		end
		self:_cardClick(rec)
		return true
	elseif name == "Contents" then
		return self:_contents()
	elseif string.sub(name, 1, 4) == "Open" then
		local j = tonumber(string.sub(name, 5))
		if j == nil or self._openBtns[j] == nil then
			return false
		end
		return self:_amount(j)
	elseif name == "Close" then
		if not pop.Open then
			return false
		end
		self:_closePop("X")
		return true
	elseif name == "Outside" then
		if not pop.Open then
			return false
		end
		self:_closePop("Outside")
		return true
	elseif name == "Back" then
		if pop.Open then
			return false -- the catcher covers it: a tap there is "Outside"
		end
		return self:_back()
	elseif name == "CoinsPlus" or name == "GemsPlus" then
		local cur = if name == "CoinsPlus" then P.Coins else P.Gems
		local b = if cur.Plus ~= nil then self._btn[cur.Plus] else nil
		if b == nil or pop.Open then
			return false
		end
		self:_soon(b)
		return true
	elseif name == "Shop" then
		local b = if P.Shop ~= nil then self._btn[P.Shop] else nil
		if b == nil or not self._g.Empty.On or pop.Open then
			return false
		end
		self:_soon(b)
		return true
	end
	return false
end

function Binder._hover(self: any, name: string, on: boolean): boolean
	local P = self._p
	if string.sub(name, 1, 5) == "Card_" then
		local rec = self._cards[string.sub(name, 6)]
		if rec == nil or rec.Leaving then
			return false
		end
		rec.Hover = on
		self:_cardLook(rec)
		return true
	end
	local obj = if name == "Contents" then P.Contents
		elseif string.sub(name, 1, 4) == "Open" then P.Open[tonumber(string.sub(name, 5)) or 0]
		elseif name == "Close" then P.Close
		elseif name == "Back" then P.Back
		elseif name == "CoinsPlus" then P.Coins.Plus
		elseif name == "GemsPlus" then P.Gems.Plus
		elseif name == "Shop" then P.Shop
		else nil
	local b = if obj ~= nil then self._btn[obj] else nil
	if b == nil or (b.Kind == "Open" or b.Kind == "Contents") and not (self._pop.Open and b.Shown) then
		return false
	end
	b.Hover = on
	self:_btnLook(b)
	return true
end

------------------------------------------------------------------------------------------------
-- Inspect / Destroy
------------------------------------------------------------------------------------------------

local function boxOf(b: any): any
	if b == nil then
		return nil
	end
	return { X = b.X, Y = b.Y, W = b.W, H = b.H }
end

function Binder.Inspect(self: any): { [string]: any }
	local P = self._p
	local pop = self._pop
	local geo = self._geo
	local cards = {}
	for i, id in self._order do
		local rec = self._cards[id]
		if rec ~= nil then
			local k = rec.K or 1
			table.insert(cards, {
				Id = id,
				Count = if rec.CountLabel ~= nil then rec.CountLabel.Text else nil,
				Shown = rec.Shown,
				Color = rec.Color.Name,
				Shine = rec.Shine ~= nil,
				Name = if rec.Name ~= nil then rec.Name.Text else nil,
				Subtitle = if rec.Sub ~= nil then rec.Sub.Text else nil,
				Slot = i - 1,
				Box = {
					X = geo.Grid.X + rec.X.V,
					Y = geo.Grid.Y + rec.Y.V,
					W = CARD_W * k,
					H = CARD_H * k,
				},
				Alpha = rec.A.V,
				Scale = if rec.Pose ~= nil then rec.Pose.Scale else nil,
				Selected = rec.Sel.B > 0.5,
				Gone = rec.Gone,
			})
		end
	end
	local leaving = 0
	for _, rec in self._cards do
		if rec.Leaving then
			leaving += 1
		end
	end
	local amounts = {}
	for _, b in self._openBtns do
		if b.Shown then
			table.insert(amounts, {
				Text = if b.Label ~= nil then b.Label.Text else "",
				Amount = b.Amount,
				Dark = b.Dark,
				Selected = b.Sel.B > 0.5,
				Waiting = b.Wait,
				X = b.X.B,
			})
		end
	end
	local rows = {}
	for j, row in P.Rows do
		local r = pop.Rows[j]
		if r.Used then
			table.insert(rows, {
				Tier = find(row, "Tier") and find(row, "Tier").Text or nil,
				Skins = find(row, "Skins") and find(row, "Skins").Text or nil,
				Chance = find(row, "Chance") and find(row, "Chance").Text or nil,
				Share = r.Share,
				Shown = row.Visible,
			})
		end
	end
	local contents = self._btn[P.Contents]
	local inkCount = self:_call(self._ink, "Count")
	local fxCount = self:_call(self._fx, "Count")
	local focus = GuiService.SelectedObject
	return {
		Design = "Final",
		Version = InventoryScreenFinal.Version,
		Mode = self._mode,
		Device = self:_deviceNow(),
		Input = self._inputKind,
		Canvas = if geo ~= nil then { W = geo.Canvas.W, H = geo.Canvas.H } else nil,
		Grid = if geo ~= nil
			then { Axis = geo.Grid.Axis, ContentW = geo.Grid.ContentW, ContentH = geo.Grid.ContentH, MaxScroll = geo.Grid.MaxScroll }
			else nil,
		Cards = cards,
		Order = table.clone(self._order),
		Leaving = leaving,
		Corners = (function()
			local out = {}
			for j, c in self._corners do
				out[j] = { Shown = c.Shown, X = c.X.B, Y = c.Y.B, InStrip = self._cornersInStrip == true }
			end
			return out
		end)(),
		Popup = {
			Open = pop.Open,
			Closing = pop.Closing,
			Visible = P.Popup.Visible,
			Item = pop.Item,
			Kind = pop.Kind,
			Title = P.Title.Text,
			Owned = P.Owned.Text,
			Amounts = amounts,
			ContentsShown = contents.Shown,
			Contents = pop.ListOn,
			Rows = rows,
			Desc = if pop.Kind ~= nil and pop.Kind ~= "Crate"
				then { find(P.Desc, "Line1") and find(P.Desc, "Line1").Text or "", find(P.Desc, "Line2") and find(P.Desc, "Line2").Text or "" }
				else nil,
			Notice = if P.Notice ~= nil and pop.NoticeA.B > 0 then P.Notice.Text else nil,
			Scale = pop.S.V,
			Alpha = pop.A.V,
			BoxMeasured = boxOf(self._boxMeasured),
		},
		Catcher = self._catcher.Visible,
		Empty = if self._g.Empty.On
			then {
				Title = find(P.Empty, "Title") and find(P.Empty, "Title").Text or nil,
				Sub = find(P.Empty, "Sub") and find(P.Empty, "Sub").Text or nil,
				Shop = P.Shop ~= nil,
			}
			else nil,
		Coins = P.Coins.Amount.Text,
		Gems = P.Gems.Amount.Text,
		CoinsShown = self._coinsShown,
		Busy = self._busy,
		Sending = if self._sending ~= nil then self._sending.Kind elseif self._use ~= nil then "Use" else nil,
		Use = if self._use ~= nil then { Id = self._use.Id, N = self._use.N, Done = self._use.Done, Sent = self._use.Sent } else nil,
		Focus = if focus ~= nil and focus:IsDescendantOf(self._root) then focus.Name else nil,
		Pad = if self._pad ~= nil then self:_call(self._pad, "Inspect") else nil,
		Moment = self._moment,
		MomentAge = self._k.t - self._momentAt,
		Entered = self._entered,
		ResetPending = self._resetPending,
		Closing = self._closing,
		Ink = { Real = self._inkReal, Count = inkCount },
		Fx = { Real = getmetatable(self._fx) ~= LocalFx, Count = fxCount },
		Helpers = {
			Layout = LayoutModule ~= nil,
			Pad = self._pad ~= nil,
			Ink = self._inkReal,
			Fx = getmetatable(self._fx) ~= LocalFx,
			Model = type(InventoryModel.finalColor) == "function",
		},
		Moving = (function()
			local n = 0
			for _ in self._k.live do
				n += 1
			end
			return n
		end)(),
		ScreenHidden = (function()
			local screen = self.Gui:FindFirstChild("Screen")
			local minimal = self.Gui:FindFirstChild("Minimal")
			return (screen == nil or not screen.Visible) and (minimal == nil or not minimal.Visible)
		end)(),
		BoardScale = self._boardS.V,
		Clock = self._k.t,
	}
end

function Binder.Destroy(self: any)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, c in self._conns do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(self._conns)
	table.clear(self._after)
	for _, method in { "Destroy" } do
		self:_call(self._ink, method)
		self:_call(self._fx, method)
		self:_call(self._pad, method)
	end
	for _, rec in self._cards do
		if rec.Card.Parent ~= nil then
			rec.Card:Destroy()
		end
	end
	table.clear(self._cards)
	-- the template as it was: transparencies, boxes, words, z-order
	for _, list in {
		self._popBody, self._popTitle, self._popArt, self._popOwnedParts, self._popDesc, self._popNotice,
		self._backParts, self._coinParts, self._gemParts, self._emptyParts,
	} do
		restoreParts(list)
	end
	for _, list in self._popRows do
		restoreParts(list)
	end
	for _, pair in self._btnParts do
		restoreParts(pair[1])
		restoreParts(pair[2])
	end
	for _, d in self._root:GetDescendants() do
		if d:GetAttribute(RUNTIME) == true then
			d:Destroy()
		end
	end
	for obj, s in self._snap do
		if obj.Parent ~= nil then
			obj.Position, obj.Size, obj.Rotation, obj.Visible, obj.ZIndex = s[1], s[2], s[3], s[4], s[5]
		end
	end
	for label, text in self._snapText do
		if label.Parent ~= nil then
			label.Text = text
		end
	end
	for obj, z in self._zWas do
		if obj.Parent ~= nil then
			obj.ZIndex = z
		end
	end
	if self._aspect ~= nil and self._aspectWas ~= nil then
		self._aspect.AspectRatio = self._aspectWas
	end
	local g = self._gridWas
	local grid = self._p.Grid
	grid.CanvasSize, grid.ScrollingDirection, grid.ScrollBarThickness, grid.ScrollingEnabled = g[1], g[2], g[3], g[4]
	if self._p.FlyLayer ~= nil then
		self._p.FlyLayer:SetAttribute("DesignHeight", self._flyHeightWas)
	end
	if self._root.Parent ~= nil then
		self._root.Visible = false
	end
	for look, visible in self._oldLooks do
		if look.Parent ~= nil then
			look.Visible = visible
		end
	end
end

return table.freeze(InventoryScreenFinal)
