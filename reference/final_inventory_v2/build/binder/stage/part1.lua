--!strict
--[[
	InventoryController.InventoryScreenPages — the FinalInventory look WITH PAGES (Figma Splatoon UI › InkShot,
	FInalInventory 1606:1144 as the user reworked it on 2026-11-11: rarity cards, a pager, wells; plan
	reference/final_inventory_v2/PLAN.md with every ★ pick and the user's 11-11 rounds; build contract
	reference/final_inventory_v2/build/CONTRACT.md §4.1; record reference/final_inventory_v2/build/binder/CHANGES.md).
	User request 2026-11-11: "Build this plan within Studio under WIP place".

	The fourth look of StarterGui.UI.InventoryScreen: the frame `Pages` (built from StarterGui.UI.Drafts.
	InventoryScreen_Pages, CONTRACT §3), picked by InventoryController.InventoryScreen when the ScreenGui has
	Look = "Pages" and a Pages frame. While bound it hides gui.Screen (V2), gui.Minimal (Lobby Minimal) and gui.Final (the
	11-05 look, which stays the rollback: Look = "Final"), so UiScreens.showsMinimal is false and the SPAWN wipe plays.
	Started from a copy of InventoryScreenFinal (its return from the crate frame, hold, Busy, USE chain, transparency and
	Reset rules are proven live); what the plan changes is below.

	API (InventoryScreenFinal's, so InventoryController is unchanged; new calls marked +)
	  InventoryScreenPages.bind(gui, { Back, Open(id, n), Use(id, slot?), Seen(id), + Equip(kind, id), + Inspect(kind, id),
	    + Shop(where: "Coins" | "Gems"), + MarkNew(keys) }) -> binder   (a missing Equip / Inspect / Shop = "Soon!")
	  binder:SetState(state) / :PlayEntrance() / :Step(dt) / :Reset() / :Destroy() / :GetDefault() / :Inspect()
	  binder:OpenCard(idOrKey) -> boolean   :CloseCard()   :IsCardOpen()   :CardItem() -> card key   :HandleBack()
	  binder:SetTab() (no-op)   + :CycleTab(dir) = a page turn (M16)   :Throw(id) -> 0   :PunchCount(idOrKey)
	  binder:Feedback(kind, idOrKey, text?): "OpenRefused" | "Used" | "UseRefused" | + "Equipped" | + "EquipRefused" |
	    + "ShopRefused" (where)
	  binder:Refit()   :SetDevice("Mouse" | "Gamepad" | "Touch" | nil)   :SetViewport(size?)
	  + binder:TurnPage(dir) -> boolean   + :GoPage(n, now?)   + :Page() -> 1-based   + :PageCount()
	  test hooks: _press(name) / _hover(name, on) do what a click / hover does (false for a hidden or unusable part):
	    "Card_<Key>" (Key = "Crate:KoiCrate", "Use:XpBoost", "Skin:<SkinId>", "Title:<Id>"), "Open1".."Open3",
	    "Inspect", "Equip", "Contents", "Close", "Back", "CoinsPlus", "GemsPlus", "Shop", "Outside", "Prev", "Next";
	    _wheel(z) (one notch, z < 0 = toward you = next), _drag(dx) (a finger dx canvas px from where it went down),
	    _release(vx) (let go at vx canvas px / s)
	Motion (PLAN §5; numbers from InventoryMotion.Pages and InventoryMotion.T; the preview's numbers win):
	  M1 the SHOWN page drops in (page 1 on every open, D14), every count splat stamps (I2); M2 hover / pad focus: grow
	  4 %, the item lifts 8 px, the Selected picture POPS UP (SelPose 0.85 -> 1, 0.22 s Back Out, the user's 11-11 call);
	  M3 press; M5 the pop-up grows out of its card, its ink in the card's rarity colours (I1); M6 the selected pop-up
	  button turns; M8 close; M9 open xN; M10 back from the crate frame with the pop-up on that crate; M11 a stack runs out
	  (the rest move back a slot ACROSS pages); M12 arrivals; M13 close; M15 the ring; M16 a page turn (the strip slides
	  0.30 s Cubic Out, cards fade by their centre x, no hard clip); M17 the wheel (one page per notch, 0.18 s gate); M18
	  a swipe (1 : 1, turns past 18 % or a flick, else springs back); M19 EQUIP (optimistic, rolled back on EquipRefused);
	  M20 the page count (rolls, the pill bumps, the arrows pop in at two pages and out at one); M21 a NEW card shines once
	  (then actions.MarkNew); M22 Legendary cards shine every 2 s.
	Skins draw as live ViewportFrames (LobbyController.WeaponModels.icon) and titles as TitleRender (Surface "Preview")
	only on the shown page (+ the neighbour while sliding), D23.
	Everything the specs check runs on this binder's own clock (Step(dt)), never on TweenService. Transparency: UiScreens'
	Transitions own it while the screen fades; this binder writes a part's transparency only when its own value changes
	(and everything again once a fade has ended). Runtime instances carry the attribute InventoryRuntime.
	Owner: FinalInventory pages build, inv2-binder session (2026-11-11).
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
		warn("[InventoryScreenPages] " .. name .. " did not load: " .. tostring(result))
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

-- skins and titles draw live (D23); both load at first use (a missing one leaves the card's picture empty)
local lazy: { [string]: any } = {}
local function lazyModule(key: string, locate: () -> Instance?): any
	local got = lazy[key]
	if got ~= nil then
		return if got == false then nil else got
	end
	local ok, module = pcall(locate)
	local result: any = false
	if ok and module ~= nil and module:IsA("ModuleScript") then
		local okReq, value = pcall(require, module)
		if okReq then
			result = value
		else
			warn("[InventoryScreenPages] " .. key .. " did not load: " .. tostring(value))
		end
	end
	lazy[key] = result
	return if result == false then nil else result
end
local function weaponModels(): any
	return lazyModule("WeaponModels", function(): Instance?
		local lobby = Controllers:FindFirstChild("LobbyController")
		return if lobby ~= nil then lobby:FindFirstChild("WeaponModels") else nil
	end)
end
local function titleRender(): any
	return lazyModule("TitleRender", function(): Instance?
		local titles = if UiFolder ~= nil then UiFolder:FindFirstChild("Titles") else nil
		return if titles ~= nil then titles:FindFirstChild("TitleRender") else nil
	end)
end
local function sharedConfig(name: string): any
	return lazyModule("Config." .. name, function(): Instance?
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
		return if config ~= nil then config:FindFirstChild(name) else nil
	end)
end

local InventoryScreenPages = {}

InventoryScreenPages.RuntimeAttribute = "InventoryRuntime"
InventoryScreenPages.Version = "InventoryPages"
InventoryScreenPages.Design = "Pages"
InventoryScreenPages.UseGap = 1.05 -- s between USE calls from the 4th on (RequestUseItem: a burst of 3 at 1 / s)
InventoryScreenPages.EquipWait = 8 -- s an optimistic EQUIP waits for its answer before the state decides again
InventoryScreenPages.SkinTilt = -6 -- deg: the gun's turn in its ViewportFrame (the Weapons screens' icons)
InventoryScreenPages.TitleSize = 31 -- card px: a title's em on its card (the preview's titlePlate 31)
InventoryScreenPages.PopTitleSize = 40 -- Box px: a title's em in the pop-up

local RUNTIME = InventoryScreenPages.RuntimeAttribute
local T = Motion.T
local C = Motion.C
local BOX_W, BOX_H = 635.52, 308.16
local CARD_W, CARD_H = 194.4, 241.2 -- the 11-11 rarity card's box (the plate; its pictures are 240 x 290 at (-20, -20))
local PAGER_W, PAGER_H = 350, 76.16
local ROW_Y, ROW_H = 229.48, 50
-- the pop-up's xN sits UNDER its picture (2026-11-05, the Final look's rule, kept): the count drops OWNED_DROP Popup px
-- and each picture is drawn at the size that ends its visible bottom on ART_LINE (ART_BOTTOM: measured from the PNGs)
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
-- the pop-up's live pictures in Box px (the preview's buildPop / fillPop): a skin's gun 308 x 106, a title's plate
local SKIN_ART = { X = 173, Y = 71, W = 308, H = 106 }
local TITLE_ART = { X = 183, Y = 73, W = 288, H = 96 }
-- a count roll's travel as a share of its clipping frame's height (the preview: 18 of 32 on a card, 30 of 76.16 on the pill)
local CARD_ROLL = 18 / 32
local PILL_ROLL = 30 / 76.16
local EQUIPPED_TEXT = Color3.fromHex("bdbdbd") -- EQUIPPED's label (the preview's dark state)
InventoryScreenPages.ArtBottom = ART_BOTTOM
InventoryScreenPages.ArtLine = ART_LINE
InventoryScreenPages.OwnedDrop = OWNED_DROP

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[InventoryScreenPages] " .. message)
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
		error("InventoryScreenPages: the template has no " .. path, 3)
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
local function imod(a: number, n: number): number
	return ((a % n) + n) % n
end
local function smooth(u: number): number
	local v = clamp01(u)
	return v * v * (3 - 2 * v)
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
	if spec == nil or e < 0 or e >= spec.Time then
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
local function spec(time: number, style: string, dir: string, extra: { [string]: any }?): any
	local out: { [string]: any } = { Time = time, Style = style, Dir = dir }
	for k, v in extra or {} do
		out[k] = v
	end
	return out
end

------------------------------------------------------------------------------------------------
-- InventoryMotion.Pages (the lead, CONTRACT §5), with the same numbers as a fallback while it is missing
------------------------------------------------------------------------------------------------

local FALLBACK_PAGES: any = {
	T = {
		Open = {
			CardFade = spec(0.15, "Quad", "Out", { Delay = 0.10, Stagger = 0.035 }),
			CardDrop = spec(0.15, "Cubic", "Out", { Delay = 0.10, Stagger = 0.035, From = -14 }),
			CountSplat = { After = 0.08 },
			CountFade = spec(0.10, "Quad", "Out", { After = 0.10 }),
			CountPop = spec(0.18, "Back", "Out", { After = 0.10, From = 0.6 }),
			CurFade = spec(0.16, "Quad", "Out", { Delay = 0.10, Stagger = 0.05 }),
			CurDrop = spec(0.16, "Cubic", "Out", { Delay = 0.10, Stagger = 0.05, From = -18 }),
			BackFade = spec(0.15, "Quad", "Out", { Delay = 0.30 }),
			BackSlide = spec(0.15, "Cubic", "Out", { Delay = 0.30, From = -46 }),
			PagerFade = spec(0.15, "Quad", "Out", { Delay = 0.30 }),
			PagerRise = spec(0.15, "Cubic", "Out", { Delay = 0.30, From = 18 }),
			EmptyFade = spec(0.18, "Quad", "Out", { Delay = 0.12 }),
			EmptyDrop = spec(0.18, "Cubic", "Out", { Delay = 0.12, From = -14 }),
		},
		Hover = {
			Grow = spec(0.10, "Quad", "Out", { Peak = 1.04 }),
			Lift = spec(0.12, "Cubic", "Out", { To = -8 }),
			LiftBack = spec(0.10, "Quad", "Out"),
			Leave = spec(0.10, "Quad", "Out"),
		},
		SelectPop = {
			Pop = spec(0.22, "Back", "Out", { From = 0.85 }),
			FadeIn = spec(0.08, "Quad", "Out"),
			FadeOut = spec(0.10, "Quad", "Out"),
			Shrink = spec(0.10, "Quad", "In", { To = 0.95 }),
			CrossFade = spec(0.10, "Quad", "Out"),
		},
		Turn = spec(0.30, "Cubic", "Out"),
		RingTurn = spec(0.30, "Cubic", "Out"),
		Flick = spec(0.26, "Cubic", "Out"),
		SpringBack = spec(0.22, "Cubic", "Out"),
		Arrow = {
			Hover = spec(0.10, "Quad", "Out", { Peak = 1.06 }),
			LightUp = spec(0.08, "Quad", "Out"),
			LightDown = spec(0.16, "Quad", "In"),
			LightHold = 0.22,
			Splat = { Size = 108, Turn = 14, Hold = 0.35, Drops = 6 },
		},
		Count = {
			Roll = spec(0.18, "Cubic", "Out"),
			RollSwap = 0.20,
			PillBump = spec(0.20, "Quad", "Out", { Peak = 1.10 }),
			ArrowsIn = spec(0.28, "Back", "Out", { From = 0, Stagger = 0.04 }),
			ArrowsInFade = spec(0.12, "Quad", "Out", { Stagger = 0.04 }),
			ArrowsOut = spec(0.16, "Cubic", "In", { To = 0.6 }),
			ReturnAfter = 0.40,
			LeaveAfter = 0.30,
		},
		Reflow = { Slide = spec(0.22, "Cubic", "Out", { Delay = 0.12, Stagger = 0.03 }) },
		Arrive = {
			Slide = spec(0.22, "Cubic", "Out", { Stagger = 0.03 }),
			Pop = spec(0.28, "Back", "Out", { From = 0 }),
			PopFade = spec(0.12, "Quad", "Out"),
		},
		Equip = {
			Roll = spec(0.18, "Cubic", "Out"),
			Darken = spec(0.18, "Quad", "Out", { Delay = 0.12 }),
			Undo = spec(0.18, "Quad", "Out"),
		},
		Preview = {
			In = spec(0.18, "Back", "Out", { From = 0.85 }),
			Out = spec(0.12, "Quad", "In"),
			Hold = 3,
			Scale = 1.3,
		},
		Shine = { Time = 0.8, Gap = 0.08, Angle = 20, Alpha = 0.9, Every = 2, AfterTurn = 0.04 },
	},
	Wheel = { Gap = 0.18 },
	Swipe = { Threshold = 0.18, Flick = 600, Slop = 10, Time = 0.26, Back = 0.22 },
	PagerAlpha = 0.35,
	Wrap = true,
	PagerArrows = true,
	NewShine = true,
	CountOnAll = true,
	SelectPop = true,
	Contents = false,
	InkFx = true,
	Textures = true,
	C = {
		Pager = Color3.fromHex("f4b4b4"),
		PagerText = Color3.fromHex("7a3a3a"),
		Inspect = Color3.fromHex("5ab2ff"),
		Equip = Color3.fromHex("49f365"),
		Equipped = Color3.fromHex("2e2e2e"),
		EquippedText = Color3.fromHex("49f365"),
		Sub = Color3.fromHex("cfcfcf"),
		Count = Color3.fromHex("49f365"),
	},
}

-- the lead's InventoryMotion.Pages when it is there (switches are read live: specs and previews flip them)
local function PM(): any
	local pages = Motion.Pages
	return if type(pages) == "table" and type(pages.T) == "table" then pages else FALLBACK_PAGES
end
local function PT(): any
	return PM().T
end
local function switch(name: string, default: boolean): boolean
	local v = PM()[name]
	if v == nil then
		return default
	end
	return v ~= false
end
local function pc(name: string, fallback: Color3): Color3
	local colors = PM().C
	local v = if type(colors) == "table" then colors[name] else nil
	return if typeof(v) == "Color3" then v else fallback
end
local function wrapOn(): boolean
	local turn = PM().Turn
	if type(turn) == "table" and turn.Wrap == false then
		return false
	end
	return switch("Wrap", true)
end

------------------------------------------------------------------------------------------------
-- The model's Pages section (inv2-data, CONTRACT §4.3), with a plain fallback until it is there
------------------------------------------------------------------------------------------------

local RARITY_CARD = { Common = "Common", Uncommon = "Uncommon", Rare = "Rare", Epic = "Epic", Legendary = "Legendary", Mythic = "Legendary", Developer = "Legendary" }
local RARITY_COLOR_NAME = { Common = "Grey", Uncommon = "Green", Rare = "Blue", Epic = "Purple", Legendary = "Orange" }
local STACK_RARITY = { StreetPaint = "Common", NeonArcade = "Uncommon", CosmicVault = "Epic", KoiCrate = "Legendary" }
local TITLE_RANK = { Developer = 7, Mythic = 6, Legendary = 5, Epic = 4, Rare = 3, Uncommon = 2, Common = 1 }
local KEY_PREFIX = { "Crate:", "Use:", "Skin:", "Title:" }

local function modelCall(name: string, ...: any): (boolean, any)
	local fn = InventoryModel[name]
	if type(fn) ~= "function" then
		return false, nil
	end
	return pcall(fn, ...)
end

-- a rarity's face / plate pair (I1's ink, the pop-up's rarity line)
local function rarityColor(rarity: string?): any
	local r = RARITY_CARD[rarity or ""] or "Common"
	local fromModel = if type(InventoryModel.RarityColors) == "table" then InventoryModel.RarityColors[r] else nil
	if type(fromModel) == "table" and typeof(fromModel.Face) == "Color3" then
		return { Name = r, Face = fromModel.Face, Plate = fromModel.Plate }
	end
	local fromMotion = if type(PM().RarityColor) == "table" then PM().RarityColor[r] else nil
	if type(fromMotion) == "table" and typeof(fromMotion.Face) == "Color3" then
		return { Name = r, Face = fromMotion.Face, Plate = fromMotion.Plate }
	end
	local pair = Motion.Card[RARITY_COLOR_NAME[r]]
	return { Name = r, Face = pair.Face, Plate = pair.Plate }
end

local function localPagesCards(state: any): { any }
	local cards: { any } = {}
	for _, item in InventoryModel.items(state) do
		local kind = if item.Kind == "Crate" then "Crate" else "Use"
		local rarity = if kind == "Crate" then (STACK_RARITY[item.Id] or "Common") else "Rare"
		local okSub, sub = modelCall("finalSubtitle", item)
		local okIcon, icon = modelCall("finalIcon", item)
		table.insert(cards, {
			Key = (if kind == "Crate" then "Crate:" else "Use:") .. item.Id,
			Kind = kind,
			Id = item.Id,
			Count = item.Count,
			Rarity = rarity,
			RarityText = rarity,
			Name = item.Name,
			Subtitle = if okSub and type(sub) == "string" then sub else "",
			Equipped = false,
			New = item.New == true,
			Icon = if okIcon and type(icon) == "string" then icon else nil,
		})
	end
	local seen = if type(state.Seen) == "table" then state.Seen else {}
	local catalog = sharedConfig("ItemCatalog")
	local skins = {}
	if catalog ~= nil and type(state.Skins) == "table" then
		local worn = if type(state.SkinByGun) == "table" then state.SkinByGun else {}
		for skinId, copy in state.Skins do
			local entry = if type(skinId) == "string" then catalog.Skins[skinId] else nil
			if entry ~= nil then
				local gun = entry.ItemId
				local okName, gunText = modelCall("gunName", gun)
				gunText = if okName and type(gunText) == "string" then gunText else tostring(gun)
				local rarity = RARITY_CARD[entry.Rarity or ""] or "Common"
				local equipped = worn[gun] == skinId
				local key = "Skin:" .. skinId
				table.insert(skins, {
					At = if type(copy) == "table" and type(copy.AcquiredAt) == "number" then copy.AcquiredAt else 0,
					Card = {
						Key = key,
						Kind = "Skin",
						Id = skinId,
						Count = 1,
						Rarity = rarity,
						RarityText = entry.Rarity or rarity,
						Name = entry.DisplayName or skinId,
						Subtitle = if equipped then "Equipped" else gunText .. " skin",
						Equipped = equipped,
						New = seen[key] ~= true,
						SeenKey = key,
						ItemId = gun,
						GunName = gunText,
						SkinId = skinId,
					},
				})
			end
		end
	end
	table.sort(skins, function(a: any, b: any): boolean
		if a.At ~= b.At then
			return a.At > b.At
		end
		return a.Card.Id < b.Card.Id
	end)
	for _, s in skins do
		table.insert(cards, s.Card)
	end
	local titleConfig = sharedConfig("TitleConfig")
	local titles = {}
	if titleConfig ~= nil and type(state.Titles) == "table" then
		for id, owned in state.Titles do
			local entry = if owned == true and type(id) == "string" then titleConfig.ById[id] else nil
			if entry ~= nil then
				local key = "Title:" .. id
				local equipped = state.EquippedTitle == id
				table.insert(titles, {
					Rank = TITLE_RANK[entry.Rarity] or 0,
					Order = entry.SortOrder or 0,
					Card = {
						Key = key,
						Kind = "Title",
						Id = id,
						Count = 1,
						Rarity = RARITY_CARD[entry.Rarity] or "Common",
						RarityText = entry.Rarity,
						Name = entry.DisplayName,
						Subtitle = if equipped then "Equipped" else "Title",
						Equipped = equipped,
						New = seen[key] ~= true,
						SeenKey = key,
					},
				})
			end
		end
	end
	table.sort(titles, function(a: any, b: any): boolean
		if a.Rank ~= b.Rank then
			return a.Rank > b.Rank
		end
		if a.Order ~= b.Order then
			return a.Order < b.Order
		end
		return a.Card.Id < b.Card.Id
	end)
	for _, t in titles do
		table.insert(cards, t.Card)
	end
	return cards
end

local function pagesCards(state: any): { any }
	local ok, cards = modelCall("pagesCards", state)
	if ok and type(cards) == "table" then
		return cards
	end
	if not ok and InventoryModel.pagesCards ~= nil then
		warnOnce("pagesCards", "InventoryModel.pagesCards failed: " .. tostring(cards))
	end
	return localPagesCards(state)
end

local function rarityLine(card: any): string
	local ok, s = modelCall("pagesRarityLine", card)
	if ok and type(s) == "string" then
		return s
	end
	local text = card.RarityText or card.Rarity or ""
	local tail = if card.Kind == "Skin" then card.GunName elseif card.Kind == "Title" then "Title" else card.Subtitle
	return if type(tail) == "string" and tail ~= "" then text .. " \u{00B7} " .. tail else text
end

-- a skin / title card's subtitle when worn or not (M19's optimistic flip)
local function wornSubtitle(card: any, equipped: boolean): string
	if equipped then
		return "Equipped"
	elseif card.Kind == "Skin" then
		return (if type(card.GunName) == "string" then card.GunName else "Weapon") .. " skin"
	elseif card.Kind == "Title" then
		return "Title"
	end
	return card.Subtitle or ""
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
	return if ok and type(list) == "table" then list else {}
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

-- the key a controller id means: a card key as it is, else the stack it names ("KoiCrate" -> "Crate:KoiCrate")
local function keyIn(cards: { [string]: any }, idOrKey: any): string?
	if type(idOrKey) ~= "string" then
		return nil
	end
	if cards[idOrKey] ~= nil then
		return idOrKey
	end
	for _, prefix in KEY_PREFIX do
		if cards[prefix .. idOrKey] ~= nil then
			return prefix .. idOrKey
		end
	end
	return nil
end

------------------------------------------------------------------------------------------------
-- Layout: InventoryLayout.pages / pagesPopupRow (the lead, CONTRACT §4.4), else the same numbers here (the preview's
-- BOARD / touchGeom). Boxes are { X, Y, W, H }: top-left + size in canvas px.
------------------------------------------------------------------------------------------------

local function bx(x: number, y: number, w: number, h: number): any
	return { X = x, Y = y, W = w, H = h }
end

local REFERENCE = {
	PC = Vector2.new(1920, 1080),
	Wide = Vector2.new(2520, 1080),
	Console = Vector2.new(1920, 1080),
	Tablet = Vector2.new(1067, 800),
	Phone = Vector2.new(1097, 507),
}
local function validSize(v: any): Vector2?
	if typeof(v) == "Vector2" and v.X > 1 and v.Y > 1 then
		return v
	end
	return nil
end

local LocalLayout = {}
function LocalLayout.mode(viewport: Vector2?, device: string?): string
	local v = validSize(viewport) or REFERENCE.PC
	if device == "Touch" then
		return if math.min(v.X, v.Y) < 500 then "Phone" else "Tablet"
	elseif device == "Gamepad" then
		return "Console"
	end
	return if v.X / v.Y > 16 / 9 + 0.01 then "Wide" else "PC"
end
function LocalLayout.pages(mode: string, viewport: Vector2?): any
	local m = if REFERENCE[mode] ~= nil then mode else "PC"
	local vp = validSize(viewport) or REFERENCE[m]
	local touch = m == "Phone" or m == "Tablet"
	local W, H = 1920, 1080
	if touch then
		H = if m == "Phone" then 507 else 800
		W = math.max(H * vp.X / vp.Y, if m == "Phone" then 900 else 1067)
	end
	local boardScale = if m == "Console" then 0.92 else 1
	local fit = math.min(vp.X / W, vp.Y / H)
	local ext = if m == "Wide" then math.max(0, (vp.X / fit - 1920) / 2) else 0
	local g: any = {
		Mode = m,
		Touch = touch,
		Board = not touch,
		Canvas = { W = W, H = H },
		BoardScale = boardScale,
		Scale = fit * boardScale,
		Pins = { Left = -ext, Right = ext },
		Console = m == "Console",
	}
	local k, cols, rows, x0, y0, sx, sy
	if m == "Phone" then
		k, cols, rows = 0.95, 5, 1
		sx, sy = 211.68 * k, 0
		x0, y0 = (W - (CARD_W * k + 4 * sx)) / 2, 96
		g.Pitch = W + 63
		g.Fade = { L0 = -60, L1 = 30, R1 = W - 30, R0 = W + 60 }
		g.Text = { Name = 18.4, Sub = 0, Count = 20.5 }
		g.NameLines, g.Subtitles = 2, false
		g.Pager = { X = (W - PAGER_W * 0.78) / 2, Y = y0 + CARD_H * k + 26, K = 0.78 }
		g.Popup = { K = 1.14, X = (W - BOX_W * 1.14) / 2, Y = 110 }
		g.Back = bx(14, H - 70, 176, 58)
		g.Empty = { X = (W - 754 * 0.8) / 2, Y = 150, W = 754, S = 0.8 }
	elseif m == "Tablet" then
		k, cols, rows = 0.9, 5, 2
		sx, sy = 211.68 * k, 274.32 * k
		x0, y0 = (W - (CARD_W * k + 4 * sx)) / 2, 112
		g.Pitch = W + 33
		g.Fade = { L0 = -50, L1 = 40, R1 = W - 40, R0 = W + 50 }
		g.Text = { Name = 15.4, Sub = 0, Count = 19.4 }
		g.NameLines, g.Subtitles = 2, false
		g.Pager = { X = (W - PAGER_W * 0.85) / 2, Y = y0 + sy + CARD_H * k + 34, K = 0.85 }
		g.Popup = { K = 1.1, X = (W - BOX_W * 1.1) / 2, Y = (H - BOX_H * 1.1) / 2 + 6 }
		g.Back = bx(14 * 1.3, H - 70 * 1.3, 176 * 1.3, 58 * 1.3)
		g.Empty = { X = (W - 754) / 2, Y = 250, W = 754, S = 1 }
	else
		k, cols, rows = 1, 5, 3
		sx, sy = 211.68, 274.32
		x0, y0 = 439.4, 148
		g.Pitch = 1200
		g.Fade = { L0 = 360, L1 = 470, R1 = 1450, R0 = 1560 }
		g.Text = { Name = 14.832, Sub = 10.872, Count = 21.6 }
		g.NameLines, g.Subtitles = 1, true
		g.Pager = { X = 785, Y = 972, K = 1 }
		g.Popup = { K = 1, X = 656, Y = 395 }
		g.Back = bx(17, 970, 265.29, 83.47)
		g.Empty = { X = 606, Y = 424, W = 754, S = 1 }
	end
	if touch then
		-- the coin / gem bars at the top right (touchGeom's cur)
		local phone = m == "Phone"
		local u = if phone then 1 else 1.3
		local cs = (if phone then 36 else 44) / 43
		local curH = if phone then 36 else 44
		local gemR = W - 10 * u
		local gemL = gemR - 180 * cs
		local coinR = gemL - 30 * u
		local coinL = coinR - 236 * cs
		local cy0 = if phone then 8 else 12
		g.Coins = { Hold = bx(coinL + 24 * cs, cy0, 212 * cs, curH), Icon = bx(coinL, cy0 - 2 * cs, 50 * cs, 50 * cs) }
		g.Gems = { Hold = bx(gemL + 26 * cs, cy0, 154 * cs, curH), Icon = bx(gemL - 12 * cs, cy0 - 10 * cs, 61 * cs, 61 * cs) }
	end
	g.K, g.Cols, g.Rows, g.PerPage = k, cols, rows, cols * rows
	g.Slot = function(j: number): (number, number)
		return x0 + sx * (j % cols), y0 + sy * math.floor(j / cols)
	end
	g.CardSize = { W = CARD_W * k, H = CARD_H * k }
	return g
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
	local fn = (LocalLayout :: any)[name]
	return if fn ~= nil then fn(...) else nil
end

-- the lead's PagesGeo in one shape (Canvas / CardSize as { W, H } or Vector2; Slot a function)
local function normGeo(g: any): any
	local canvas = g.Canvas
	local W = if typeof(canvas) == "Vector2" then canvas.X else (canvas and canvas.W) or 1920
	local H = if typeof(canvas) == "Vector2" then canvas.Y else (canvas and canvas.H) or 1080
	local size = g.CardSize
	local k = g.K or 1
	local cw = if typeof(size) == "Vector2" then size.X else (size and (size.W or size.X)) or CARD_W * k
	local ch = if typeof(size) == "Vector2" then size.Y else (size and (size.H or size.Y)) or CARD_H * k
	local fadeZone = g.Fade or {}
	local pager = g.Pager or { X = 785, Y = 972, K = 1 }
	local text = g.Text or g.TextSize or {}
	return {
		Mode = g.Mode or "PC",
		Touch = g.Touch == true or g.Board == false,
		Board = g.Board ~= false,
		W = W,
		H = H,
		Aspect = W / H,
		BoardScale = g.BoardScale or (if g.Console then 0.92 else 1),
		Pins = g.Pins or { Left = 0, Right = 0 },
		K = k,
		Cols = g.Cols or 5,
		Rows = g.Rows or 3,
		Per = math.max(1, g.PerPage or ((g.Cols or 5) * (g.Rows or 3))),
		Pitch = g.Pitch or 1200,
		Fade = {
			L0 = fadeZone.L0 or fadeZone[1] or 360,
			L1 = fadeZone.L1 or fadeZone[2] or 470,
			R1 = fadeZone.R1 or fadeZone[3] or 1450,
			R0 = fadeZone.R0 or fadeZone[4] or 1560,
		},
		Slot = g.Slot,
		CW = cw,
		CH = ch,
		Pager = { X = pager.X, Y = pager.Y, K = pager.K or 1, W = pager.W or PAGER_W * (pager.K or 1), H = pager.H or PAGER_H * (pager.K or 1) },
		Popup = g.Popup or { X = 656, Y = 395, K = 1 },
		Back = g.Back,
		Coins = g.Coins,
		Gems = g.Gems,
		Empty = g.Empty,
		Text = { Name = text.Name or 14.832, Sub = text.Sub or 10.872, Count = text.Count or 21.6 },
		NameLines = g.NameLines or 1,
		Subtitles = g.Subtitles ~= false,
		Console = g.Console == true or g.Mode == "Console",
	}
end

-- the pop-up's row in Box px at k = 1: { Open = { box... }, Desc?, Contents?, Inspect?, Equip? }
local function localRow(kind: string, amounts: { number }): any
	local out: any = { Open = {} }
	local n = #amounts
	if kind == "Skin" or kind == "Title" then
		local x0 = 304 - (2 * 159 + 64) / 2
		out.Inspect = bx(x0, ROW_Y, 159, ROW_H)
		out.Equip = bx(x0 + 159 + 64, ROW_Y, 159, ROW_H)
		return out
	end
	if kind == "Use" or kind == "Contents" then
		local total = 159 + (if n > 0 then 64 + n * 75 + (n - 1) * 24 else 0)
		local x0 = 304 - total / 2
		if kind == "Use" then
			out.Desc = bx(x0, ROW_Y, 159, ROW_H)
		else
			out.Contents = bx(x0, ROW_Y, 159, ROW_H)
		end
		for j = 1, n do
			out.Open[j] = bx(x0 + 159 + 64 + (j - 1) * 99, ROW_Y, 75, ROW_H)
		end
		return out
	end
	local total = if n > 0 then n * 75 + (n - 1) * 24 else 0
	local x0 = 304 - total / 2
	for j = 1, n do
		out.Open[j] = bx(x0 + (j - 1) * 99, ROW_Y, 75, ROW_H)
	end
	return out
end
local function popupRow(kind: string, amounts: { number }): any
	-- a crate with CONTENTS back on (Pages.Contents = true) uses the 11-04 row: CONTENTS, then the amounts
	local wantKind = if kind == "Crate" and switch("Contents", false) then "Contents" else kind
	if wantKind == "Contents" then
		return localRow("Contents", amounts)
	end
	local module = LayoutModule
	if module ~= nil and type(module.pagesPopupRow) == "function" then
		local ok, r = pcall(module.pagesPopupRow, kind, amounts)
		if ok and type(r) == "table" then
			local out: any = { Open = {}, Desc = r.Desc, Inspect = r.Inspect or r.InspectBtn, Equip = r.Equip or r.EquipBtn }
			for j = 1, #amounts do
				out.Open[j] = r["Open" .. j] or (if type(r.Open) == "table" then r.Open[j] else nil)
			end
			return out
		end
		warnOnce("pagesPopupRow", "InventoryLayout.pagesPopupRow failed: " .. tostring(r))
	end
	return localRow(kind, amounts)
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
		if type(b) == "table" and b.W ~= nil then
			x0, y0 = math.min(x0, b.X), math.min(y0, b.Y)
			x1, y1 = math.max(x1, b.X + b.W), math.max(y1, b.Y + b.H)
		end
	end
	if x0 == math.huge then
		return nil
	end
	return bx(x0, y0, x1 - x0, y1 - y0)
end
-- every box a currency table holds (Hold, Plus, Amount, Icon, ... whatever the layout names them)
local function curBoxes(cur: any): { any }
	local out = {}
	if type(cur) == "table" then
		for _, b in cur do
			if type(b) == "table" and b.W ~= nil and b.H ~= nil then
				table.insert(out, b)
			end
		end
	end
	return out
end
-- `tb` scaled uniformly to fit `gb` (centred, or against its left / right side)
local function fitBox(tb: any, gb: any, align: string?): any
	local s = math.min(gb.W / math.max(tb.W, 1e-3), gb.H / math.max(tb.H, 1e-3))
	local w, h = tb.W * s, tb.H * s
	local x = if align == "Right" then gb.X + gb.W - w elseif align == "Left" then gb.X else gb.X + (gb.W - w) / 2
	return bx(x, gb.Y + (gb.H - h) / 2, w, h)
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
-- to `v` with `spec`'s Time / Style / Dir, starting spec.Delay + `delay` s from now (from wherever it is: a retarget)
function Val.to(self: any, v: number, sp: any, delay: number?)
	local clock = self.K
	self.A = self.V
	self.B = v
	self.T0 = clock.t + (sp.Delay or 0) + (delay or 0)
	self.D = math.max(sp.Time or 0, 1e-3)
	self.St = sp.Style or "Linear"
	self.Dr = sp.Dir or "Out"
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
function Val.moving(self: any): boolean
	return self.K.live[self] == true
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

-- the pager's arrows: their authored 35 % look at light 0, full strength at light 1, x alpha
local function fadeLit(parts: { any }?, alpha: number, light: number, force: boolean?)
	if parts == nil then
		return
	end
	local a = clamp01(alpha)
	local l = clamp01(light)
