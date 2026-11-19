local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("WL_Binder")
if not v then v = Instance.new("StringValue"); v.Name = "WL_Binder"; v.Archivable = true; v.Parent = f end
v.Value = [====[--!strict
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
]====]
return "WL_Binder part 1/6: " .. #v.Value
