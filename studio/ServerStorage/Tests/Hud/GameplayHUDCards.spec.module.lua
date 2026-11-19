--!strict
--[[
	Hud/GameplayHUDCards (2026-10-19; plan reference/gameplay_hud_trythis/PLAN.md §7b W1-W9 / D23-D30, record
	reference/gameplay_hud_trythis/build/weapons/specs_NOTES.md) — the Figma WeaponSlots gun cards (Splatoon UI › InkShot ›
	Trythis › WeaponSlots 1098:2766), MatchHud.Screens.GameplayHUDNew.Cards, on detached, script-free copies of the card
	template: the live StarterGui.UI.GameplayHUDScreen once its GunSlots says SlotStyle = "Cards", else
	StarterGui.UI.Drafts.GameplayHUDScreen_TrythisCards (the place is only read).
	(2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked TrythisCards / TrythisPlates templates are gone:
	the card template is the live one (its GunSlots says SlotStyle = "Cards"); the rollback-binds-plates check went with
	them, and the name's look is checked against the plate row's look kept as constants (PLATE_NAME_LOOK).
	Cards is bound directly with a fake store entry, a fake HudMotion (Since nil = at rest) and a recording lib that uses
	the real tiers (ItemRarity), names, keys (KeyHints) and touch spot; the last case binds it through GameplayHUDNew on a
	real Store. Covered: the template (the Figma box, every card part, the drawn tiers, anchors), the pure helpers, binding
	only a card row, the 144 / 115 springs (right edge 545, bottom 134, 20 px apart), the faces' 0.12 s cross-fade, the
	rarity paint, the titles, the badges per device, refusals (W6), the reload band (W4), the flip (W5), the landing
	(W1 / W7), the sheen (W8) and the name 8 px left of Slot1 in the live name states' look.
	(2026-10-19, lead's fixes after the Edit preview) touch centres the cards themselves on TouchSlots (the box moves left
	by the cards' centre's distance from its own, at its on-screen width: a stand-in root gives a detached copy one), and a
	gun change with its skin a frame later flips the card once, the swap showing both.
	(2026-10-19, the user's fixes, Cards 47039) no title inside the cards unless GunSlots.ShowTitles = true; the gun along
	the card's diagonal, lit brighter, over one GunShadow per mounted gun.
	(2026-10-20, the user's fixes) the cards x1.15 of the Figma (115 / 144, 29 px badges; the row's left edge 131) and the
	guns of the cards that aren't held half see-through (IdleGunFade), their shadows with them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudNew = require(MatchHudFolder.Screens.GameplayHUDNew) :: any
local HudMotion = require(MatchHudFolder.HudMotion) :: any
local KeyHints = require(MatchHudFolder.KeyHints) :: any
local Store = require(MatchHudFolder.Store) :: any
local Ui = require(MatchHudFolder.Ui) :: any
local WeaponIcon = require(MatchHudFolder.WeaponIcon) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner) :: any
local HudGeometry = require(Controllers.MobileController.HudGeometry) :: any

-- the module under test: a missing one fails each case with a message instead of the whole file
local cardsModule = MatchHudFolder.Screens.GameplayHUDNew:FindFirstChild("Cards")
local Cards: any = if cardsModule ~= nil and cardsModule:IsA("ModuleScript") then require(cardsModule) else nil

-- (2026-10-20, user: x1.15) the card sizes and the row's left edge, from the module (the right edge 545 and the
-- bottom 134 stay; 20 px gaps)
local IDLE: number = if Cards ~= nil then Cards.Idle else 115
local HELD: number = if Cards ~= nil then Cards.HeldSize else 144
local LEFT: number = 545 - (HELD + 2 * IDLE + 2 * 20) -- 131
local BADGE = 29 -- px: the Figma's 25 x1.15

local function config(name: string): any
	local folder = ReplicatedStorage.Shared:FindFirstChild("Config")
	local module = if folder ~= nil then folder:FindFirstChild(name) else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok then value else nil
end
local ItemRarity: any = config("ItemRarity")
local ItemCatalog: any = config("ItemCatalog")

local ATTR = Keys.CombatantAttributes
local W, H = 553, 134 -- GunSlots in design px (the Figma group, at 1338, 882 in the 1920 x 1080 frame)
local S0 = 1000 -- the fake server clock at T = 0
-- design px / scale tolerances: the binder skips writes under 1e-5 of a scale (0.0055 px of GunSlots), 1e-4 on a
-- UIScale and 1e-3 on a transparency, so a part can rest that close to its value
local PX, POSE, ALPHA = 0.02, 2e-4, 1e-3
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local ARROW = { "\u{25C0}", "\u{25B2}", "\u{25B6}" } -- slots 1 / 2 / 3 on the d-pad: left, up, right
-- (task, 2026-10-19) the five tiers the faces are checked in, from ItemRarity
local TIER_OF = { InkAK = "Common", InkSniper = "Epic", InkRPG = "Legendary", InkShotgun = "Rare", InkBurstRifle = "Uncommon" }

local function find(root: Instance?, path: string): any
	local node = root
	for _, name in string.split(path, ".") do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
end

------------------------------------------------------------------------------------------------
-- Templates
------------------------------------------------------------------------------------------------

local function liveHud(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
	return if live ~= nil and live:IsA("ScreenGui") then live else nil
end
local function slotStyle(gui: Instance): any
	local slots = find(gui, "Screen.GunSlots")
	return if slots ~= nil then slots:GetAttribute("SlotStyle") else nil
end
-- the card template: the live one while its GunSlots says SlotStyle = "Cards" (no parked card / plate templates since
-- the 2026-10-28 cleanup). (2026-11-07, Weapons Frame & Settings: reference/weapons_frame_settings/build/CHANGES.md) these
-- cases test the classic card look: once the live cards say CardLook = "Frames" (Hud/WeaponsFrameSettings tests that
-- look), the parked classic template Drafts.GameplayHUDScreen_FinalV2 (the rollback)
local function cardTemplate(): ScreenGui?
	local live = liveHud()
	-- (2026-11-18, FinalV5: reference/gameplay_ui_build/lead/NOTES.md) only a live template with the classic look (no
	-- CardLook, or "Classic"): FinalV4's "Frames" and FinalV5's "Showcase" have their own specs
	local liveSlots = if live ~= nil then find(live, "Screen.GunSlots") else nil
	local look = if liveSlots ~= nil then liveSlots:GetAttribute("CardLook") else nil
	if live ~= nil and slotStyle(live) == "Cards" and (look == nil or look == "Classic") then
		return live
	end
	local templates = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local parked = if templates ~= nil then find(templates, "Drafts.GameplayHUDScreen_FinalV2") else nil
	if parked ~= nil and parked:IsA("ScreenGui") and slotStyle(parked) == "Cards" then
		return parked
	end
	return nil
end

------------------------------------------------------------------------------------------------
-- The direct rig: Cards on a copy's GunSlots, a fake entry, a fake HudMotion, a recording lib
------------------------------------------------------------------------------------------------

-- GameplayHUDNew's slotWeapon rule: the slot's id, else the primary / sub weapon for slots 1 / 3
local function slotWeapon(entry: any, index: number): string?
	local weapons = entry.Weapons
	local id = if type(weapons) == "table" then weapons[index] else nil
	if (id == nil or id == "") and index == 1 then
		id = entry.WeaponId
	end
	if (id == nil or id == "") and index == 3 then
		id = entry.SubWeaponId
	end
	return if id ~= nil and id ~= "" then id else nil
end

type Log = { Names: { any }, Sounds: { string }, Acts: { string }, Taps: { [Instance]: () -> () } }

local function makeLib(log: Log): any
	return {
		Ui = Ui,
		HudMotion = HudMotion,
		WeaponIcon = WeaponIcon,
		TierOf = HudNew.tierOf,
		ItemName = HudNew.itemName,
		KeyText = function(action: string, device: string): string
			local ok, text = pcall(KeyHints.text, action, device)
			return if ok and type(text) == "string" then text else ""
		end,
		SlotWeapon = slotWeapon,
		ShowName = function(text: string, tier: string, alpha: number)
			table.insert(log.Names, { Text = text, Tier = tier, Alpha = alpha })
		end,
		Sound = function(name: string)
			table.insert(log.Sounds, name)
		end,
		Button = function(target: Instance, call: () -> ())
			log.Taps[target] = call
		end,
		Act = function(name: string, ...: any)
			local parts = {}
			for _, value in { ... } do
				table.insert(parts, tostring(value))
			end
			table.insert(log.Acts, name .. "(" .. table.concat(parts, ",") .. ")")
		end,
		TouchSlots = HudNew.TouchSlots,
	}
end

-- HudMotion's two calls Cards makes: Since("Weapons", now) (nil = no cue: the row at rest) and Inspect (the Reland cue)
local function fakeMotion(): any
	local motion: any = { Beat = nil, RelandAt = nil, RelandLength = nil }
	function motion.Since(self: any, key: string, now: number): number?
		if key ~= "Weapons" or self.Beat == nil then
			return nil
		end
		return now - self.Beat
	end
	function motion.Inspect(self: any): { [string]: any }
		return { RelandAt = self.RelandAt, RelandLength = self.RelandLength }
	end
	return motion
end

-- InputController.SlotPressed's shape: Connect -> a connection with Disconnect
local function fakeSignal(): any
	local handlers: { any } = {}
	local signal: any = {}
	function signal.Connect(_self: any, fn: any): any
		table.insert(handlers, fn)
		return {
			Disconnect = function()
				local at = table.find(handlers, fn)
				if at ~= nil then
					table.remove(handlers, at)
				end
			end,
		}
	end
	function signal.Fire(_self: any, ...: any)
		for _, fn in table.clone(handlers) do
			fn(...)
		end
	end
	return signal
end

-- GunSlots with an on-screen width (a detached copy has none): every member is the real frame's but AbsoluteSize. Cards
-- only reads its root's attributes, children, Position and AbsoluteSize and writes its Position.
local function sizedRoot(real: Instance, width: number): any
	return setmetatable({}, {
		__index = function(_, key: string): any
			if key == "AbsoluteSize" then
				return Vector2.new(width, width * 134 / 553)
			end
			local value = (real :: any)[key]
			if type(value) == "function" then
				return function(_self: any, ...: any): ...any
					return value(real, ...)
				end
			end
			return value
		end,
		__newindex = function(_, key: string, value: any)
			(real :: any)[key] = value
		end,
	})
end

-- (lead, 2026-10-19) the row's spot on touch: TouchSlots, the box moved left so the cards themselves (rowLeft .. 545 of
-- its 553 design px) are centred, at the box's on-screen width (none on a detached copy: no shift)
local function touchSpot(width: number, rowLeft: number): UDim2
	local spot = HudNew.TouchSlots
	local shift = ((rowLeft + 545) / 2 / 553 - 0.5) * width
	return UDim2.new(spot.X.Scale, spot.X.Offset - math.floor(shift + 0.5), spot.Y.Scale, spot.Y.Offset)
end

local function entryOf(weapons: { string }, fields: { [string]: any }?): any
	local entry: any = { Weapons = table.clone(weapons), Skins = {}, ActiveSlot = 1, Alive = true, Reloading = false }
	for key, value in fields or {} do
		entry[key] = value
	end
	return entry
end

type Rig = {
	Host: Folder,
	Gui: ScreenGui,
	Slots: any,
	Cards: any,
	Log: Log,
	Motion: any,
	Entry: any,
	T: number,
	Home: UDim2,
	Done: () -> (),
}
local open: { () -> () } = {} -- every rig's Done; afterEach closes what a failed case left

local function rig(entry: any, options: { Input: any?, Width: number? }?): Rig?
	local source = cardTemplate()
	if Cards == nil or source == nil then
		return nil
	end
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	if gui == nil then
		host:Destroy()
		return nil
	end
	local slots = find(gui, "Screen.GunSlots")
	local log: Log = { Names = {}, Sounds = {}, Acts = {}, Taps = {} }
	local motion = fakeMotion()
	local home = slots.Position
	local width = if options ~= nil then options.Width else nil
	local cards = Cards.new({
		Root = if width ~= nil then sizedRoot(slots, width) else slots,
		Name = slots:FindFirstChild("WeaponName"),
		Motion = motion,
		Input = if options ~= nil then options.Input else nil,
		Lib = makeLib(log),
	})
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		if cards ~= nil then
			pcall(cards.Destroy, cards)
		end
		host:Destroy()
	end
	table.insert(open, close)
	return {
		Host = host,
		Gui = gui,
		Slots = slots,
		Cards = cards,
		Log = log,
		Motion = motion,
		Entry = entry,
		T = 0,
		Home = home,
		Done = close,
	}
end
local NO_RIG = "no card template (the live GameplayHUDScreen with GunSlots.SlotStyle = Cards) or no MatchHud.Screens.GameplayHUDNew.Cards"

local function step(r: Rig, n: number, device: string?, each: ((number) -> ())?)
	for frame = 1, n do
		r.T += 1 / 60
		r.Cards:Step({ Dt = 1 / 60, Now = r.T, ServerNow = S0 + r.T, Device = device or "KeyboardMouse" }, r.T, r.Entry)
		if each ~= nil then
			each(frame)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Geometry (GunSlots design px)
------------------------------------------------------------------------------------------------

local function poseOf(g: Instance): number
	local pose = g:FindFirstChild("CardPose")
	return if pose ~= nil and pose:IsA("UIScale") then pose.Scale else 1
end
-- a card's layout box (its pose UIScale grows it from the centre; the binder keeps the drawn bottom on the line)
type Box = { X: number, Right: number, W: number, CX: number, CY: number, Top: number, Bottom: number }
local function boxOf(g: any): Box
	local s = poseOf(g)
	local w, h = g.Size.X.Scale * W, g.Size.Y.Scale * H
	local cx, cy = g.Position.X.Scale * W, g.Position.Y.Scale * H
	return { X = cx - w / 2, Right = cx + w / 2, W = w, CX = cx, CY = cy, Top = cy - s * h / 2, Bottom = cy + s * h / 2 }
end
local function card(r: Rig, index: number): any
	return r.Slots:FindFirstChild("Slot" .. index)
end
-- where the name's text ends: its states' Text frames end alike (right-aligned labels); the stamp keeps that end
local function nameRight(slots: any): number
	local name = slots.WeaponName
	local text = name.Legendary.Text
	local k = text.Position.X.Scale + text.Size.X.Scale / 2
	return name.Position.X.Scale * W + (k - 0.5) * name.Size.X.Scale * W * poseOf(name)
end
local function nameBottom(slots: any): number
	local name = slots.WeaponName
	return name.Position.Y.Scale * H + 0.5 * name.Size.Y.Scale * H * poseOf(name)
end
local function seqAt(seq: NumberSequence, x: number): number
	local keys = seq.Keypoints
	for index = 1, #keys - 1 do
		local a, b = keys[index], keys[index + 1]
		if x >= a.Time and x <= b.Time then
			local span = b.Time - a.Time
			return if span <= 0 then b.Value else a.Value + (b.Value - a.Value) * (x - a.Time) / span
		end
	end
	return keys[#keys].Value
end
local function hex(c: Color3): string
	return c:ToHex()
end

-- the mounted gun views (a ViewportFrame holding a model) and the GunShadows in a card's Render
local function gunViews(render: Instance): ({ ViewportFrame }, { ViewportFrame })
	local guns, shadows = {}, {}
	for _, child in render:GetChildren() do
		if child:IsA("ViewportFrame") then
			if child.Name == "GunShadow" then
				table.insert(shadows, child)
			elseif child:FindFirstChildWhichIsA("Model") ~= nil then
				table.insert(guns, child)
			end
		end
	end
	return guns, shadows
end

-- the first skin (by id) ItemCatalog.Skins has for `itemId`, with its DisplayName
local function skinFor(itemId: string): (string?, string?)
	local skins = if ItemCatalog ~= nil then ItemCatalog.Skins else nil
	if type(skins) ~= "table" then
		return nil, nil
	end
	local ids = {}
	for id, row in skins do
		if type(row) == "table" and row.ItemId == itemId and type(row.DisplayName) == "string" and row.DisplayName ~= "" then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	local id = ids[1]
	return id, if id ~= nil then skins[id].DisplayName else nil
end

------------------------------------------------------------------------------------------------
-- The name states' look (the template comparison)
------------------------------------------------------------------------------------------------

local LOOK: { [string]: { string } } = {
	GuiObject = { "AnchorPoint", "Position", "Size", "Rotation", "ZIndex", "BackgroundTransparency", "BackgroundColor3", "ClipsDescendants" },
	ImageLabel = { "Image", "ImageColor3", "ImageTransparency", "ImageRectOffset", "ImageRectSize", "ScaleType", "SliceCenter", "SliceScale", "ResampleMode" },
	TextLabel = { "FontFace", "TextSize", "TextScaled", "TextColor3", "TextTransparency", "TextXAlignment", "TextYAlignment", "TextStrokeTransparency", "TextStrokeColor3", "TextWrapped", "LineHeight" },
	UIStroke = { "Color", "Thickness", "Transparency", "ApplyStrokeMode", "LineJoinMode", "Enabled" },
	UIGradient = { "Color", "Transparency", "Rotation", "Offset", "Enabled" },
	UITextSizeConstraint = { "MaxTextSize", "MinTextSize" },
	UIAspectRatioConstraint = { "AspectRatio", "AspectType", "DominantAxis" },
}
local function show(value: any): string
	local kind = typeof(value)
	if kind == "number" then
		return string.format("%.4f", value)
	elseif kind == "Color3" then
		return value:ToHex()
	elseif kind == "UDim2" then
		return string.format("%.4f,%.1f,%.4f,%.1f", value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset)
	elseif kind == "Vector2" then
		return string.format("%.4f,%.4f", value.X, value.Y)
	elseif kind == "Rect" then
		return string.format("%.2f,%.2f,%.2f,%.2f", value.Min.X, value.Min.Y, value.Max.X, value.Max.Y)
	elseif kind == "ColorSequence" then
		local parts = {}
		for _, k in value.Keypoints do
			table.insert(parts, string.format("%.3f:%s", k.Time, k.Value:ToHex()))
		end
		return table.concat(parts, " ")
	elseif kind == "NumberSequence" then
		local parts = {}
		for _, k in value.Keypoints do
			table.insert(parts, string.format("%.3f:%.4f", k.Time, k.Value))
		end
		return table.concat(parts, " ")
	end
	return tostring(value)
end
-- every descendant of `root` as "path Class prop=value" lines, in path order
local function lookOf(root: Instance): { string }
	local lines = {}
	local base = #root:GetFullName() + 2
	for _, d in root:GetDescendants() do
		local path = string.sub(d:GetFullName(), base)
		for class, props in LOOK do
			if d:IsA(class) then
				for _, prop in props do
					local ok, value = pcall(function()
						return (d :: any)[prop]
					end)
					if ok then
						table.insert(lines, path .. " " .. d.ClassName .. " " .. prop .. "=" .. show(value))
					end
				end
			end
		end
		if not d:IsA("GuiObject") and LOOK[d.ClassName] == nil then
			table.insert(lines, path .. " " .. d.ClassName)
		end
	end
	table.sort(lines)
	return lines
end
local function lookDiff(a: { string }, b: { string }): { string }
	local inB, inA = {}, {}
	for _, line in b do
		inB[line] = true
	end
	for _, line in a do
		inA[line] = true
	end
	local out = {}
	for _, line in a do
		if not inB[line] then
			table.insert(out, "cards: " .. line)
		end
	end
	for _, line in b do
		if not inA[line] then
			table.insert(out, "plates: " .. line)
		end
	end
	return out
end

-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the plate row's name look (lookOf) and px size at
-- 1920 x 1080, captured from the parked Drafts.GameplayHUDScreen_TrythisPlates before the cleanup deleted it
-- (build/cleanup/specs/plate_name_look.json; the template is in build/cleanup/backup/templates): the card row's
-- name keeps this look (WeaponSlots requirement 3)
local PLATE_NAME_LOOK: { string } = string.split([==[
Common Frame AnchorPoint=0.5000,0.5000
Common Frame BackgroundColor3=a3a2a5
Common Frame BackgroundTransparency=1.0000
Common Frame ClipsDescendants=false
Common Frame Position=0.5000,0.0,0.5000,0.0
Common Frame Rotation=0.0000
Common Frame Size=1.0000,0.0,1.0000,0.0
Common Frame ZIndex=5.0000
Common.Bar ImageLabel AnchorPoint=0.5000,0.5000
Common.Bar ImageLabel BackgroundColor3=a3a2a5
Common.Bar ImageLabel BackgroundTransparency=1.0000
Common.Bar ImageLabel ClipsDescendants=false
Common.Bar ImageLabel Image=rbxassetid://91699276001971
Common.Bar ImageLabel ImageColor3=ffffff
Common.Bar ImageLabel ImageRectOffset=0.0000,0.0000
Common.Bar ImageLabel ImageRectSize=0.0000,0.0000
Common.Bar ImageLabel ImageTransparency=0.0000
Common.Bar ImageLabel Position=0.7952,0.0,0.6379,0.0
Common.Bar ImageLabel ResampleMode=Enum.ResamplerMode.Default
Common.Bar ImageLabel Rotation=0.0000
Common.Bar ImageLabel ScaleType=Enum.ScaleType.Stretch
Common.Bar ImageLabel Size=0.4857,0.0,1.3448,0.0
Common.Bar ImageLabel SliceCenter=0.00,0.00,0.00,0.00
Common.Bar ImageLabel SliceScale=1.0000
Common.Bar ImageLabel ZIndex=1.0000
Common.Text Frame AnchorPoint=0.5000,0.5000
Common.Text Frame BackgroundColor3=a3a2a5
Common.Text Frame BackgroundTransparency=1.0000
Common.Text Frame ClipsDescendants=false
Common.Text Frame Position=0.5170,0.0,0.4931,0.0
Common.Text Frame Rotation=0.0000
Common.Text Frame Size=1.0000,0.0,0.9448,0.0
Common.Text Frame ZIndex=2.0000
Common.Text.Shadow TextLabel AnchorPoint=0.5000,0.5000
Common.Text.Shadow TextLabel BackgroundColor3=a3a2a5
Common.Text.Shadow TextLabel BackgroundTransparency=1.0000
Common.Text.Shadow TextLabel ClipsDescendants=false
Common.Text.Shadow TextLabel FontFace=Font { Family = rbxasset://fonts/families/FredokaOne.json, Weight = Regular, Style = Normal }
Common.Text.Shadow TextLabel LineHeight=1.0000
Common.Text.Shadow TextLabel Position=0.5000,0.0,0.5730,0.0
Common.Text.Shadow TextLabel Rotation=0.0000
Common.Text.Shadow TextLabel Size=1.0000,0.0,1.0000,0.0
Common.Text.Shadow TextLabel TextColor3=000000
Common.Text.Shadow TextLabel TextScaled=true
Common.Text.Shadow TextLabel TextSize=8.0000
Common.Text.Shadow TextLabel TextStrokeColor3=000000
Common.Text.Shadow TextLabel TextStrokeTransparency=1.0000
Common.Text.Shadow TextLabel TextTransparency=0.5800
Common.Text.Shadow TextLabel TextWrapped=true
Common.Text.Shadow TextLabel TextXAlignment=Enum.TextXAlignment.Right
Common.Text.Shadow TextLabel TextYAlignment=Enum.TextYAlignment.Center
Common.Text.Shadow TextLabel ZIndex=1.0000
Common.Text.Shadow.UIStroke UIStroke ApplyStrokeMode=Enum.ApplyStrokeMode.Contextual
Common.Text.Shadow.UIStroke UIStroke Color=000000
Common.Text.Shadow.UIStroke UIStroke Enabled=true
Common.Text.Shadow.UIStroke UIStroke LineJoinMode=Enum.LineJoinMode.Round
Common.Text.Shadow.UIStroke UIStroke Thickness=1.1000
Common.Text.Shadow.UIStroke UIStroke Transparency=0.5800
Common.Text.Text TextLabel AnchorPoint=0.5000,0.5000
Common.Text.Text TextLabel BackgroundColor3=a3a2a5
Common.Text.Text TextLabel BackgroundTransparency=1.0000
Common.Text.Text TextLabel ClipsDescendants=false
Common.Text.Text TextLabel FontFace=Font { Family = rbxasset://fonts/families/FredokaOne.json, Weight = Regular, Style = Normal }
Common.Text.Text TextLabel LineHeight=1.0000
Common.Text.Text TextLabel Position=0.5000,0.0,0.5000,0.0
Common.Text.Text TextLabel Rotation=0.0000
Common.Text.Text TextLabel Size=1.0000,0.0,1.0000,0.0
Common.Text.Text TextLabel TextColor3=ffffff
Common.Text.Text TextLabel TextScaled=true
Common.Text.Text TextLabel TextSize=8.0000
Common.Text.Text TextLabel TextStrokeColor3=000000
Common.Text.Text TextLabel TextStrokeTransparency=1.0000
Common.Text.Text TextLabel TextTransparency=0.0000
Common.Text.Text TextLabel TextWrapped=true
Common.Text.Text TextLabel TextXAlignment=Enum.TextXAlignment.Right
Common.Text.Text TextLabel TextYAlignment=Enum.TextYAlignment.Center
Common.Text.Text TextLabel ZIndex=2.0000
Common.Text.Text.UIGradient UIGradient Color=0.000:ffffff 0.500:9c9c9c 1.000:e0e0e0
Common.Text.Text.UIGradient UIGradient Enabled=true
Common.Text.Text.UIGradient UIGradient Offset=0.0000,0.0000
Common.Text.Text.UIGradient UIGradient Rotation=0.0000
Common.Text.Text.UIGradient UIGradient Transparency=0.000:0.0000 0.500:0.0000 1.000:0.0000
Common.Text.Text.UIStroke UIStroke ApplyStrokeMode=Enum.ApplyStrokeMode.Contextual
Common.Text.Text.UIStroke UIStroke Color=000000
Common.Text.Text.UIStroke UIStroke Enabled=true
Common.Text.Text.UIStroke UIStroke LineJoinMode=Enum.LineJoinMode.Round
Common.Text.Text.UIStroke UIStroke Thickness=1.1000
Common.Text.Text.UIStroke UIStroke Transparency=0.7200
Epic Frame AnchorPoint=0.5000,0.5000
Epic Frame BackgroundColor3=a3a2a5
Epic Frame BackgroundTransparency=1.0000
Epic Frame ClipsDescendants=false
Epic Frame Position=0.5000,0.0,0.5000,0.0
Epic Frame Rotation=0.0000
Epic Frame Size=1.0000,0.0,1.0000,0.0
Epic Frame ZIndex=2.0000
Epic.Bar ImageLabel AnchorPoint=0.5000,0.5000
Epic.Bar ImageLabel BackgroundColor3=a3a2a5
Epic.Bar ImageLabel BackgroundTransparency=1.0000
Epic.Bar ImageLabel ClipsDescendants=false
Epic.Bar ImageLabel Image=rbxassetid://79078604950743
Epic.Bar ImageLabel ImageColor3=ffffff
Epic.Bar ImageLabel ImageRectOffset=0.0000,0.0000
Epic.Bar ImageLabel ImageRectSize=0.0000,0.0000
Epic.Bar ImageLabel ImageTransparency=0.0000
Epic.Bar ImageLabel Position=0.7952,0.0,0.6379,0.0
Epic.Bar ImageLabel ResampleMode=Enum.ResamplerMode.Default
Epic.Bar ImageLabel Rotation=0.0000
Epic.Bar ImageLabel ScaleType=Enum.ScaleType.Stretch
Epic.Bar ImageLabel Size=0.4857,0.0,1.3448,0.0
Epic.Bar ImageLabel SliceCenter=0.00,0.00,0.00,0.00
Epic.Bar ImageLabel SliceScale=1.0000
Epic.Bar ImageLabel ZIndex=1.0000
Epic.Text Frame AnchorPoint=0.5000,0.5000
Epic.Text Frame BackgroundColor3=a3a2a5
Epic.Text Frame BackgroundTransparency=1.0000
Epic.Text Frame ClipsDescendants=false
Epic.Text Frame Position=0.5170,0.0,0.4931,0.0
Epic.Text Frame Rotation=0.0000
Epic.Text Frame Size=1.0000,0.0,0.9448,0.0
Epic.Text Frame ZIndex=2.0000
Epic.Text.Shadow TextLabel AnchorPoint=0.5000,0.5000
Epic.Text.Shadow TextLabel BackgroundColor3=a3a2a5
Epic.Text.Shadow TextLabel BackgroundTransparency=1.0000
Epic.Text.Shadow TextLabel ClipsDescendants=false
Epic.Text.Shadow TextLabel FontFace=Font { Family = rbxasset://fonts/families/FredokaOne.json, Weight = Regular, Style = Normal }
Epic.Text.Shadow TextLabel LineHeight=1.0000
Epic.Text.Shadow TextLabel Position=0.5000,0.0,0.5730,0.0
Epic.Text.Shadow TextLabel Rotation=0.0000
Epic.Text.Shadow TextLabel Size=1.0000,0.0,1.0000,0.0
Epic.Text.Shadow TextLabel TextColor3=000000
Epic.Text.Shadow TextLabel TextScaled=true
Epic.Text.Shadow TextLabel TextSize=8.0000
Epic.Text.Shadow TextLabel TextStrokeColor3=000000
Epic.Text.Shadow TextLabel TextStrokeTransparency=1.0000
Epic.Text.Shadow TextLabel TextTransparency=0.5800
Epic.Text.Shadow TextLabel TextWrapped=true
Epic.Text.Shadow TextLabel TextXAlignment=Enum.TextXAlignment.Right
Epic.Text.Shadow TextLabel TextYAlignment=Enum.TextYAlignment.Center
Epic.Text.Shadow TextLabel ZIndex=1.0000
Epic.Text.Shadow.UIStroke UIStroke ApplyStrokeMode=Enum.ApplyStrokeMode.Contextual
Epic.Text.Shadow.UIStroke UIStroke Color=000000
Epic.Text.Shadow.UIStroke UIStroke Enabled=true
Epic.Text.Shadow.UIStroke UIStroke LineJoinMode=Enum.LineJoinMode.Round
Epic.Text.Shadow.UIStroke UIStroke Thickness=1.1000
Epic.Text.Shadow.UIStroke UIStroke Transparency=0.5800
Epic.Text.Text TextLabel AnchorPoint=0.5000,0.5000
Epic.Text.Text TextLabel BackgroundColor3=a3a2a5
Epic.Text.Text TextLabel BackgroundTransparency=1.0000
Epic.Text.Text TextLabel ClipsDescendants=false
Epic.Text.Text TextLabel FontFace=Font { Family = rbxasset://fonts/families/FredokaOne.json, Weight = Regular, Style = Normal }
Epic.Text.Text TextLabel LineHeight=1.0000
Epic.Text.Text TextLabel Position=0.5000,0.0,0.5000,0.0
Epic.Text.Text TextLabel Rotation=0.0000
Epic.Text.Text TextLabel Size=1.0000,0.0,1.0000,0.0
Epic.Text.Text TextLabel TextColor3=ffffff
Epic.Text.Text TextLabel TextScaled=true
Epic.Text.Text TextLabel TextSize=8.0000
Epic.Text.Text TextLabel TextStrokeColor3=000000
Epic.Text.Text TextLabel TextStrokeTransparency=1.0000
Epic.Text.Text TextLabel TextTransparency=0.0000
Epic.Text.Text TextLabel TextWrapped=true
Epic.Text.Text TextLabel TextXAlignment=Enum.TextXAlignment.Right
Epic.Text.Text TextLabel TextYAlignment=Enum.TextYAlignment.Center
Epic.Text.Text TextLabel ZIndex=2.0000
Epic.Text.Text.UIGradient UIGradient Color=0.000:ff00ee 0.500:9900ff 1.000:ff00ee
Epic.Text.Text.UIGradient UIGradient Enabled=true
Epic.Text.Text.UIGradient UIGradient Offset=0.0000,0.0000
Epic.Text.Text.UIGradient UIGradient Rotation=0.0000
Epic.Text.Text.UIGradient UIGradient Transparency=0.000:0.0000 0.500:0.0000 1.000:0.0000
Epic.Text.Text.UIStroke UIStroke ApplyStrokeMode=Enum.ApplyStrokeMode.Contextual
Epic.Text.Text.UIStroke UIStroke Color=000000
Epic.Text.Text.UIStroke UIStroke Enabled=true
Epic.Text.Text.UIStroke UIStroke LineJoinMode=Enum.LineJoinMode.Round
Epic.Text.Text.UIStroke UIStroke Thickness=1.1000
Epic.Text.Text.UIStroke UIStroke Transparency=0.7200
Legendary Frame AnchorPoint=0.5000,0.5000
Legendary Frame BackgroundColor3=a3a2a5
Legendary Frame BackgroundTransparency=1.0000
Legendary Frame ClipsDescendants=false
Legendary Frame Position=0.5000,0.0,0.5000,0.0
Legendary Frame Rotation=0.0000
Legendary Frame Size=1.0000,0.0,1.0000,0.0
Legendary Frame ZIndex=1.0000
Legendary.Bar ImageLabel AnchorPoint=0.5000,0.5000
Legendary.Bar ImageLabel BackgroundColor3=a3a2a5
Legendary.Bar ImageLabel BackgroundTransparency=1.0000
Legendary.Bar ImageLabel ClipsDescendants=false
Legendary.Bar ImageLabel Image=rbxassetid://138605903913470
Legendary.Bar ImageLabel ImageColor3=ffffff
Legendary.Bar ImageLabel ImageRectOffset=0.0000,0.0000
Legendary.Bar ImageLabel ImageRectSize=0.0000,0.0000
Legendary.Bar ImageLabel ImageTransparency=0.0000
Legendary.Bar ImageLabel Position=0.7952,0.0,0.6379,0.0
Legendary.Bar ImageLabel ResampleMode=Enum.ResamplerMode.Default
Legendary.Bar ImageLabel Rotation=0.0000
Legendary.Bar ImageLabel ScaleType=Enum.ScaleType.Stretch
Legendary.Bar ImageLabel Size=0.4857,0.0,1.3448,0.0
Legendary.Bar ImageLabel SliceCenter=0.00,0.00,0.00,0.00
Legendary.Bar ImageLabel SliceScale=1.0000
Legendary.Bar ImageLabel ZIndex=1.0000
Legendary.Text Frame AnchorPoint=0.5000,0.5000
Legendary.Text Frame BackgroundColor3=a3a2a5
Legendary.Text Frame BackgroundTransparency=1.0000
Legendary.Text Frame ClipsDescendants=false
Legendary.Text Frame Position=0.5170,0.0,0.4931,0.0
Legendary.Text Frame Rotation=0.0000
Legendary.Text Frame Size=1.0000,0.0,0.9448,0.0
Legendary.Text Frame ZIndex=2.0000
Legendary.Text.Shadow TextLabel AnchorPoint=0.5000,0.5000
Legendary.Text.Shadow TextLabel BackgroundColor3=a3a2a5
Legendary.Text.Shadow TextLabel BackgroundTransparency=1.0000
Legendary.Text.Shadow TextLabel ClipsDescendants=false
Legendary.Text.Shadow TextLabel FontFace=Font { Family = rbxasset://fonts/families/FredokaOne.json, Weight = Regular, Style = Normal }
Legendary.Text.Shadow TextLabel LineHeight=1.0000
Legendary.Text.Shadow TextLabel Position=0.5000,0.0,0.5730,0.0
Legendary.Text.Shadow TextLabel Rotation=0.0000
Legendary.Text.Shadow TextLabel Size=1.0000,0.0,1.0000,0.0
Legendary.Text.Shadow TextLabel TextColor3=000000
Legendary.Text.Shadow TextLabel TextScaled=true
Legendary.Text.Shadow TextLabel TextSize=8.0000
Legendary.Text.Shadow TextLabel TextStrokeColor3=000000
Legendary.Text.Shadow TextLabel TextStrokeTransparency=1.0000
Legendary.Text.Shadow TextLabel TextTransparency=0.5800
Legendary.Text.Shadow TextLabel TextWrapped=true
Legendary.Text.Shadow TextLabel TextXAlignment=Enum.TextXAlignment.Right
Legendary.Text.Shadow TextLabel TextYAlignment=Enum.TextYAlignment.Center
Legendary.Text.Shadow TextLabel ZIndex=1.0000
Legendary.Text.Shadow.UIStroke UIStroke ApplyStrokeMode=Enum.ApplyStrokeMode.Contextual
Legendary.Text.Shadow.UIStroke UIStroke Color=000000
Legendary.Text.Shadow.UIStroke UIStroke Enabled=true
Legendary.Text.Shadow.UIStroke UIStroke LineJoinMode=Enum.LineJoinMode.Round
Legendary.Text.Shadow.UIStroke UIStroke Thickness=1.1000
Legendary.Text.Shadow.UIStroke UIStroke Transparency=0.5800
Legendary.Text.Text TextLabel AnchorPoint=0.5000,0.5000
Legendary.Text.Text TextLabel BackgroundColor3=a3a2a5
Legendary.Text.Text TextLabel BackgroundTransparency=1.0000
Legendary.Text.Text TextLabel ClipsDescendants=false
Legendary.Text.Text TextLabel FontFace=Font { Family = rbxasset://fonts/families/FredokaOne.json, Weight = Regular, Style = Normal }
Legendary.Text.Text TextLabel LineHeight=1.0000
Legendary.Text.Text TextLabel Position=0.5000,0.0,0.5000,0.0
Legendary.Text.Text TextLabel Rotation=0.0000
Legendary.Text.Text TextLabel Size=1.0000,0.0,1.0000,0.0
Legendary.Text.Text TextLabel TextColor3=ffffff
Legendary.Text.Text TextLabel TextScaled=true
Legendary.Text.Text TextLabel TextSize=8.0000
Legendary.Text.Text TextLabel TextStrokeColor3=000000
Legendary.Text.Text TextLabel TextStrokeTransparency=1.0000
Legendary.Text.Text TextLabel TextTransparency=0.0000
Legendary.Text.Text TextLabel TextWrapped=true
Legendary.Text.Text TextLabel TextXAlignment=Enum.TextXAlignment.Right
Legendary.Text.Text TextLabel TextYAlignment=Enum.TextYAlignment.Center
Legendary.Text.Text TextLabel ZIndex=2.0000
Legendary.Text.Text.UIGradient UIGradient Color=0.000:ffea00 0.500:ff8000 1.000:ffea00
Legendary.Text.Text.UIGradient UIGradient Enabled=true
Legendary.Text.Text.UIGradient UIGradient Offset=0.0000,0.0000
Legendary.Text.Text.UIGradient UIGradient Rotation=0.0000
Legendary.Text.Text.UIGradient UIGradient Transparency=0.000:0.0000 0.500:0.0000 1.000:0.0000
Legendary.Text.Text.UIStroke UIStroke ApplyStrokeMode=Enum.ApplyStrokeMode.Contextual
Legendary.Text.Text.UIStroke UIStroke Color=000000
Legendary.Text.Text.UIStroke UIStroke Enabled=true
Legendary.Text.Text.UIStroke UIStroke LineJoinMode=Enum.LineJoinMode.Round
Legendary.Text.Text.UIStroke UIStroke Thickness=1.1000
Legendary.Text.Text.UIStroke UIStroke Transparency=0.7200
Rare Frame AnchorPoint=0.5000,0.5000
Rare Frame BackgroundColor3=a3a2a5
Rare Frame BackgroundTransparency=1.0000
Rare Frame ClipsDescendants=false
Rare Frame Position=0.5000,0.0,0.5000,0.0
Rare Frame Rotation=0.0000
Rare Frame Size=1.0000,0.0,1.0000,0.0
Rare Frame ZIndex=3.0000
Rare.Bar ImageLabel AnchorPoint=0.5000,0.5000
Rare.Bar ImageLabel BackgroundColor3=a3a2a5
Rare.Bar ImageLabel BackgroundTransparency=1.0000
Rare.Bar ImageLabel ClipsDescendants=false
Rare.Bar ImageLabel Image=rbxassetid://135631540720649
Rare.Bar ImageLabel ImageColor3=ffffff
Rare.Bar ImageLabel ImageRectOffset=0.0000,0.0000
Rare.Bar ImageLabel ImageRectSize=0.0000,0.0000
Rare.Bar ImageLabel ImageTransparency=0.0000
Rare.Bar ImageLabel Position=0.7952,0.0,0.6379,0.0
Rare.Bar ImageLabel ResampleMode=Enum.ResamplerMode.Default
Rare.Bar ImageLabel Rotation=0.0000
Rare.Bar ImageLabel ScaleType=Enum.ScaleType.Stretch
Rare.Bar ImageLabel Size=0.4857,0.0,1.3448,0.0
Rare.Bar ImageLabel SliceCenter=0.00,0.00,0.00,0.00
Rare.Bar ImageLabel SliceScale=1.0000
Rare.Bar ImageLabel ZIndex=1.0000
Rare.Text Frame AnchorPoint=0.5000,0.5000
Rare.Text Frame BackgroundColor3=a3a2a5
Rare.Text Frame BackgroundTransparency=1.0000
Rare.Text Frame ClipsDescendants=false
Rare.Text Frame Position=0.5170,0.0,0.4931,0.0
Rare.Text Frame Rotation=0.0000
Rare.Text Frame Size=1.0000,0.0,0.9448,0.0
Rare.Text Frame ZIndex=2.0000
Rare.Text.Shadow TextLabel AnchorPoint=0.5000,0.5000
Rare.Text.Shadow TextLabel BackgroundColor3=a3a2a5
Rare.Text.Shadow TextLabel BackgroundTransparency=1.0000
Rare.Text.Shadow TextLabel ClipsDescendants=false
Rare.Text.Shadow TextLabel FontFace=Font { Family = rbxasset://fonts/families/FredokaOne.json, Weight = Regular, Style = Normal }
Rare.Text.Shadow TextLabel LineHeight=1.0000
Rare.Text.Shadow TextLabel Position=0.5000,0.0,0.5730,0.0
Rare.Text.Shadow TextLabel Rotation=0.0000
Rare.Text.Shadow TextLabel Size=1.0000,0.0,1.0000,0.0
Rare.Text.Shadow TextLabel TextColor3=000000
Rare.Text.Shadow TextLabel TextScaled=true
Rare.Text.Shadow TextLabel TextSize=8.0000
Rare.Text.Shadow TextLabel TextStrokeColor3=000000
Rare.Text.Shadow TextLabel TextStrokeTransparency=1.0000
Rare.Text.Shadow TextLabel TextTransparency=0.5800
Rare.Text.Shadow TextLabel TextWrapped=true
Rare.Text.Shadow TextLabel TextXAlignment=Enum.TextXAlignment.Right
Rare.Text.Shadow TextLabel TextYAlignment=Enum.TextYAlignment.Center
Rare.Text.Shadow TextLabel ZIndex=1.0000
Rare.Text.Shadow.UIStroke UIStroke ApplyStrokeMode=Enum.ApplyStrokeMode.Contextual
Rare.Text.Shadow.UIStroke UIStroke Color=000000
Rare.Text.Shadow.UIStroke UIStroke Enabled=true
Rare.Text.Shadow.UIStroke UIStroke LineJoinMode=Enum.LineJoinMode.Round
Rare.Text.Shadow.UIStroke UIStroke Thickness=1.1000
Rare.Text.Shadow.UIStroke UIStroke Transparency=0.5800
Rare.Text.Text TextLabel AnchorPoint=0.5000,0.5000
Rare.Text.Text TextLabel BackgroundColor3=a3a2a5
Rare.Text.Text TextLabel BackgroundTransparency=1.0000
Rare.Text.Text TextLabel ClipsDescendants=false
Rare.Text.Text TextLabel FontFace=Font { Family = rbxasset://fonts/families/FredokaOne.json, Weight = Regular, Style = Normal }
Rare.Text.Text TextLabel LineHeight=1.0000
Rare.Text.Text TextLabel Position=0.5000,0.0,0.5000,0.0
Rare.Text.Text TextLabel Rotation=0.0000
Rare.Text.Text TextLabel Size=1.0000,0.0,1.0000,0.0
Rare.Text.Text TextLabel TextColor3=ffffff
Rare.Text.Text TextLabel TextScaled=true
Rare.Text.Text TextLabel TextSize=8.0000
Rare.Text.Text TextLabel TextStrokeColor3=000000
Rare.Text.Text TextLabel TextStrokeTransparency=1.0000
Rare.Text.Text TextLabel TextTransparency=0.0000
Rare.Text.Text TextLabel TextWrapped=true
Rare.Text.Text TextLabel TextXAlignment=Enum.TextXAlignment.Right
Rare.Text.Text TextLabel TextYAlignment=Enum.TextYAlignment.Center
Rare.Text.Text TextLabel ZIndex=2.0000
Rare.Text.Text.UIGradient UIGradient Color=0.000:6efff3 0.500:0095ff 1.000:6efff3
Rare.Text.Text.UIGradient UIGradient Enabled=true
Rare.Text.Text.UIGradient UIGradient Offset=0.0000,0.0000
Rare.Text.Text.UIGradient UIGradient Rotation=0.0000
Rare.Text.Text.UIGradient UIGradient Transparency=0.000:0.0000 0.500:0.0000 1.000:0.0000
Rare.Text.Text.UIStroke UIStroke ApplyStrokeMode=Enum.ApplyStrokeMode.Contextual
Rare.Text.Text.UIStroke UIStroke Color=000000
Rare.Text.Text.UIStroke UIStroke Enabled=true
Rare.Text.Text.UIStroke UIStroke LineJoinMode=Enum.LineJoinMode.Round
Rare.Text.Text.UIStroke UIStroke Thickness=1.1000
Rare.Text.Text.UIStroke UIStroke Transparency=0.7200
Uncommon Frame AnchorPoint=0.5000,0.5000
Uncommon Frame BackgroundColor3=a3a2a5
Uncommon Frame BackgroundTransparency=1.0000
Uncommon Frame ClipsDescendants=false
Uncommon Frame Position=0.5000,0.0,0.5000,0.0
Uncommon Frame Rotation=0.0000
Uncommon Frame Size=1.0000,0.0,1.0000,0.0
Uncommon Frame ZIndex=4.0000
Uncommon.Bar ImageLabel AnchorPoint=0.5000,0.5000
Uncommon.Bar ImageLabel BackgroundColor3=a3a2a5
Uncommon.Bar ImageLabel BackgroundTransparency=1.0000
Uncommon.Bar ImageLabel ClipsDescendants=false
Uncommon.Bar ImageLabel Image=rbxassetid://72784110804880
Uncommon.Bar ImageLabel ImageColor3=ffffff
Uncommon.Bar ImageLabel ImageRectOffset=0.0000,0.0000
Uncommon.Bar ImageLabel ImageRectSize=0.0000,0.0000
Uncommon.Bar ImageLabel ImageTransparency=0.0000
Uncommon.Bar ImageLabel Position=0.7952,0.0,0.6379,0.0
Uncommon.Bar ImageLabel ResampleMode=Enum.ResamplerMode.Default
Uncommon.Bar ImageLabel Rotation=0.0000
Uncommon.Bar ImageLabel ScaleType=Enum.ScaleType.Stretch
Uncommon.Bar ImageLabel Size=0.4857,0.0,1.3448,0.0
Uncommon.Bar ImageLabel SliceCenter=0.00,0.00,0.00,0.00
Uncommon.Bar ImageLabel SliceScale=1.0000
Uncommon.Bar ImageLabel ZIndex=1.0000
Uncommon.Text Frame AnchorPoint=0.5000,0.5000
Uncommon.Text Frame BackgroundColor3=a3a2a5
Uncommon.Text Frame BackgroundTransparency=1.0000
Uncommon.Text Frame ClipsDescendants=false
Uncommon.Text Frame Position=0.5170,0.0,0.4931,0.0
Uncommon.Text Frame Rotation=0.0000
Uncommon.Text Frame Size=1.0000,0.0,0.9448,0.0
Uncommon.Text Frame ZIndex=2.0000
Uncommon.Text.Shadow TextLabel AnchorPoint=0.5000,0.5000
Uncommon.Text.Shadow TextLabel BackgroundColor3=a3a2a5
Uncommon.Text.Shadow TextLabel BackgroundTransparency=1.0000
Uncommon.Text.Shadow TextLabel ClipsDescendants=false
Uncommon.Text.Shadow TextLabel FontFace=Font { Family = rbxasset://fonts/families/FredokaOne.json, Weight = Regular, Style = Normal }
Uncommon.Text.Shadow TextLabel LineHeight=1.0000
Uncommon.Text.Shadow TextLabel Position=0.5000,0.0,0.5730,0.0
Uncommon.Text.Shadow TextLabel Rotation=0.0000
Uncommon.Text.Shadow TextLabel Size=1.0000,0.0,1.0000,0.0
Uncommon.Text.Shadow TextLabel TextColor3=000000
Uncommon.Text.Shadow TextLabel TextScaled=true
Uncommon.Text.Shadow TextLabel TextSize=8.0000
Uncommon.Text.Shadow TextLabel TextStrokeColor3=000000
Uncommon.Text.Shadow TextLabel TextStrokeTransparency=1.0000
Uncommon.Text.Shadow TextLabel TextTransparency=0.5800
Uncommon.Text.Shadow TextLabel TextWrapped=true
Uncommon.Text.Shadow TextLabel TextXAlignment=Enum.TextXAlignment.Right
Uncommon.Text.Shadow TextLabel TextYAlignment=Enum.TextYAlignment.Center
Uncommon.Text.Shadow TextLabel ZIndex=1.0000
Uncommon.Text.Shadow.UIStroke UIStroke ApplyStrokeMode=Enum.ApplyStrokeMode.Contextual
Uncommon.Text.Shadow.UIStroke UIStroke Color=000000
Uncommon.Text.Shadow.UIStroke UIStroke Enabled=true
Uncommon.Text.Shadow.UIStroke UIStroke LineJoinMode=Enum.LineJoinMode.Round
Uncommon.Text.Shadow.UIStroke UIStroke Thickness=1.1000
Uncommon.Text.Shadow.UIStroke UIStroke Transparency=0.5800
Uncommon.Text.Text TextLabel AnchorPoint=0.5000,0.5000
Uncommon.Text.Text TextLabel BackgroundColor3=a3a2a5
Uncommon.Text.Text TextLabel BackgroundTransparency=1.0000
Uncommon.Text.Text TextLabel ClipsDescendants=false
Uncommon.Text.Text TextLabel FontFace=Font { Family = rbxasset://fonts/families/FredokaOne.json, Weight = Regular, Style = Normal }
Uncommon.Text.Text TextLabel LineHeight=1.0000
Uncommon.Text.Text TextLabel Position=0.5000,0.0,0.5000,0.0
Uncommon.Text.Text TextLabel Rotation=0.0000
Uncommon.Text.Text TextLabel Size=1.0000,0.0,1.0000,0.0
Uncommon.Text.Text TextLabel TextColor3=ffffff
Uncommon.Text.Text TextLabel TextScaled=true
Uncommon.Text.Text TextLabel TextSize=8.0000
Uncommon.Text.Text TextLabel TextStrokeColor3=000000
Uncommon.Text.Text TextLabel TextStrokeTransparency=1.0000
Uncommon.Text.Text TextLabel TextTransparency=0.0000
Uncommon.Text.Text TextLabel TextWrapped=true
Uncommon.Text.Text TextLabel TextXAlignment=Enum.TextXAlignment.Right
Uncommon.Text.Text TextLabel TextYAlignment=Enum.TextYAlignment.Center
Uncommon.Text.Text TextLabel ZIndex=2.0000
Uncommon.Text.Text.UIGradient UIGradient Color=0.000:70ff91 0.500:00bc2c 1.000:70ff91
Uncommon.Text.Text.UIGradient UIGradient Enabled=true
Uncommon.Text.Text.UIGradient UIGradient Offset=0.0000,0.0000
Uncommon.Text.Text.UIGradient UIGradient Rotation=0.0000
Uncommon.Text.Text.UIGradient UIGradient Transparency=0.000:0.0000 0.500:0.0000 1.000:0.0000
Uncommon.Text.Text.UIStroke UIStroke ApplyStrokeMode=Enum.ApplyStrokeMode.Contextual
Uncommon.Text.Text.UIStroke UIStroke Color=000000
Uncommon.Text.Text.UIStroke UIStroke Enabled=true
Uncommon.Text.Text.UIStroke UIStroke LineJoinMode=Enum.LineJoinMode.Round
Uncommon.Text.Text.UIStroke UIStroke Thickness=1.1000
Uncommon.Text.Text.UIStroke UIStroke Transparency=0.7200]==], "\n")
local PLATE_NAME_SIZE = Vector2.new(525, 36.25)

------------------------------------------------------------------------------------------------
-- Through GameplayHUDNew on a real Store
------------------------------------------------------------------------------------------------

type HudRig = { Host: Folder, Gui: ScreenGui, Root: any, Store: any, Hud: any, Calls: { string }, T: number, S0: number, Done: () -> () }
local function hudRig(source: ScreenGui?): HudRig?
	if source == nil then
		return nil
	end
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	if gui == nil then
		host:Destroy()
		return nil
	end
	local calls: { string } = {}
	local actions = setmetatable({}, {
		__index = function(_, name: string)
			return function(...)
				local parts = {}
				for _, value in { ... } do
					table.insert(parts, tostring(value))
				end
				table.insert(calls, name .. "(" .. table.concat(parts, ",") .. ")")
			end
		end,
	})
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 4 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id <= 2 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, id)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.Alive, true)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	store:ApplyAttribute(1, ATTR.WeaponPrimary, "InkAK")
	store:ApplyAttribute(1, ATTR.WeaponSecondary, "InkPistol")
	store:ApplyAttribute(1, ATTR.WeaponUtility, "InkGrenade")
	store:ApplyAttribute(1, ATTR.ActiveSlot, 1)
	local s0 = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = s0 + 90, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 0 }, { Id = 2, Score = 0 } }, Combatants = {} })
	local motion = HudMotion.new()
	motion:Intro(0)
	local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions :: any, Motion = motion })
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		if hud ~= nil then
			pcall(hud.Destroy, hud)
		end
		host:Destroy()
	end
	table.insert(open, close)
	return { Host = host, Gui = gui, Root = gui:FindFirstChild("Screen"), Store = store, Hud = hud, Calls = calls, T = 0, S0 = s0, Done = close }
end
local function stepHud(r: HudRig, n: number, device: string?)
	for _ = 1, n do
		r.T += 1 / 60
		r.Hud:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.S0 + r.T, Device = device or "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = false, BoardOpen = false })
	end
end

------------------------------------------------------------------------------------------------

return function(t: TestKit.Context)
	t.describe("GameplayHUDNew.Cards (the WeaponSlots gun row)", function()
		t.afterEach(function()
			for _, close in open do
				pcall(close)
			end
			table.clear(open)
		end)

		t.it("the card template: GunSlots is the Figma box with SlotStyle Cards; three cards with every part, drawn Common / Uncommon / Rare; no number row; anchors 0.5", function()
			local source = cardTemplate()
			if source == nil then
				t.fail(NO_RIG)
				return
			end
			local slots = find(source, "Screen.GunSlots") :: GuiObject
			t.expect(slots:GetAttribute("SlotStyle")).toBe("Cards")
			local pos, size = HudGeometry.solve(slots, Vector2.new(1920, 1080))
			t.expect(pos).toBeCloseTo(Vector2.new(1338, 882), 0.5)
			t.expect(size).toBeCloseTo(Vector2.new(553, 134), 0.5)
			local missing = {}
			for index = 1, 3 do
				local button = slots:FindFirstChild("Slot" .. index)
				if button == nil or not button:IsA("GuiButton") then
					table.insert(missing, "Slot" .. index .. " (a GuiButton)")
					continue
				end
				for _, part in {
					"Square.Face.UIGradient", "Square.Face.Bottom.UIGradient", "Square.Face.Pattern.UIGradient", "Square.Face.Band",
					"Square.Face.Shine", "Square.Face.Sheen.UIGradient", "Square.Face.Flash", "Held.Frame", "Held.Fill.UIGradient",
					"Held.Bottom.UIGradient", "Held.Pattern.UIGradient", "Held.Band", "Held.Shine", "Held.BandFill.UIGradient",
					"Held.Sheen.UIGradient", "Held.Flash", "Render", "Title.Shadow", "Title.Text", "Badge.Gloss", "Badge.Key",
				} do
					if find(button, part) == nil then
						table.insert(missing, "Slot" .. index .. "." .. part)
					end
				end
			end
			t.expect(table.concat(missing, ", ")).toBe("")
			t.expect(slots:FindFirstChild("Numbers")).toBeNil() -- the badges show the keys
			t.expect(find(slots, "WeaponName.Legendary.Bar") ~= nil).toBe(true) -- the live name states stay
			-- as drawn (the binder repaints each card in its gun's rarity): Slot1 Common, Slot2 Uncommon, Slot3 Rare
			if Cards ~= nil then
				for index, tier in { "Common", "Uncommon", "Rare" } do
					local face = Cards.Tiers[tier]
					t.expect(hex(find(slots, "Slot" .. index .. ".Square.Face.Band").ImageColor3)).toBe(hex(Color3.fromHex(face.Band)))
					t.expect(hex(find(slots, "Slot" .. index .. ".Held.Band").ImageColor3)).toBe(hex(Color3.fromHex(face.Band)))
					t.expect(hex(find(slots, "Slot" .. index .. ".Square.Face.UIGradient").Color.Keypoints[1].Value)).toBe(hex(Color3.fromHex(face.Light[1])))
				end
			end
			local off = {}
			for _, d in slots:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					table.insert(off, d:GetFullName())
				end
			end
			t.expect(table.concat(off, ", ")).toBe("")
		end)

		t.it("pure helpers: layout, pop, bump, shake, badgeText, titleOf, reveal, paint, Tiers", function()
			if Cards == nil then
				t.fail(NO_RIG)
				return
			end
			-- (W2) the right edge 545 and the bottom 134 fixed, 20 px apart, whatever is held
			local a = Cards.layout({ 125, 100, 100 })
			t.expect(a[1].X).toBeCloseTo(180, 1e-9)
			t.expect(a[1].Y).toBeCloseTo(9, 1e-9)
			t.expect(a[2].X).toBeCloseTo(325, 1e-9)
			t.expect(a[3].X + a[3].W).toBeCloseTo(545, 1e-9)
			t.expect(a[3].Y).toBeCloseTo(34, 1e-9)
			local b = Cards.layout({ 100, 100, 125 })
			t.expect(b[3].X).toBeCloseTo(420, 1e-9)
			t.expect(b[2].X).toBeCloseTo(300, 1e-9)
			t.expect(b[1].X).toBeCloseTo(180, 1e-9)
			local mid = Cards.layout({ 112.5, 100, 112.5 })
			t.expect(mid[3].X + mid[3].W).toBeCloseTo(545, 1e-9)
			t.expect(mid[2].X - (mid[1].X + mid[1].W)).toBeCloseTo(20, 1e-9)
			t.expect(Cards.Right).toBe(545)
			t.expect(Cards.Bottom).toBe(134)
			-- (user 2026-10-20) x1.15 of the Figma's 100 / 125; the left edge 131 whatever is held
			t.expect(Cards.Idle).toBe(115)
			t.expect(Cards.HeldSize).toBe(144)
			t.expect(Cards.IdleGunFade).toBe(0.5)
			t.expect(Cards.layout({ HELD, IDLE, IDLE })[1].X).toBeCloseTo(131, 1e-9)
			t.expect(Cards.layout({ IDLE, IDLE, HELD })[1].X).toBeCloseTo(131, 1e-9)
			t.expect(Cards.layout({ IDLE, IDLE, HELD })[3].Y).toBeCloseTo(134 - 144, 1e-9)
			t.expect(Cards.Gap).toBe(20)
			t.expect(Cards.NameGap).toBe(8)
			-- pops and bumps: one overshoot, back to 1
			t.expect(Cards.pop(-1, 0.28, 0, 1.12)).toBe(0)
			t.expect(Cards.pop(0, 0.28, 0, 1.12)).toBe(0)
			t.expect(Cards.pop(0.28 * 0.55, 0.28, 0, 1.12)).toBeCloseTo(1.12, 1e-6)
			t.expect(Cards.pop(0.28, 0.28, 0, 1.12)).toBe(1)
			t.expect(Cards.bump(0, 0.25, 1.06)).toBe(1)
			t.expect(Cards.bump(0.075, 0.25, 1.06)).toBeCloseTo(1.06, 1e-6)
			t.expect(Cards.bump(0.25, 0.25, 1.06)).toBe(1)
			for _, at in { 0.01, 0.05, 0.12, 0.2, 0.24 } do
				local v = Cards.bump(at, 0.25, 1.06)
				t.expect(v >= 1 and v <= 1.06 + 1e-9).toBe(true)
			end
			-- (W6) a dying shake within +-3 px
			t.expect(Cards.shake(0, 0.3, 3)).toBe(0)
			t.expect(Cards.shake(0.3, 0.3, 3)).toBe(0)
			t.expect(Cards.shake(1 / (4 * 26), 0.3, 3)).toBeCloseTo(3 * (1 - 1 / (4 * 26) / 0.3), 1e-6)
			for _, at in { 0.02, 0.1, 0.2, 0.29 } do
				t.expect(math.abs(Cards.shake(at, 0.3, 3)) <= 3 * (1 - at / 0.3) + 1e-9).toBe(true)
			end
			-- (W9) the d-pad words become arrows; keys stay
			t.expect(Cards.badgeText("LEFT")).toBe(ARROW[1])
			t.expect(Cards.badgeText("UP")).toBe(ARROW[2])
			t.expect(Cards.badgeText("RIGHT")).toBe(ARROW[3])
			t.expect(Cards.badgeText("DOWN")).toBe("\u{25BC}")
			t.expect(Cards.badgeText("left")).toBe(ARROW[1])
			t.expect(Cards.badgeText("1")).toBe("1")
			t.expect(Cards.badgeText("RB")).toBe("RB")
			-- (D24) the skin's name, else the gun's, in capitals
			t.expect(Cards.titleOf("Ink AK", "Koi Pond")).toBe("KOI POND")
			t.expect(Cards.titleOf("Ink AK", nil)).toBe("INK AK")
			t.expect(Cards.titleOf("Ink AK", "")).toBe("INK AK")
			-- a left-to-right reveal with a soft edge
			t.expect(Cards.reveal(0).Keypoints[1].Value).toBe(1)
			t.expect(Cards.reveal(1).Keypoints[1].Value).toBe(0)
			local half = Cards.reveal(0.5, 0.12)
			t.expect(seqAt(half, 0.2)).toBeCloseTo(0, 1e-6)
			t.expect(seqAt(half, 0.44)).toBeCloseTo(0.5, 1e-6)
			t.expect(seqAt(half, 0.7)).toBeCloseTo(1, 1e-6)
			local sliver = Cards.reveal(0.05, 0.12)
			t.expect(seqAt(sliver, 0) > 0 and seqAt(sliver, 0) < 1).toBe(true)
			t.expect(seqAt(sliver, 0.5)).toBe(1)
			for _, p in { 0.001, 0.12, 0.5, 0.999, 0.9999 } do
				local keys = Cards.reveal(p, 0.15).Keypoints
				for index = 2, #keys do
					t.expect(keys[index].Time > keys[index - 1].Time).toBe(true)
				end
			end
			-- (D23) every tier has a face; the paint follows Cards.Tiers; unknown tiers wear Common
			for _, tier in HudNew.TierOrder do
				t.expect(Cards.Tiers[tier] ~= nil).toBe(true)
			end
			local epic = Cards.paint("Epic")
			t.expect(hex(epic.Band)).toBe("b65cff")
			t.expect(hex(epic.Stroke)).toBe("5a1499")
			t.expect(hex(epic.Light.Keypoints[1].Value)).toBe("f1c4ff")
			t.expect(hex(epic.Bottom.Keypoints[1].Value)).toBe("c77dff")
			t.expect(hex(epic.Bottom.Keypoints[3].Value)).toBe("7a1fe0")
			t.expect(epic.PatternAlpha.Keypoints[1].Value).toBeCloseTo(0.6, 1e-6)
			local gold = Cards.paint("Legendary")
			t.expect(hex(gold.Band)).toBe("ffcf3a")
			t.expect(hex(gold.Stroke)).toBe("8a3f00")
			t.expect(hex(Cards.paint("NoSuchTier").Band)).toBe(hex(Cards.paint("Common").Band))
		end)

		t.it("binds only a card row: nil without SlotStyle Cards or without three cards", function()
			local source = cardTemplate()
			if Cards == nil or source == nil then
				t.fail(NO_RIG)
				return
			end
			local log: Log = { Names = {}, Sounds = {}, Acts = {}, Taps = {} }
			local host = Instance.new("Folder")
			table.insert(open, function()
				host:Destroy()
			end)
			local gui = ScreenCloner.CloneScreen(source, host)
			local slots = find(gui, "Screen.GunSlots")
			slots:SetAttribute("SlotStyle", nil)
			t.expect(Cards.new({ Root = slots, Name = slots.WeaponName, Lib = makeLib(log) })).toBeNil()
			slots:SetAttribute("SlotStyle", "Cards")
			slots.Slot3:Destroy()
			t.expect(Cards.new({ Root = slots, Name = slots.WeaponName, Lib = makeLib(log) })).toBeNil()
		end)

		t.it("(W2) the held card springs to 144, the others to 115: the right edge at 545, the bottom at 134, 20 px apart, through a switch", function()
			local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }))
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 40)
			local i = r.Cards:Inspect()
			t.expect(i.Style).toBe("Cards")
			t.expect(i.Held).toBe(1)
			t.expect(i.Sizes[1]).toBe(HELD)
			t.expect(i.Sizes[2]).toBe(IDLE)
			t.expect(i.Sizes[3]).toBe(IDLE)
			local b1, b2, b3 = boxOf(card(r, 1)), boxOf(card(r, 2)), boxOf(card(r, 3))
			t.expect(b1.W).toBeCloseTo(HELD, PX)
			t.expect(b2.W).toBeCloseTo(IDLE, PX)
			t.expect(b1.X).toBeCloseTo(LEFT, PX)
			t.expect(b2.X - b1.Right).toBeCloseTo(20, PX)
			t.expect(b3.X - b2.Right).toBeCloseTo(20, PX)
			t.expect(b3.Right).toBeCloseTo(545, PX)
			for index = 1, 3 do
				local b = boxOf(card(r, index))
				t.expect(b.Bottom).toBeCloseTo(134, PX)
				t.expect(poseOf(card(r, index))).toBeCloseTo(1, POSE) -- at rest
				t.expect(card(r, index).Size.Y.Scale * H).toBeCloseTo(b.W, PX) -- square
			end
			-- a switch: the row keeps its right edge and bottom every frame; critically damped (no overshoot)
			r.Entry.ActiveSlot = 3
			local problems = {}
			step(r, 60, nil, function(frame: number)
				local sizes = r.Cards:Inspect().Sizes
				if sizes[1] < IDLE - 1e-6 or sizes[1] > HELD + 1e-6 or sizes[3] < IDLE - 1e-6 or sizes[3] > HELD + 1e-6 then
					table.insert(problems, string.format("frame %d sizes %.3f / %.3f", frame, sizes[1], sizes[3]))
				end
				local right = boxOf(card(r, 3)).Right
				if math.abs(right - 545) > PX then
					table.insert(problems, string.format("frame %d right edge %.3f", frame, right))
				end
				for index = 1, 3 do
					local bottom = boxOf(card(r, index)).Bottom
					if math.abs(bottom - 134) > PX then
						table.insert(problems, string.format("frame %d Slot%d bottom %.3f", frame, index, bottom))
					end
				end
			end)
			t.expect(table.concat(problems, "; ")).toBe("")
			i = r.Cards:Inspect()
			t.expect(i.Held).toBe(3)
			t.expect(i.Sizes[1]).toBe(IDLE)
			t.expect(i.Sizes[3]).toBe(HELD)
			t.expect(boxOf(card(r, 3)).X).toBeCloseTo(545 - HELD, PX)
			t.expect(boxOf(card(r, 1)).X).toBeCloseTo(LEFT, PX)
			r.Done()
		end)

		t.it("(W2) the held face shows after 0.12 s: the square face fades out, the framed one in from x0.92; the old held card folds back", function()
			local source = cardTemplate()
			local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }))
			if r == nil or r.Cards == nil or source == nil then
				t.fail(NO_RIG)
				return
			end
			local base = (find(source, "Screen.GunSlots.Slot1.Held.Frame") :: ImageLabel).ImageTransparency
			local faceBase = (find(source, "Screen.GunSlots.Slot1.Square.Face") :: Frame).BackgroundTransparency
			step(r, 1)
			local held, square = card(r, 1).Held, card(r, 1).Square
			t.expect(square.Visible).toBe(true)
			t.expect(held.Visible).toBe(true)
			t.expect(held.Frame.ImageTransparency > base + 0.5).toBe(true) -- just starting
			step(r, 6) -- 7 frames: 0.117 s, still fading
			t.expect(square.Visible).toBe(true)
			step(r, 1) -- 8 frames: 0.133 s
			t.expect(square.Visible).toBe(false)
			t.expect(held.Visible).toBe(true)
			t.expect(held.Frame.ImageTransparency).toBeCloseTo(base, ALPHA)
			t.expect(poseOf(held)).toBeCloseTo(1, POSE)
			for index = 2, 3 do
				t.expect(card(r, index).Square.Visible).toBe(true)
				t.expect(card(r, index).Held.Visible).toBe(false)
				t.expect(card(r, index).Square.Face.BackgroundTransparency).toBeCloseTo(faceBase, ALPHA)
			end
			-- switch to 2: half way both faces show and the frame is unfolding; then 2 framed, 1 square again
			step(r, 30)
			r.Entry.ActiveSlot = 2
			step(r, 4)
			local two = card(r, 2)
			t.expect(two.Square.Visible and two.Held.Visible).toBe(true)
			t.expect(poseOf(two.Held) > 0.92 and poseOf(two.Held) < 1).toBe(true)
			t.expect(card(r, 1).Square.Visible and card(r, 1).Held.Visible).toBe(true)
			step(r, 4)
			t.expect(two.Square.Visible).toBe(false)
			t.expect(two.Held.Visible).toBe(true)
			t.expect(card(r, 1).Square.Visible).toBe(true)
			t.expect(card(r, 1).Held.Visible).toBe(false)
			t.expect(card(r, 1).Square.Face.BackgroundTransparency).toBeCloseTo(faceBase, ALPHA)
			r.Done()
		end)

		t.it("(D23) the faces paint from ItemRarity: InkAK Common, InkSniper Epic, InkRPG Legendary, InkShotgun Rare, InkBurstRifle Uncommon", function()
			if Cards == nil or cardTemplate() == nil then
				t.fail(NO_RIG)
				return
			end
			local problems = {}
			for _, weapons in { { "InkAK", "InkSniper", "InkRPG" }, { "InkShotgun", "InkBurstRifle", "InkRPG" } } do
				local r = rig(entryOf(weapons)) :: Rig
				step(r, 20)
				local i = r.Cards:Inspect()
				for index, item in weapons do
					local tier = TIER_OF[item]
					local where = "Slot" .. index .. " " .. item
					if ItemRarity ~= nil and type(ItemRarity.Tiers) == "table" and ItemRarity.Tiers[item] ~= tier then
						table.insert(problems, where .. ": ItemRarity says " .. tostring(ItemRarity.Tiers[item]))
					end
					if i.Tiers[index] ~= tier then
						table.insert(problems, where .. ": Inspect tier " .. tostring(i.Tiers[index]))
					end
					local face = Cards.Tiers[tier]
					local c = card(r, index)
					local function same(label: string, got: Color3, want: string)
						if hex(got) ~= hex(Color3.fromHex(want)) then
							table.insert(problems, string.format("%s: %s %s, want %s", where, label, hex(got), want))
						end
					end
					same("square band", c.Square.Face.Band.ImageColor3, face.Band)
					same("held band", c.Held.Band.ImageColor3, face.Band)
					same("square light", c.Square.Face.UIGradient.Color.Keypoints[1].Value, face.Light[1])
					same("held light", c.Held.Fill.UIGradient.Color.Keypoints[1].Value, face.Light[1])
					same("square bottom", c.Square.Face.Bottom.UIGradient.Color.Keypoints[1].Value, face.Bottom[1])
					same("held bottom end", c.Held.Bottom.UIGradient.Color.Keypoints[3].Value, face.Bottom[3])
					same("pattern", c.Held.Pattern.UIGradient.Color.Keypoints[1].Value, face.Pattern[1])
					same("title shadow", c.Title.Shadow.TextColor3, face.Stroke)
					local stroke = c.Title.Text:FindFirstChildOfClass("UIStroke")
					if stroke ~= nil then
						same("title outline", stroke.Color, face.Stroke)
					end
					local alpha = c.Square.Face.Pattern.UIGradient.Transparency.Keypoints[1].Value
					if math.abs(alpha - (1 - face.PatternAlpha)) > 1e-3 then
						table.insert(problems, string.format("%s: pattern alpha %.3f", where, alpha))
					end
				end
				r.Done()
			end
			t.expect(table.concat(problems, "; ")).toBe("")
		end)

		t.it("(user 2026-10-19) each mounted gun lies along the card's diagonal, lit brighter, over one GunShadow (behind, offset, 0.62, its camera following); none on an empty slot", function()
			local r = rig(entryOf({ "InkAK", "InkPistol" })) -- slot 3 empty
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 20)
			local function views(index: number): ({ ViewportFrame }, { ViewportFrame })
				return gunViews(card(r, index).Render)
			end
			local problems = {}
			local function check(index: number, label: string)
				local guns, shadows = views(index)
				if #guns ~= 1 or #shadows ~= 1 then
					table.insert(problems, string.format("%s: %d guns, %d shadows", label, #guns, #shadows))
					return
				end
				local gun, shadow = guns[1], shadows[1]
				if gun.Ambient ~= Cards.GunAmbient or gun.LightColor ~= Cards.GunLight then
					table.insert(problems, label .. ": the gun's light " .. tostring(gun.Ambient) .. " / " .. tostring(gun.LightColor))
				end
				-- (2026-10-20) a gun that isn't held fades (IdleGunFade) and its shadow with it: 1 - (1 - 0.62) * (1 - fade)
				local shadowWant = 1 - (1 - Cards.ShadowTransparency) * (1 - gun.ImageTransparency)
				if math.abs(shadow.ImageTransparency - shadowWant) > 2e-3 then
					table.insert(problems, string.format("%s: shadow transparency %.3f with the gun at %.3f", label, shadow.ImageTransparency, gun.ImageTransparency))
				end
				if shadow.ZIndex >= gun.ZIndex then
					table.insert(problems, label .. ": the shadow is not behind the gun")
				end
				if shadow.Size ~= gun.Size or shadow.Position ~= gun.Position + UDim2.fromScale(Cards.ShadowOffset.X, Cards.ShadowOffset.Y) then
					table.insert(problems, label .. ": the shadow's box " .. tostring(shadow.Position) .. " / " .. tostring(shadow.Size))
				end
				if shadow:FindFirstChildWhichIsA("Model") == nil then
					table.insert(problems, label .. ": the shadow has no model")
				end
				local cam, gunCam = shadow.CurrentCamera, gun.CurrentCamera
				if cam == nil or gunCam == nil or cam.CFrame ~= gunCam.CFrame then
					table.insert(problems, label .. ": the shadow's camera doesn't follow the gun's")
				end
			end
			check(1, "slot 1 (held)")
			check(2, "slot 2")
			local noGuns, noShadows = views(3)
			t.expect(#noGuns + #noShadows).toBe(0)
			t.expect(card(r, 3).Render.Visible).toBe(false)
			-- the boxes (GunSlots attributes win over Cards.GunSquare / GunHeld): along the diagonal, filling the face
			local function box(held: boolean): { number }
				local base = if held then Cards.GunHeld else Cards.GunSquare
				local out = { base[1], base[2], base[3], base[4], base[5] }
				local at = r.Slots:GetAttribute(if held then "GunHeld" else "GunSquare")
				if typeof(at) == "Vector3" then
					out[1], out[2], out[5] = at.X, at.Y, at.Z
				end
				local size = r.Slots:GetAttribute(if held then "GunHeldSize" else "GunSquareSize")
				if typeof(size) == "Vector2" then
					out[3], out[4] = size.X, size.Y
				end
				return out
			end
			for _, face in { { Card = 2, Held = false, Unit = 100 }, { Card = 1, Held = true, Unit = 125 } } do
				local want = box(face.Held)
				local render = card(r, face.Card).Render
				t.expect(render.Rotation).toBeCloseTo(want[5], 1e-3)
				t.expect(render.Position.X.Scale).toBeCloseTo(want[1] / face.Unit, 1e-4)
				t.expect(render.Position.Y.Scale).toBeCloseTo(want[2] / face.Unit, 1e-4)
				t.expect(render.Size.X.Scale).toBeCloseTo(want[3] / face.Unit, 1e-4)
				t.expect(render.Size.Y.Scale).toBeCloseTo(want[4] / face.Unit, 1e-4)
			end
			t.expect(Cards.GunSquare[5]).toBe(-42)
			t.expect(Cards.GunHeld[5]).toBe(-42)
			-- a new gun on slot 2: one shadow, the new gun's; the slot emptied: none
			r.Entry.Weapons[2] = "InkRPG"
			step(r, 40)
			check(2, "slot 2 after a new gun")
			r.Entry.Weapons[2] = nil
			step(r, 40)
			local guns2, shadows2 = views(2)
			t.expect(#guns2 + #shadows2).toBe(0)
			t.expect(table.concat(problems, "; ")).toBe("")
			r.Done()
		end)

		t.it("(user 2026-10-20) the guns of the cards that aren't held are half see-through, their shadows with them; a switch crosses over with the face fade", function()
			local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }))
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 20)
			local problems = {}
			-- a card's gun and shadow transparencies (nil when nothing is mounted)
			local function fadeOf(index: number): (number?, number?)
				local guns, shadows = gunViews(card(r, index).Render)
				if #guns ~= 1 or #shadows ~= 1 then
					return nil, nil
				end
				return guns[1].ImageTransparency, shadows[1].ImageTransparency
			end
			local function expect(index: number, gun: number, label: string)
				local g, sh = fadeOf(index)
				local shadow = 1 - (1 - Cards.ShadowTransparency) * (1 - gun)
				if g == nil or sh == nil then
					table.insert(problems, label .. ": no mounted gun / shadow")
				elseif math.abs(g - gun) > 2e-3 or math.abs(sh - shadow) > 2e-3 then
					table.insert(problems, string.format("%s: gun %.3f / shadow %.3f, want %.3f / %.3f", label, g, sh, gun, shadow))
				end
			end
			-- held: solid (0 / 0.62); the others: 0.5 / 0.81
			expect(1, 0, "held slot 1")
			expect(2, Cards.IdleGunFade, "slot 2")
			expect(3, Cards.IdleGunFade, "slot 3")
			-- a switch to 2: half way through the face fade both guns are partly faded, then 2 is solid and 1 faded
			r.Entry.ActiveSlot = 2
			step(r, 4)
			local g1, g2 = fadeOf(1), fadeOf(2)
			if g1 == nil or g2 == nil or not (g1 > 0.05 and g1 < 0.45 and g2 > 0.05 and g2 < 0.45) then
				table.insert(problems, string.format("half way: guns %s / %s", tostring(g1), tostring(g2)))
			end
			step(r, 6, nil, function(frame: number)
				for index = 1, 3 do
					local g, sh = fadeOf(index)
					if g ~= nil and sh ~= nil and math.abs(sh - (1 - (1 - Cards.ShadowTransparency) * (1 - g))) > 2e-3 then
						table.insert(problems, string.format("frame %d slot %d: the shadow %.3f doesn't follow the gun %.3f", frame, index, sh, g))
					end
				end
			end)
			expect(2, 0, "held slot 2")
			expect(1, Cards.IdleGunFade, "slot 1 after the switch")
			expect(3, Cards.IdleGunFade, "slot 3 after the switch")
			t.expect(table.concat(problems, "; ")).toBe("")
			r.Done()
		end)

		t.it("(D24) the title is the skin's DisplayName (ItemCatalog.Skins) in capitals, else the gun's name; a new skin flips it in", function()
			local akSkin, akName = skinFor("InkAK")
			local pistolSkin, pistolName = skinFor("InkPistol")
			if akSkin == nil or pistolSkin == nil then
				t.fail("ItemCatalog.Skins has no InkAK / InkPistol skin with a DisplayName")
				return
			end
			local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }, { Skins = { akSkin, "Default", "" } }))
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 20)
			local i = r.Cards:Inspect()
			local want = {
				string.upper(akName :: string),
				string.upper(HudNew.itemName("InkPistol")),
				string.upper(HudNew.itemName("InkGrenade")),
			}
			for index = 1, 3 do
				t.expect(i.Titles[index]).toBe(want[index])
				t.expect(card(r, index).Title.Text.Text).toBe(want[index])
				t.expect(card(r, index).Title.Shadow.Text).toBe(want[index])
			end
			t.expect(i.Skins[1]).toBe(akSkin)
			-- a skin change on a shown card flips it (W5) and the title follows at half way
			r.Entry.Skins[2] = pistolSkin
			step(r, 20)
			t.expect(r.Cards:Inspect().Titles[2]).toBe(string.upper(pistolName :: string))
			t.expect(card(r, 2).Title.Text.Text).toBe(string.upper(pistolName :: string))
			r.Done()
		end)

		t.it("(user 2026-10-19) no title inside the cards (Cards.ShowTitles false); GunSlots.ShowTitles = true shows them, false hides them; the text is set either way", function()
			local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }))
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			t.expect(Cards.ShowTitles).toBe(false)
			t.expect(r.Slots:GetAttribute("ShowTitles") ~= true).toBe(true) -- the card template keeps them hidden
			step(r, 10)
			local items = { "InkAK", "InkPistol", "InkGrenade" }
			for index = 1, 3 do
				t.expect(card(r, index).Title.Visible).toBe(false)
				t.expect(card(r, index).Title.Text.Text).toBe(string.upper(HudNew.itemName(items[index])))
			end
			-- the override: shown, in its face's spot (the square one 50.5 / 91.3 of 100, the held one 63.8 / 108.1 of 125)
			r.Slots:SetAttribute("ShowTitles", true)
			step(r, 1)
			for index = 1, 3 do
				t.expect(card(r, index).Title.Visible).toBe(true)
			end
			t.expect(card(r, 2).Title.Position.X.Scale).toBeCloseTo(50.5 / 100, 1e-4)
			t.expect(card(r, 2).Title.Position.Y.Scale).toBeCloseTo(91.3 / 100, 1e-4)
			t.expect(card(r, 1).Title.Position.Y.Scale).toBeCloseTo(108.1 / 125, 1e-4)
			r.Slots:SetAttribute("ShowTitles", false)
			step(r, 1)
			for index = 1, 3 do
				t.expect(card(r, index).Title.Visible).toBe(false)
			end
			r.Done()
		end)

		t.it("(W9) badges show 1 / 2 / 3 on keyboard, flip to the d-pad arrows on gamepad, hide on touch with the row at TouchSlots and the name hidden", function()
			local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }))
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 20)
			local function badgeHeight(index: number): number
				return card(r, index).Badge.Size.Y.Scale * boxOf(card(r, index)).W
			end
			for index = 1, 3 do
				local badge = card(r, index).Badge
				t.expect(badge.Visible).toBe(true)
				t.expect(badge.Key.Text).toBe(tostring(index))
				t.expect(badgeHeight(index)).toBeCloseTo(BADGE, PX)
			end
			t.expect(table.concat(r.Cards:Inspect().Badges, " ")).toBe("1 2 3")
			-- gamepad: a 0.22 s flip; the old key shows until half way
			step(r, 3, "Gamepad")
			t.expect(card(r, 1).Badge.Key.Text).toBe("1")
			t.expect(badgeHeight(1) < BADGE - 1).toBe(true)
			step(r, 12, "Gamepad")
			for index = 1, 3 do
				t.expect(card(r, index).Badge.Key.Text).toBe(ARROW[index])
				t.expect(card(r, index).Badge.Visible).toBe(true)
				t.expect(badgeHeight(index)).toBeCloseTo(BADGE, PX)
			end
			t.expect(table.concat(r.Cards:Inspect().Badges, " ")).toBe(table.concat(ARROW, " "))
			-- touch: the row at the bottom centre (the cards centred: no shift on a detached copy), no badges, no name
			step(r, 2, "Touch")
			t.expect(r.Slots.Position).toEqual(touchSpot(r.Slots.AbsoluteSize.X, LEFT))
			t.expect(r.Slots.WeaponName.Visible).toBe(false)
			for index = 1, 3 do
				t.expect(card(r, index).Badge.Visible).toBe(false)
			end
			-- back on the keyboard: home, badges and name back
			step(r, 20)
			t.expect(r.Slots.Position).toEqual(r.Home)
			t.expect(r.Slots.WeaponName.Visible).toBe(true)
			for index = 1, 3 do
				t.expect(card(r, index).Badge.Visible).toBe(true)
				t.expect(card(r, index).Badge.Key.Text).toBe(tostring(index))
			end
			r.Done()
		end)

		t.it("(W9, lead 2026-10-19) on touch the box moves left so the cards themselves sit centred on TouchSlots, at its on-screen width", function()
			local problems = {}
			-- 553 px: the box at 1920 x 1080 (-61: the cards' centre 61.5 px right of the box's); 231.5 px: a phone (-26)
			for _, case in { { Width = 553, Offset = touchSpot(553, LEFT).X.Offset }, { Width = 231.5, Offset = touchSpot(231.5, LEFT).X.Offset } } do
				local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }), { Width = case.Width })
				if r == nil or r.Cards == nil then
					t.fail(NO_RIG)
					return
				end
				for _, held in { 1, 3 } do
					r.Entry.ActiveSlot = held
					step(r, 40)
					step(r, 2, "Touch")
					local spot = HudNew.TouchSlots
					local want = UDim2.new(spot.X.Scale, spot.X.Offset + case.Offset, spot.Y.Scale, spot.Y.Offset)
					if r.Slots.Position ~= want then
						table.insert(problems, string.format("%s px, slot %d held: %s, want %s", tostring(case.Width), held, tostring(r.Slots.Position), tostring(want)))
					end
					-- the cards' centre (from their own boxes) lands within half a pixel of the spot
					local left, right = boxOf(card(r, 1)).X, boxOf(card(r, 3)).Right
					local off = r.Slots.Position.X.Offset - spot.X.Offset + ((left + right) / 2 / W - 0.5) * case.Width
					if math.abs(off) > 0.5 + PX then
						table.insert(problems, string.format("%s px, slot %d held: the cards' centre %.2f px off", tostring(case.Width), held, off))
					end
					step(r, 2)
					if r.Slots.Position ~= r.Home then
						table.insert(problems, string.format("%s px: back on the keyboard at %s", tostring(case.Width), tostring(r.Slots.Position)))
					end
				end
				r.Done()
			end
			t.expect(table.concat(problems, "; ")).toBe("")
		end)

		t.it("(W6) a press on an empty slot (or while splatted) is refused: shake, red flash, badge flash, error sound; a tap picks its slot", function()
			local signal = fakeSignal()
			local r = rig(entryOf({ "InkAK", "InkPistol" }), { Input = { SlotPressed = signal } }) -- slot 3 empty
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 20)
			t.expect(r.Cards:Inspect().Weapons[3]).toBeNil()
			t.expect(card(r, 3).Render.Visible).toBe(false) -- an empty card has no gun
			local rest = boxOf(card(r, 3)).CX
			r.Cards:Pressed(3, r.T)
			t.expect(table.concat(r.Log.Sounds, " ")).toBe("Error")
			local most = 0
			step(r, 1)
			t.expect(card(r, 3).Square.Face.Flash.BackgroundTransparency < 0.7).toBe(true)
			local gloss = card(r, 3).Badge.Gloss.ImageColor3
			t.expect(gloss.R > 0.99 and gloss.G < 0.7 and gloss.B < 0.7).toBe(true)
			t.expect(card(r, 2).Square.Face.Flash.BackgroundTransparency).toBeCloseTo(1, ALPHA) -- only the pressed card
			t.expect(card(r, 2).Badge.Gloss.ImageColor3:ToHex()).toBe("ffffff")
			step(r, 16, nil, function()
				most = math.max(most, math.abs(boxOf(card(r, 3)).CX - rest))
			end)
			t.expect(most > 0.5 and most <= 3 + 1e-6).toBe(true)
			step(r, 6) -- past the 0.35 s flash
			t.expect(card(r, 3).Square.Face.Flash.BackgroundTransparency).toBeCloseTo(1, ALPHA)
			t.expect(card(r, 3).Badge.Gloss.ImageColor3:ToHex()).toBe("ffffff")
			t.expect(boxOf(card(r, 3)).CX).toBeCloseTo(rest, PX)
			-- the held slot and a slot with a gun do nothing
			r.Cards:Pressed(1, r.T)
			r.Cards:Pressed(2, r.T)
			t.expect(#r.Log.Sounds).toBe(1)
			-- splatted: any switch is refused
			r.Entry.Alive = false
			step(r, 1)
			r.Cards:Pressed(2, r.T)
			t.expect(#r.Log.Sounds).toBe(2)
			-- a tap acts (the game switches) and the card checks it the same way
			local tap = r.Log.Taps[card(r, 2)]
			t.expect(tap ~= nil).toBe(true)
			if tap ~= nil then
				tap()
			end
			t.expect(table.concat(r.Log.Acts, " ")).toBe("Slot(2)")
			t.expect(#r.Log.Sounds).toBe(3)
			-- the slot keys' signal: refused on the empty slot; nothing once destroyed
			r.Entry.Alive = true
			step(r, 1)
			signal:Fire(3)
			t.expect(#r.Log.Sounds).toBe(4)
			r.Cards:Destroy()
			signal:Fire(3)
			t.expect(#r.Log.Sounds).toBe(4)
			r.Done()
		end)

		t.it("(W4) the reload band fills on the held card while Reloading, the gun dips; at the end the band flashes and the card pops", function()
			local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }))
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 20)
			local fill = card(r, 1).Held.BandFill :: ImageLabel
			local render = card(r, 1).Render :: ImageLabel
			local restY = render.Position.Y.Scale
			t.expect(fill.ImageTransparency).toBeCloseTo(1, ALPHA)
			r.Entry.Reloading = true
			r.Entry.ReloadEndsAt = S0 + r.T + 1
			step(r, 30) -- half way
			t.expect(r.Cards:Inspect().Reloading).toBe(true)
			t.expect(fill.ImageTransparency).toBeCloseTo(0.05, ALPHA)
			local seq = (fill:FindFirstChildOfClass("UIGradient") :: UIGradient).Transparency
			t.expect(seqAt(seq, 0.3)).toBeCloseTo(0, 1e-3)
			t.expect(seqAt(seq, 0.7)).toBeCloseTo(1, 1e-3)
			t.expect(render.Position.Y.Scale - restY).toBeCloseTo(3 / HELD, 1e-3)
			for index = 2, 3 do
				t.expect(card(r, index).Held.BandFill.ImageTransparency).toBeCloseTo(1, ALPHA)
			end
			step(r, 27) -- 0.95 s in: nearly full
			t.expect(seqAt((fill:FindFirstChildOfClass("UIGradient") :: UIGradient).Transparency, 0.85)).toBeCloseTo(0, 1e-3)
			-- done: the band flashes (0.2 s) and the card pops x1.04
			r.Entry.Reloading = false
			local peak = 1
			step(r, 1)
			t.expect(r.Cards:Inspect().Reloading).toBe(false)
			t.expect(fill.ImageTransparency < 0.2).toBe(true)
			step(r, 14, nil, function()
				peak = math.max(peak, poseOf(card(r, 1)))
			end)
			t.expect(peak > 1.03 and peak < 1.041).toBe(true)
			t.expect(fill.ImageTransparency).toBeCloseTo(1, ALPHA)
			step(r, 10)
			t.expect(render.Position.Y.Scale).toBeCloseTo(restY, 1e-4)
			t.expect(poseOf(card(r, 1))).toBeCloseTo(1, POSE)
			r.Done()
		end)

		t.it("(W5) a weapon change on a shown card flips it (width |cos|, 0.3 s), swaps at half way, pops x1.08; Reset redraws without a flip", function()
			local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }))
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 20)
			r.Entry.Weapons[2] = "InkSniper"
			step(r, 5) -- 0.067 s into the flip
			local i = r.Cards:Inspect()
			t.expect(i.Weapons[2]).toBe("InkPistol")
			t.expect(boxOf(card(r, 2)).W < 0.9 * IDLE).toBe(true)
			t.expect(card(r, 2).Size.Y.Scale * H).toBeCloseTo(IDLE, PX) -- only the width turns
			step(r, 3) -- 0.117 s: still the old gun
			t.expect(r.Cards:Inspect().Weapons[2]).toBe("InkPistol")
			step(r, 3) -- 0.167 s: swapped (half way is 0.15 s)
			i = r.Cards:Inspect()
			t.expect(i.Weapons[2]).toBe("InkSniper")
			t.expect(i.Tiers[2]).toBe("Epic")
			t.expect(i.Titles[2]).toBe(string.upper(HudNew.itemName("InkSniper")))
			local peak = 1
			step(r, 30, nil, function()
				peak = math.max(peak, poseOf(card(r, 2)))
			end)
			t.expect(peak > 1.07 and peak < 1.081).toBe(true)
			t.expect(boxOf(card(r, 2)).W).toBeCloseTo(IDLE, PX)
			t.expect(poseOf(card(r, 2))).toBeCloseTo(1, POSE)
			-- the other cards never moved
			t.expect(boxOf(card(r, 3)).Right).toBeCloseTo(545, PX)
			-- Reset (a new life / match): the next entry draws at once
			r.Cards:Reset()
			r.Entry.Weapons[3] = "InkRPG"
			step(r, 1)
			t.expect(r.Cards:Inspect().Weapons[3]).toBe("InkRPG")
			t.expect(r.Cards:Inspect().Tiers[3]).toBe("Legendary")
			t.expect(boxOf(card(r, 3)).W).toBeCloseTo(IDLE, PX)
			r.Done()
		end)

		t.it("(W5, lead 2026-10-19) a gun change and its skin a frame later flip the card once; the swap shows the new gun in the new skin", function()
			local rpgSkin, rpgName = skinFor("InkRPG")
			if rpgSkin == nil then
				t.fail("ItemCatalog.Skins has no InkRPG skin with a DisplayName")
				return
			end
			local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }))
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 20)
			r.Entry.Weapons[2] = "InkRPG"
			step(r, 1) -- the flip starts
			r.Entry.Skins[2] = rpgSkin -- the skin lands a frame after the gun
			local flips, turning, narrowest = 0, false, IDLE
			step(r, 60, nil, function()
				local w = boxOf(card(r, 2)).W
				narrowest = math.min(narrowest, w)
				if w < IDLE - 0.1 and not turning then
					flips += 1
				end
				turning = w < IDLE - 0.1
			end)
			t.expect(flips).toBe(1)
			t.expect(narrowest < 10).toBe(true) -- edge-on at half way
			local i = r.Cards:Inspect()
			t.expect(i.Weapons[2]).toBe("InkRPG")
			t.expect(i.Skins[2]).toBe(rpgSkin)
			t.expect(i.Tiers[2]).toBe("Legendary")
			t.expect(i.Titles[2]).toBe(string.upper(rpgName :: string))
			t.expect(card(r, 2).Title.Text.Text).toBe(string.upper(rpgName :: string))
			t.expect(boxOf(card(r, 2)).W).toBeCloseTo(IDLE, PX)
			r.Done()
		end)

		t.it("(W1 / W7) on the Weapons beat the cards rise 36 px and pop in left to right, badges after them, the name stamps at 0.42 s; a respawn runs at 0.6x without the name", function()
			local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }))
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			r.Motion.Beat = 0
			local shown: { [number]: number } = {}
			local cardPeak, framePeak, badgePeak = 0, 0, 0
			step(r, 3) -- beat 0.05
			t.expect(card(r, 1).Visible).toBe(true)
			t.expect(card(r, 2).Visible).toBe(false)
			t.expect(card(r, 3).Visible).toBe(false)
			t.expect(boxOf(card(r, 1)).Bottom > 150).toBe(true) -- still rising
			t.expect(poseOf(card(r, 1).Badge) < 0.01).toBe(true) -- its badge waits 0.1 s
			t.expect(r.Log.Names[#r.Log.Names].Alpha).toBe(0) -- the name waits for 0.42 s
			t.expect(poseOf(r.Slots.WeaponName)).toBeCloseTo(1.5, 1e-4)
			step(r, 39, nil, function(frame: number)
				for index = 1, 3 do
					if shown[index] == nil and card(r, index).Visible then
						shown[index] = frame
					end
				end
				cardPeak = math.max(cardPeak, poseOf(card(r, 1)))
				framePeak = math.max(framePeak, poseOf(card(r, 1).Held))
				badgePeak = math.max(badgePeak, poseOf(card(r, 1).Badge))
			end)
			t.expect(shown[2] ~= nil and shown[3] ~= nil and shown[2] < shown[3]).toBe(true)
			t.expect(cardPeak > 1.1 and cardPeak < 1.121).toBe(true)
			t.expect(framePeak > 1.02 and framePeak < 1.041).toBe(true) -- the held frame snaps on
			t.expect(badgePeak > 1.15 and badgePeak < 1.201).toBe(true)
			-- beat 0.7: landed, the name stamped and fully shown
			for index = 1, 3 do
				t.expect(boxOf(card(r, index)).Bottom).toBeCloseTo(134, PX)
				t.expect(poseOf(card(r, index))).toBeCloseTo(1, POSE)
				t.expect(poseOf(card(r, index).Badge)).toBeCloseTo(1, POSE)
			end
			t.expect(r.Log.Names[#r.Log.Names].Alpha).toBe(1)
			t.expect(r.Log.Names[#r.Log.Names].Text).toBe(HudNew.itemName("InkAK"))
			t.expect(poseOf(r.Slots.WeaponName)).toBeCloseTo(1, POSE)
			-- (W7) the respawn: 0.6x, the name stays
			r.Motion.Beat = r.T
			r.Motion.RelandAt = r.T
			r.Motion.RelandLength = 2
			step(r, 3) -- beat 0.05: card 2 is already in (0.07 x 0.6 = 0.042)
			t.expect(card(r, 2).Visible).toBe(true)
			t.expect(card(r, 3).Visible).toBe(false)
			t.expect(r.Log.Names[#r.Log.Names].Alpha).toBe(1)
			t.expect(poseOf(r.Slots.WeaponName)).toBeCloseTo(1, POSE)
			step(r, 30)
			for index = 1, 3 do
				t.expect(card(r, index).Visible).toBe(true)
				t.expect(boxOf(card(r, index)).Bottom).toBeCloseTo(134, PX)
			end
			-- no cue (Since nil): at rest
			r.Motion.Beat = nil
			r.Motion.RelandAt = nil
			step(r, 2)
			t.expect(r.Cards:Inspect().Beat).toBe(math.huge)
			r.Done()
		end)

		t.it("(W8) Epic and Legendary faces sheen every 3 s (0.6 s); a Common face never does", function()
			local r = rig(entryOf({ "InkAK", "InkSniper", "InkRPG" }))
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			local counts = { 0, 0, 0 }
			local offsets: { number } = {}
			step(r, 192, nil, function()
				for index = 1, 3 do
					local face = if index == 1 then card(r, 1).Held else card(r, index).Square.Face
					local sheen = face:FindFirstChild("Sheen")
					if sheen.Visible then
						counts[index] += 1
						if index == 2 then
							table.insert(offsets, (sheen:FindFirstChildOfClass("UIGradient") :: UIGradient).Offset.X)
						end
					end
				end
			end)
			t.expect(counts[1]).toBe(0)
			t.expect(counts[2] >= 30 and counts[2] <= 42).toBe(true)
			t.expect(counts[3] >= 30 and counts[3] <= 42).toBe(true)
			t.expect(offsets[1] < -0.5 and offsets[#offsets] > 0.5).toBe(true) -- left to right
			r.Done()
		end)

		t.it("the name: its text ends 8 px left of Slot1 on the cards' bottom line (x 1461 at 1920 x 1080), in the live name states' look", function()
			local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }))
			local source = cardTemplate()
			if r == nil or r.Cards == nil or source == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 30)
			t.expect(nameRight(r.Slots)).toBeCloseTo(boxOf(card(r, 1)).X - 8, PX)
			t.expect(nameBottom(r.Slots)).toBeCloseTo(134, PX)
			local last = r.Log.Names[#r.Log.Names]
			t.expect(last.Text).toBe(HudNew.itemName("InkAK"))
			t.expect(last.Tier).toBe("Common")
			t.expect(last.Alpha).toBe(1)
			-- holding slot 3: the same left edge, the same spot (1338 + 123 = 1461)
			r.Entry.ActiveSlot = 3
			step(r, 60)
			t.expect(nameRight(r.Slots)).toBeCloseTo(LEFT - 8, PX)
			t.expect(r.Log.Names[#r.Log.Names].Text).toBe(HudNew.itemName("InkGrenade"))
			-- the glow bars' sweep gradient is fully on at rest (it only reveals during a stamp)
			for _, state in r.Slots.WeaponName:GetChildren() do
				local sweep = find(state, "Bar.HudSweep")
				if sweep ~= nil then
					for _, k in (sweep :: UIGradient).Transparency.Keypoints do
						t.expect(k.Value).toBe(0)
					end
				end
			end
			r.Done()
			-- the states' text is right-aligned (so the last letter is the frame's end) and the look is the plate row's
			local name = find(source, "Screen.GunSlots.WeaponName") :: GuiObject
			for _, tier in HudNew.TierOrder do
				for _, label in { "Text.Text", "Text.Shadow" } do
					local l = find(name, tier .. "." .. label)
					t.expect(l ~= nil and l.TextXAlignment).toBe(Enum.TextXAlignment.Right)
				end
			end
			-- (2026-10-28) against the plate row's look and size, kept as constants (PLATE_NAME_LOOK / PLATE_NAME_SIZE)
			local diff = lookDiff(lookOf(name), PLATE_NAME_LOOK)
			t.expect(table.concat(diff, "; ", 1, math.min(#diff, 8))).toBe("")
			local _, size = HudGeometry.solve(name, Vector2.new(1920, 1080))
			t.expect(size).toBeCloseTo(PLATE_NAME_SIZE, 0.5) -- its own px size
		end)

		t.it("through GameplayHUDNew on a real Store: Inspect().Slots is the cards', the name states show the held gun, SlotPressed / SlotRefused, a tap, touch, nothing left behind", function()
			local r = hudRig(cardTemplate())
			if r == nil or r.Hud == nil then
				t.fail(NO_RIG)
				return
			end
			local akSkin, akName = skinFor("InkAK")
			if akSkin ~= nil then
				r.Store:ApplyAttribute(1, ATTR.SkinPrimary, akSkin)
			end
			stepHud(r, 180)
			local i = r.Hud:Inspect()
			t.expect(i.SlotStyle).toBe("Cards")
			t.expect(i.SlotCount).toBe(3)
			local s = i.Slots
			t.expect(s.Style).toBe("Cards")
			t.expect(s.Held).toBe(1)
			t.expect(table.concat(s.Weapons, " ")).toBe("InkAK InkPistol InkGrenade")
			t.expect(s.Sizes[1]).toBe(HELD)
			t.expect(s.Sizes[2]).toBe(IDLE)
			t.expect(s.Name).toBe(HudNew.itemName("InkAK"))
			t.expect(s.Tier).toBe("Common")
			if akSkin ~= nil then
				t.expect(s.Titles[1]).toBe(string.upper(akName :: string))
			end
			local slots = r.Root.GunSlots
			-- the real name states: the held gun's tier shows, in its authored look
			local source = cardTemplate() :: ScreenGui
			for _, tier in HudNew.TierOrder do
				t.expect(slots.WeaponName[tier].Visible).toBe(tier == "Common")
			end
			local label = find(slots, "WeaponName.Common.Text.Text") :: TextLabel
			t.expect(label.Text).toBe(HudNew.itemName("InkAK"))
			t.expect(label.TextTransparency).toBeCloseTo((find(source, "Screen.GunSlots.WeaponName.Common.Text.Text") :: TextLabel).TextTransparency, ALPHA)
			t.expect(nameRight(slots)).toBeCloseTo(boxOf(slots.Slot1).X - 8, PX)
			-- a switch to a Legendary utility
			r.Store:ApplyAttribute(1, ATTR.WeaponUtility, "InkRPG")
			r.Store:ApplyAttribute(1, ATTR.ActiveSlot, 3)
			stepHud(r, 60)
			s = r.Hud:Inspect().Slots
			t.expect(s.Held).toBe(3)
			t.expect(s.Sizes[3]).toBe(HELD)
			t.expect(s.Sizes[1]).toBe(IDLE)
			t.expect(s.Tiers[3]).toBe("Legendary")
			t.expect(s.Name).toBe(HudNew.itemName("InkRPG"))
			t.expect(slots.WeaponName.Legendary.Visible).toBe(true)
			t.expect(slots.WeaponName.Common.Visible).toBe(false)
			t.expect(boxOf(slots.Slot3).Right).toBeCloseTo(545, PX)
			-- refusals: splatted, a slot key is refused; SlotRefused flashes at once
			r.Store:ApplyAttribute(1, ATTR.Alive, false)
			stepHud(r, 1)
			r.Hud:SlotPressed(1, r.T)
			stepHud(r, 2)
			t.expect(slots.Slot1.Square.Face.Flash.BackgroundTransparency < 0.7).toBe(true)
			r.Hud:SlotRefused(2, r.T)
			stepHud(r, 2)
			t.expect(slots.Slot2.Square.Face.Flash.BackgroundTransparency < 0.7).toBe(true)
			-- a tap asks the game for the slot
			table.clear(r.Calls)
			Ui.Fx.Activate(slots.Slot2)
			task.wait()
			t.expect(table.find(r.Calls, "Slot(2)") ~= nil).toBe(true)
			-- touch: the row at TouchSlots, no badges, no name
			stepHud(r, 2, "Touch")
			-- (the layout's left edge: Slot1's drawn box still shakes from the refusal above)
			t.expect(slots.Position).toEqual(touchSpot(slots.AbsoluteSize.X, LEFT))
			t.expect(slots.WeaponName.Visible).toBe(false)
			t.expect(slots.Slot1.Badge.Visible).toBe(false)
			stepHud(r, 2)
			t.expect(slots.Position).toEqual((find(source, "Screen.GunSlots") :: GuiObject).Position)
			-- nothing left behind
			r.Hud:Destroy()
			local left = {}
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute("HudNewRuntime") then
					table.insert(left, d:GetFullName())
				end
			end
			t.expect(table.concat(left, ", ")).toBe("")
			r.Done()
		end)
	end)
end
