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
	    + "InspectRefused" | + "ShopRefused" (where)
	  (the showroom's return: PlayEntrance() then OpenCard(key) in one frame = back on that card's page, its pop-up open)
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
