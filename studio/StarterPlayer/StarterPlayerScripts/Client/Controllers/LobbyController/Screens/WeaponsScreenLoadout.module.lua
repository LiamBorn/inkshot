--!strict
--[[
	WeaponsScreenLoadout — the binder of the Figma WEAPONS frame (Splatoon UI › NewInkShot 2214:918, GROUP "Teleporting"
	2214:919), the lobby's Weapons screen since 2026-11-17. Plan: reference/weapon_loadout_plan/PLAN.md (every ★ D1-D23;
	the ink splats removed 11-17 at the user's request); record: reference/weapon_loadout_plan/build/CHANGES.md.

	Bound by the dispatcher LobbyController.Screens.WeaponsScreen when the gui attribute Design == "Loadout" and the
	ScreenGui holds Screen.Board.Templates (rollback: build/rollback.lua puts the FinalWeapons template back; no code
	change). Same API as WeaponsScreenFinal:
	  new(gui, ctx, actions) -> binder:Refresh(view) / PlayIntro() / SetCategory(name) / CycleTab(dir) / ShowSkins(itemId) /
	  Select(itemId, skinId?) / GetSelection() / SetCurrency(coins, gems?) / Step(dt) / Notice(text, kind) /
	  SetInkColor(color) / HandleBack() / GetDefault() / Inspect() / Destroy(), the field .Preview (the 3-D gun's
	  WeaponPreview), test hooks _press(name) / _pick(key) / _hover(name, on) / _mode(mode?), Design = "Loadout";
	  WeaponsScreenLoadout.refs(gui).

	What it does (PLAN §4-§6):
	  tabs 1-4 = the profile's four loadouts (actions.SelectLoadout; LT / RT on a pad)
	  3 slots = the loadout's PRIMARY / SECONDARY / UTILITY (the match hotbar 1 / 2 / 3); the open slot wears your slanted
	    white + gold look; LB / RB (Q / E) step through them (CycleTab)
	  rows = the open slot's guns in their rarity colours (owned first), the gun's silhouette, a padlock while not owned, the
	    green check on the one in the loadout; the selected row = your white card with the yellow outline
	  the info panel = the name, the game's description, the mastery ring (kills to the next passive tier 10 / 50 / 150; the
	    number = tiers reached), DAMAGE / Ammo / Range / Fire Rate / Reload Time counting up, and the action button:
	    EQUIP (green, actions.Equip, shown at once) / EQUIPPED (inert) / BUY <price> (yellow, actions.Buy armed + sent; a
	    shake and "Not enough coins" when short) / in SKINS: WEAR / WORN / IN CRATES
	  SKINS (Y) = the gun's looks in the same rows (actions.WearSkin); CHARMS / WRAPS = a SOON! bubble (no such items yet)
	  FAVORITE = the star on the title card (owned guns); PREVIEW = the Test Range (actions.Preview)
	  the 3-D gun (LoadoutStage), the blurred lobby (Lighting.WeaponsBlur 0 -> 12) under a navy scrim, the server line
	  open (M1) at the SPAWN wipe's reveal; close (M11: X, B, Backspace) folds the rows, fades, then actions.Back
	No ink anywhere (the user, 2026-11-17: "Remove the ink splats within the plan"); no coins pill (removed from the frame).
	Every motion runs on this binder's own clock (WeaponLoadoutMotion, stepped by :Step): deterministic; specs finish it
	with :Step(5). Hover / press scaling and the pad focus ring are UiFx's (rows +3 %, slots +5 %, tabs and buttons +6 %,
	press -6 %). Device layouts: WeaponLoadoutLayout. Runtime parts carry WLRuntime = true and go with :Destroy(), which
	also puts the template back as drawn.
]]

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local LobbyController = script.Parent.Parent
local Client = LobbyController.Parent.Parent
local Motion = require(LobbyController.WeaponLoadoutMotion) :: any
local Model = require(LobbyController.WeaponLoadoutModel) :: any
local FinalModel = require(LobbyController.WeaponsFinalModel) :: any
local WeaponsModel = require(LobbyController.WeaponsModel) :: any
local LayoutModule = require(LobbyController.WeaponLoadoutLayout) :: any
local LoadoutStage = require(LobbyController.LoadoutStage) :: any

local Binder = {}
Binder.Design = "Loadout"
Binder.RuntimeAttribute = "WLRuntime"
Binder.WornHold = 5 -- seconds a worn skin shows before the profile must agree
Binder.FavoriteHold = 3
Binder.SendTimeout = 4
Binder.BlurName = "WeaponsBlur"
Binder.Views = table.freeze({ "Guns", "Skins" })

local RUNTIME = Binder.RuntimeAttribute
local T = Motion.T
local WHITE = Color3.new(1, 1, 1)
local C = table.freeze({
	RowName = Color3.fromHex("A8A9B3"), -- a locked gun's name (your Row2)
	TabOpen = WHITE,
	TabOpenNumber = Color3.fromHex("2B3352"),
	TabOpenShadow = Color3.fromRGB(140, 152, 184),
	TabClosed = Color3.fromHex("100C18"),
	TabClosedNumber = WHITE,
	TabClosedShadow = Color3.fromRGB(90, 90, 106),
})

local function spec(time: number, style: string, dir: string): any
	return table.freeze({ Time = time, Style = (Enum.EasingStyle :: any)[style], Dir = (Enum.EasingDirection :: any)[dir] })
end
-- the plan's smaller moves (PLAN §5), beside WeaponLoadoutMotion.T
local S = table.freeze({
	NameOut = spec(0.07, "Quad", "In"), -- M6 the name roll (0.16 in all)
	NameIn = spec(0.12, "Cubic", "Out"),
	HeaderOut = spec(0.09, "Quad", "In"), -- M3 the header roll
	HeaderIn = spec(0.14, "Cubic", "Out"),
	ActionOut = spec(0.06, "Quad", "In"), -- M7 the action label roll
	ActionIn = spec(0.12, "Cubic", "Out"),
	Fold = spec(0.09, "Quad", "In"), -- M2 / M3 rows and slots fold out
	StageOut = spec(0.06, "Quad", "In"), -- M6 the old gun shrinks
	Underline = spec(0.18, "Cubic", "Out"), -- M1
	Header = spec(0.15, "Cubic", "Out"),
	Divider = spec(0.20, "Cubic", "Out"),
	Card = spec(0.16, "Cubic", "Out"),
	Pop = spec(0.18, "Back", "Out"), -- locks
	Check = spec(0.24, "Back", "Out"),
	Mastery = spec(0.15, "Quad", "Out"),
})
local SHORT_TOAST = 1.6
-- (2026-11-22) PREVIEW is switched off for now: the button stays drawn but does nothing. Flip to true to bring it back.
local PREVIEW_ENABLED = false

------------------------------------------------------------------------------------------------
-- helpers
------------------------------------------------------------------------------------------------

local function find(root: Instance?, path: string): Instance?
	local node = root
	for _, part in string.split(path, ".") do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(part)
	end
	return node
end

local function need(root: Instance?, path: string): any
	local found = find(root, path)
	if found == nil then
		error(string.format("[WeaponsScreenLoadout] the template has no %s.%s", if root ~= nil then root:GetFullName() else "?", path), 2)
	end
	return found
end

local function mark(object: Instance)
	object:SetAttribute(RUNTIME, true)
end

local warned: { [string]: boolean } = {}
local function warnOnce(message: string)
	if not warned[message] then
		warned[message] = true
		warn("[WeaponsScreenLoadout] " .. message)
	end
end

local function safe(fn: any, ...: any): any
	if type(fn) ~= "function" then
		return nil
	end
	local ok, value = pcall(fn, ...)
	if not ok then
		warnOnce(tostring(value))
		return nil
	end
	return value
end

-- a TextLabel, or a Frame holding the importer's "Text" + "Shadow" copies
local function setText(target: Instance?, text: string)
	if target == nil then
		return
	end
	if target:IsA("TextLabel") then
		if target.Text ~= text then
			target.Text = text
		end
		if target.Name == "Text" and target.Parent ~= nil then
			local copy = target.Parent:FindFirstChild("Shadow")
			if copy ~= nil and copy:IsA("TextLabel") and copy.Text ~= text then
				copy.Text = text
			end
		end
		return
	end
	for _, name in { "Text", "Shadow" } do
		local child = target:FindFirstChild(name)
		if child ~= nil and child:IsA("TextLabel") and child.Text ~= text then
			child.Text = text
		end
	end
end

local function textOf(target: Instance?): string
	if target == nil then
		return ""
	end
	if target:IsA("TextLabel") then
		return target.Text
	end
	local child = target:FindFirstChild("Text")
	return if child ~= nil and child:IsA("TextLabel") then child.Text else ""
end

local function labelColor(frame: Instance, color: Color3)
	local text = frame:FindFirstChild("Text")
	if text ~= nil and text:IsA("TextLabel") then
		text.TextColor3 = color
	end
end

local function fmtNum(v: number, decimals: number, commas: boolean): string
	if decimals > 0 then
		return string.format("%." .. tostring(decimals) .. "f", v)
	end
	local n = math.floor(v + 0.5)
	if commas then
		local ok, text = pcall(FinalModel.fmt, n)
		if ok and type(text) == "string" then
			return text
		end
	end
	return tostring(n)
end

local function decimalsOf(text: string): number
	local frac = string.match(text, "^%d+%.(%d+)")
	return if frac ~= nil then #frac else 0
end

------------------------------------------------------------------------------------------------
-- refs
------------------------------------------------------------------------------------------------

function Binder.refs(gui: ScreenGui): { [string]: any }
	local screen = need(gui, "Screen")
	local board = need(screen, "Board")
	local P: any = { Gui = gui, Screen = screen, Board = board, Scrim = need(screen, "Scrim") }
	P.Title = need(board, "Heading.Title")
	P.Underline = need(board, "Heading.Underline")
	P.Close = need(board, "CloseBtn")
	P.Status = need(board, "Status")
	P.StatusRegion = need(board, "Status.Region")
	P.StatusPing = need(board, "Status.Ping")
	P.StatusFps = need(board, "Status.FPS")
	P.StatusVersion = need(board, "Status.Version")
	P.Tabs = {}
	for i = 1, 4 do
		local button = need(board, "Tabs.Tab" .. i)
		P.Tabs[i] = { Button = button, Plate = need(button, "Tab"), Number = need(button, "Number") }
	end
	P.Slots = {}
	for i = 1, 3 do
		local button = need(board, "Slots.Slot" .. i)
		P.Slots[i] = {
			Button = button,
			Pic = need(button, "Pic"),
			Static = need(button, "Pic.Static"),
			Rest = need(button, "Rest"),
			Sel = need(button, "Sel"),
			RestStrip = need(button, "RestStrip"),
			SelStrip = need(button, "SelStrip"),
		}
	end
	P.List = need(board, "List")
	P.Header = need(board, "List.Header")
	P.HeaderLabel = need(board, "List.Header.Label")
	P.Divider = need(board, "List.Divider")
	P.Rows = need(board, "List.Rows")
	P.Templates = need(board, "Templates")
	P.RowTemplate = need(board, "Templates.Row")
	P.Info = need(board, "Info")
	P.TitleCard = need(board, "Info.TitleCard")
	P.Name = need(board, "Info.TitleCard.WeaponName")
	P.Description = need(board, "Info.TitleCard.Description")
	P.Favorite = need(board, "Info.TitleCard.FavoriteBtn")
	P.FavoriteFill = need(board, "Info.TitleCard.FavoriteBtn.Fill")
	P.Mastery = need(board, "Info.Mastery")
	P.Track = need(board, "Info.Mastery.Track")
	P.Arc = need(board, "Info.Mastery.Arc")
	P.ArcHolder = need(board, "Info.Mastery.ArcHolder")
	P.RightHalf = need(board, "Info.Mastery.ArcHolder.RightClip.Half")
	P.LeftHalf = need(board, "Info.Mastery.ArcHolder.LeftClip.Half")
	P.TipHolder = need(board, "Info.Mastery.ArcHolder.TipHolder")
	P.Tip = need(board, "Info.Mastery.ArcHolder.TipHolder.Tip")
	P.Tier = need(board, "Info.Mastery.Tier")
	P.KillsNow = need(board, "Info.Mastery.KillsNow")
	P.KillsGoal = need(board, "Info.Mastery.KillsGoal")
	P.Stat = {}
	for j = 1, 5 do
		local frame = need(board, "Info.Stats.Stat" .. j)
		P.Stat[j] = { Frame = frame, Label = need(frame, "Label"), Value = need(frame, "Value") }
	end
	P.Action = need(board, "Info.ActionBtn")
	P.ActionFace = need(board, "Info.ActionBtn.Face")
	P.ActionLabel = need(board, "Info.ActionBtn.Label")
	P.Bar = need(board, "Bar")
	P.Skins = need(board, "Bar.SkinsBtn")
	P.Charms = need(board, "Bar.CharmsBtn")
	P.Wraps = need(board, "Bar.WrapsBtn")
	P.CharmsSoon = need(board, "Bar.CharmsBtn.Soon")
	P.WrapsSoon = need(board, "Bar.WrapsBtn.Soon")
	P.Stage = need(board, "Stage")
	P.Preview = need(board, "PreviewBtn")
	P.Toast = need(board, "Toast")
	P.ToastLabel = need(board, "Toast.Label")
	return P
end

------------------------------------------------------------------------------------------------
-- the binder
------------------------------------------------------------------------------------------------

function Binder.new(gui: ScreenGui, ctx: any, actions: any): any
	local P = Binder.refs(gui)
	actions = actions or {}
	local self: any = { Gui = gui, Design = Binder.Design, Preview = nil, _p = P }

	local UiFx: any = nil
	pcall(function()
		UiFx = require(Client.UI.UiFx)
	end)
	local ServerStatus: any = nil
	pcall(function()
		local module = find(Client, "Controllers.UIController.MatchHud.Screens.GameplayHUDNew.ServerStatus")
		if module ~= nil and module:IsA("ModuleScript") then
			ServerStatus = require(module)
		end
	end)
	local function playSound(cue: string)
		if UiFx ~= nil and type(UiFx.PlaySound) == "function" then
			pcall(UiFx.PlaySound, cue)
		end
	end

	local destroyed = false
	local connections: { RBXScriptConnection } = {}
	-- the template as drawn: every property this binder changes comes back on Destroy
	local originals: { [Instance]: { [string]: { any } } } = {}
	local function edit(inst: Instance, prop: string, value: any)
		local o = originals[inst]
		if o == nil then
			o = {}
			originals[inst] = o
		end
		if o[prop] == nil then
			o[prop] = { (inst :: any)[prop] }
		end
		if (inst :: any)[prop] ~= value then
			(inst :: any)[prop] = value
		end
	end
	local texts: { [Instance]: string } = {}
	local template: { [Instance]: boolean } = {}
	for _, d in gui:GetDescendants() do
		template[d] = true
		if d:IsA("TextLabel") then
			texts[d] = d.Text
		end
	end

	-- other designs' frames hide while this one is bound
	for _, name in { "Final", "Minimal" } do
		local other = gui:FindFirstChild(name)
		if other ~= nil and other:IsA("GuiObject") then
			edit(other, "Visible", false)
		end
	end
	edit(P.Screen, "Visible", true)
	for i = 1, 3 do
		edit(P.Slots[i].Static, "Visible", false) -- Figma's pictures: the game's own guns come instead
	end
	edit(P.Arc, "Visible", false)
	edit(P.Templates, "Visible", false)
	edit(P.Toast, "Visible", false)
	edit(P.CharmsSoon, "Visible", false)
	edit(P.WrapsSoon, "Visible", false)
	edit(P.FavoriteFill, "Visible", false)

	local layout = LayoutModule.new(P.Board) -- before anything moves
	local m = Motion.new()
	self._m = m

	------------------------------------------------------------------------------------------------
	-- nodes: what moves, scales and fades (Position / Size from a base, a fader per subtree)
	------------------------------------------------------------------------------------------------
	local nodes: { any } = {}
	local screenAlpha = 1
	local function boxSize(inst: Instance?): (number, number)
		if inst == nil then
			return 1920, 1080
		end
		local b = layout:box(inst)
		return math.max(b.w, 1e-3), math.max(b.h, 1e-3)
	end
	local function node(obj: GuiObject, parent: any?, opts: { [string]: any }?): any
		local o = opts or {}
		local pw, ph = o.PW, o.PH
		if pw == nil or ph == nil then
			pw, ph = boxSize(obj.Parent)
		end
		local restA = if o.RestA ~= nil then o.RestA else 1
		local n: any = {
			Obj = obj,
			Parent = parent,
			Key = "n" .. tostring(#nodes + 1) .. ":",
			BasePos = obj.Position,
			BaseSize = obj.Size,
			AuthPos = obj.Position,
			AuthSize = obj.Size,
			BaseRot = obj.Rotation,
			PW = pw,
			PH = ph,
			Dx = 0,
			Dy = 0,
			S = 1,
			Sx = 1,
			A = restA,
			RestA = restA,
			Rot = 0,
			Eff = -1,
			Dirty = true,
			GrowLeft = o.GrowLeft == true,
			Fixed = o.Fixed == true,
		}
		if o.Fade ~= false then
			n.Fader = Motion.fader(obj)
			local p = parent
			while p ~= nil do
				if p.Fader ~= nil then
					p.Fader:forget(obj)
				end
				p = p.Parent
			end
		end
		table.insert(nodes, n)
		return n
	end

	local SET: { [string]: (any, number) -> () } = {}
	for _, field in { "A", "Dx", "Dy", "S", "Sx", "Rot" } do
		SET[field] = function(n: any, v: number)
			n[field] = v
			n.Dirty = true
		end
	end
	local REST: { [string]: number } = { Dx = 0, Dy = 0, S = 1, Sx = 1, Rot = 0 }
	local function tw(n: any, field: string, from: number?, to: number, s: any, delay: number?)
		m:tween(n.Key .. field, n, SET[field], if from ~= nil then from else n[field], to, s, delay)
	end
	local function set(n: any, field: string, v: number)
		m:cancel(n.Key .. field)
		n[field] = v
		n.Dirty = true
	end
	-- from these values back to rest, after the delay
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
			skin = nil
		end
		local shown = slotShown[i]
		if shown ~= nil and shown.Id == id and shown.Skin == skin then
			return false, nil
		end
		local oldId = if shown ~= nil then shown.Id else nil
		slotShown[i] = { Id = id, Skin = skin }
		setPicture(slotPics[i], P.Slots[i].Pic, id, skin, nil, N.Slots[i])
		if animate then
			bump(N.Slots[i], T.Equip.SlotBump, T.Equip.SlotBumpTime)
		end
		return true, oldId
	end

	------------------------------------------------------------------------------------------------
	-- wiring (UiFx: activation, hover / press scale, sounds, the pad ring, touch hit areas)
	------------------------------------------------------------------------------------------------
	local wires: { any } = {}
	local pressers: { [string]: () -> () } = {}
	local function wire(button: GuiButton, fn: () -> (), opts: { [string]: any }?): any
		local o = opts or {}
		local handle: any = nil
		if UiFx ~= nil then
			handle = safe(UiFx.Button, button, {
				HoverScale = o.HoverScale or 1.06,
				PressScale = o.PressScale or 0.94,
				SelectionRing = true,
				Sound = if o.Sound == nil then "UiClick" else o.Sound,
				DripSound = false,
				Drips = false,
			})
		end
		local run = function()
			if not destroyed then
				fn()
			end
		end
		local conns: { any } = {}
		if handle ~= nil and handle.Activated ~= nil then
			table.insert(conns, handle.Activated:Connect(run))
		else
			table.insert(conns, button.Activated:Connect(run))
		end
		local record = { Button = button, Handle = handle, Connections = conns }
		table.insert(wires, record)
		return record
	end

	------------------------------------------------------------------------------------------------
	-- rows
	------------------------------------------------------------------------------------------------
	local pickRow: (any) -> ()
	local selectRow: (any, boolean, boolean) -> ()

	local function layoutRows()
		local R = rowsSpec
		if R == nil then
			return
		end
		local n = shownRows
		local contentH = R.TopPad + R.BottomPad + math.max(n - 1, 0) * R.Pitch + R.RowH
		local effH = math.max(contentH, R.DesignH)
		rowsEffH = effH
		local scrolls = contentH > R.DesignH + 0.5
		local lw = boxSize(P.List)
		edit(P.Rows, "CanvasSize", UDim2.fromScale(R.DesignW / lw, effH / math.max(R.ParentH, 1)))
		edit(P.Rows, "ScrollingEnabled", scrolls)
		edit(P.Rows, "ScrollBarThickness", if scrolls then 6 else 0)
		if not scrolls then
			edit(P.Rows, "CanvasPosition", Vector2.zero)
		end
		for i = 1, n do
			local nd = rowPool[i].Node
			local cy = R.TopPad + (i - 1) * R.Pitch + R.RowH / 2
			nd.BasePos = UDim2.fromScale((R.RowLeft + R.RowW / 2) / R.DesignW, cy / effH)
			nd.BaseSize = UDim2.fromScale(R.RowW / R.DesignW, R.RowH / effH)
			nd.PW, nd.PH = R.DesignW, effH
			nd.Dirty = true
		end
	end

	local function scrollTo(i: number)
		local R = rowsSpec
		if R == nil or not P.Rows.ScrollingEnabled then
			return
		end
		local window = P.Rows.AbsoluteSize.Y
		if window <= 1 then
			return
		end
		local k = window / R.DesignH -- px per design px
		local top = (R.TopPad + (i - 1) * R.Pitch) * k
		local bottom = top + R.RowH * k
		local y = P.Rows.CanvasPosition.Y
		if top - R.TopPad * k < y then
			y = top - R.TopPad * k
		elseif bottom + R.BottomPad * k > y + window then
			y = bottom + R.BottomPad * k - window
		end
		local maxY = math.max(0, rowsEffH * k - window)
		edit(P.Rows, "CanvasPosition", Vector2.new(0, math.clamp(y, 0, maxY)))
	end

	local function makeRow(i: number): any
		local f = P.RowTemplate:Clone()
		f.Name = "Row" .. i
		for _, d in f:GetDescendants() do
			if d.Name == "UiFxHitArea" then
				d:Destroy()
			end
		end
		mark(f)
		f.Visible = false
		f.Parent = P.Rows
		local R = rowsSpec or { RowW = 332.1, RowH = 74.9, DesignW = 456.8, DesignH = 521.2 }
		local r: any = {
			Index = i,
			Frame = f,
			Rest = need(f, "Rest"),
			Sel = need(f, "Sel"),
			Check = need(f, "Check"),
			Fill = need(f, "Rest.Card.Fill"),
			Art = need(f, "Rest.Card.Art"),
			RestLabel = need(f, "Rest.Label"),
			SelLabel = need(f, "Sel.Label"),
			Lock = need(f, "Rest.Lock"),
			SelPicHost = need(f, "Sel.Pic"),
			SelP = 0,
			Selected = false,
		}
		need(f, "Sel.Static").Visible = false
		r.Check.Visible = true
		r.Sel.Visible = false
		r.Rest.Visible = true
		r.Gradient = r.Fill:FindFirstChildOfClass("UIGradient")
		r.Node = node(f, N.List, { PW = R.DesignW, PH = R.DesignH, Fixed = true })
		r.RestN = node(r.Rest, r.Node, { PW = R.RowW, PH = R.RowH, Fixed = true })
		r.SelN = node(r.Sel, r.Node, { PW = R.RowW, PH = R.RowH, Fixed = true })
		r.CheckN = node(r.Check, r.Node, { PW = R.RowW, PH = R.RowH, Fixed = true })
		r.LockN = node(r.Lock, r.RestN, { PW = R.RowW, PH = R.RowH, Fixed = true })
		set(r.CheckN, "S", 0)
		r.SelN.A = 0
		r.ArtPic = safe(LoadoutStage.picture, r.Art, nil, nil)
		wire(f, function()
			pickRow(r)
		end, { HoverScale = 1.03 })
		rowPool[i] = r
		return r
	end

	local function ensureSelPic(r: any)
		if r.SelPic == nil then
			r.SelPic = safe(LoadoutStage.picture, r.SelPicHost, nil, nil)
		end
		if r.SelPic ~= nil and (r.SelPicId ~= r.PicId or r.SelPicSkin ~= r.PicSkin or not r.SelPicSet) then
			r.SelPicId, r.SelPicSkin, r.SelPicSet = r.PicId, r.PicSkin, true
			setPicture(r.SelPic, r.SelPicHost, r.PicId, r.PicSkin, nil, r.SelN)
		end
	end

	local function paintSel(r: any)
		local p = r.SelP
		local a = math.clamp(p, 0, 1)
		r.RestN.A = 1 - a
		r.RestN.Dx = 20.3 * p
		r.RestN.Dirty = true
		r.SelN.A = a
		r.SelN.Dx = -58 * (1 - p)
		r.SelN.Dirty = true
		r.Rest.Visible = a < 0.999
		r.Sel.Visible = a > 0.001
	end
	local function setSelP(r: any, v: number)
		r.SelP = v
		paintSel(r)
	end
	selectRow = function(r: any, on: boolean, instant: boolean)
		local key = "sel" .. r.Index
		if instant then
			m:cancel(key)
			setSelP(r, if on then 1 else 0)
			return
		end
		m:tween(key, r, setSelP, r.SelP, if on then 1 else 0, if on then T.Select.Slide else T.Select.Old)
	end

	-- one row's words, colours, padlock, check and picture; true = it just became yours (the unlock plays)
	local function fillRow(r: any, entry: any, kind: string, animate: boolean): boolean
		local key = keyOf(entry, kind)
		local same = r.Key == key and r.Kind == kind
		r.Entry, r.Kind, r.Key = entry, kind, key
		local colors = Model.rarityColors(entry.Rarity)
		if r.Gradient ~= nil then
			r.Gradient.Color = ColorSequence.new(colors.Top, colors.Bottom)
		end
		local name = if kind == "Skin" then Model.skinTitle(entry) else Model.rowName(entry.Id, ctx)
		setText(r.RestLabel, name)
		setText(r.SelLabel, name)
		local locked = if kind == "Skin" then entry.Owned ~= true else entry.Locked == true
		local unlocking = animate and same and kind == "Item" and r.Locked == true and not locked
		r.Locked = locked
		if not unlocking then
			labelColor(r.RestLabel, if locked then C.RowName else WHITE)
			r.Lock.Visible = locked
			set(r.LockN, "S", 1)
			set(r.LockN, "Dy", 0)
			set(r.LockN, "A", 1)
		end
		local equipped = if kind == "Skin" then entry.Worn == true else entry.InLoadout == true
		if animate and same then
			-- M8: the check leaves the old row and pops on the new one
			if equipped and not r.Equipped then
				set(r.CheckN, "S", 0)
				tw(r.CheckN, "S", 0, 1, T.Equip.CheckIn, T.Equip.CheckDelay)
			elseif r.Equipped and not equipped then
				tw(r.CheckN, "S", r.CheckN.S, 0, T.Equip.CheckOut)
			end
		else
			set(r.CheckN, "S", if equipped then 1 else 0)
		end
		r.Equipped = equipped
		local id = if kind == "Skin" then (if gun ~= nil then gun.Id else nil) else entry.Id
		local skin = if kind == "Skin" then entry.SkinId else wornOf(entry.Id)
		if skin == Model.DefaultSkin then
			skin = nil
		end
		if r.PicId ~= id or r.PicSkin ~= skin or r.PicTint ~= colors.Bottom or not r.PicSet then
			r.PicId, r.PicSkin, r.PicTint, r.PicSet = id, skin, colors.Bottom, true
			setPicture(r.ArtPic, r.Art, id, skin, colors.Bottom, r.RestN)
		end
		if r.Selected then
			ensureSelPic(r)
		end
		return unlocking
	end

	local function setRows(l: { any }, kind: string)
		for i, entry in l do
			local r = rowPool[i] or makeRow(i)
			r.Frame.Visible = true
			fillRow(r, entry, kind, false)
		end
		for i = #l + 1, #rowPool do
			local r = rowPool[i]
			r.Frame.Visible = false
			r.Selected = false
			selectRow(r, false, true)
		end
		shownRows = #l
		listKind = kind
		layoutRows()
	end

	-- M9: the padlock pops off, the name turns white, then the toast
	local function unlockRow(r: any)
		lastUnlockAt = m.t
		local B = T.Buy
		r.Lock.Visible = true
		set(r.LockN, "S", 1)
		set(r.LockN, "Dy", 0)
		set(r.LockN, "A", 1)
		tw(r.LockN, "S", 1, B.LockTo, B.Lock, B.LockDelay)
		tw(r.LockN, "Dy", 0, B.LockDy, B.Lock, B.LockDelay)
		tw(r.LockN, "A", 1, 0, B.Lock, B.LockDelay)
		m:at(B.LockDelay, function()
			labelColor(r.RestLabel, WHITE)
		end)
		m:at(B.LockDelay + B.Lock.Time, function()
			if not r.Locked then
				r.Lock.Visible = false
				set(r.LockN, "S", 1)
				set(r.LockN, "Dy", 0)
				set(r.LockN, "A", 1)
			end
		end)
		local words = if pendingBought ~= nil then pendingBought.Words else string.upper(FinalModel.name(r.Key, ctx)) .. " IS YOURS"
		pendingBought = nil
		m:cancel("boughtFallback")
		m:at(B.ToastDelay, function()
			toast(words)
		end, "boughtToast")
	end

	------------------------------------------------------------------------------------------------
	-- the info panel (M6 / M7)
	------------------------------------------------------------------------------------------------
	local function setTitle(text: string, animate: boolean)
		if animate and text == nameText then
			return
		end
		nameText = text
		if animate then
			roll(N.Name, function()
				setText(P.Name, text)
			end, S.NameOut, S.NameIn, 58)
		else
			stopRoll(N.Name)
			setText(P.Name, text)
		end
	end
	local function setDescription(text: string, animate: boolean)
		if animate and text == descText then
			return
		end
		descText = text
		setText(P.Description, text)
		if animate then
			tw(N.Desc, "A", 0, 1, T.Select.Fade)
		else
			set(N.Desc, "A", 1)
		end
	end

	local function showMastery(item: any, animate: boolean, delay: number, arcSpec: any, countSpec: any)
		local kills = 0
		if item ~= nil then
			kills = tonumber(item.Kills) or FinalModel.kills(item.Id, data())
		end
		local ms = Model.mastery(kills)
		masteryFor = if item ~= nil then item.Id else nil
		setText(P.Tier, tostring(ms.Tier))
		setText(P.KillsGoal, if ms.Goal ~= nil then FinalModel.fmt(ms.Goal) else "MAX")
		countTo(killsRec, FinalModel.fmt(ms.Now), ms.Now, "", animate, 0, countSpec, delay)
		if animate then
			setArc(nil, 0)
			m:tween("arc", nil, setArc, 0, ms.Frac, arcSpec, delay)
		else
			m:cancel("arc")
			setArc(nil, ms.Frac)
		end
	end

	local function showStats(item: any, animate: boolean, delay: number, s: any, fromOld: boolean)
		statsFor = if item ~= nil then item.Id else nil
		local rows = if item ~= nil then Model.stats(item.Id, data(), ctx) else {}
		for j = 1, 5 do
			local st = rows[j]
			setText(P.Stat[j].Label, if st ~= nil then st.Label else "")
			local value = if st ~= nil then st.Value else "–"
			local number = if st ~= nil then st.Number else nil
			local rec = statRecs[j]
			local from = if fromOld and rec.To ~= nil then rec.V else 0
			local d = delay + (j - 1) * T.Select.CountStagger
			countTo(rec, value, number, if st ~= nil then st.Suffix else "", animate and number ~= nil, from, s, d)
			if animate and number ~= nil and fromOld then
				m:at(d, function()
					bump(N.Values[j], T.Select.Bump, T.Select.BumpTime)
				end)
			end
		end
	end

	local function actionFor(): any
		local item = itemShown()
		if item == nil then
			return { State = "None", Text = "", Color = WHITE, Inert = true }
		end
		if viewName == "Skins" then
			return Model.action("Skins", item, current())
		end
		return Model.action("Guns", item)
	end
	local function refreshAction(animate: boolean)
		local a = table.clone(actionFor())
		local item = itemShown()
		local purchase = if view ~= nil then view.Purchase else nil
		if a.State == "Buy" and type(purchase) == "table" and purchase.Phase == "Pending" and item ~= nil and purchase.ItemId == item.Id then
			a.Inert = true -- sent: the answer is on its way
		end
		local old = actionState
		actionState = a
		edit(P.Action, "Visible", a.State ~= "None")
		if old == nil or not animate then
			stopRoll(N.ActionLabel)
			setText(P.ActionLabel, a.Text)
			m:cancel("actionColor")
			edit(P.ActionFace, "ImageColor3", a.Color)
		else
			if old.Text ~= a.Text then
				roll(N.ActionLabel, function()
					setText(P.ActionLabel, a.Text)
				end, S.ActionOut, S.ActionIn, 30)
			end
			if old.Color ~= a.Color then
				m:tween("actionColor", nil, function(_: any, c: Color3)
					edit(P.ActionFace, "ImageColor3", c)
				end, P.ActionFace.ImageColor3, a.Color, T.Action.Color)
			end
			if old.State ~= a.State then
				bump(N.Action, T.Action.Bump, T.Action.BumpTime)
			end
		end
		if UiFx ~= nil and actionInert ~= a.Inert then
			actionInert = a.Inert
			safe(UiFx.Button, P.Action, { HoverScale = if a.Inert then 1 else 1.06, PressScale = if a.Inert then 1 else 0.94 })
		end
	end

	local function refreshFavorite()
		local item = itemShown()
		local shown = item ~= nil and viewName == "Guns" and item.Owned == true
		edit(P.Favorite, "Visible", shown)
		favLit = shown and favoriteOf(item.Id)
		edit(P.FavoriteFill, "Visible", favLit)
	end

	local function showStage(how: string)
		local item = itemShown()
		local id: string?, skin: string? = nil, nil
		local state: any = { Kind = "Gun" }
		if item ~= nil then
			id = item.Id
			if viewName == "Skins" then
				local e = current()
				skin = if e ~= nil then e.SkinId else nil
			else
				skin = wornOf(item.Id)
			end
			if skin == Model.DefaultSkin then
				skin = nil
			end
			state = { Locked = false, Soon = false, Kind = FinalModel.kindOf(item.Id, ctx) }
		end
		if stageShown.Id == id and stageShown.Skin == skin then
			return
		end
		stageShown.Id, stageShown.Skin = id, skin
		safe(function()
			stage:Show(id, skin, state, how)
		end)
		self.Preview = stage.Preview
		for _, d in P.Stage:GetChildren() do
			if not template[d] and d:GetAttribute(RUNTIME) == nil then
				mark(d)
			end
		end
		if how == "Swap" then
			tw(N.Stage, "S", N.Stage.S, 0.9, S.StageOut)
			m:at(S.StageOut.Time, function()
				set(N.Stage, "S", T.Open.GunFrom)
				set(N.Stage, "Rot", -6)
				tw(N.Stage, "S", T.Open.GunFrom, 1, T.Open.Gun)
				tw(N.Stage, "Rot", -6, 0, T.Open.Gun)
			end, "stageIn")
		end
	end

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

	local function showInfo(animate: boolean)
		local item = itemShown()
		if item == nil then
			setTitle("", false)
			setDescription("", false)
			showMastery(nil, false, 0, T.Select.Arc, T.Select.Count)
			showStats(nil, false, 0, T.Select.Count, false)
		else
			local entry = current()
			if viewName == "Skins" then
				setTitle(Model.skinTitle(entry), animate)
				setDescription(Model.skinLine(entry, FinalModel.name(item.Id, ctx)), animate)
			else
				setTitle(Model.title(item.Id, ctx), animate)
				setDescription(Model.description(item.Id), animate)
			end
			if masteryFor ~= item.Id or not animate then
				showMastery(item, animate, 0, T.Select.Arc, T.Select.Count)
			end
			if statsFor ~= item.Id or not animate then
				showStats(item, animate, 0, T.Select.Count, true)
			end
		end
		refreshAction(animate)
		refreshFavorite()
		showStage(if animate then "Swap" else "Instant")
		if item ~= nil and viewName == "Guns" then
			local id = item.Id
			m:at(0.05, function()
				markSeen(id)
			end, "seen")
		end
	end

	------------------------------------------------------------------------------------------------
	-- the pad graph (PLAN §6)
	------------------------------------------------------------------------------------------------
	local function linkGraph()
		local shown: { GuiObject } = {}
		for i = 1, shownRows do
			shown[i] = rowPool[i].Frame
		end
		local selRow = shown[sel] or shown[1]
		local openSlotButton = P.Slots[slot].Button
		local openTab = P.Tabs[loadoutIndex].Button
		for i, f in shown do
			f.NextSelectionUp = if i > 1 then shown[i - 1] else openSlotButton
			f.NextSelectionDown = if i < #shown then shown[i + 1] else P.Skins
			f.NextSelectionRight = P.Preview
		end
		for i = 1, 3 do
			local b = P.Slots[i].Button
			edit(b, "NextSelectionLeft", if i > 1 then P.Slots[i - 1].Button else nil)
			edit(b, "NextSelectionRight", if i < 3 then P.Slots[i + 1].Button else P.Preview)
			edit(b, "NextSelectionUp", openTab)
			edit(b, "NextSelectionDown", selRow or P.Skins)
		end
		for i = 1, 4 do
			local b = P.Tabs[i].Button
			edit(b, "NextSelectionLeft", if i > 1 then P.Tabs[i - 1].Button else nil)
			edit(b, "NextSelectionRight", if i < 4 then P.Tabs[i + 1].Button else P.Close)
			edit(b, "NextSelectionDown", openSlotButton)
		end
		local favShown = P.Favorite.Visible
		edit(P.Preview, "NextSelectionLeft", selRow or openSlotButton)
		edit(P.Preview, "NextSelectionRight", P.Action)
		edit(P.Preview, "NextSelectionDown", P.Charms)
		edit(P.Preview, "NextSelectionUp", if favShown then P.Favorite else P.Close)
		edit(P.Action, "NextSelectionLeft", P.Preview)
		edit(P.Action, "NextSelectionUp", if favShown then P.Favorite else P.Close)
		edit(P.Action, "NextSelectionDown", P.Wraps)
		edit(P.Favorite, "NextSelectionDown", P.Action)
		edit(P.Favorite, "NextSelectionLeft", P.Preview)
		edit(P.Favorite, "NextSelectionUp", P.Close)
		edit(P.Skins, "NextSelectionRight", P.Charms)
		edit(P.Charms, "NextSelectionLeft", P.Skins)
		edit(P.Charms, "NextSelectionRight", P.Wraps)
		edit(P.Wraps, "NextSelectionLeft", P.Charms)
		edit(P.Wraps, "NextSelectionRight", P.Action)
		for _, b in { P.Skins, P.Charms, P.Wraps } do
			edit(b, "NextSelectionUp", selRow or openSlotButton)
		end
		edit(P.Close, "NextSelectionDown", if favShown then P.Favorite else P.Action)
		edit(P.Close, "NextSelectionLeft", P.Tabs[4].Button)
	end

	------------------------------------------------------------------------------------------------
	-- selection, slots, skins, loadouts (M2 / M3 / M6 / M10)
	------------------------------------------------------------------------------------------------
	local function selectIndex(i: number, how: string)
		local r = rowAt(i)
		if r == nil then
			return
		end
		local instant = how == "instant"
		if i == sel and r.Selected and not instant then
			return
		end
		local old = rowAt(sel)
		if old ~= nil and old ~= r and old.Selected then
			old.Selected = false
			selectRow(old, false, instant)
		end
		sel = i
		r.Selected = true
		selectRow(r, true, instant)
		ensureSelPic(r)
		if not instant then
			bump(r.Node, T.Select.Pop, T.Select.Slide.Time)
			scrollTo(i)
		end
		showInfo(not instant)
		linkGraph()
	end

	pickRow = function(r: any)
		if not interactive() or r.Index > shownRows then
			return
		end
		selectIndex(r.Index, "click")
	end

	-- the rows fold out (fade + X -16, 15 ms apart), then the new list rises (X -40 -> 0, 35 ms apart)
	local function swapRows(preferKey: string?, how: string)
		transition += 1
		local serial = transition
		local function land(animate: boolean)
			pendingSwap = false
			local fresh, kind = buildList()
			list = fresh
			for _, r in rowPool do
				r.Selected = false
				selectRow(r, false, true)
			end
			setRows(list, kind)
			edit(P.Rows, "CanvasPosition", Vector2.zero)
			sel = indexIn(list, kind, preferKey)
			local r = rowAt(sel)
			if r ~= nil then
				r.Selected = true
				selectRow(r, true, true)
				ensureSelPic(r)
			end
			for i = 1, shownRows do
				local row = rowPool[i]
				resetNode(row.Node)
				if animate then
					enter(row.Node, { Dx = T.Rows.Dx, A = 0 }, T.Rows.In, (i - 1) * T.Rows.Stagger)
				end
			end
			showInfo(animate)
			scrollTo(sel)
			linkGraph()
		end
		if how == "instant" or shownRows == 0 then
			land(how ~= "instant")
			return
		end
		pendingSwap = true
		local n = shownRows
		for i = 1, n do
			local row = rowPool[i]
			local d = (i - 1) * 0.015
			tw(row.Node, "A", row.Node.A, 0, S.Fold, d)
			tw(row.Node, "Dx", row.Node.Dx, -16, S.Fold, d)
		end
		local foldEnd = S.Fold.Time + (n - 1) * 0.015
		busyUntil = m.t + foldEnd + 0.12
		m:at(foldEnd, function()
			if serial == transition and not destroyed then
				land(true)
			end
		end, "rowsSwap")
	end

	local function openSlot(i: number, how: string)
		if i < 1 or i > 3 then
			return
		end
		if i == slot and viewName == "Guns" and how ~= "instant" then
			return
		end
		local old = slot
		slot = i
		viewName = "Guns"
		gun = nil
		slotLook(old, false)
		slotLook(i, true)
		if how == "instant" then
			stopRoll(N.Header)
			setText(P.HeaderLabel, Model.SlotLabels[i])
		else
			if old ~= i then
				set(N.SlotSels[i], "S", T.Slot.LookFrom)
				tw(N.SlotSels[i], "S", T.Slot.LookFrom, 1, T.Slot.Look)
			end
			roll(N.Header, function()
				setText(P.HeaderLabel, Model.SlotLabels[i])
			end, S.HeaderOut, S.HeaderIn, 26)
		end
		swapRows(nil, how)
	end

	local function skinsView(on: boolean, how: string?)
		local animate = how ~= "instant"
		if on then
			if viewName == "Skins" then
				return
			end
			local item = itemShown()
			if item == nil then
				return
			end
			if #skinsOf(item.Id) <= 1 then
				shakeNode(N.BarButtons[1])
				playSound("UiError")
				toast("The " .. FinalModel.name(item.Id, ctx) .. " has no skins yet", SHORT_TOAST)
				return
			end
			gun = item
			viewName = "Skins"
			if animate then
				roll(N.Header, function()
					setText(P.HeaderLabel, Model.SkinsLabel)
				end, S.HeaderOut, S.HeaderIn, 26)
			else
				stopRoll(N.Header)
				setText(P.HeaderLabel, Model.SkinsLabel)
			end
			swapRows(nil, if animate then "click" else "instant")
		else
			if viewName ~= "Skins" then
				return
			end
			local back = gun
			viewName = "Guns"
			gun = nil
			if animate then
				roll(N.Header, function()
					setText(P.HeaderLabel, Model.SlotLabels[slot])
				end, S.HeaderOut, S.HeaderIn, 26)
			else
				stopRoll(N.Header)
				setText(P.HeaderLabel, Model.SlotLabels[slot])
			end
			swapRows(if back ~= nil then back.Id else nil, if animate then "click" else "instant")
		end
	end

	-- the profile changed while shown: rows in place (no jumping), the unlock, the check moving, the slots
	local function refreshAll(animate: boolean, skipSlots: boolean?)
		local fresh, kind = buildList()
		local byKey: { [string]: any } = {}
		for _, e in fresh do
			byKey[keyOf(e, kind)] = e
		end
		local same = #fresh == shownRows and kind == listKind
		if same then
			for i = 1, shownRows do
				if byKey[rowPool[i].Key] == nil then
					same = false
					break
				end
			end
		end
		if viewName == "Skins" and gun ~= nil then
			for _, it in itemsOf(slot) do
				if it.Id == gun.Id then
					gun = it
				end
			end
		end
		if not same then
			local keep = if rowAt(sel) ~= nil then rowAt(sel).Key else nil
			list = fresh
			for _, r in rowPool do
				r.Selected = false
				selectRow(r, false, true)
			end
			setRows(list, kind)
			sel = indexIn(list, kind, keep)
			local r = rowAt(sel)
			if r ~= nil then
				r.Selected = true
				selectRow(r, true, true)
				ensureSelPic(r)
			end
			showInfo(false)
		else
			for i = 1, shownRows do
				local r = rowPool[i]
				local e = byKey[r.Key]
				list[i] = e
				if fillRow(r, e, kind, animate) then
					unlockRow(r)
				end
			end
			if viewName == "Skins" and current() ~= nil then
				local entry = current()
				setTitle(Model.skinTitle(entry), animate)
			end
			refreshAction(animate)
			refreshFavorite()
			showStage(if animate then "Swap" else "Instant")
		end
		if not skipSlots then
			for i = 1, 3 do
				local changed, oldId = refreshSlotPicture(i, animate)
				if changed and animate and equipPending ~= nil and equipPending.Slot == i then
					if i == 3 then
						toast(Model.replaceText(Model.slotItem(loadout(), i) or "", oldId, ctx))
					end
					equipPending = nil
				end
			end
		end
		linkGraph()
	end

	-- M2: another loadout tab (the profile's Selected changed)
	local function switchLoadout(index: number, animate: boolean)
		loadoutIndex = index
		for i = 1, 4 do
			tabTo(i, i == index, not animate)
		end
		if animate then
			for i = 1, 3 do
				local n = N.Slots[i]
				tw(n, "A", n.A, 0, S.Fold, (i - 1) * 0.015)
				m:at(0.10, function()
					refreshSlotPicture(i, false)
					enter(n, { Dy = T.Open.SlotsDy, A = 0 }, T.Open.Slots, (i - 1) * T.Open.SlotsStagger)
				end, "slotSwap" .. i)
			end
		else
			for i = 1, 3 do
				refreshSlotPicture(i, false)
			end
		end
		if pendingSwap then
			return -- the rows land with the newest profile
		end
		refreshAll(animate, true)
		if viewName == "Guns" then
			local inSlot = Model.slotItem(loadout(), slot)
			for i = 1, shownRows do
				if rowPool[i].Key == inSlot and i ~= sel then
					selectIndex(i, if animate then "click" else "instant")
					break
				end
			end
		end
	end

	-- the screen as at rest, the slot and selection kept (the first fill, a fresh open)
	local function fill()
		loadoutIndex = loadoutOf(data())
		for i = 1, 4 do
			tabTo(i, i == loadoutIndex, true)
		end
		viewName = "Guns"
		gun = nil
		slot = 1
		for i = 1, 3 do
			slotLook(i, i == 1)
			refreshSlotPicture(i, false)
		end
		stopRoll(N.Header)
		setText(P.HeaderLabel, Model.SlotLabels[1])
		transition += 1
		pendingSwap = false
		busyUntil = 0
		local fresh, kind = buildList()
		list = fresh
		for _, r in rowPool do
			r.Selected = false
			selectRow(r, false, true)
		end
		setRows(list, kind)
		edit(P.Rows, "CanvasPosition", Vector2.zero)
		sel = indexIn(list, kind, nil)
		local r = rowAt(sel)
		if r ~= nil then
			r.Selected = true
			selectRow(r, true, true)
			ensureSelPic(r)
		end
		showInfo(false)
		scrollTo(sel)
		linkGraph()
	end

	------------------------------------------------------------------------------------------------
	-- presses
	------------------------------------------------------------------------------------------------
	local function pressBuy(item: any)
		local purchase = if view ~= nil then view.Purchase else nil
		if type(purchase) == "table" and purchase.Phase == "Pending" then
			return
		end
		local short = FinalModel.need(item.Id, data(), ctx)
		if short > 0 then
			shakeNode(N.Action)
			playSound("UiError")
			toast(FinalModel.toast("Poor", { Need = short }), SHORT_TOAST)
			return
		end
		playSound("UiConfirm")
		local entry = { ItemId = item.Id, SkinId = Model.DefaultSkin }
		-- ShopModel's two phases in one press: the first call arms (Confirm), the second sends (Pending)
		safe(actions.Buy, entry)
		safe(actions.Buy, entry)
	end

	local function pressAction()
		if not interactive() then
			return
		end
		local a = actionState
		local item = itemShown()
		if a == nil or item == nil or a.State == "None" then
			return
		end
		if a.Inert then
			return
		end
		if a.State == "Equip" then
			playSound("UiConfirm")
			equipPending = { ItemId = item.Id, Slot = slot, At = m.t }
			safe(actions.Equip, item.Id)
		elseif a.State == "Buy" then
			pressBuy(item)
		elseif a.State == "Wear" then
			local skin = current()
			if skin == nil then
				return
			end
			if item.Locked then
				shakeNode(N.Action)
				playSound("UiError")
				toast(FinalModel.toast("BuyFirst", { Name = FinalModel.name(item.Id, ctx) }), SHORT_TOAST)
				return
			end
			playSound("UiConfirm")
			wornOverlay[item.Id] = { Skin = skin.SkinId, Until = m.t + Binder.WornHold }
			safe(actions.WearSkin, item.Id, skin.SkinId)
			refreshAll(true)
			toast(FinalModel.toast("Worn", { Name = FinalModel.name(item.Id, ctx), SkinName = skin.Name }), SHORT_TOAST)
		elseif a.State == "InCrates" then
			shakeNode(N.Action)
			playSound("UiError")
			toast(Model.skinLine(current(), FinalModel.name(item.Id, ctx)), SHORT_TOAST)
		end
	end

	local function pressFavorite()
		if not interactive() then
			return
		end
		local item = itemShown()
		if item == nil or viewName ~= "Guns" or not item.Owned then
			return
		end
		local on = not favoriteOf(item.Id)
		favOverlay[item.Id] = { On = on, Until = m.t + Binder.FavoriteHold }
		safe(actions.Favorite, item.Id, on)
		refreshFavorite()
		bump(N.Fav, T.Favorite.Pop, T.Favorite.PopTime)
	end

	local function pressPreview()
		if not PREVIEW_ENABLED then
			return
		end
		if destroyed or openState == "Closing" or openState == "Closed" then
			return
		end
		local item = itemShown()
		if item == nil then
			return
		end
		local skin: string? = nil
		if viewName == "Skins" then
			local e = current()
			skin = if e ~= nil then e.SkinId else nil
		else
			skin = wornOf(item.Id)
		end
		if skin == Model.DefaultSkin then
			skin = nil
		end
		local id = item.Id
		m:at(0.12, function()
			if destroyed then
				return
			end
			if type(actions.Preview) == "function" then
				safe(actions.Preview, id, skin)
			else
				safe(actions.Soon, P.Preview, "Preview")
			end
		end, "preview")
	end

	local function pressSkins()
		if not interactive() then
			return
		end
		skinsView(viewName ~= "Skins")
	end

	local function pressSlot(i: number)
		if not interactive() then
			return
		end
		openSlot(i, "click")
	end

	local function pressLoadout(i: number)
		if not interactive() then
			return
		end
		safe(actions.SelectLoadout, i)
	end

	-- M11: the close (X, B, Backspace): the rows fold up bottom-first, then everything fades; then Back
	local startClose: () -> ()
	local function restoreShown()
		openState = "Shown"
		closedAt = nil
		m:clear()
		screenAlpha = 1
		for _, n in nodes do
			resetNode(n)
		end
		transition += 1
		pendingSwap = false
		busyUntil = 0
		hideToast()
		hideSoon()
		edit(P.Stage, "Visible", true)
		for i, r in rowPool do
			local shown = i <= shownRows
			r.Selected = shown and i == sel
			selectRow(r, r.Selected, true)
			set(r.CheckN, "S", if shown and r.Equipped then 1 else 0)
			r.Lock.Visible = r.Locked == true
		end
		for i = 1, 4 do
			tabTo(i, i == loadoutIndex, true)
		end
		stageShown.Id, stageShown.Skin = nil, nil
		showInfo(false)
		if gui.Enabled then
			setBlur(nil, T.Open.BlurSize)
		end
	end
	startClose = function()
		if openState == "Closing" or openState == "Closed" then
			return
		end
		openState = "Closing"
		transition += 1
		pendingSwap = false
		local n = shownRows
		for i = 1, n do
			local r = rowPool[i]
			local d = T.Close.RowsStagger * (n - i)
			tw(r.Node, "A", r.Node.A, 0, T.Close.Rows, d)
			tw(r.Node, "Dy", r.Node.Dy, T.Close.RowsDy, T.Close.Rows, d)
		end
		local d = T.Close.RowsStagger * n + T.Close.Rows.Time
		m:tween("screenA", nil, function(_: any, v: number)
			screenAlpha = v
		end, screenAlpha, 0, T.Close.All, d)
		blurTo(0, T.Close.Blur, d)
		m:at(d, function()
			safe(function()
				stage:Show(nil, nil, { Kind = "Gun" }, "Swap")
			end)
			stageShown.Id, stageShown.Skin = nil, nil
		end)
		m:at(d + T.Close.Blur.Time + 0.01, function()
			if destroyed or openState ~= "Closing" then
				return
			end
			openState = "Closed"
			closedAt = m.t
			safe(actions.Back)
		end, "closeBack")
	end

	pressers.Close = function()
		startClose()
	end
	pressers.Preview = pressPreview
	pressers.Action = pressAction
	pressers.Skins = pressSkins
	pressers.Charms = function()
		soon("Charms")
	end
	pressers.Wraps = function()
		soon("Wraps")
	end
	pressers.Favorite = pressFavorite
	for i = 1, 4 do
		pressers["Tab" .. i] = function()
			pressLoadout(i)
		end
	end
	for i = 1, 3 do
		pressers["Slot" .. i] = function()
			pressSlot(i)
		end
	end

	wire(P.Close, pressers.Close)
	if PREVIEW_ENABLED then
		wire(P.Preview, pressers.Preview)
	else
		P.Preview.Active = false
		P.Preview.AutoButtonColor = false
		P.Preview.Selectable = false
	end
	wire(P.Action, pressers.Action, { Sound = false }) -- its own sounds: UiConfirm / UiError
	wire(P.Skins, pressers.Skins)
	wire(P.Charms, pressers.Charms)
	wire(P.Wraps, pressers.Wraps)
	wire(P.Favorite, pressers.Favorite)
	for i = 1, 4 do
		wire(P.Tabs[i].Button, pressers["Tab" .. i])
	end
	for i = 1, 3 do
		wire(P.Slots[i].Button, pressers["Slot" .. i], { HoverScale = 1.05 })
	end

	------------------------------------------------------------------------------------------------
	-- the server line (ServerStatus' words and colours; live only)
	------------------------------------------------------------------------------------------------
	local statusClock, frames, frameTime = 0, 0, 0
	local regionAsked = false
	local function paintStatus(fps: number?, ping: number?)
		if ServerStatus == nil then
			return
		end
		local colors = ServerStatus.Colors
		local function level(value: number?, levelOf: (number) -> string, good: Color3): Color3
			if value == nil then
				return colors.Grey
			end
			local l = levelOf(value)
			return if l == "Good" then good elseif l == "Warn" then colors.Yellow else colors.Red
		end
		setText(P.StatusPing, ServerStatus.pingText(ping))
		edit(P.StatusPing, "TextColor3", level(ping, ServerStatus.pingLevel, colors.Grey))
		setText(P.StatusFps, ServerStatus.fpsText(fps))
		edit(P.StatusFps, "TextColor3", level(fps, ServerStatus.fpsLevel, colors.Green))
		local suffix = gui:GetAttribute("VersionSuffix")
		setText(P.StatusVersion, ServerStatus.versionText(game.PlaceVersion, if type(suffix) == "string" then suffix else nil))
	end
	local function askRegion()
		if regionAsked or ServerStatus == nil then
			return
		end
		regionAsked = true
		local region = ReplicatedStorage:GetAttribute("ServerRegion")
		if type(region) == "string" and region ~= "" then
			setText(P.StatusRegion, ServerStatus.regionText(region))
			return
		end
		local player = Players.LocalPlayer
		if player == nil then
			return
		end
		task.spawn(function()
			local ok, code = pcall(function()
				return LocalizationService:GetCountryRegionForPlayerAsync(player)
			end)
			if destroyed then
				return
			end
			setText(P.StatusRegion, if ok and type(code) == "string" then ServerStatus.regionText(code) else "")
		end)
	end
	local function stepStatus(dt: number)
		frames += 1
		frameTime += dt
		statusClock += dt
		if statusClock < 1 then
			return
		end
		statusClock = 0
		if not isLive() then
			frames, frameTime = 0, 0
			return
		end
		local fps = if frameTime > 0 then frames / frameTime else nil
		frames, frameTime = 0, 0
		local ping: number? = nil
		local player = Players.LocalPlayer
		if player ~= nil then
			local ok, value = pcall(function()
				return player:GetNetworkPing() * 1000
			end)
			if ok and type(value) == "number" then
				ping = value
			end
		end
		paintStatus(fps, ping)
		askRegion()
	end

	------------------------------------------------------------------------------------------------
	-- devices (WeaponLoadoutLayout)
	------------------------------------------------------------------------------------------------
	local function modeNow(): string
		if forcedMode ~= nil then
			return forcedMode
		end
		return LayoutModule.mode(P.Screen.AbsoluteSize, LayoutModule.input())
	end
	local function relayout()
		for _, n in nodes do
			if not n.Fixed then
				n.Obj.Position = n.BasePos
				n.Obj.Size = n.BaseSize
			end
		end
		local result = layout:apply(mode, P.Screen.AbsoluteSize)
		rowsSpec = result.Rows
		for _, n in nodes do
			if not n.Fixed then
				n.BasePos = n.Obj.Position
				n.BaseSize = n.Obj.Size
				n.PW, n.PH = boxSize(n.Obj.Parent)
			end
			n.Dirty = true
		end
		for _, r in rowPool do
			for _, part in { r.RestN, r.SelN, r.CheckN, r.LockN } do
				part.PW, part.PH = rowsSpec.RowW, rowsSpec.RowH
			end
		end
		layoutRows()
		scrollTo(sel)
		if actionState ~= nil then
			edit(P.Action, "Visible", actionState.State ~= "None")
		end
		applyAll()
	end
	local function checkMode()
		if destroyed then
			return
		end
		local now = modeNow()
		local viewport = P.Screen.AbsoluteSize
		if now ~= mode or (now == "Phone" and viewport ~= lastViewport) then
			mode = now
			lastViewport = viewport
			relayout()
		end
	end

	------------------------------------------------------------------------------------------------
	-- input: X = the action, Y = SKINS, LT / RT = loadouts, arrows = rows (nothing pad-selected)
	------------------------------------------------------------------------------------------------
	table.insert(connections, UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if destroyed or processed or not gui.Enabled or not P.Screen.Visible then
			return
		end
		if UserInputService:GetFocusedTextBox() ~= nil or openState == "Closing" or openState == "Closed" then
			return
		end
		local k = io.KeyCode
		if k == Enum.KeyCode.ButtonX then
			pressAction()
		elseif k == Enum.KeyCode.ButtonY then
			pressSkins()
		elseif k == Enum.KeyCode.ButtonL2 then
			pressLoadout(((loadoutIndex - 2) % 4) + 1)
		elseif k == Enum.KeyCode.ButtonR2 then
			pressLoadout((loadoutIndex % 4) + 1)
		elseif (k == Enum.KeyCode.Up or k == Enum.KeyCode.Down) and GuiService.SelectedObject == nil then
			if not interactive() or shownRows == 0 then
				return
			end
			local target = math.clamp(sel + (if k == Enum.KeyCode.Up then -1 else 1), 1, shownRows)
			if target ~= sel then
				selectIndex(target, "click")
			end
		end
	end))
	table.insert(connections, P.Screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(checkMode))
	table.insert(connections, UserInputService.LastInputTypeChanged:Connect(checkMode))
	table.insert(connections, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if destroyed then
			return
		end
		if gui.Enabled then
			if openState == "Shown" or openState == "Opening" then
				blurTo(T.Open.BlurSize, T.Open.Blur)
			end
		else
			m:cancel("blur")
			setBlur(nil, 0)
		end
	end))

	local function focusDefault()
		local selected = GuiService.SelectedObject
		local target = self:GetDefault()
		if selected ~= nil and selected:IsDescendantOf(gui) and target ~= nil and selected ~= target then
			pcall(function()
				GuiService.SelectedObject = target
			end)
		end
	end

	------------------------------------------------------------------------------------------------
	-- API
	------------------------------------------------------------------------------------------------
	function self.Refresh(_self: any, newView: any)
		if destroyed then
			return
		end
		view = newView
		local d = data()
		for id, o in wornOverlay do
			local raw = if type(d.SkinByGun) == "table" then d.SkinByGun[id] else nil
			if o.Until <= m.t or raw == o.Skin or (raw == nil and o.Skin == Model.DefaultSkin) then
				wornOverlay[id] = nil
			end
		end
		for id, o in favOverlay do
			if o.Until <= m.t or FinalModel.isFavorite(id, d) == o.On then
				favOverlay[id] = nil
			end
		end
		if openState == "Closed" then
			restoreShown()
		end
		if not filled then
			-- the first real profile: PRIMARY, your loadout's gun selected
			filled = true
			fill()
			applyAll()
			return
		end
		local animate = openState == "Shown" or openState == "Opening"
		local index = loadoutOf(d)
		if index ~= loadoutIndex then
			switchLoadout(index, animate)
			return
		end
		if pendingSwap then
			return -- the rows land with the newest profile
		end
		refreshAll(animate)
	end

	-- M1: a fresh open at the SPAWN wipe's reveal: PRIMARY, your loadout's gun, then everything lands in order
	function self.PlayIntro(_self: any)
		if destroyed then
			return
		end
		m:clear()
		openState = "Opening"
		closedAt = nil
		screenAlpha = 1
		for _, n in nodes do
			resetNode(n)
		end
		hideToast()
		hideSoon()
		stageShown.Id, stageShown.Skin = nil, nil
		fill()
		local O = T.Open
		local s0 = O.Start
		enter(N.Scrim, { A = 0 }, O.Blur, s0)
		blurTo(O.BlurSize, O.Blur, s0)
		enter(N.Title, { Dy = O.TitleDy, A = 0 }, O.Title, s0 + O.TitleDelay)
		enter(N.Underline, { Sx = 0.6, A = 0 }, S.Underline, s0 + 0.08)
		enter(N.Close, { S = O.CloseFrom, A = 0 }, O.Close, s0 + O.CloseDelay, O.Fade)
		enter(N.Status, { A = 0 }, O.Status, s0 + O.StatusDelay)
		for i = 1, 4 do
			enter(N.Tabs[i], { Dx = O.TabsDx, A = 0 }, O.Tabs, s0 + O.TabsDelay + (i - 1) * O.TabsStagger)
		end
		for i = 1, 3 do
			local d = s0 + O.SlotsDelay + (i - 1) * O.SlotsStagger
			enter(N.Slots[i], { Dy = O.SlotsDy, A = 0 }, O.Slots, d)
			if i == slot then
				enter(N.SlotSels[i], { S = O.SlotPopFrom }, O.SlotPop, d + O.Slots.Time)
			end
		end
		enter(N.List, { Dx = O.ListDx, A = 0 }, O.List, s0 + O.ListDelay)
		enter(N.Header, { Dy = -10, A = 0 }, S.Header, s0 + 0.16)
		enter(N.Divider, { Sx = 0, A = 0 }, S.Divider, s0 + 0.18)
		for i = 1, shownRows do
			local r = rowPool[i]
			local d = s0 + O.RowsDelay + (i - 1) * O.RowsStagger
			enter(r.Node, { Dx = O.RowsDx, A = 0 }, O.Rows, d, O.Fade)
			if r.Locked and not r.Selected then
				enter(r.LockN, { S = 0.6 }, S.Pop, d + 0.04)
			end
			if r.Equipped then
				enter(r.CheckN, { S = 0 }, S.Check, d + 0.06)
			end
		end
		enter(N.Info, { Dx = O.InfoDx, A = 0 }, O.Info, s0 + O.InfoDelay)
		enter(N.Card, { Dy = -16, A = 0 }, S.Card, s0 + 0.16)
		enter(N.Mastery, { A = 0 }, S.Mastery, s0 + O.RingDelay)
		for _, n in N.Ring do
			enter(n, { S = O.RingFrom }, O.Ring, s0 + O.RingDelay)
		end
		local item = itemShown()
		showMastery(item, item ~= nil, s0 + O.ArcDelay, O.Arc, O.Count)
		showStats(item, item ~= nil, s0 + O.CountDelay, O.Count, false)
		for j = 1, 5 do
			enter(N.Stats[j], { Dx = O.StatsDx, A = 0 }, O.Stats, s0 + O.StatsDelay + (j - 1) * O.StatsStagger)
		end
		enter(N.Action, { S = O.ActionFrom, A = 0 }, O.Action, s0 + O.ActionDelay, O.Fade)
		enter(N.Bar, { Dy = O.BarDy, A = 0 }, O.Bar, s0 + O.BarDelay)
		for j = 1, 3 do
			if N.Icons[j] ~= nil then
				enter(N.Icons[j], { S = O.IconsFrom }, O.Icons, s0 + O.IconsDelay + (j - 1) * O.IconsStagger)
			end
		end
		edit(P.Stage, "Visible", false)
		m:at(s0 + O.GunDelay, function()
			edit(P.Stage, "Visible", true)
		end, "stageShow")
		enter(N.Stage, { S = O.GunFrom }, O.Gun, s0 + O.GunDelay)
		enter(N.Preview, { S = O.PreviewFrom, A = 0 }, O.Preview, s0 + O.PreviewDelay, O.Fade)
		m:at(s0 + 0.75, function()
			if openState == "Opening" then
				openState = "Shown"
			end
		end, "opened")
		applyAll()
		focusDefault()
	end

	function self.SetCategory(_self: any, name: string)
		local i = Model.slotIndex(name)
		if i ~= nil then
			openSlot(i, if openState == "Shown" or openState == "Opening" then "click" else "instant")
		end
	end

	-- LB / RB (Q / E): the slots, round
	function self.CycleTab(_self: any, direction: number)
		if not interactive() then
			return
		end
		local i = ((slot - 1 + (if direction < 0 then -1 else 1)) % 3) + 1
		openSlot(i, "click")
	end

	function self.Select(_self: any, itemId: string, skinId: string?)
		if destroyed then
			return
		end
		local s = Model.slotOf(itemId, data(), ctx, loadout())
		if s == nil then
			return
		end
		if s ~= slot or viewName ~= "Guns" then
			openSlot(s, "instant")
		end
		for i = 1, shownRows do
			if rowPool[i].Key == itemId then
				if i ~= sel then
					selectIndex(i, "instant")
				end
				break
			end
		end
		if skinId ~= nil and skinId ~= Model.DefaultSkin then
			local item = itemShown()
			if item ~= nil and item.Id == itemId and #skinsOf(itemId) > 1 then
				gun = item
				viewName = "Skins"
				stopRoll(N.Header)
				setText(P.HeaderLabel, Model.SkinsLabel)
				swapRows(skinId, "instant")
			end
		end
		applyAll()
	end

	-- (FiringRangeUI's EDIT) back here on that gun's skins
	function self.ShowSkins(_self: any, itemId: string)
		self:Select(itemId)
		local item = itemShown()
		if item ~= nil and item.Id == itemId then
			skinsView(true, "instant")
		end
		applyAll()
	end

	function self.GetSelection(_self: any): (string?, string?)
		local entry = current()
		if viewName == "Skins" and gun ~= nil then
			return gun.Id, if entry ~= nil then entry.SkinId else nil
		end
		return if entry ~= nil then entry.Id else nil, nil
	end

	function self.SetCurrency(_self: any, coinCount: number, gemCount: number?)
		coins = tonumber(coinCount) or 0
		gems = tonumber(gemCount) or 0
	end

	function self.Notice(_self: any, text: string?, kind: string?)
		if destroyed or type(text) ~= "string" or text == "" then
			return
		end
		local ok, msg, _, boughtName = pcall(FinalModel.notice, text, kind)
		if not ok then
			msg, boughtName = text, nil
		end
		if type(boughtName) == "string" then
			local words = string.upper(boughtName) .. " IS YOURS"
			if m.t - lastUnlockAt < 1 then
				m:at(T.Buy.ToastDelay, function()
					toast(words)
				end, "boughtToast")
			else
				pendingBought = { Words = words, At = m.t }
				-- the profile may already show it (no unlock left to play): the toast anyway, a moment later
				m:at(0.5, function()
					if pendingBought ~= nil and pendingBought.Words == words then
						pendingBought = nil
						toast(words)
					end
				end, "boughtFallback")
			end
			return
		end
		if kind == "Error" and actionState ~= nil and actionState.State == "Buy" then
			shakeNode(N.Action)
		end
		toast(msg)
	end

	function self.SetInkColor(_self: any, color: Color3)
		self._inkColor = color -- no ink on this screen (11-17)
	end

	-- Backspace / B / X in steps: SKINS -> the guns; else the close plays and calls actions.Back itself (true either way)
	function self.HandleBack(_self: any): boolean
		if destroyed then
			return false
		end
		if openState == "Closing" then
			return true
		end
		if openState == "Closed" then
			return false
		end
		if viewName == "Skins" then
			skinsView(false)
			return true
		end
		startClose()
		return true
	end

	function self.GetDefault(_self: any): GuiObject?
		local r = rowAt(sel)
		return if r ~= nil then r.Frame else P.Close
	end

	function self._press(_self: any, name: string): boolean
		local fn = pressers[name]
		if fn == nil then
			return false
		end
		if (name == "Action" and not P.Action.Visible) or (name == "Favorite" and not P.Favorite.Visible) then
			return false -- a hidden button can't be pressed by a click either
		end
		fn()
		return true
	end

	function self._pick(_self: any, key: string): boolean
		for i = 1, shownRows do
			if rowPool[i].Key == key then
				pickRow(rowPool[i])
				return true
			end
		end
		return false
	end

	function self._hover(_self: any, name: string, _on: boolean): boolean
		return pressers[name] ~= nil -- hover is UiFx's scale (no ink, PLAN M4)
	end

	function self._mode(_self: any, forced: string?)
		forcedMode = forced
		mode = modeNow()
		lastViewport = P.Screen.AbsoluteSize
		relayout()
	end

	function self.Step(_self: any, dt: number)
		if destroyed then
			return
		end
		local d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)
		m:step(d)
		local ok, problem = pcall(stage.Step, stage, d)
		if not ok then
			warnOnce(tostring(problem))
		end
		self.Preview = stage.Preview
		-- a close whose Back didn't take the screen away: back to the screen as it was
		if openState == "Closed" and closedAt ~= nil and m.t - closedAt > 0.6 then
			restoreShown()
		end
		-- overlays that ran out without the profile agreeing: the profile wins again
		local changed = false
		for id, o in wornOverlay do
			if o.Until <= m.t then
				wornOverlay[id] = nil
				changed = true
			end
		end
		for id, o in favOverlay do
			if o.Until <= m.t then
				favOverlay[id] = nil
				changed = true
			end
		end
		if changed and view ~= nil and not pendingSwap and openState ~= "Closing" then
			refreshAll(false)
		end
		if equipPending ~= nil and m.t - equipPending.At > Binder.SendTimeout then
			equipPending = nil
		end
		stepStatus(d)
		applyAll()
	end

	function self.Inspect(_self: any): { [string]: any }
		local rows = {}
		for i = 1, shownRows do
			local r = rowPool[i]
			local e = r.Entry or {}
			table.insert(rows, {
				Id = r.Key,
				Name = textOf(r.RestLabel),
				Rarity = e.Rarity,
				Locked = r.Locked == true,
				Equipped = r.Equipped == true,
				Selected = r.Selected == true,
				Check = r.CheckN.S > 0.5,
				Lock = r.Lock.Visible,
				Index = i,
			})
		end
		local stats = {}
		for j = 1, 5 do
			stats[j] = { Label = textOf(P.Stat[j].Label), Value = textOf(P.Stat[j].Value) }
		end
		local item = itemShown()
		local entry = current()
		local skin: string? = nil
		if viewName == "Skins" then
			skin = if entry ~= nil then entry.SkinId else nil
		elseif item ~= nil then
			skin = wornOf(item.Id)
		end
		local slots = {}
		for i = 1, 3 do
			slots[i] = { Id = if slotShown[i] ~= nil then slotShown[i].Id else nil, Open = i == slot }
		end
		local focus: string? = nil
		local target = GuiService.SelectedObject
		if target ~= nil and target:IsDescendantOf(gui) then
			focus = target.Name
		end
		local runtime = 0
		for _, d in gui:GetDescendants() do
			if d:GetAttribute(RUNTIME) == true then
				runtime += 1
			end
		end
		return {
			Design = Binder.Design,
			Version = gui:GetAttribute("Version"),
			Mode = mode,
			Loadout = loadoutIndex,
			Slot = Model.Slots[slot],
			Header = textOf(P.HeaderLabel),
			View = viewName,
			Item = if item ~= nil then item.Id else nil,
			Skin = skin,
			Title = textOf(P.Name),
			Description = textOf(P.Description),
			Rows = rows,
			Selected = sel,
			Count = shownRows,
			Action = {
				State = if actionState ~= nil then actionState.State else nil,
				Text = textOf(P.ActionLabel),
				Inert = if actionState ~= nil then actionState.Inert else nil,
				Visible = P.Action.Visible,
			},
			Mastery = { Tier = textOf(P.Tier), Now = textOf(P.KillsNow), Goal = textOf(P.KillsGoal), Arc = arcV },
			Stats = stats,
			Slots = slots,
			Tabs = { Open = loadoutIndex, Looks = table.clone(tabLook) },
			Favorite = { Shown = P.Favorite.Visible, On = favLit },
			Toast = toastText,
			Soon = { Charms = P.CharmsSoon.Visible, Wraps = P.WrapsSoon.Visible },
			State = openState,
			Open = openState == "Shown" or openState == "Opening",
			Busy = m:busy(),
			Blur = blurSize,
			BlurApplied = if blur ~= nil and blur.Parent ~= nil then blur.Size else 0,
			Scrim = N.Scrim.A,
			ScreenAlpha = screenAlpha,
			Status = {
				Region = textOf(P.StatusRegion),
				Ping = textOf(P.StatusPing),
				Fps = textOf(P.StatusFps),
				Version = textOf(P.StatusVersion),
			},
			Focus = focus,
			Scrolls = P.Rows.ScrollingEnabled,
			Coins = coins,
			Gems = gems,
			Runtime = runtime,
			Stage = safe(function()
				return stage:Inspect()
			end),
			UiFx = UiFx ~= nil,
			Ink = false,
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
			for _, c in w.Connections do
				pcall(function()
					c:Disconnect()
				end)
			end
			if w.Handle ~= nil and type(w.Handle.Destroy) == "function" then
				pcall(function()
					w.Handle:Destroy()
				end)
			end
		end
		m:clear()
		safe(function()
			stage:Destroy()
		end)
		for _, pic in slotPics do
			safe(function()
				pic:Destroy()
			end)
		end
		for _, r in rowPool do
			for _, pic in { r.ArtPic, r.SelPic } do
				if pic ~= nil then
					safe(function()
						pic:Destroy()
					end)
				end
			end
			r.Frame:Destroy()
		end
		table.clear(rowPool)
		-- the template as drawn: positions, sizes, turns, transparencies, properties, words
		for _, n in nodes do
			if not n.Fixed and n.Obj.Parent ~= nil then
				n.Obj.Position = n.AuthPos
				n.Obj.Size = n.AuthSize
				n.Obj.Rotation = n.BaseRot
				if n.Fader ~= nil then
					n.Fader:set(1)
				end
			end
		end
		layout:restore()
		for inst, props in originals do
			if inst.Parent ~= nil then
				for prop, value in props do
					pcall(function()
						(inst :: any)[prop] = value[1]
					end)
				end
			end
		end
		for label, text in texts do
			if label.Parent ~= nil and (label :: TextLabel).Text ~= text then
				(label :: TextLabel).Text = text
			end
		end
		local b = blur
		if b ~= nil then
			if b:GetAttribute(RUNTIME) == true then
				b:Destroy()
			else
				b.Size = 0
			end
		end
		for _, d in gui:GetDescendants() do
			if d:GetAttribute(RUNTIME) == true then
				d:Destroy()
			end
		end
	end

	------------------------------------------------------------------------------------------------
	-- first fill (the profile isn't here yet: the first Refresh fills again)
	------------------------------------------------------------------------------------------------
	mode = modeNow()
	lastViewport = P.Screen.AbsoluteSize
	relayout()
	paintStatus(nil, nil)
	setText(P.StatusRegion, "")
	fill()
	applyAll()
	return self
end

return table.freeze(Binder)
