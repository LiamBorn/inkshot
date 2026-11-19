--!strict
--[[
	EquipViewV3 — the binder for the user's Figma LoadoutSelect (StarterGui.UI.EquipScreen with Version =
	"LoadoutSelect": Figma "LoadoutSelect" 1014:147, page InkShot; reference/loadout_select/PLAN.md; user 2026-10-17 "make
	this plan live ... go with all your recommended picks"). Picked by the EquipView dispatcher; EquipViewV2 / EquipViewV1
	bind the older templates (rollback = put the v2 template back as EquipScreen, build/lead/rollback.lua).

	Weapons first, then Abilities (PLAN §1, D2 A): one heading over a row of three slots per category,
	  Weapons   = steps 1-3 (Primary, Secondary, Utility), keys 1 / 2 / 3
	  Abilities = step 4 (Ability 1 = the Special, key X) + two view-only SOON slots, "Rain Cloud" (Z) and "Splash" (D19 A)
	One white stroke marks the slot being edited; it springs between slots and stretches like goo (M7). Under the slots,
	the list shows EquipModel.dChoices(state, step) 5 a row, each row centred, never a Random tile (D13); names in the five
	rarity looks (ItemRarity, else today's tiers: D5 / D6); items not owned are locked (padlock + coin price) and keep their
	rarity name (D12); the item in the slot wears the check (C3). Slots with one owned item pass with a pulse + "ONLY ONE
	OWNED", SOON slots with "SOON" (D3 A). (2026-10-23) A blank-start frame (join / prematch) draws the slots the
	player has not picked yet empty (state.Blank), and :Incomplete(state, step, now) shakes the empty slot SPAWN found. Join only: the hint line and Back (C8, D16, D17). The lobby's own SPAWN / F
	deploys (EquipController:Confirm; user, 2026-10-18), so the user's SPAWN button (C7) stays in the template on stand-by:
	the gui attribute OwnSpawn = true shows it again at join. The Q / E arrows beside the heading are hidden too (user,
	2026-10-18: "Remove the Q & E buttons"); the Q / E keys still switch category. ShowArrows = true shows them again.
	Motion M1-M16 (PLAN §7) runs from Step(now, dt) on EquipMotion.LS, with the three slime moments: the landing splat in the
	item's rarity colour with 2 drips + droplets (M5), the heading melting into a team-ink splash when the category turns
	(M9), the gooey stroke (M7). A respawn list with a 2nd row scales the content x0.86 above the killer card (D9). Phones
	(< PhoneHeight px tall): the template's Touch* attributes (D20).

	  EquipViewV3.new(gui, options) -> View
	      options = { Ink, OnPick(k), OnSlot(step), OnQuick(i), OnSave(), OnSpawn(), OnBack(), OnCategory(cat) }
	  :Open(state, info, now)   info = { Mode = "Respawn" | "Join", Header = string }
	  :Refresh(state, now)   :Went(state, fromStep, now)   :Category(state, cat, now)   :Quick(state, i, now)
	  :Picked(state, step, k, result, now) -> number?   the os.clock() time of the All-set beat (M10) when the pick left
	                                                      the state Ready, else nil (the controller's D4 auto-deploy)
	  :Save() / :Saved() (no-ops: no cards here)   :Refused(now)   :Close(now)   :Step(now, dt)
	  :HoverTile(k)   :FirstSelectable()   :Inspect()   :Destroy()   .Design = "V3"
	It also draws a v1 (non-draft) state, so today's controller can drive it before its V3 rules land: the tiles then come
	from EquipModel.choices without the Random entry, and OnPick gets the controller's own index (tile.Pick).
	Template contract: reference/loadout_select/build/binder/CHANGES.md. Owner: LoadoutSelect build (ls-binder), 2026-10-17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EquipModel = require(script.Parent.EquipModel)
local EquipMotion = require(script.Parent.EquipMotion)

local Controllers = script.Parent.Parent -- Controllers (EquipController's parent)
local Client = Controllers.Parent
local UiFx = require(Client.UI.UiFx)
local InkSplat = require(Client.UI.InkSplat)
local WeaponModels = require(Controllers.LobbyController.WeaponModels)
local Common = require(Controllers.LobbyController.Common) -- fitScreenTopbar: clear of Roblox's top bar

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)

-- ls-rarity's ItemRarity (the ItemCatalog Rarity field); until it is there, today's tiers below
local ItemRarity: any = nil
do
	local module = ReplicatedStorage.Shared.Config:FindFirstChild("ItemRarity")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" and type(result.of) == "function" then
			ItemRarity = result
		end
	end
end

local EquipViewV3 = {}
EquipViewV3.__index = EquipViewV3
EquipViewV3.Design = "V3"
EquipViewV3.Version = "LoadoutSelect" -- the template's Version attribute
EquipViewV3.RuntimeAttribute = "EquipV3Runtime" -- every instance the binder makes (Destroy removes them)
EquipViewV3.PhoneHeight = 500 -- px: a shorter screen is a phone (as EquipViewV2)

local LS = EquipMotion.LS
local P = EquipMotion.Presets
local W, H = 1920, 1080
local RANDOM = EquipModel.Random
local DEFAULT_SKIN = (ItemCatalog :: any).DefaultSkinId or "Default"
local WHITE = Color3.new(1, 1, 1)
local MELT_WHITE = Color3.fromRGB(246, 246, 250)
local PASS_ONE, PASS_SOON = "ONLY ONE OWNED", "SOON"
local GLOW_PAD = 16 -- design px of blur either side of a name (GameplayHUDNew.GlowPad)

EquipViewV3.TierOrder = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary" })
-- today's tiers (PLAN §6 / CONTRACT "Rarity"), used while ReplicatedStorage.Shared.Config.ItemRarity is missing
EquipViewV3.Tiers = table.freeze({
	InkAK = "Common", InkPistol = "Common", InkGrenade = "Common",
	InkBurstRifle = "Uncommon",
	InkShotgun = "Rare", TidalSlam = "Rare",
	InkSniper = "Epic", InkTempest = "Epic",
	InkRPG = "Legendary",
})
-- the landing splat per tier (D8 A: the item's rarity colour; the mock-up's inks)
EquipViewV3.TierInk = table.freeze({
	Common = Color3.fromRGB(222, 226, 234),
	Uncommon = Color3.fromRGB(62, 232, 102),
	Rare = Color3.fromRGB(44, 170, 255),
	Epic = Color3.fromRGB(196, 40, 255),
	Legendary = Color3.fromRGB(255, 176, 0),
})
-- the uploaded renders (default skins; the Equip v2 ones, reference/equip_v2_figma_export); a gun on another skin, or
-- one without a picture, gets a WeaponModels 3D render (D18 A)
EquipViewV3.Images = table.freeze({
	InkAK = "rbxassetid://111065336247886",
	InkBurstRifle = "rbxassetid://124722380147483",
	InkShotgun = "rbxassetid://130211859010797",
	InkSniper = "rbxassetid://93123389535738",
	InkPistol = "rbxassetid://107787265805588",
	InkGrenade = "rbxassetid://111038891178405",
	InkRPG = "rbxassetid://78019984292297",
	TidalSlam = "rbxassetid://124187274230405",
	InkTempest = "rbxassetid://117359846651815",
})
-- the two view-only abilities (no data: MAP.md I.1); the lobby Weapons screen's Soon1 / Soon2 art
EquipViewV3.Soon = table.freeze({
	table.freeze({ Name = "Rain Cloud", Label = "Ability 2", Image = "rbxassetid://91607049072825" }),
	table.freeze({ Name = "Splash", Label = "Ability 3", Image = "rbxassetid://77976707559129" }),
})
EquipViewV3.SlotKeys = table.freeze({
	Weapons = table.freeze({ "1", "2", "3" }),
	Abilities = table.freeze({ "X", "Z", "" }), -- D19 A: the HUD's keys; Ability 3 has none yet
})
EquipViewV3.Rows = table.freeze({ "Weapons", "Abilities" }) -- category 1, 2 (also the heading words)
EquipViewV3.Categories = table.freeze({ table.freeze({ 1, 2, 3 }), table.freeze({ 4 }) })
-- where a picture sits in its cell (cell scale; the mock-up's boxes): guns oversized and tilted like the clip (D18 A)
-- 122 % x 70 %, the grenade 60 % x 80 %, abilities 80 % x 76 %. Size = the box a 3D render or unknown art fills.
EquipViewV3.Boxes = table.freeze({
	Gun = table.freeze({ Size = Vector2.new(1.22, 0.7), Centre = Vector2.new(0.5, 0.49), Rotation = -18 }),
	Tall = table.freeze({ Size = Vector2.new(0.6, 0.8), Centre = Vector2.new(0.5, 0.42), Rotation = 0 }),
	Icon = table.freeze({ Size = Vector2.new(0.8, 0.76), Centre = Vector2.new(0.5, 0.41), Rotation = 0 }),
})
-- the uploaded renders carry different transparent margins (measured: content 96 % of the width, 49-96 % of the
-- height), so each gets the image size that makes its content fill its kind's box (Fit; reference/loadout_select/build/
-- binder/CHANGES.md "Pictures")
EquipViewV3.PictureSize = table.freeze({
	InkAK = Vector2.new(1.259, 1.101),
	InkBurstRifle = Vector2.new(1.106, 0.968),
	InkShotgun = Vector2.new(1.211, 1.059),
	InkSniper = Vector2.new(1.27, 0.922),
	InkPistol = Vector2.new(0.829, 0.726),
	InkRPG = Vector2.new(1.264, 1.107),
	InkGrenade = Vector2.new(0.948, 0.83),
	TidalSlam = Vector2.new(0.864, 0.76),
	InkTempest = Vector2.new(0.923, 0.807),
})

------------------------------------------------------------------------------------------------
-- Items
------------------------------------------------------------------------------------------------

local function catalogItem(itemId: string?): any
	if itemId == nil then
		return nil
	end
	local item = (ItemCatalog.Items :: any)[itemId]
	return if type(item) == "table" then item else nil
end

local function isSpecial(itemId: string?): boolean
	local item = catalogItem(itemId)
	return item ~= nil and item.Kind == "Special"
end

-- "Gun" (oversized, tilted), "Tall" (the grenade) or "Icon" (abilities, SOON art)
local function kindOf(itemId: string?): string
	if itemId == nil or itemId == "" or isSpecial(itemId) then
		return "Icon"
	end
	local item = catalogItem(itemId)
	if itemId == "InkGrenade" or (item ~= nil and item.Kind == "SubWeapon") then
		return "Tall"
	end
	return "Gun"
end

-- "Ink AK" -> "AK": guns drop the "Ink " they all share; abilities keep their whole name ("Ink Tempest")
local function shortName(itemId: string?): string
	if itemId == nil or itemId == "" then
		return ""
	end
	local item = catalogItem(itemId)
	local name = if item ~= nil and type(item.DisplayName) == "string"
		then item.DisplayName
		else (string.gsub(itemId, "(%l)(%u)", "%1 %2"))
	if isSpecial(itemId) then
		return name
	end
	return string.match(name, "^Ink (.+)$") or name
end
EquipViewV3.shortName = shortName

local function rarityOf(itemId: string?): string
	if itemId == nil or itemId == "" then
		return "Common"
	end
	if ItemRarity ~= nil then
		local ok, tier = pcall(ItemRarity.of, itemId)
		if ok and type(tier) == "string" and table.find(EquipViewV3.TierOrder, tier) ~= nil then
			return tier
		end
	end
	return EquipViewV3.Tiers[itemId] or "Common"
end
EquipViewV3.rarityOf = rarityOf

local function rankOf(tier: string): number
	return table.find(EquipViewV3.TierOrder, tier) or 1
end

local function categoryOf(step: number): number
	local fn = (EquipModel :: any).categoryOf
	if type(fn) == "function" then
		local ok, cat = pcall(fn, step)
		if ok and (cat == 1 or cat == 2) then
			return cat
		end
	end
	return if step >= 4 then 2 else 1
end

-- the first step of category `cat` with 2+ owned items (EquipModel.firstChoiceIn when ls-flow's model has it)
local function firstChoiceIn(state: any, cat: number): number?
	local fn = (EquipModel :: any).firstChoiceIn
	if type(fn) == "function" then
		local ok, step = pcall(fn, state, cat)
		if ok then
			return if type(step) == "number" then step else nil
		end
	end
	for _, step in EquipViewV3.Categories[cat] or {} do
		if #((state.Choices or {})[EquipModel.Keys[step]] or {}) >= 2 then
			return step
		end
	end
	return nil
end

export type Info = { Item: string, Locked: boolean, Price: number?, Pick: number }

-- The tiles of a step, never Random (D13). A draft state (EquipViewV2's controller mode): dChoices with locked items; a
-- v1 state (today's controller before its V3 rules): the owned ids. Pick = the controller's index for OnPick.
local function itemsOf(state: any, step: number): { Info }
	local list: { Info } = {}
	if state == nil or EquipModel.Keys[step] == nil then
		return list
	end
	if state.Draft == true then
		for k, tile in EquipModel.dChoices(state, step) do
			if tile.Item ~= RANDOM then
				table.insert(list, { Item = tile.Item, Locked = tile.Locked == true, Price = tile.Price, Pick = k })
			end
		end
	else
		for k, id in EquipModel.choices(state, step) do
			if id ~= RANDOM then
				table.insert(list, { Item = id, Locked = false, Price = nil, Pick = k })
			end
		end
	end
	return list
end

-- the item in a step's slot (a Random flag left on an old loadout shows the item it keeps: no dice here, D13)
local function slotItem(state: any, step: number): string
	local key = EquipModel.Keys[step]
	if state == nil or key == nil then
		return ""
	end
	if state.Draft == true and type(state.Blank) == "table" and state.Blank[key] == true then
		return "" -- (2026-10-23, blank join) not picked yet: the slot shows empty
	end
	local slots = if state.Draft == true then state.Slots else EquipModel.loadout(state)
	local item = if type(slots) == "table" then slots[key] else nil
	return if type(item) == "string" then item else ""
end

local function slotSkin(state: any, step: number): string?
	local key = EquipModel.Keys[step]
	if state == nil or key == nil or key == "Special" then
		return nil
	end
	if state.Draft == true and type(state.Blank) == "table" and state.Blank[key] == true then
		return nil -- (2026-10-23, blank join)
	end
	local slots = if state.Draft == true then state.Slots else EquipModel.loadout(state)
	local skins = if type(slots) == "table" then slots.Skins else nil
	return if type(skins) == "table" then skins[key] else nil
end

local function comma(amount: number): string
	local text = tostring(math.floor(amount))
	local out = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

-- D15: tile k's number key (1-9, then 0 for the 10th)
local function keyText(k: number): string
	return if k <= 9 then tostring(k) elseif k == 10 then "0" else ""
end

------------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------------

local function mark(instance: Instance): Instance
	instance:SetAttribute(EquipViewV3.RuntimeAttribute, true)
	return instance
end

-- every TextLabel of a designer label (a TextLabel, or a Frame { Shadow, Text }), so shadows keep the text
local function labels(root: Instance?): { TextLabel }
	local out: { TextLabel } = {}
	if root == nil then
		return out
	end
	if root:IsA("TextLabel") then
		table.insert(out, root)
	end
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") then
			table.insert(out, d)
		end
	end
	return out
end

local function setText(root: Instance?, text: string)
	for _, label in labels(root) do
		if label.Text ~= text then
			label.Text = text
		end
	end
end

-- the visible text of a designer label (its "Text" TextLabel when it has one)
local function textOf(root: Instance?): string?
	if root == nil then
		return nil
	end
	local inner = root:FindFirstChild("Text", true)
	if inner ~= nil and inner:IsA("TextLabel") then
		return inner.Text
	end
	local list = labels(root)
	return if #list > 0 then list[1].Text else nil
end

local function show(object: Instance?, on: boolean)
	if object ~= nil and object:IsA("GuiObject") and object.Visible ~= on then
		object.Visible = on
	end
end

local function setShade(render: Instance?, k: number)
	if render == nil then
		return
	end
	local color = Color3.new(k, k, k)
	if render:IsA("ImageLabel") or render:IsA("ImageButton") or render:IsA("ViewportFrame") then
		if (render :: any).ImageColor3 ~= color then
			(render :: any).ImageColor3 = color
		end
	end
	local icon = render:FindFirstChildWhichIsA("ViewportFrame")
	if icon ~= nil and icon.ImageColor3 ~= color then
		icon.ImageColor3 = color
	end
end

-- descendants' authored transparencies, for fading runtime copies (as EquipViewV2)
local function fadeTree(cache: { [Instance]: { [string]: number } }, root: Instance, alpha: number)
	local list = root:GetDescendants()
	table.insert(list, root)
	for _, d in list do
		local base = cache[d]
		if base == nil then
			base = {}
			if d:IsA("GuiObject") then
				base.BackgroundTransparency = d.BackgroundTransparency
			end
			if d:IsA("ImageLabel") or d:IsA("ImageButton") or d:IsA("ViewportFrame") then
				base.ImageTransparency = (d :: any).ImageTransparency
			end
			if d:IsA("TextLabel") then
				base.TextTransparency = d.TextTransparency
			end
			if d:IsA("UIStroke") then
				base.Transparency = d.Transparency
			end
			cache[d] = base
		end
		for prop, value in base do
			(d :: any)[prop] = 1 - (1 - value) * alpha
		end
	end
end

-- A picture holder (an ImageLabel "Render"): the uploaded render in its kind's box, a 3D render for a skinned gun, or
-- `image` (SOON art).
local function setPicture(render: Instance?, itemId: string?, skinId: string?, image: string?)
	if render == nil or not render:IsA("ImageLabel") then
		return
	end
	local label = render :: ImageLabel
	local kind = kindOf(itemId)
	local box = (EquipViewV3.Boxes :: any)[kind]
	local picture = image or (if itemId ~= nil then (EquipViewV3.Images :: any)[itemId] else nil)
	local gun = itemId ~= nil and itemId ~= "" and kind ~= "Icon"
	local skinned = gun and skinId ~= nil and skinId ~= "" and skinId ~= DEFAULT_SKIN
	local size = if image == nil and not skinned and itemId ~= nil then (EquipViewV3.PictureSize :: any)[itemId] else nil
	size = size or box.Size
	label.Size = UDim2.fromScale(size.X, size.Y)
	label.Position = UDim2.fromScale(box.Centre.X, box.Centre.Y)
	label.Rotation = box.Rotation
	label.ScaleType = Enum.ScaleType.Fit
	if gun and (skinned or picture == nil) then
		label.Image = ""
		local ok = pcall(WeaponModels.icon, label, itemId, skinId, 0)
		if ok then
			local icon = label:FindFirstChildWhichIsA("ViewportFrame")
			if icon ~= nil then
				mark(icon)
			end
		end
	else
		pcall(WeaponModels.icon, label, nil)
		label.Image = picture or ""
	end
end
EquipViewV3.setPicture = setPicture

------------------------------------------------------------------------------------------------
-- Motion records (size-based: a part's pose scales its Size; no UIScale next to UiFx's own)
------------------------------------------------------------------------------------------------

type Anim = {
	Root: GuiObject,
	Space: Vector2, -- design px of the root's parent box (px offsets -> scale)
	BasePos: UDim2,
	BaseSize: UDim2,
	BaseRot: number,
	Appear: { At: number, Preset: any, Ts: number, Sign: number, From: number? }?,
	Leave: { At: number, Ts: number }?,
	Move: { At: number, Dx: number, Dy: number, Dur: number }?, -- arrives from base + (Dx, Dy)
	Out: { At: number, Dx: number, Dy: number, Dur: number }?, -- leaves toward base + (Dx, Dy)
	Hover: number,
	HoverTarget: number,
	HoverScale: number,
	Lift: number,
	PressAt: number,
	PunchAt: number,
	Peak: number,
	ShakeAt: number,
	Hidden: boolean, -- left out by the mode (SPAWN after a death) or the row not up
	TouchHidden: boolean, -- a "TouchHidden" part on a phone
	Sx: number,
	Sy: number,
	Alpha: number,
}

local function anim(root: GuiObject, space: Vector2?): Anim
	return {
		Root = root,
		Space = space or Vector2.new(W, H),
		BasePos = root.Position,
		BaseSize = root.Size,
		BaseRot = root.Rotation,
		Appear = nil,
		Leave = nil,
		Move = nil,
		Out = nil,
		Hover = 0,
		HoverTarget = 0,
		HoverScale = 0,
		Lift = 0,
		PressAt = -math.huge,
		PunchAt = -math.huge,
		Peak = 1.12,
		ShakeAt = -math.huge,
		Hidden = false,
		TouchHidden = false,
		Sx = 1,
		Sy = 1,
		Alpha = 0,
	}
end

local function land(a: Anim, at: number, preset: any, ts: number, sign: number?, from: number?)
	a.Appear = { At = at, Preset = preset, Ts = ts, Sign = sign or 1, From = from }
	a.Leave = nil
	a.Out = nil
	a.Move = nil
end

local function leave(a: Anim, at: number, ts: number)
	if a.Leave == nil then
		a.Leave = { At = at, Ts = ts }
	end
end

local function gone(a: Anim, now: number): boolean
	return a.Leave ~= nil and now - a.Leave.At >= EquipMotion.dryEnd(a.Leave.Ts)
end

-- applies the pose; returns its alpha (Visible follows it: the kit reaches 1 within ~0.16 s)
local function apply(a: Anim, now: number, dt: number): number
	local s, r, alpha = 1, 0, 1
	if a.Appear ~= nil then
		local p = a.Appear
		local l = EquipMotion.land(now - p.At, p.Preset, p.Ts, p.Sign, p.From)
		s *= l.Scale
		r += l.Rotation
		alpha *= l.Alpha
	end
	if a.Leave ~= nil then
		local d = EquipMotion.dry(now - a.Leave.At, a.Leave.Ts)
		s *= d.Scale
		alpha *= d.Alpha
	end
	a.Hover = EquipMotion.ease(a.Hover, a.HoverTarget, dt, EquipMotion.T.HoverIn, EquipMotion.T.HoverOut)
	s *= 1 + a.HoverScale * a.Hover
	s *= EquipMotion.press(now - a.PressAt)
	s *= EquipMotion.punch(now - a.PunchAt, a.Peak, 1)
	local dx, dy = EquipMotion.shake(now - a.ShakeAt), -a.Lift * a.Hover
	local move = a.Move
	if move ~= nil then
		local k = EquipMotion.outCubic(math.clamp((now - move.At) / move.Dur, 0, 1))
		dx += move.Dx * (1 - k)
		dy += move.Dy * (1 - k)
	end
	local out = a.Out
	if out ~= nil then
		local k = EquipMotion.inCubic((now - out.At) / out.Dur)
		dx += out.Dx * k
		dy += out.Dy * k
	end
	local base = a.BasePos
	a.Root.Position = UDim2.new(base.X.Scale + dx / a.Space.X, base.X.Offset, base.Y.Scale + dy / a.Space.Y, base.Y.Offset)
	a.Root.Rotation = a.BaseRot + r
	local size = a.BaseSize
	local kx, ky = math.max(s * a.Sx, 0.001), math.max(s * a.Sy, 0.001)
	a.Root.Size = UDim2.new(size.X.Scale * kx, size.X.Offset * kx, size.Y.Scale * ky, size.Y.Offset * ky)
	a.Alpha = alpha
	return alpha
end

local function showAnim(a: Anim, now: number, alpha: number)
	local on = alpha > 0.02 and not a.Hidden and not a.TouchHidden and not gone(a, now)
	if a.Root.Visible ~= on then
		a.Root.Visible = on
	end
end

-- (phones) a top-level part's two layouts: as authored, and its TouchPosition / TouchSize / TouchHidden attributes
type Layout = { Frame: GuiObject, Position: UDim2, Size: UDim2, TouchPosition: UDim2, TouchSize: UDim2, Hidden: boolean }

local function layoutsOf(root: Instance): { Layout }
	local list: { Layout } = {}
	for _, object in root:GetChildren() do
		if object:IsA("GuiObject") then
			local position, size = object:GetAttribute("TouchPosition"), object:GetAttribute("TouchSize")
			local hidden = object:GetAttribute("TouchHidden") == true
			if typeof(position) == "UDim2" or typeof(size) == "UDim2" or hidden then
				table.insert(list, {
					Frame = object,
					Position = object.Position,
					Size = object.Size,
					TouchPosition = if typeof(position) == "UDim2" then position else object.Position,
					TouchSize = if typeof(size) == "UDim2" then size else object.Size,
					Hidden = hidden,
				})
			end
		end
	end
	return list
end

local function need(root: Instance, path: { string }): Instance
	local node: Instance? = root
	for _, name in path do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	if node == nil then
		error("EquipScreen (V3): missing " .. table.concat(path, "."), 2)
	end
	return node :: Instance
end

export type Options = {
	Ink: Color3?,
	OnPick: ((k: number) -> ())?,
	OnSlot: ((step: number) -> ())?,
	OnQuick: ((index: number) -> ())?,
	OnSave: (() -> ())?,
	OnSpawn: (() -> ())?,
	OnBack: (() -> ())?,
	OnCategory: ((cat: number) -> ())?,
}

-- a button the binder animates itself: UiFx keeps its sound / selection ring / hit area at scale 1 (`into`: where its
-- connections go; a tile keeps its own, dropped with it)
local function wire(self: any, button: GuiButton, onActivated: () -> (), onVisual: ((string) -> ())?, options: any?, into: { any }?)
	local hit = button:FindFirstChild("UiFxHitArea")
	if hit ~= nil and button:GetAttribute(EquipViewV3.RuntimeAttribute) == true then
		hit:Destroy() -- a clone's copy (UiFx makes its own)
	end
	local opts = { HoverScale = 1, PressScale = 1 }
	if options ~= nil then
		for k, v in options do
			opts[k] = v
		end
	end
	local handle = UiFx.Button(button, opts :: any)
	local list = into or self.Connections
	table.insert(list, handle.Activated:Connect(onActivated))
	if onVisual ~= nil then
		table.insert(list, handle.StateChanged:Connect(onVisual))
	end
	return handle
end

local function hot(visual: string): boolean
	return visual == "Hot" or visual == "Pressed"
end

------------------------------------------------------------------------------------------------
-- Records
------------------------------------------------------------------------------------------------

type Slot = {
	Anim: Anim,
	Root: GuiButton,
	Row: string, -- "Weapons" | "Abilities"
	Index: number, -- 1-3 in its row
	Step: number?, -- the EquipModel step (nil = a SOON slot)
	Soon: any?, -- EquipViewV3.Soon entry
	Render: Instance?,
	Key: Instance?,
	Names: Instance?,
	SoonTag: Instance?,
	Item: string?,
}

type Tile = {
	Anim: Anim,
	Root: GuiButton,
	Info: Info,
	K: number, -- its place in the list (and its number key)
	Pick: number, -- the controller's index (OnPick)
	Current: boolean,
	Dying: boolean,
	Spent: boolean, -- a pick left this list: no more clicks
	Render: Instance?,
	RenderRot: number,
	Names: GuiObject?,
	NamesBase: UDim2?,
	EdgeFrame: GuiObject?,
	Edge: UIStroke?,
	Connections: { any },
}

function EquipViewV3.new(gui: ScreenGui, options: Options): any
	local screen = gui:FindFirstChild("Screen")
	if screen == nil then
		error("EquipScreen (V3): missing Screen", 2)
	end
	local board = need(screen :: Instance, { "Board" })
	local content = need(board, { "Content" }) :: Frame
	for _, path in {
		{ "FxBack" }, { "FxFront" }, { "Header", "Label" }, { "Heading", "Weapons" }, { "Heading", "Abilities" },
		{ "Arrows", "Prev" }, { "Arrows", "Next" }, { "Stroke" }, { "List" }, { "SpawnBtn" }, { "BackBtn" }, { "Hint" },
		{ "Toast", "Label" }, { "PassTag", "Label" }, { "Templates", "Tile", "Render" }, { "Templates", "Tile", "Names", "Common" },
		{ "Templates", "Tile", "Check" }, { "Templates", "Tile", "Lock" }, { "Templates", "Tile", "Price", "Amount" },
		{ "Templates", "Splat" }, { "Templates", "Drip" },
	} do
		need(content, path)
	end
	for _, row in EquipViewV3.Rows do
		for i = 1, 3 do
			for _, part in { "Render", "Names", "Badge" } do
				need(content, { "Slots", row, "Slot" .. i, part })
			end
		end
	end
	local self = setmetatable({}, EquipViewV3) :: any
	self.Gui = gui
	self.Board = board
	self.Content = content
	self.Options = options
	self.Ink = options.Ink or Color3.fromRGB(255, 138, 20)
	self.Connections = {}
	self.Anims = {} :: { Anim }
	self.AnimOf = {} :: { [Instance]: Anim }
	self.Tiles = {} :: { Tile }
	self.Dying = {} :: { Tile }
	self.Flyers = {} :: { any }
	self.Splats = {} :: { any }
	self.Drips = {} :: { any }
	self.Rings = {} :: { any }
	self.Melts = {} :: { any }
	self.Tags = {} :: { any }
	self.Sweeps = {} :: { any }
	self.Timers = {} :: { { At: number, Fn: () -> () } }
	self.FadeCache = {} :: { [Instance]: { [string]: number } }
	self.Looks = {} :: { [Instance]: any }
	self.NameBase = {} :: { [Instance]: { [string]: number } }
	self.BarBase = {} :: { [Instance]: number }
	self.Flow = 0 -- bumps on every pick / slot / category / open: a newer one cancels what an older pick still had to do
	self.State = nil
	self.Mode = "Respawn"
	self.IsOpen = false
	self.OpenedAt = -math.huge
	self.ShownCategory = 1
	self.ListStep = nil :: number?
	self.StrokeStep = nil :: number?
	self.Ready = false
	self.DimAt = nil :: number?
	self.HoverIndex = 0
	self.Phone = false
	self.Fit = 1
	self.FitTarget = 1
	self.ToastAt = -math.huge
	self.ToastText = ""
	self.Now = 0
	self.Count = 0 -- effects made (seeds the splat art and droplets)

	local function keep(a: Anim): Anim
		table.insert(self.Anims, a)
		self.AnimOf[a.Root] = a
		return a
	end
	local function spaceOf(object: Instance): Vector2
		-- design px of a top-level group (its authored, desktop size)
		local g = object :: GuiObject
		return Vector2.new(g.Size.X.Scale * W, g.Size.Y.Scale * H)
	end

	-- header, heading, arrows
	self.Header = keep(anim(content:FindFirstChild("Header") :: GuiObject))
	self.HeaderLabel = (content :: any).Header.Label
	local heading = content:FindFirstChild("Heading") :: GuiObject
	self.Heading = keep(anim(heading))
	local arrows = content:FindFirstChild("Arrows") :: GuiObject
	local arrowSpace = spaceOf(arrows)
	self.ArrowsFrame = arrows
	self.Prev = keep(anim(arrows:FindFirstChild("Prev") :: GuiObject, arrowSpace))
	self.Next = keep(anim(arrows:FindFirstChild("Next") :: GuiObject, arrowSpace))
	for dir, a in { [-1] = self.Prev, [1] = self.Next } do
		a.HoverScale = LS.ArrowHover
		wire(self, a.Root :: GuiButton, function()
			self:_arrow(dir)
		end, function(visual: string)
			a.HoverTarget = if hot(visual) then 1 else 0
		end, { Sound = false })
	end

	-- the two rows of slots (category 1 Weapons = steps 1-3, category 2 Abilities = step 4 + the SOON slots)
	local slotsFrame = content:FindFirstChild("Slots") :: GuiObject
	self.SlotsFrame = slotsFrame
	local rowSpace = spaceOf(slotsFrame)
	self.Rows = {} :: { [string]: { Slot } }
	for _, rowName in EquipViewV3.Rows do
		local rowFrame = slotsFrame:FindFirstChild(rowName) :: GuiObject
		local row: { Slot } = {}
		for i = 1, 3 do
			local root = rowFrame:FindFirstChild("Slot" .. i) :: GuiButton
			local a = keep(anim(root, rowSpace))
			a.HoverScale = LS.SlotHover
			a.Lift = LS.SlotLift
			local step: number? = if rowName == "Weapons" then i elseif i == 1 then 4 else nil
			local slot: Slot = {
				Anim = a,
				Root = root,
				Row = rowName,
				Index = i,
				Step = step,
				Soon = if step == nil then EquipViewV3.Soon[i - 1] else nil,
				Render = root:FindFirstChild("Render"),
				Key = root:FindFirstChild("Badge"),
				Names = root:FindFirstChild("Names"),
				SoonTag = root:FindFirstChild("Soon"),
				Item = nil,
			}
			wire(self, root, function()
				self:_slot(slot)
			end, function(visual: string)
				a.HoverTarget = if hot(visual) and slot.Soon == nil then 1 else 0
			end, if slot.Soon ~= nil then { Sound = false } else nil)
			row[i] = slot
		end
		self.Rows[rowName] = row
	end

	-- the white stroke (one part: it glides on a spring)
	self.Stroke = keep(anim(content:FindFirstChild("Stroke") :: GuiObject))
	self.Stroke.Hidden = true
	self.StrokeX, self.StrokeV, self.StrokeTarget, self.StrokeY = W / 2, 0, W / 2, H / 3
	self.StrokeSize = Vector2.new(LS.Slot, LS.Slot)

	-- the list: runtime copies of Templates.Tile ("Tile_<itemId>"), placed in the List box's desktop design px
	local list = content:FindFirstChild("List") :: GuiObject
	self.List = list
	self.ListDesign = spaceOf(list)
	local templates = content:FindFirstChild("Templates") :: GuiObject
	templates.Visible = false
	self.TileProto = (templates:FindFirstChild("Tile") :: GuiObject):Clone()
	self.TileProto.Visible = true
	self.SplatProto = templates:FindFirstChild("Splat") :: GuiObject
	self.DripProto = templates:FindFirstChild("Drip") :: GuiObject
	self.TileSize = UDim2.fromScale(LS.Tile / self.ListDesign.X, LS.Tile / self.ListDesign.Y)

	-- the footer (join only)
	local spawnBtn = content:FindFirstChild("SpawnBtn") :: GuiButton
	self.SpawnBtn = keep(anim(spawnBtn))
	self.SpawnBtn.HoverScale = LS.ButtonHover
	self.SpawnBtn.Lift = LS.ButtonLift
	local face = spawnBtn:FindFirstChild("Face")
	local corner = if face ~= nil then face:FindFirstChildOfClass("UICorner") else nil
	self.SpawnCorner = if corner ~= nil then corner.CornerRadius else UDim.new(0.19, 0)
	wire(self, spawnBtn, function()
		self.SpawnBtn.PressAt = self.Now
		if self.IsOpen and self.Options.OnSpawn ~= nil then
			self.Options.OnSpawn()
		end
	end, function(visual: string)
		self.SpawnBtn.HoverTarget = if hot(visual) then 1 else 0
	end, { Sound = UiFx.Sounds.Confirm })
	local backBtn = content:FindFirstChild("BackBtn") :: GuiButton
	self.BackBtn = keep(anim(backBtn))
	self.BackBtn.HoverScale = LS.ButtonHover
	wire(self, backBtn, function()
		self.BackBtn.PressAt = self.Now
		if self.IsOpen and self.Options.OnBack ~= nil then
			self.Options.OnBack()
		end
	end, function(visual: string)
		self.BackBtn.HoverTarget = if hot(visual) then 1 else 0
	end, { Sound = UiFx.Sounds.Back })
	self.Hint = keep(anim(content:FindFirstChild("Hint") :: GuiObject))

	-- toast, pass tags, effect layers
	self.Toast = content:FindFirstChild("Toast") :: GuiObject
	self.Toast.Visible = false
	self.ToastBase = self.Toast.Size
	self.PassProto = (content:FindFirstChild("PassTag") :: GuiObject):Clone()
	show(content:FindFirstChild("PassTag"), false)
	self.FxBack = content:FindFirstChild("FxBack") :: GuiObject
	self.FxFront = content:FindFirstChild("FxFront") :: GuiObject
	self.InkLayer = mark(InkSplat.layer(self.FxBack, "EquipInk", 5))
	self.Spray = InkSplat.Spray.new(self.InkLayer)

	-- phones: the template's Touch* layouts, now and on every resize
	self.Layouts = layoutsOf(content)
	self:_layout(true)
	table.insert(self.Connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layout(false)
	end))
	local okTop, topbar = pcall(Common.fitScreenTopbar, gui, {})
	self.Topbar = if okTop then topbar else nil
	-- nothing shows until Open lands it
	for _, a in self.Anims do
		a.Root.Visible = false
	end
	return self
end

------------------------------------------------------------------------------------------------
-- Geometry (design px of the 1920x1080 Content box; every anchor is 0.5, 0.5)
------------------------------------------------------------------------------------------------

-- An object's resting centre and size in Content design px, from the scale chain (animated parts at their base, so a
-- flight or a splat aims where the part settles; works before any layout pass, e.g. in ServerStorage specs).
local function restBox(self: any, object: Instance): (Vector2, Vector2)
	local chain = {}
	local node: Instance? = object
	while node ~= nil and node ~= self.Content do
		table.insert(chain, 1, node)
		node = node.Parent
	end
	local cx, cy, w, h = W / 2, H / 2, W, H
	for _, item in chain do
		if item:IsA("GuiObject") then
			local a = self.AnimOf[item]
			local pos = if a ~= nil then a.BasePos else item.Position
			local size = if a ~= nil then a.BaseSize else item.Size
			local left, top = cx - w / 2, cy - h / 2
			cx, cy = left + pos.X.Scale * w, top + pos.Y.Scale * h
			w, h = size.X.Scale * w, size.Y.Scale * h
		end
	end
	return Vector2.new(cx, cy), Vector2.new(w, h)
end

local function px(self: any): number
	return math.max(self.FxBack.AbsoluteSize.Y, 1) / H
end

local function toLayer(self: any, p: Vector2): Vector2
	local size = self.FxBack.AbsoluteSize
	return Vector2.new(p.X * size.X / W, p.Y * size.Y / H)
end

local function after(self: any, at: number, fn: () -> ())
	table.insert(self.Timers, { At = at, Fn = fn })
end

local function rowName(cat: number): string
	return EquipViewV3.Rows[cat] or "Weapons"
end

local function slotFor(self: any, step: number?): Slot?
	if step == nil then
		return nil
	end
	if step >= 1 and step <= 3 then
		return self.Rows.Weapons[step]
	elseif step == 4 then
		return self.Rows.Abilities[1]
	end
	return nil
end

-- tile k of the list: centred rows of 5 (List scale)
local function cellPos(self: any, k: number, n: number): UDim2
	local dx, dy = EquipMotion.cell(k, n)
	local box = self.ListDesign
	return UDim2.fromScale(0.5 + dx / box.X, (LS.Tile / 2 + dy) / box.Y)
end

------------------------------------------------------------------------------------------------
-- Effects (slime: splats, drips, droplets; rings, flights, pass tags, shine sweeps, the toast)
------------------------------------------------------------------------------------------------

local function spray(self: any, at: Vector2, radius: number, count: number, startAt: number, color: Color3, options: any?)
	local o = { Count = count, Distance = { 0.35, 0.95 }, Size = { 10, 20 }, Hold = 0.06, Fade = 0.075, Drag = 56 }
	if options ~= nil then
		for k, v in options do
			o[k] = v
		end
	end
	self.Count += 1
	o.Seed = self.Count * 7919 + 17
	self.Spray:Launch(startAt, toLayer(self, at), radius * px(self), color, o)
end

-- a slime splat (white art tinted, a white gloss) behind a slot or the heading: lands, holds, dries (M5 / M9)
local function splat(self: any, centre: Vector2, size: number, color: Color3, startAt: number, hold: number, squash: number)
	self.Count += 1
	local frame = mark(self.SplatProto:Clone()) :: ImageLabel
	frame.Name = "EquipSplat"
	frame.Archivable = false
	frame.Visible = false
	frame.ImageColor3 = color
	local art = InkSplat.Art.Splats
	if #art > 0 then
		frame.Image = art[(self.Count % #art) + 1]
	end
	frame.Position = UDim2.fromScale(centre.X / W, centre.Y / H)
	frame.Parent = self.FxBack
	table.insert(self.Splats, {
		Frame = frame,
		Gloss = frame:FindFirstChild("Gloss"),
		Centre = centre,
		Size = size,
		Squash = squash,
		At = startAt,
		Hold = hold,
		Turn = ((self.Count * 47) % 60) - 30,
	})
end

-- a drip hanging from `top` (its edge): grows, pinches, drops (M5 / M9)
local function drip(self: any, top: Vector2, color: Color3, startAt: number, length: number, width: number)
	local frame = mark(self.DripProto:Clone()) :: GuiObject
	frame.Name = "EquipDrip"
	frame.Archivable = false
	frame.Visible = false
	frame.BackgroundColor3 = WHITE
	local gradient = frame:FindFirstChildOfClass("UIGradient")
	if gradient ~= nil then
		local function k(c: Color3, f: number, add: number): Color3
			return Color3.new(math.clamp(c.R * f + add, 0, 1), math.clamp(c.G * f + add, 0, 1), math.clamp(c.B * f + add, 0, 1))
		end
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, k(color, 0.8, 0)),
			ColorSequenceKeypoint.new(0.45, color),
			ColorSequenceKeypoint.new(0.6, k(color, 1, 40 / 255)),
			ColorSequenceKeypoint.new(1, k(color, 0.85, 0)),
		})
	else
		frame.BackgroundColor3 = color
	end
	frame.Parent = self.FxBack
	table.insert(self.Drips, { Frame = frame, Top = top, At = startAt, Length = length, Width = width })
end

-- a thin ink ring popping out of a slot (M5)
local function ring(self: any, centre: Vector2, size: number, color: Color3, startAt: number)
	local holder = mark(Instance.new("Frame")) :: Frame
	holder.Name = "EquipRing"
	holder.Archivable = false
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromScale(centre.X / W, centre.Y / H)
	holder.Size = UDim2.fromScale(size / W, size / H)
	holder.ZIndex = 3
	holder.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = holder
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = math.max(2, 6 * px(self))
	stroke.Transparency = 1
	stroke.Parent = holder
	holder.Parent = self.FxFront
	table.insert(self.Rings, { Frame = holder, Stroke = stroke, Size = size, At = startAt })
end

-- a picture flying tile -> slot on an arc, growing, turning to level (M4)
local function flyer(self: any, itemId: string, skin: string?, from: Vector2, to: Vector2, size0: number, size1: number, startAt: number, duration: number, rise: number)
	local holder = mark(Instance.new("Frame")) :: Frame
	holder.Name = "EquipFlyer"
	holder.Archivable = false
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromScale(from.X / W, from.Y / H)
	holder.Size = UDim2.fromScale(size0 / W, size0 / H)
	holder.ZIndex = 5
	holder.Visible = false
	local render = Instance.new("ImageLabel")
	render.Name = "Render"
	render.AnchorPoint = Vector2.new(0.5, 0.5)
	render.BackgroundTransparency = 1
	render.ZIndex = 6
	render.Parent = holder
	holder.Parent = self.FxFront
	setPicture(render, itemId, skin, nil)
	table.insert(self.Flyers, { Frame = holder, From = from, To = to, Size0 = size0, Size1 = size1, At = startAt, Duration = duration, Rise = rise })
end

-- the shine band across a cell or a button (a full-size white frame under a moving UIGradient), as EquipViewV2
local function sweep(self: any, holder: GuiObject, startAt: number, duration: number, radius: UDim?, zIndex: number?)
	local clip = holder:FindFirstChild("EquipSweep")
	if clip == nil then
		local frame = mark(Instance.new("Frame")) :: Frame
		frame.Name = "EquipSweep"
		frame.Archivable = false
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.fromScale(0.97, 0.97)
		frame.BackgroundColor3 = WHITE
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.ZIndex = zIndex or 2
		frame.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = radius or UDim.new(0.04, 0)
		corner.Parent = frame
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 20
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.4, 1),
			NumberSequenceKeypoint.new(0.5, 0.2),
			NumberSequenceKeypoint.new(0.6, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = frame
		frame.Parent = holder
		clip = frame
	end
	table.insert(self.Sweeps, { Frame = clip, Gradient = (clip :: Frame):FindFirstChildOfClass("UIGradient"), At = startAt, Duration = duration })
end

-- a pass tag above a slot: "ONLY ONE OWNED" / "SOON" (C10, M6)
local function passTag(self: any, slot: Slot, text: string)
	local tag = mark(self.PassProto:Clone()) :: GuiObject
	tag.Name = "PassTag_" .. slot.Row .. slot.Index
	tag.Archivable = false
	setText(tag, text)
	local c, size = restBox(self, slot.Root)
	local y = c.Y - size.Y / 2 - LS.TagGap
	tag.Position = UDim2.fromScale(c.X / W, y / H)
	tag.Visible = false
	tag.Parent = self.FxFront
	table.insert(self.Tags, { Frame = tag, At = self.Now, X = c.X, Y = y, Cache = {} })
end

-- the toast under the list (respawn) or at the bottom (join) (M12, M15)
local function toast(self: any, text: string)
	self.ToastAt = self.Now
	self.ToastText = text
	setText(self.Toast, text)
	local y = 1000
	if self.Mode ~= "Join" then
		local listCentre, listSize = restBox(self, self.List)
		local rows = EquipMotion.rows(math.max(#self.Tiles, 1))
		y = listCentre.Y - listSize.Y / 2 + LS.Tile + (rows - 1) * LS.TileStepY + 40
	end
	local width = math.clamp(#text * 11 + 90, 320, 1200)
	local base = self.ToastBase :: UDim2
	self.Toast.Size = UDim2.fromScale(width / W, base.Y.Scale)
	self.Toast.Position = UDim2.fromScale(0.5, y / H)
end

------------------------------------------------------------------------------------------------
-- Names in their rarity looks (D6 A, M13)
------------------------------------------------------------------------------------------------

-- `alpha` over a tier frame's authored transparencies (SOON names at 55 %); the bar, shine and sparkles move each Step
local function fadeName(self: any, state: Instance, alpha: number)
	for _, d in state:GetDescendants() do
		local inMotion = d.Name == "Bar" or d.Name == "Shine" or d:FindFirstAncestor("Sparkles") ~= nil or d.Name == "Sparkles"
		if inMotion then
			continue
		end
		local base = self.NameBase[d]
		if base == nil then
			base = {}
			if d:IsA("TextLabel") then
				base.TextTransparency = d.TextTransparency
			elseif d:IsA("UIStroke") then
				base.Transparency = d.Transparency
			elseif d:IsA("ImageLabel") then
				base.ImageTransparency = d.ImageTransparency
			end
			self.NameBase[d] = base
		end
		for prop, value in base do
			local want = 1 - (1 - value) * alpha
			if (d :: any)[prop] ~= want then
				(d :: any)[prop] = want
			end
		end
	end
end

local function setName(self: any, names: Instance?, text: string, tier: string, soon: boolean, phase: number?)
	if names == nil then
		return
	end
	local look = self.Looks[names]
	if look == nil then
		look = { Names = names, Phase = phase or 0 }
		self.Looks[names] = look
	end
	for _, t in EquipViewV3.TierOrder do
		show(names:FindFirstChild(t), t == tier and text ~= "")
	end
	local state = names:FindFirstChild(tier)
	look.State = if state ~= nil and state:IsA("GuiObject") then state else nil
	look.Tier = tier
	look.Rank = rankOf(tier)
	look.Text = text
	look.Alpha = if soon then LS.SoonName else 1
	if look.State ~= nil then
		setText(look.State, text)
		fadeName(self, look.State, look.Alpha)
		local bar = look.State:FindFirstChild("Bar")
		look.Bar = if bar ~= nil and bar:IsA("ImageLabel") then bar else nil
		if look.Bar ~= nil then
			local base = self.BarBase[look.Bar]
			if base == nil then
				base = (look.Bar :: ImageLabel).ImageTransparency
				self.BarBase[look.Bar] = base
			end
			look.BarBase = base
		end
		local shine = look.State:FindFirstChild("Shine", true)
		look.Shine = if shine ~= nil and shine:IsA("TextLabel") then shine else nil
		local sparkles = look.State:FindFirstChild("Sparkles")
		look.Sparkles = if sparkles ~= nil then sparkles:GetChildren() else {}
		local label = look.State:FindFirstChild("Text")
		local inner = if label ~= nil then label:FindFirstChild("Text") else nil
		look.Label = if inner ~= nil and inner:IsA("TextLabel") then inner elseif label ~= nil and label:IsA("TextLabel") then label else nil
	end
end

-- the blurred bar fitted to the rendered name (GameplayHUDNew.fitGlow): the text's width + 16 design px a side
local function fitBar(self: any, look: any)
	local state, bar, label = look.State, look.Bar, look.Label
	if state == nil or bar == nil or label == nil then
		return
	end
	local size = state.AbsoluteSize
	local bounds = label.TextBounds.X
	if size.X <= 1 or size.Y <= 1 or bounds <= 0 or label.AbsoluteSize.X <= 0 then
		return -- not laid out (specs, the first frame)
	end
	local left = label.AbsolutePosition.X + (label.AbsoluteSize.X - bounds) / 2
	local width = bounds + 2 * GLOW_PAD * px(self)
	local x = (left + bounds / 2 - state.AbsolutePosition.X) / size.X
	local w = width / size.X
	if math.abs(bar.Size.X.Scale - w) > 1e-3 or math.abs(bar.Position.X.Scale - x) > 1e-3 then
		bar.Size = UDim2.new(w, 0, bar.Size.Y.Scale, 0)
		bar.Position = UDim2.new(x, 0, bar.Position.Y.Scale, 0)
	end
end

local function stepNames(self: any, now: number)
	for names, look in self.Looks do
		local state = look.State
		if state == nil or names.Parent == nil or not state.Visible then
			continue
		end
		local alpha = look.Alpha or 1
		if look.Bar ~= nil then
			local base = look.BarBase or 0
			local want = 1 - (1 - base) * alpha * EquipMotion.barAlpha(look.Rank, now)
			if math.abs(look.Bar.ImageTransparency - want) > 1e-3 then
				look.Bar.ImageTransparency = want
			end
		end
		if look.Shine ~= nil then
			local u = EquipMotion.shine(look.Rank, now, look.Phase)
			local shine = look.Shine :: TextLabel
			show(shine, u ~= nil)
			if u ~= nil then
				local gradient = shine:FindFirstChildOfClass("UIGradient")
				if gradient ~= nil then
					gradient.Offset = Vector2.new(-1 + 2 * EquipMotion.outCubic(u), 0)
				end
				shine.TextTransparency = 1 - alpha
			end
		end
		for i, sparkle in look.Sparkles do
			if sparkle:IsA("GuiObject") then
				local v, scale = EquipMotion.sparkle(now, i)
				local base = sparkle:GetAttribute("BaseSize")
				if typeof(base) ~= "UDim2" then
					base = sparkle.Size
					sparkle:SetAttribute("BaseSize", base)
				end
				local b = base :: UDim2
				sparkle.Visible = v * alpha > 0.02
				sparkle.Size = UDim2.new(b.X.Scale * scale, 0, b.Y.Scale * scale, 0)
				sparkle.Rotation = (now * 90) % 360
				for _, bar in sparkle:GetChildren() do
					if bar:IsA("GuiObject") then
						bar.BackgroundTransparency = 1 - v * alpha
					end
				end
			end
		end
		fitBar(self, look)
	end
end

------------------------------------------------------------------------------------------------
-- Drawing the state
------------------------------------------------------------------------------------------------

local function drawSlot(self: any, slot: Slot, state: any)
	setText(slot.Key, EquipViewV3.SlotKeys[slot.Row][slot.Index])
	show(slot.Key, EquipViewV3.SlotKeys[slot.Row][slot.Index] ~= "")
	local phase = slot.Index * 0.37 + (if slot.Row == "Abilities" then 0.19 else 0)
	if slot.Soon ~= nil then
		setPicture(slot.Render, nil, nil, slot.Soon.Image)
		setShade(slot.Render, LS.SoonShade)
		setName(self, slot.Names, slot.Soon.Name, "Common", true, phase)
		show(slot.SoonTag, true)
		slot.Item = nil
		return
	end
	local step = slot.Step :: number
	local item = slotItem(state, step)
	setPicture(slot.Render, if item ~= "" then item else nil, slotSkin(state, step), nil)
	setShade(slot.Render, 1)
	setName(self, slot.Names, shortName(item), rarityOf(item), false, phase)
	show(slot.SoonTag, false)
	slot.Item = item
end

local function drawRows(self: any, state: any)
	for _, name in EquipViewV3.Rows do
		for _, slot in self.Rows[name] do
			drawSlot(self, slot, state)
		end
	end
end

local function drawTile(self: any, tile: Tile, state: any, step: number)
	local root, info = tile.Root, tile.Info
	local item = info.Item
	local skin = if not info.Locked and slotItem(state, step) == item then slotSkin(state, step) else nil
	setPicture(tile.Render, item, skin, nil)
	tile.RenderRot = if tile.Render ~= nil then (tile.Render :: GuiObject).Rotation else 0
	setShade(tile.Render, if info.Locked then LS.LockedShade else 1)
	setName(self, tile.Names, shortName(item), rarityOf(item), false, tile.K * 0.29)
	setText(root:FindFirstChild("Badge"), keyText(tile.K))
	show(root:FindFirstChild("Badge"), keyText(tile.K) ~= "")
	show(root:FindFirstChild("Lock"), info.Locked)
	local price = root:FindFirstChild("Price")
	show(price, info.Locked and info.Price ~= nil)
	if price ~= nil and info.Price ~= nil then
		setText(price:FindFirstChild("Amount"), comma(info.Price))
	end
	show(root:FindFirstChild("Soon"), false)
	show(root:FindFirstChild("Check"), tile.Current)
end

local function refreshCurrent(self: any, state: any)
	local current = if self.ListStep ~= nil then slotItem(state, self.ListStep) else nil
	for _, tile in self.Tiles do
		tile.Current = tile.Info.Item == current
		show(tile.Root:FindFirstChild("Check"), tile.Current)
	end
end

-- a tile gone for good: its button connections, caches and instance
local function dropTile(self: any, tile: Tile)
	for _, c in tile.Connections do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(tile.Connections)
	if tile.Names ~= nil then
		self.Looks[tile.Names] = nil
	end
	self.AnimOf[tile.Root] = nil
	tile.Root:Destroy()
end

local function clearTiles(self: any, at: number)
	for _, tile in self.Tiles do
		tile.Anim.Leave = { At = at, Ts = LS.DryTs }
		tile.Anim.HoverTarget = 0
		tile.Dying = true
		table.insert(self.Dying, tile)
	end
	table.clear(self.Tiles)
	self.HoverIndex = 0
end

local function lockedText(info: Info): string
	local name = shortName(info.Item)
	if info.Price ~= nil then
		return string.format("%s is locked: buy it in the Weapons screen for %s coins", name, comma(info.Price))
	end
	return name .. " is locked"
end

local function buildTiles(self: any, state: any, step: number, at: number, ts: number)
	clearTiles(self, at)
	self.ListStep = step
	self.DimAt = nil
	local list = itemsOf(state, step)
	local n = #list
	local current = slotItem(state, step)
	for k, info in list do
		local root = mark(self.TileProto:Clone()) :: GuiButton
		root.Name = "Tile_" .. info.Item
		root.Archivable = false
		root:SetAttribute("Index", k)
		root.Position = cellPos(self, k, n)
		root.Size = self.TileSize
		root.Visible = false
		local a = anim(root, self.ListDesign)
		a.HoverScale = LS.TileHover
		a.Lift = LS.TileLift
		self.AnimOf[root] = a
		local names = root:FindFirstChild("Names")
		local edge = root:FindFirstChild("Edge")
		local tile: Tile = {
			Anim = a,
			Root = root,
			Info = info,
			K = k,
			Pick = info.Pick,
			Current = info.Item == current,
			Dying = false,
			Spent = false,
			Render = root:FindFirstChild("Render"),
			RenderRot = 0,
			Names = if names ~= nil and names:IsA("GuiObject") then names else nil,
			NamesBase = if names ~= nil and names:IsA("GuiObject") then names.Size else nil,
			EdgeFrame = if edge ~= nil and edge:IsA("GuiObject") then edge else nil,
			Edge = if edge ~= nil then edge:FindFirstChildOfClass("UIStroke") else nil,
			Connections = {},
		}
		root.Parent = self.List
		drawTile(self, tile, state, step)
		local landAt = at + LS.TileDelay + (k - 1) * LS.TileStagger
		land(a, landAt, P.Panel, ts, 1, LS.TileFrom)
		a.Move = { At = landAt, Dx = 0, Dy = LS.TileRise, Dur = LS.TileRiseTime }
		sweep(self, root, landAt + LS.TileSweepAt, LS.TileSweep)
		wire(self, root, function()
			self:_tile(tile)
		end, function(visual: string)
			if tile.Dying then
				return
			end
			local isHot = hot(visual)
			a.HoverTarget = if isHot then (if info.Locked then 0.35 else 1) else 0
			if isHot then
				if self.HoverIndex ~= k and not info.Locked then
					sweep(self, root, self.Now, LS.HoverSweep)
				end
				self.HoverIndex = k
			elseif self.HoverIndex == k then
				self.HoverIndex = 0
			end
		end, if info.Locked then { Sound = false } else nil, tile.Connections)
		table.insert(self.Tiles, tile)
	end
	-- D9: a 2nd row after a death scales the content x0.86 above the killer card
	local rows = EquipMotion.rows(n)
	self.FitTarget = if self.Mode == "Respawn" and n > 0 and rows >= LS.FitRows then LS.Fit else 1
end

------------------------------------------------------------------------------------------------
-- The stroke (M7: one part on a spring between slots, stretching like goo)
------------------------------------------------------------------------------------------------

local function strokeShown(self: any): boolean
	local a = self.Stroke
	return self.StrokeStep ~= nil and not a.Hidden and a.Leave == nil
end

local function strokeDrop(self: any, step: number, at: number, ts: number)
	local slot = slotFor(self, step)
	if slot == nil then
		return
	end
	local c, size = restBox(self, slot.Root)
	self.StrokeStep = step
	self.StrokeX, self.StrokeV, self.StrokeTarget, self.StrokeY = c.X, 0, c.X, c.Y
	self.StrokeSize = size
	self.Stroke.Hidden = false
	land(self.Stroke, at, P.Dot, ts)
end

local function strokeTo(self: any, step: number, at: number)
	if not strokeShown(self) then
		strokeDrop(self, step, at, 1)
		return
	end
	local slot = slotFor(self, step)
	if slot == nil then
		return
	end
	local c, size = restBox(self, slot.Root)
	self.StrokeStep = step
	self.StrokeTarget = c.X
	self.StrokeY = c.Y
	self.StrokeSize = size
end

local function strokeLeave(self: any, at: number)
	if not self.Stroke.Hidden then
		leave(self.Stroke, at, LS.DryTs)
	end
	self.StrokeStep = nil
end

------------------------------------------------------------------------------------------------
-- Beats
------------------------------------------------------------------------------------------------

local function pulseRow(self: any, cat: number, startAt: number, stagger: number, peak: number)
	for i, slot in self.Rows[rowName(cat)] do
		after(self, startAt + (i - 1) * stagger, function()
			if self.IsOpen then
				slot.Anim.PunchAt = self.Now
				slot.Anim.Peak = peak
			end
		end)
	end
end

local function passSlot(self: any, slot: Slot, text: string)
	-- (2026-10-23, blank join) an empty one-item slot fills as the flow passes it
	if slot.Soon == nil and slot.Step ~= nil and self.State ~= nil and slot.Item ~= slotItem(self.State, slot.Step :: number) then
		drawSlot(self, slot, self.State)
	end
	slot.Anim.PunchAt = self.Now
	slot.Anim.Peak = LS.PassPunch
	passTag(self, slot, text)
end

local function showHeading(self: any, cat: number)
	for i, name in EquipViewV3.Rows do
		show(self.Heading.Root:FindFirstChild(name), i == cat)
	end
end

-- the slot being edited changes within the row: the stroke glides over, the list swaps (M7, M8)
local function editStep(self: any, state: any, step: number, at: number)
	self.Ready = false
	strokeTo(self, step, at)
	buildTiles(self, state, step, at, LS.SwapTs)
end

-- M9: the category turns to `cat`. The old heading melts (3 white drips), the new one stamps in over a team-ink splash,
-- the rows slide, the stroke dries and drops onto `stepTo`'s slot with its list (none: no stroke, no list).
local function turnTo(self: any, cat: number, at: number, stepTo: number?, passes: { any }?)
	local from = self.ShownCategory
	if cat == from then
		if stepTo ~= nil then
			editStep(self, self.State, stepTo, at)
		else
			strokeLeave(self, at)
			clearTiles(self, at)
		end
		return
	end
	self.ShownCategory = cat
	self.Ready = false
	self.DimAt = nil
	local dir = if cat > from then 1 else -1
	-- the heading
	local word = self.Heading.Root:FindFirstChild(EquipViewV3.Rows[from])
	local headCentre = restBox(self, self.Heading.Root)
	if word ~= nil and word:IsA("GuiObject") and self.Heading.Root.Visible then
		local c, size = restBox(self, word)
		local copy = mark(word:Clone()) :: GuiObject
		copy.Name = "EquipMelt"
		copy.Archivable = false
		copy.Visible = false
		copy.Position = UDim2.fromScale(c.X / W, c.Y / H)
		copy.Size = UDim2.fromScale(size.X / W, size.Y / H)
		copy.Parent = self.FxFront
		table.insert(self.Melts, { Frame = copy, Centre = c, Size = size, At = at, Cache = {} })
		for _, d in LS.MeltDrips do
			drip(self, Vector2.new(c.X + d.X, c.Y + LS.MeltDripY), MELT_WHITE, at + d.At, d.Length, LS.MeltDripWidth)
		end
	end
	showHeading(self, cat)
	land(self.Heading, at + LS.StampAt, P.Stamp, LS.StampTs)
	splat(self, headCentre + Vector2.new(0, LS.SplashDrop), LS.SplashSize, self.Ink, at + LS.SplashAt, LS.SplashHold, LS.SplashSquash)
	spray(self, headCentre + Vector2.new(0, LS.SplashDrop), LS.SplashRadius, LS.SplashDroplets, at + LS.StampAt, self.Ink,
		{ Squash = 0.4, Size = { 10, 18 } })
	-- the rows: the old one slides away and dries, the new one slides in and splats (0.05 s apart)
	for _, slot in self.Rows[rowName(from)] do
		slot.Anim.HoverTarget = 0
		slot.Anim.Leave = { At = at + LS.RowAt, Ts = LS.DryTs }
		slot.Anim.Out = { At = at + LS.RowAt, Dx = -dir * LS.RowOut, Dy = 0, Dur = LS.RowOutTime }
	end
	for i, slot in self.Rows[rowName(cat)] do
		drawSlot(self, slot, self.State)
		slot.Anim.Hidden = false
		local landAt = at + LS.RowAt + (i - 1) * LS.RowStagger
		land(slot.Anim, landAt, P.Splat, LS.RowTs, if i % 2 == 0 then -1 else 1)
		slot.Anim.Move = { At = landAt, Dx = dir * LS.RowIn, Dy = 0, Dur = LS.RowInTime }
	end
	-- the stroke and the list
	local flow = self.Flow
	strokeLeave(self, at)
	if stepTo ~= nil then
		local step = stepTo
		after(self, at + LS.StrokeDrop, function()
			if self.IsOpen and self.Flow == flow then
				strokeDrop(self, step, self.Now, 1)
			end
		end)
		buildTiles(self, self.State, step, at + LS.TurnTilesAt, LS.SwapTs)
	else
		clearTiles(self, at)
		self.ListStep = nil
	end
	for _, p in passes or {} do
		after(self, at + LS.TurnTagsAt, function()
			if self.IsOpen and self.Flow == flow then
				passSlot(self, p.Slot, p.Text)
			end
		end)
	end
	UiFx.PlaySound(UiFx.Sounds.SplatIn)
end

-- M5: the picture lands in its slot: punch, a splat in the item's rarity colour, droplets, 2 drips, a ring, a shine
local function landInSlot(self: any, slot: Slot, state: any)
	local t = self.Now
	drawSlot(self, slot, state)
	slot.Anim.PunchAt = t
	slot.Anim.Peak = LS.LandPunch
	local color = EquipViewV3.TierInk[rarityOf(slot.Item)] or WHITE
	local c, size = restBox(self, slot.Root)
	local k = size.X / LS.Slot -- phones: bigger slots, bigger slime
	splat(self, c + Vector2.new(0, LS.SplatDrop * k), LS.SplatSize * k, color, t, LS.SplatHold, 1)
	spray(self, c, LS.LandRadius * k, LS.LandDroplets, t, color)
	for _, d in LS.Drips do
		drip(self, Vector2.new(c.X + d.X * k, c.Y + size.Y / 2 - 2), color, t + d.At, d.Length * k, d.Width * k)
	end
	ring(self, c, size.X + LS.RingPad * k, color, t)
	sweep(self, slot.Root, t + LS.LandSweepAt, LS.LandSweep)
	UiFx.PlaySound(UiFx.Sounds.SplatIn)
end

-- M10: all set. The stroke dries, the list dims, the slots pulse; at join SPAWN punches and shines.
local function becomeReady(self: any, state: any, at: number)
	self.Ready = true
	strokeLeave(self, at)
	self.DimAt = at
	refreshCurrent(self, state)
	pulseRow(self, self.ShownCategory, at + LS.ReadyAt, LS.ReadyStagger, LS.ReadyPunch)
	if self.Mode == "Join" and not self.SpawnBtn.Hidden then
		after(self, at + LS.SpawnPunchAt, function()
			if not self.IsOpen then
				return
			end
			local spawn = self.SpawnBtn
			spawn.PunchAt = self.Now
			spawn.Peak = LS.SpawnPunch
			sweep(self, spawn.Root, self.Now, LS.SpawnSweep, self.SpawnCorner, 2)
		end)
	end
	UiFx.PlaySound(UiFx.Sounds.Confirm)
end

------------------------------------------------------------------------------------------------
-- Input (the view's own buttons)
------------------------------------------------------------------------------------------------

function EquipViewV3._live(self: any): boolean
	return self.IsOpen and self.Now >= self.OpenedAt + LS.Interactive
end

function EquipViewV3._tile(self: any, tile: Tile)
	if tile.Dying or tile.Spent or not self:_live() then
		return
	end
	local a = tile.Anim
	a.PressAt = self.Now
	if tile.Info.Locked then
		a.ShakeAt = self.Now
		UiFx.PlaySound(UiFx.Sounds.Error)
		toast(self, lockedText(tile.Info))
		return
	end
	if self.Options.OnPick ~= nil then
		self.Options.OnPick(tile.Pick)
	end
end

function EquipViewV3._slot(self: any, slot: Slot)
	if not self:_live() or slot.Anim.Leave ~= nil then
		return
	end
	local a = slot.Anim
	if slot.Soon ~= nil then
		a.ShakeAt = self.Now
		UiFx.PlaySound(UiFx.Sounds.Error)
		toast(self, slot.Soon.Label .. " is coming soon")
		return
	end
	a.PressAt = self.Now
	if self.Options.OnSlot ~= nil and slot.Step ~= nil then
		self.Options.OnSlot(slot.Step)
	end
end

-- ‹ / › (C6, D14): the other category; at either end a shake
function EquipViewV3._arrow(self: any, dir: number)
	local a = if dir < 0 then self.Prev else self.Next
	a.PressAt = self.Now
	if not self:_live() then
		return
	end
	local cat = self.ShownCategory + dir
	if cat < 1 or cat > #EquipViewV3.Rows then
		a.ShakeAt = self.Now
		UiFx.PlaySound(UiFx.Sounds.Error)
		return
	end
	UiFx.PlaySound(UiFx.Sounds.Click)
	if self.Options.OnCategory ~= nil then
		self.Options.OnCategory(cat)
		return
	end
	-- today's controller has no OnCategory: open the category's first slot with a choice, else just show it
	local step = firstChoiceIn(self.State, cat)
	if step ~= nil and self.Options.OnSlot ~= nil then
		self.Options.OnSlot(step)
	else
		self:Category(self.State, cat, self.Now)
	end
end

------------------------------------------------------------------------------------------------
-- Flows (the controller's calls)
------------------------------------------------------------------------------------------------

-- drops every effect, timer and tile (a fresh open)
function EquipViewV3._reset(self: any)
	self.Flow += 1
	table.clear(self.Timers)
	for _, list in { self.Flyers, self.Splats, self.Drips, self.Rings, self.Melts, self.Tags } do
		for _, item in list do
			item.Frame:Destroy()
		end
		table.clear(list)
	end
	for _, item in self.Sweeps do
		if item.Frame.Parent ~= nil then
			item.Frame.Visible = false
		end
	end
	table.clear(self.Sweeps)
	for _, tile in self.Tiles do
		dropTile(self, tile)
	end
	for _, tile in self.Dying do
		dropTile(self, tile)
	end
	table.clear(self.Tiles)
	table.clear(self.Dying)
	table.clear(self.FadeCache)
	for names in self.Looks do
		if names.Parent == nil then
			self.Looks[names] = nil
		end
	end
	for _, cache in { self.NameBase, self.BarBase } do
		for object in cache do
			if object.Parent == nil then
				cache[object] = nil
			end
		end
	end
	self.Spray:Clear()
	self.ListStep = nil
	self.StrokeStep = nil
	self.Stroke.Hidden = true
	self.Ready = false
	self.DimAt = nil
	self.HoverIndex = 0
	self.ToastAt = -math.huge
	self.FitTarget = 1
	for _, a in self.Anims do
		a.Appear, a.Leave, a.Move, a.Out = nil, nil, nil, nil
		a.Hover, a.HoverTarget = 0, 0
		a.PressAt, a.PunchAt, a.ShakeAt = -math.huge, -math.huge, -math.huge
	end
end

function EquipViewV3.Open(self: any, state: any, info: { Mode: string, Header: string }, now: number): ()
	self:_reset()
	self.State = state
	self.Mode = if info ~= nil and info.Mode == "Join" then "Join" else "Respawn"
	self.IsOpen = true
	self.Now = now
	self.OpenedAt = now
	setText(self.HeaderLabel, if info ~= nil and type(info.Header) == "string" then info.Header else "")
	local join = self.Mode == "Join"
	-- (2026-10-18, user: "remove the Spawn button I made in the plan, and just use the Spawn button thats already in the
	-- lobby") the lobby's SPAWN / F deploys through EquipController:Confirm; this one waits on stand-by (OwnSpawn = true)
	self.SpawnBtn.Hidden = not join or self.Gui:GetAttribute("OwnSpawn") ~= true
	self.BackBtn.Hidden = not join
	self.Hint.Hidden = not join
	-- the category of the step being edited (Weapons when nothing is)
	local step: number? = if state ~= nil and state.Phase == "Pick" and EquipModel.Keys[state.Step] ~= nil then state.Step else nil
	local cat = if step ~= nil then categoryOf(step) else 1
	self.ShownCategory = cat
	showHeading(self, cat)
	-- M1: the pill drops in, the heading stamps, the arrows dot in, the slots splat in, the list rises, the stroke lands
	land(self.Header, now, P.Panel, LS.HeaderTs)
	self.Header.Move = { At = now, Dx = 0, Dy = -LS.HeaderDrop, Dur = LS.HeaderDropTime }
	land(self.Heading, now + LS.HeadingAt, P.Stamp, LS.HeadingTs)
	-- (2026-10-18, user: "Remove the Q & E buttons on the Loadout Selector") on stand-by unless ShowArrows = true
	local arrows = self.Gui:GetAttribute("ShowArrows") == true
	self.Prev.Hidden = not arrows
	self.Next.Hidden = not arrows
	land(self.Prev, now + LS.ArrowsAt, P.Dot, LS.ArrowTs)
	land(self.Next, now + LS.ArrowsAt + LS.ArrowStagger, P.Dot, LS.ArrowTs)
	drawRows(self, state)
	for _, name in EquipViewV3.Rows do
		local up = name == rowName(cat)
		for i, slot in self.Rows[name] do
			slot.Anim.Hidden = not up
			if up then
				land(slot.Anim, now + LS.SlotsAt + (i - 1) * LS.SlotStagger, P.Splat, LS.SlotTs, if i % 2 == 0 then -1 else 1)
			end
		end
	end
	land(self.SpawnBtn, now + LS.SpawnAt, P.Splat, LS.FooterTs)
	land(self.BackBtn, now + LS.BackAt, P.Panel, LS.FooterTs)
	land(self.Hint, now + LS.HintAt, P.Panel, LS.FooterTs)
	if step ~= nil then
		buildTiles(self, state, step, now + LS.TilesAt, LS.TilesTs)
		strokeDrop(self, step, now + LS.StrokeAt, LS.StrokeTs)
	end
	self:Step(now, 0)
end

function EquipViewV3.Refresh(self: any, state: any, now: number)
	self.State = state
	drawRows(self, state)
	local step = self.ListStep
	if step ~= nil and #self.Tiles > 0 then
		-- the same items: just the check; another list (a newer profile): a fresh one
		local want = itemsOf(state, step)
		local same = #want == #self.Tiles
		if same then
			for k, info in want do
				local tile = self.Tiles[k]
				if tile.Info.Item ~= info.Item or tile.Info.Locked ~= info.Locked then
					same = false
					break
				end
			end
		end
		if same then
			for k, info in want do
				self.Tiles[k].Pick = info.Pick
			end
			refreshCurrent(self, state)
		elseif self.IsOpen then
			buildTiles(self, state, step, now, LS.SwapTs)
		end
	end
end

-- A slot opened by hand (a click, Q / E, or the controller's go): the stroke glides there, or the category turns first.
function EquipViewV3.Went(self: any, state: any, _fromStep: number?, now: number)
	self.State = state
	if not self.IsOpen or state == nil or state.Phase ~= "Pick" or EquipModel.Keys[state.Step] == nil then
		return
	end
	self.Flow += 1
	local step = state.Step
	local cat = categoryOf(step)
	if cat ~= self.ShownCategory then
		turnTo(self, cat, now, step, nil)
	else
		editStep(self, state, step, now)
	end
end

-- A category with no slot to edit (Q / E, an arrow): its row and SOON tags only; no stroke, no list.
function EquipViewV3.Category(self: any, state: any, cat: number, now: number)
	self.State = state
	if not self.IsOpen or (cat ~= 1 and cat ~= 2) then
		return
	end
	self.Flow += 1
	turnTo(self, cat, now, nil, nil)
end

-- A pick: the picture flies into its slot and lands (M4, M5); single-choice / SOON slots pass (M6); then the stroke
-- glides on, the category turns (M9), or all is set (M10). Returns the All-set beat's time when the pick left the state
-- Ready (CONTRACT: the controller deploys AutoDeployDelay after it at join), else nil.
function EquipViewV3.Picked(self: any, state: any, step: number, k: number, result: any, now: number): number?
	self.State = state
	local slot = slotFor(self, step)
	if slot == nil or not self.IsOpen then
		return nil
	end
	self.Flow += 1
	local flow = self.Flow
	local tile: Tile? = nil
	if self.ListStep == step then
		for _, other in self.Tiles do
			if other.Pick == k then
				tile = other
			end
		end
	end
	for _, other in self.Tiles do
		other.Spent = true -- the controller moved on: this list takes no more clicks
		other.Current = other == tile
		show(other.Root:FindFirstChild("Check"), other.Current)
	end
	if tile ~= nil then
		if now - tile.Anim.PressAt > 0.12 then
			tile.Anim.PressAt = now -- a number key presses the tile too
		end
		local from, fromSize = restBox(self, tile.Root)
		local to, toSize = restBox(self, slot.Root)
		flyer(self, tile.Info.Item, slotSkin(state, step), from - Vector2.new(0, LS.FlyLift), to, fromSize.X, toSize.X,
			now + LS.FlyDelay, LS.Fly, LS.FlyRise)
	end
	local landAt = now + LS.FlyDelay + LS.Fly
	after(self, landAt, function()
		if self.IsOpen then
			landInSlot(self, slot :: Slot, state)
		end
	end)
	-- what comes next, on absolute times (the All-set beat is known now)
	local cat = categoryOf(step)
	local passes, later = {}, {}
	local skipped = if type(result) == "table" and type(result.Skipped) == "table" then result.Skipped else {}
	for _, s in skipped do
		local passed = slotFor(self, s)
		if passed ~= nil then
			table.insert(if categoryOf(s) == cat then passes else later, { Slot = passed, Text = PASS_ONE })
		end
	end
	local nextStep: number? = if type(result) == "table" and type(result.Next) == "number" then result.Next else nil
	local ready = nextStep == nil and state ~= nil and state.Phase == "Ready"
	if nextStep == nil then
		-- the abilities are done too: Abilities 2 and 3 pass as SOON
		local soon = if cat == 2 then passes else later
		for i = 2, 3 do
			table.insert(soon, { Slot = self.Rows.Abilities[i], Text = PASS_SOON })
		end
	end
	local advanceAt = landAt + LS.AdvanceAt
	local function live(): boolean
		return self.IsOpen and self.Flow == flow
	end
	for n, p in passes do
		after(self, advanceAt + (n - 1) * LS.PassStagger, function()
			if live() then
				passSlot(self, p.Slot, p.Text)
			end
		end)
	end
	local when = advanceAt + #passes * LS.PassStagger
	local readyAt: number? = nil
	if nextStep ~= nil and categoryOf(nextStep) == cat then
		local target = nextStep
		after(self, when, function()
			if live() then
				editStep(self, state, target, self.Now)
			end
		end)
	elseif nextStep ~= nil or cat == 1 then
		-- this row is done: its slots pulse in turn, then the category turns (M9)
		local pulseAt = when + LS.TurnPulseAt
		local turnAt = pulseAt + LS.TurnAfter
		for i, row in self.Rows[rowName(cat)] do
			after(self, pulseAt + (i - 1) * LS.TurnPulse, function()
				if live() then
					row.Anim.PunchAt = self.Now
					row.Anim.Peak = LS.PassPunch
				end
			end)
		end
		local target = nextStep
		after(self, turnAt, function()
			if live() then
				turnTo(self, if cat == 1 then 2 else 1, turnAt, target, later)
			end
		end)
		if nextStep == nil then
			readyAt = turnAt + LS.TurnSettle
		end
	else
		readyAt = when + LS.ReadyAfter
	end
	if readyAt ~= nil then
		local at = readyAt
		after(self, at, function()
			if live() then
				becomeReady(self, state, at)
			end
		end)
	end
	return if ready then readyAt else nil
end

-- (today's controller only: keys 1-4 load a saved loadout) the slots take it; the stroke leaves once it is all set
function EquipViewV3.Quick(self: any, state: any, _index: number, now: number)
	self.State = state
	for i, slot in self.Rows[rowName(self.ShownCategory)] do
		after(self, now + 0.04 + (i - 1) * 0.05, function()
			if self.IsOpen then
				drawSlot(self, slot, state)
				slot.Anim.PunchAt = self.Now
				slot.Anim.Peak = 1.1
			end
		end)
	end
	local other = rowName(if self.ShownCategory == 1 then 2 else 1)
	for _, slot in self.Rows[other] do
		drawSlot(self, slot, state)
	end
	if state ~= nil and state.Phase == "Ready" then
		local at = now + 0.25
		after(self, at, function()
			if self.IsOpen then
				becomeReady(self, state, at)
			end
		end)
	else
		self:Refresh(state, now)
	end
end

function EquipViewV3.Save(_self: any, _state: any, _index: number?, _changed: boolean?, _now: number?)
	-- no Save button here: every pick is saved by the controller (D11 A)
end

function EquipViewV3.Saved(_self: any, _index: number?, _now: number?)
end

-- (2026-10-23, blank join) SPAWN with a slot still empty: that slot shakes and the toast says what to pick (the
-- controller has moved the stroke to it first)
EquipViewV3.BlankWords = table.freeze({ "primary", "secondary", "utility", "ability" })
function EquipViewV3.Incomplete(self: any, _state: any, step: number, now: number)
	self.Now = math.max(self.Now or now, now)
	local slot = slotFor(self, step)
	if slot ~= nil then
		slot.Anim.ShakeAt = now
	end
	local word = EquipViewV3.BlankWords[step]
	toast(self, if word ~= nil then "Pick your " .. word .. " first" else "Pick your loadout first")
	UiFx.PlaySound(UiFx.Sounds.Error)
end

-- a refused save / equip (the controller restored the server's loadout and played the error cue)
function EquipViewV3.Refused(self: any, now: number)
	for _, slot in self.Rows[rowName(self.ShownCategory)] do
		slot.Anim.PunchAt = now
		slot.Anim.Peak = 0.94
	end
end

-- M11: every part dries in a quick cascade (the wipes cover after it)
function EquipViewV3.Close(self: any, now: number)
	self.IsOpen = false
	self.Flow += 1
	table.clear(self.Timers)
	local list = { self.Header, self.Heading, self.Prev, self.Next, self.SpawnBtn, self.Hint, self.BackBtn }
	for n, a in list do
		leave(a, now + math.min(n - 1, 10) * LS.CloseStagger, LS.CloseTs)
	end
	for i, slot in self.Rows[rowName(self.ShownCategory)] do
		leave(slot.Anim, now + LS.CloseSlotsAt + (i - 1) * LS.CloseSlotStagger, LS.CloseTs)
	end
	strokeLeave(self, now)
	clearTiles(self, now)
	self.ToastAt = -math.huge
end

------------------------------------------------------------------------------------------------
-- Phones and the respawn fit
------------------------------------------------------------------------------------------------

-- (phones) the phone or desktop layout for the gui's current size (`force`: apply even if unchanged)
function EquipViewV3._layout(self: any, force: boolean?)
	local size = self.Gui.AbsoluteSize
	local phone = size.Y > 1 and size.Y < EquipViewV3.PhoneHeight
	if self.ForcePhone ~= nil then
		phone = self.ForcePhone == true -- (specs) the phone layout on any screen
	end
	if phone == self.Phone and not force then
		return
	end
	self.Phone = phone
	for _, item in self.Layouts do
		local position = if phone then item.TouchPosition else item.Position
		local extent = if phone then item.TouchSize else item.Size
		item.Frame.Size = extent
		item.Frame.Position = position
		local a = self.AnimOf[item.Frame]
		if a ~= nil then
			a.BasePos = position
			a.BaseSize = extent
			a.TouchHidden = phone and item.Hidden
		elseif item.Hidden then
			item.Frame.Visible = not phone
		end
	end
	-- an open screen follows: the stroke stays on its slot
	if self.StrokeStep ~= nil then
		local slot = slotFor(self, self.StrokeStep)
		if slot ~= nil then
			local c, box = restBox(self, slot.Root)
			self.StrokeX, self.StrokeV, self.StrokeTarget, self.StrokeY = c.X, 0, c.X, c.Y
			self.StrokeSize = box
		end
	end
end

local function stepFit(self: any, dt: number)
	local target = self.FitTarget
	if self.Fit ~= target then
		self.Fit = EquipMotion.ease(self.Fit, target, dt, LS.FitTime, LS.FitTime)
	end
	local k = self.Fit
	local pivot = LS.FitPivot / H
	local want = UDim2.fromScale(k, k)
	if self.Content.Size ~= want then
		self.Content.Size = want
		self.Content.Position = UDim2.fromScale(0.5, pivot + (0.5 - pivot) * k)
	end
end

------------------------------------------------------------------------------------------------
-- The clock
------------------------------------------------------------------------------------------------

local function runTimers(self: any, now: number)
	for _ = 1, 8 do -- a timer may schedule another due at once
		if #self.Timers == 0 then
			return
		end
		local due, keep = {}, {}
		for _, item in self.Timers do
			if item.At <= now then
				table.insert(due, item)
			else
				table.insert(keep, item)
			end
		end
		if #due == 0 then
			return
		end
		self.Timers = keep
		table.sort(due, function(a, b)
			return a.At < b.At
		end)
		for _, item in due do
			item.Fn()
		end
	end
end

local function stepStroke(self: any, now: number, dt: number)
	local a = self.Stroke
	self.StrokeX, self.StrokeV = EquipMotion.spring(self.StrokeX, self.StrokeV, self.StrokeTarget, dt)
	local sx, sy = EquipMotion.stretch(self.StrokeV)
	a.BasePos = UDim2.fromScale(self.StrokeX / W, self.StrokeY / H)
	a.BaseSize = UDim2.fromScale(self.StrokeSize.X / W, self.StrokeSize.Y / H)
	a.Sx, a.Sy = sx, sy
	showAnim(a, now, apply(a, now, dt))
end

local function stepTiles(self: any, now: number, dt: number)
	local dimU = if self.DimAt ~= nil then math.clamp((now - self.DimAt) / LS.ReadyDimTime, 0, 1) else 0
	for _, tile in self.Tiles do
		local a = tile.Anim
		local alpha = apply(a, now, dt)
		show(tile.Root, alpha > 0.02)
		if tile.Render ~= nil and tile.Render:IsA("GuiObject") then
			(tile.Render :: GuiObject).Rotation = tile.RenderRot + LS.TileTilt * a.Hover
			local shade = if tile.Info.Locked then LS.LockedShade else 1
			if not tile.Current and a.HoverTarget <= 0 then
				shade *= 1 - (1 - LS.ReadyDim) * dimU
			end
			setShade(tile.Render, shade)
		end
		if tile.Names ~= nil and tile.NamesBase ~= nil then
			local k = 1 + LS.NameHover * a.Hover
			local b = tile.NamesBase :: UDim2
			tile.Names.Size = UDim2.new(b.X.Scale * k, 0, b.Y.Scale * k, 0)
		end
		if tile.EdgeFrame ~= nil and tile.Edge ~= nil then
			local on = if tile.Current then 1 else 0.75 * a.Hover
			show(tile.EdgeFrame, on > 0.01)
			tile.Edge.Transparency = 1 - on
		end
	end
	for index = #self.Dying, 1, -1 do
		local tile = self.Dying[index]
		local alpha = apply(tile.Anim, now, dt)
		fadeTree(self.FadeCache, tile.Root, alpha)
		if tile.Anim.Leave ~= nil and now - tile.Anim.Leave.At >= EquipMotion.dryEnd(tile.Anim.Leave.Ts) then
			for _, d in tile.Root:GetDescendants() do
				self.FadeCache[d] = nil
				self.NameBase[d] = nil
				self.BarBase[d] = nil
			end
			self.FadeCache[tile.Root] = nil
			dropTile(self, tile)
			table.remove(self.Dying, index)
		end
	end
end

local function stepEffects(self: any, now: number)
	for index = #self.Flyers, 1, -1 do
		local f = self.Flyers[index]
		local u = (now - f.At) / f.Duration
		if u >= 1 then
			f.Frame:Destroy()
			table.remove(self.Flyers, index)
		elseif u >= 0 then
			local p = EquipMotion.fly(u, f.From, f.To, f.Rise)
			local k = EquipMotion.outCubic(u)
			local size = f.Size0 + (f.Size1 - f.Size0) * k
			f.Frame.Visible = true
			f.Frame.Position = UDim2.fromScale(p.X / W, p.Y / H)
			f.Frame.Size = UDim2.fromScale(size / W, size / H)
			f.Frame.Rotation = LS.FlyTurn * (1 - k)
		end
	end
	for index = #self.Splats, 1, -1 do
		local s = self.Splats[index]
		local pose = EquipMotion.splat(now - s.At, s.Hold)
		if pose == nil then
			s.Frame:Destroy()
			table.remove(self.Splats, index)
		else
			s.Frame.Visible = pose.Alpha > 0.01
			s.Frame.Size = UDim2.fromScale(s.Size * pose.Scale / W, s.Size * pose.Scale * s.Squash / H)
			s.Frame.Rotation = s.Turn + pose.Rotation
			s.Frame.ImageTransparency = 1 - pose.Alpha
			if s.Gloss ~= nil and s.Gloss:IsA("GuiObject") then
				s.Gloss.BackgroundTransparency = 1 - 0.4 * pose.Alpha
			end
		end
	end
	for index = #self.Drips, 1, -1 do
		local d = self.Drips[index]
		local age = now - d.At
		local pose = EquipMotion.drip(age, d.Length, d.Width)
		if pose == nil then
			if age >= 0 then
				d.Frame:Destroy()
				table.remove(self.Drips, index)
			else
				d.Frame.Visible = false
			end
		else
			d.Frame.Visible = true
			local top = d.Top.Y + pose.Y - 4
			d.Frame.Position = UDim2.fromScale(d.Top.X / W, (top + math.max(1, pose.Height) / 2) / H)
			d.Frame.Size = UDim2.fromScale(pose.Width / W, math.max(1, pose.Height) / H)
			d.Frame.BackgroundTransparency = 1 - pose.Alpha
		end
	end
	for index = #self.Rings, 1, -1 do
		local r = self.Rings[index]
		local age = now - r.At
		if age >= 0.4 then
			r.Frame:Destroy()
			table.remove(self.Rings, index)
		else
			local b = EquipMotion.burst(age, 1)
			r.Frame.Visible = age >= 0
			r.Frame.Size = UDim2.fromScale(r.Size * b.Scale / W, r.Size * b.Scale / H)
			r.Stroke.Transparency = 1 - 0.6 * b.Alpha
		end
	end
	for index = #self.Melts, 1, -1 do
		local m = self.Melts[index]
		local pose = EquipMotion.melt(now - m.At)
		if pose == nil then
			m.Frame:Destroy()
			table.remove(self.Melts, index)
		else
			m.Frame.Visible = now >= m.At
			local w, h = m.Size.X * pose.ScaleX, m.Size.Y * pose.ScaleY
			m.Frame.Position = UDim2.fromScale(m.Centre.X / W, (m.Centre.Y + pose.Y + (h - m.Size.Y) / 2) / H)
			m.Frame.Size = UDim2.fromScale(w / W, h / H)
			fadeTree(m.Cache, m.Frame, pose.Alpha)
		end
	end
	for index = #self.Tags, 1, -1 do
		local tag = self.Tags[index]
		local age = now - tag.At
		if age >= LS.Tag then
			tag.Frame:Destroy()
			table.remove(self.Tags, index)
		else
			local alpha, rise = EquipMotion.tag(age)
			tag.Frame.Visible = alpha > 0.01
			tag.Frame.Position = UDim2.fromScale(tag.X / W, (tag.Y + rise) / H)
			fadeTree(tag.Cache, tag.Frame, alpha)
		end
	end
	for index = #self.Sweeps, 1, -1 do
		local s = self.Sweeps[index]
		local u = (now - s.At) / s.Duration
		if s.Frame.Parent == nil or u >= 1 then
			if s.Frame.Parent ~= nil then
				s.Frame.Visible = false
			end
			table.remove(self.Sweeps, index)
		elseif u >= 0 and s.Gradient ~= nil then
			s.Frame.Visible = true
			s.Frame.BackgroundTransparency = 1 - 0.8 * math.sin(math.pi * u)
			s.Gradient.Offset = Vector2.new(-1 + 2 * (0.5 - 0.5 * math.cos(math.pi * u)), 0)
		end
	end
end

local function stepToast(self: any, now: number)
	local alpha = EquipMotion.toast(now - self.ToastAt)
	local on = alpha > 0.01 and self.IsOpen
	show(self.Toast, on)
	if on then
		self.Toast.BackgroundTransparency = 1 - 0.88 * alpha
		for _, label in labels(self.Toast) do
			label.TextTransparency = 1 - alpha
			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Transparency = 1 - alpha
			end
		end
	end
end

function EquipViewV3.Step(self: any, now: number, dt: number)
	if dt ~= dt then
		dt = 0 -- NaN
	end
	dt = math.clamp(dt, 0, 0.25)
	self.Now = now
	self:_layout(false)
	runTimers(self, now)
	for _, a in self.Anims do
		if a ~= self.Stroke then
			showAnim(a, now, apply(a, now, dt))
		end
	end
	stepStroke(self, now, dt)
	stepTiles(self, now, dt)
	stepEffects(self, now)
	stepNames(self, now)
	stepToast(self, now)
	stepFit(self, dt)
	self.Spray:Step(now)
end

------------------------------------------------------------------------------------------------
-- Gamepad, Inspect, Destroy
------------------------------------------------------------------------------------------------

-- the gamepad / keyboard hover: tile k as the hot one
function EquipViewV3.HoverTile(self: any, k: number)
	for _, tile in self.Tiles do
		tile.Anim.HoverTarget = if tile.K == k then (if tile.Info.Locked then 0.35 else 1) else 0
	end
	self.HoverIndex = k
end

function EquipViewV3.FirstSelectable(self: any): GuiObject?
	for _, tile in self.Tiles do
		if not tile.Info.Locked and not tile.Spent then
			return tile.Root
		end
	end
	local slot = slotFor(self, self.StrokeStep)
	if slot ~= nil then
		return slot.Root
	end
	return self.Rows[rowName(self.ShownCategory)][1].Root
end

local function nameOf(self: any, names: Instance?): string
	local look = if names ~= nil then self.Looks[names] else nil
	return if look ~= nil then look.Text or "" else ""
end

function EquipViewV3.Inspect(self: any): { [string]: any }
	local tiles, locked, keys, tiers, prices = {}, {}, {}, {}, {}
	local current: string? = nil
	for _, tile in self.Tiles do
		local item = tile.Info.Item
		table.insert(tiles, item)
		table.insert(keys, textOf(tile.Root:FindFirstChild("Badge")) or "")
		tiers[item] = rarityOf(item)
		if tile.Info.Locked then
			table.insert(locked, item)
			prices[item] = textOf(tile.Root:FindFirstChild("Price")) or ""
		end
		if tile.Current then
			current = item
		end
	end
	local rows = {}
	local slotTiers = {}
	for _, name in EquipViewV3.Rows do
		local names = {}
		for _, slot in self.Rows[name] do
			table.insert(names, nameOf(self, slot.Names))
			local look = if slot.Names ~= nil then self.Looks[slot.Names] else nil
			slotTiers[name .. slot.Index] = if look ~= nil then look.Tier else nil
		end
		rows[name] = names
	end
	local heading = nil
	for _, name in EquipViewV3.Rows do
		local word = self.Heading.Root:FindFirstChild(name)
		if word ~= nil and word:IsA("GuiObject") and word.Visible then
			heading = name
		end
	end
	local soonTags = {}
	for _, slot in self.Rows.Abilities do
		if slot.SoonTag ~= nil and slot.SoonTag:IsA("GuiObject") and slot.SoonTag.Visible then
			table.insert(soonTags, slot.Index)
		end
	end
	return {
		Design = "V3",
		Open = self.IsOpen,
		Mode = self.Mode,
		Category = rowName(self.ShownCategory),
		Heading = heading,
		ListStep = self.ListStep,
		StrokeStep = self.StrokeStep,
		Stroke = self.Stroke.Root.Visible,
		Tiles = tiles,
		Locked = locked,
		Prices = prices,
		Keys = keys,
		Current = current,
		Tiers = tiers,
		Slots = rows,
		SlotTiers = slotTiers,
		SoonTags = soonTags,
		Ready = self.Ready,
		Spawn = self.SpawnBtn.Root.Visible,
		Back = self.BackBtn.Root.Visible,
		Hint = self.Hint.Root.Visible,
		Toast = if self.Toast.Visible then self.ToastText else nil,
		Phone = self.Phone,
		Fit = math.floor(self.Fit * 1000 + 0.5) / 1000,
		FitTarget = self.FitTarget,
		Flyers = #self.Flyers,
		Splats = #self.Splats,
		Drips = #self.Drips,
		Rings = #self.Rings,
		Melts = #self.Melts,
		Tags = #self.Tags,
		Droplets = self.Spray:Count(),
		Dying = #self.Dying,
		Timers = #self.Timers,
		Rarity = if ItemRarity ~= nil then "ItemRarity" else "fallback",
	}
end

function EquipViewV3.Destroy(self: any)
	table.clear(self.Timers)
	for _, c in self.Connections do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(self.Connections)
	for _, list in { self.Flyers, self.Splats, self.Drips, self.Rings, self.Melts, self.Tags } do
		for _, item in list do
			item.Frame:Destroy()
		end
		table.clear(list)
	end
	table.clear(self.Sweeps)
	for _, tile in self.Tiles do
		dropTile(self, tile)
	end
	for _, tile in self.Dying do
		dropTile(self, tile)
	end
	table.clear(self.Tiles)
	table.clear(self.Dying)
	table.clear(self.Looks)
	table.clear(self.FadeCache)
	table.clear(self.NameBase)
	table.clear(self.BarBase)
	self.Spray:Destroy()
	if self.Topbar ~= nil then
		pcall(function()
			self.Topbar:Disconnect()
		end)
	end
	-- every runtime instance left (sweeps inside template slots, 3D renders, the ink layer)
	for _, d in self.Gui:GetDescendants() do
		if d:GetAttribute(EquipViewV3.RuntimeAttribute) == true then
			d:Destroy()
		end
	end
end

return table.freeze(EquipViewV3)
