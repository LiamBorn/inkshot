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

local ContextActionService = game:GetService("ContextActionService")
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
-- (2026-11-13, audit Modular client_ui_meta#35) RequestUseItem's own limit (Shared.Networking.Remotes): the first UseBurst
-- calls go at once, then one each UseGap s (1 / PerSecond + 0.05: 1.05 s today, a burst of 3 at 1 / s)
InventoryScreenPages.UseBurst = (require(ReplicatedStorage.Shared.Networking.Remotes) :: any).RequestUseItem.RateLimit.Burst
InventoryScreenPages.UseGap = 1 / (require(ReplicatedStorage.Shared.Networking.Remotes) :: any).RequestUseItem.RateLimit.PerSecond + 0.05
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
-- (2026-11-13, audit Modular client_ui_meta#34) a stack's card rarity: a crate's Rarity in CrateConfig, a consumable's
-- in ConsumableConfig (one owner each); without one, the defaults below (Common / Rare)
local STACK_RARITY = (function(): { [string]: string }
	local out: { [string]: string } = {}
	for _, crate in (require(ReplicatedStorage.Shared.Config.CrateConfig) :: any).List do
		if type(crate.Rarity) == "string" then
			out[crate.Id] = crate.Rarity
		end
	end
	for id, item in InventoryModel.consumables().Items do
		if type((item :: any).Rarity) == "string" then
			out[id] = (item :: any).Rarity
		end
	end
	return out
end)()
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
		local rarity = STACK_RARITY[item.Id] or (if kind == "Crate" then "Common" else "Rare") -- (audit Modular client_ui_meta#34)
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
	for _, part in parts do
		local v = 1 - (1 - part.B * (1 - l)) * a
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

-- a clone's parts from the template's (the clone may have been made while a screen fade dimmed the template)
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

-- a roll's second label (authored invisible) fades with the first label's authored look
local function mirrorParts(partsA: { any }, labelA: Instance, labelB: Instance?): { any }
	if labelB == nil then
		return {}
	end
	local map: { [Instance]: Instance } = { [labelA] = labelB }
	local a, b = labelA:GetDescendants(), labelB:GetDescendants()
	for i, inst in a do
		local other = b[i]
		if other ~= nil and other.ClassName == inst.ClassName and other.Name == inst.Name then
			map[inst] = other
		end
	end
	local out = {}
	for _, part in partsA do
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
		local sp = T.Coins.CountUp
		local u = (self.t - c.At) / sp.Time
		local v = lerp(c.From, c.To, ease(sp.Style, sp.Dir, u))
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

function InventoryScreenPages.refs(root: Instance): any
	local board = need(root, "Board")
	local P: any = {
		Root = root,
		Board = board,
		Background = find(root, "Background"),
		Templates = need(root, "Templates"),
	}
	P.CardTemplate = need(P.Templates, "Card")
	P.WellTemplate = find(P.Templates, "Well")
	P.Wells = find(board, "Wells")
	P.Band = need(board, "Band")
	P.Pager = need(board, "Pager")
	P.Prev = need(P.Pager, "PrevBtn")
	P.Next = need(P.Pager, "NextBtn")
	P.PageCount = need(P.Pager, "Count")
	P.Pill = find(P.PageCount, "Pill")
	P.PageClip = find(P.PageCount, "Clip")
	P.PageA = need(P.PageCount, "Clip.LabelA")
	P.PageB = find(P.PageCount, "Clip.LabelB")
	P.Left = need(board, "Left")
	P.Back = need(P.Left, "BackBtn")
	P.Right = need(board, "Right")
	P.Coins = currency(need(P.Right, "Coins"))
	P.Gems = currency(need(P.Right, "Gems"))
	P.Popup = need(board, "Popup")
	P.PopPose = find(P.Popup, "Pose")
	P.Flash = find(P.Popup, "Flash")
	P.Box = need(P.Popup, "Box")
	P.Close = need(P.Popup, "CloseBtn")
	P.Title = need(P.Popup, "Title")
	P.Art = need(P.Popup, "Art")
	P.Owned = need(P.Popup, "Owned")
	P.Desc = need(P.Popup, "Desc")
	P.ArtView = find(P.Popup, "ArtView")
	P.Rarity = find(P.Popup, "Rarity")
	P.Inspect = find(P.Popup, "InspectBtn")
	P.Equip = find(P.Popup, "EquipBtn")
	P.Contents = find(P.Popup, "ContentsBtn")
	P.List = find(P.Popup, "List")
	P.Rows = {}
	if P.List ~= nil then
		for j = 1, 5 do
			local row = find(P.List, "Row" .. j)
			if row ~= nil then
				table.insert(P.Rows, row)
			end
		end
	end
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

-- the game's one device rule (Client.Controllers.InputController), required at bind, never at load
local function inputController(): any
	if not RunService:IsRunning() then
		return nil -- Edit (checks, specs, previews): no device to follow (SetDevice decides)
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
-- the wheel (M17) is bound above the camera's zoom while the screen shows and sunk there, so the lobby camera ignores it
-- (CONTRACT §4.1); one action name per binder, so a binder that goes never unbinds the next one's
local WHEEL_ACTION = "Inkwave.InventoryPagesWheel"
local WHEEL_PRIORITY = Enum.ContextActionPriority.High.Value
local wheelSerial = 0

-- a key's own phase on the Legendary loop (deterministic: specs sample any instant)
local function phaseOf(key: string): number
	local h = 0
	for i = 1, #key do
		h = (h * 31 + string.byte(key, i)) % 2000
	end
	return h / 1000
end

function InventoryScreenPages.bind(gui: ScreenGui, actions: any): any
	local root = need(gui, "Pages")
	local P = InventoryScreenPages.refs(root)
	local self: any = setmetatable({}, Binder)
	self.Gui = gui
	self._root = root
	self._p = P
	self._actions = actions or {}
	self._k = { t = 0, live = {} }
	self._state = {}
	self._list = {} -- the PageCards in order (the model's, with an optimistic EQUIP on top)
	self._byKey = {} -- key -> PageCard
	self._stacks = {} -- crate / consumable id -> InventoryModel.items' Item (amounts, Desc, boosts)
	self._cards = {} -- key -> card record
	self._order = {} -- keys in slot order (cards leaving are already out of it)
	self._wells = {} -- [page (0-based)] = { well records }
	self._wellPages = 0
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
	-- the strip (M16-M18): page p sits at rel(p) x Pitch; `_target` is the page turned to (an integer that keeps
	-- counting past the ends, so a wrap slides on), `_pos` eases to it, `_dragX` is a finger's offset (canvas px)
	self._pos = newVal(self._k, 0)
	self._target = 0
	self._targetN = 1 -- the page count `_target` was last kept in [0, n) under (_normTarget)
	self._dragX = 0
	self._swipe = nil
	self._dragUntil = -1e9
	self._lastWheel = -1e9
	wheelSerial += 1
	self._wheelAction = WHEEL_ACTION .. "." .. wheelSerial
	self._wheelBound = false
	self._padHold = nil -- the card the pad was handed on a turn, kept Visible (transparent) while it slides in
	self._tcache = setmetatable({}, { __mode = "k" }) -- [obj] = the transparency this binder wrote last (_ownT)
	self._pagesShown = 1 -- what the pager says (M20 rolls it)
	self._shone = {} -- key -> true: a NEW card shines once (M21)
	self._marked = {} -- SeenKey -> true: sent through actions.MarkNew
	self._warmed = {} -- "<id>\0<name>" -> true: its layout is measured in the background (_warmTitles)
	self._equip = nil -- an optimistic EQUIP waiting for its answer (M19)
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) write on change: what the apply pass wrote last
	-- (also rec.Memo on each card, PoseS / VisMemo on the buttons, _boardMemo / _emptyMemo / _countMemo / _popPoseMemo)
	self._relMemo = {} -- [page] = its place on the strip this frame (_applyCards)
	self._wellMemo = setmetatable({}, { __mode = "k" }) -- [a page's wells] = { on, place, geo } at their last write
	self._posMemo = setmetatable({}, { __mode = "k" }) -- [obj] = { rest, x, y } of its last Position write (_restPos)

	-- the other looks stay in the gui, hidden while this binder is bound
	self._oldLooks = {}
	for _, name in { "Screen", "Minimal", "Final" } do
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
	self._snapColor = {}
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") and not d:IsDescendantOf(P.Templates) then
			self._snapText[d] = d.Text
			self._snapColor[d] = d.TextColor3
		end
	end
	local aspect = P.Board:FindFirstChildOfClass("UIAspectRatioConstraint")
	self._aspect = aspect
	self._aspectWas = if aspect ~= nil then aspect.AspectRatio else nil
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
	self._artViewBox = if P.ArtView ~= nil then inPop(P.ArtView) else nil

	self:_buildFaders()
	self:_buildRuntime()
	self:_buildHelpers()
	self:_wireAll()

	-- live signals: the viewport, the fade-out's end (Reset), the input kind; the wheel and the swipe (live only: an
	-- Edit session's own mouse must never turn a spec's pages)
	table.insert(self._conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self._needLayout = true
	end))
	table.insert(self._conns, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not gui.Enabled and self._resetPending and not self._destroyed then
			self:_applyReset()
		end
	end))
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
	if RunService:IsRunning() and RunService:IsClient() then
		table.insert(self._conns, UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
			if self._destroyed then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseWheel then
				-- (2026-11-12, audit client_ui_meta#16) a notch another screen took, away from the card board, is not ours
				if processed and not self:_overBoard(input.Position) then
					return
				end
				-- always: over a card (an Active button) the notch never reaches the ContextActionService action, only
				-- this event (gameProcessed); the 0.18 s gate keeps one notch one turn when both fire
				self:_wheelInput(input.Position.Z)
			elseif input.UserInputType == Enum.UserInputType.Touch then
				self:_touchMoved(input)
			end
		end))
		table.insert(self._conns, UserInputService.InputBegan:Connect(function(input: InputObject)
			if not self._destroyed and input.UserInputType == Enum.UserInputType.Touch then
				self:_touchBegan(input)
			end
		end))
		table.insert(self._conns, UserInputService.InputEnded:Connect(function(input: InputObject)
			if not self._destroyed and input.UserInputType == Enum.UserInputType.Touch then
				self:_touchEnded(input)
			end
		end))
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
	-- the card template: its body (the Selected picture, the count, the live art holder and the shine are driven on
	-- their own), the count's two labels, its splat
	local card = P.CardTemplate
	local selected = card:FindFirstChild("SelectedArt") or card:FindFirstChild("Selected") -- (CONTRACT §9 00:3xZ) never card.Selected
	local count = card:FindFirstChild("Count")
	local wide = card:FindFirstChild("ItemWide")
	local shine = card:FindFirstChild("Shine")
	self._cardBody = capture(card, function(inst: Instance): boolean
		return inst == selected or inst == count or inst == wide or inst == shine
	end)
	local labelA = find(count, "Clip.LabelA")
	local splat = find(count, "Splat")
	self._cardLabel = if labelA ~= nil then capture(labelA) else {}
	self._cardSplat = if splat ~= nil then capture(splat) else {}
	self._wellParts = if P.WellTemplate ~= nil then capture(P.WellTemplate) else {}

	-- the pop-up: Flash and every click Splat belong to the ink; the X's own splat is ours (pop-up alpha)
	local pop = P.Popup
	local own = { P.Title, P.Art, P.Owned, P.Desc, P.List, P.Contents, P.Notice, P.Flash, P.ArtView, P.Rarity, P.Inspect, P.Equip }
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
	self._popRarity = if P.Rarity ~= nil then capture(P.Rarity) else nil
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
	for _, obj in { P.Contents, P.Inspect, P.Equip, P.Open[1], P.Open[2], P.Open[3] } do
		if obj ~= nil then
			self._btnParts[obj] = { buttonParts(obj) }
		end
	end
	-- the screen's own groups (M1 brings them in): BACK, the currency bars, the empty state, the pager
	self._backParts = capture(P.Back, isSplat)
	self._coinParts = capture(P.Coins.Frame, function(inst: Instance): boolean
		return isSplat(inst) or inst == P.Coins.Gain
	end)
	self._gemParts = capture(P.Gems.Frame, function(inst: Instance): boolean
		return isSplat(inst) or inst == P.Gems.Gain
	end)
	self._emptyParts = capture(P.Empty, isSplat)
	local function arrowParts(btn: Instance): any
		return capture(btn, function(inst: Instance): boolean
			return isSplat(inst) or inst.Name == "Glyph"
		end)
	end
	self._prevParts = arrowParts(P.Prev)
	self._nextParts = arrowParts(P.Next)
	self._prevGlyph = if P.Prev:FindFirstChild("Glyph") ~= nil then capture(P.Prev.Glyph) else {}
	self._nextGlyph = if P.Next:FindFirstChild("Glyph") ~= nil then capture(P.Next.Glyph) else {}
	self._pillParts = if P.Pill ~= nil then capture(P.Pill) else {}
	self._pageAParts = capture(P.PageA)
	self._pageBParts = mirrorParts(self._pageAParts, P.PageA, P.PageB)
end

function Binder._buildRuntime(self: any)
	local P = self._p
	local board = P.Board
	-- a pop-up grow scale when the template has none (a second UIScale on a GuiObject is ignored by the engine)
	if P.PopPose == nil then
		local pose = Instance.new("UIScale")
		pose.Name = "Pose"
		mark(pose)
		pose.Parent = P.Popup
		P.PopPose = pose
	end
	-- the page count's bump (M20) when the template has no scale on it
	local countPose = P.PageCount:FindFirstChildOfClass("UIScale")
	if countPose == nil then
		countPose = Instance.new("UIScale")
		countPose.Name = "Pose"
		mark(countPose)
		countPose.Parent = P.PageCount
	end
	self._countPose = countPose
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
	-- the FlyLayer tells the ink its canvas height (InventoryInk: Pixel = height / DesignHeight)
	if P.FlyLayer ~= nil then
		self._flyHeightWas = P.FlyLayer:GetAttribute("DesignHeight")
	end
	-- a template without a Wells frame: the wells go under the band (behind the cards)
	if P.Wells == nil and P.WellTemplate ~= nil then
		local wells = Instance.new("Frame")
		wells.Name = "Wells"
		wells.BackgroundTransparency = 1
		wells.BorderSizePixel = 0
		wells.AnchorPoint = Vector2.new(0.5, 0.5)
		wells.ZIndex = math.max(1, P.Band.ZIndex - 1)
		mark(wells)
		wells.Parent = board
		P.Wells = wells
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
			OnX = function(btn: any)
				self:_padX(btn)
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
-- the ink, unless Pages.InkFx is off: then a staying splat only shows at rest and nothing else lands
function Binder._inkDo(self: any, method: string, ...: any): any
	if not switch("InkFx", true) then
		local first = ...
		if method == "Stamp" and typeof(first) == "Instance" and first:IsA("GuiObject") then
			first.Visible = true
		elseif method == "Dry" and typeof(first) == "Instance" and first:IsA("GuiObject") and first.Name == "Splat" then
			first.Visible = false
		end
		return nil
	end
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
	-- a card's connections go on the card (opts.Conns) and leave with it (_killCard)
	local bucket = if type(o.Conns) == "table" then o.Conns else self._conns
	if handle ~= nil and handle.Activated ~= nil and type(handle.Activated.Connect) == "function" then
		table.insert(bucket, handle.Activated:Connect(fire))
	else
		table.insert(bucket, obj.Activated:Connect(fire))
	end
	if o.OnHover ~= nil then
		table.insert(bucket, obj.MouseEnter:Connect(function()
			if self._inputKind ~= "Touch" and not self._destroyed then
				o.OnHover(true)
			end
		end))
		table.insert(bucket, obj.MouseLeave:Connect(function()
			if not self._destroyed then
				o.OnHover(false)
			end
		end))
	end
	if o.OnTouchDown ~= nil then
		table.insert(bucket, obj.InputBegan:Connect(function(input: InputObject)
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
			Dark = newVal(self._k, 0), -- EQUIPPED (M19)
			PressAt = -1e9,
			TouchAt = -1e9,
			Shown = true,
			Wait = false,
			Amount = nil,
			IsDark = false,
			Hover = false,
			Focus = false,
		}
		local parts = self._btnParts[obj]
		if parts ~= nil then
			rec.Body, rec.LabelParts = parts[1], parts[2]
		end
		if rec.Art ~= nil and rec.Art:IsA("ImageLabel") then
			rec.ArtColor = rec.Art.ImageColor3
		end
		if rec.Label ~= nil and rec.Label:IsA("TextLabel") then
			rec.LabelColor = rec.Label.TextColor3
		end
		self._btn[obj] = rec
		return rec
	end
	local function hoverOf(b: any): (boolean) -> ()
		return function(on: boolean)
			b.Hover = on
			self:_btnLook(b)
		end
	end
	local function touchOf(b: any): () -> ()
		return function()
			self:_touchPress(b)
		end
	end
	-- the pop-up's row: CONTENTS (only with Pages.Contents = true), the amounts, INSPECT / PREVIEW, EQUIP
	if P.Contents ~= nil then
		local contents = btn(P.Contents, C.Contents, "Contents")
		contents.Shown = false
		self._wire(self, P.Contents, function()
			self:_contents()
		end, { OnHover = hoverOf(contents), OnTouchDown = touchOf(contents) })
	end
	self._openBtns = {}
	for j = 1, 3 do
		local b = btn(P.Open[j], C.Buy, "Open")
		b.Index = j
		self._openBtns[j] = b
		self._wire(self, P.Open[j], function()
			self:_amount(j)
		end, { OnHover = hoverOf(b), OnTouchDown = touchOf(b) })
	end
	if P.Inspect ~= nil then
		local b = btn(P.Inspect, pc("Inspect", C.Contents), "Inspect")
		b.Shown = false
		self._wire(self, P.Inspect, function()
			self:_inspectPress()
		end, { OnHover = hoverOf(b), OnTouchDown = touchOf(b) })
	end
	if P.Equip ~= nil then
		local b = btn(P.Equip, pc("Equip", C.Buy), "Equip")
		b.Shown = false
		self._wire(self, P.Equip, function()
			self:_equipPress()
		end, { OnHover = hoverOf(b), OnTouchDown = touchOf(b) })
	end
	-- the X, BACK, the "+" squares, SHOP: grow on hover (5 %), squash on press
	local close = btn(P.Close, C.X, "Close")
	self._wire(self, P.Close, function()
		self:_closePop("X")
	end, { OnHover = hoverOf(close), OnTouchDown = touchOf(close) })
	local back = btn(P.Back, C.Back, "Back")
	back.DX = newVal(self._k, 0)
	self._wire(self, P.Back, function()
		self:_back()
	end, { OnHover = hoverOf(back), OnTouchDown = touchOf(back) })
	for _, cur in { P.Coins, P.Gems } do
		if cur.Plus ~= nil then
			local where = if cur == P.Coins then "Coins" else "Gems"
			local plus = btn(cur.Plus, if cur == P.Coins then C.Gold else C.Blue, "Plus")
			plus.Where = where
			self._wire(self, cur.Plus, function()
				self:_shopPress(plus, where)
			end, { OnHover = hoverOf(plus), OnTouchDown = touchOf(plus) })
		end
	end
	if P.Shop ~= nil then
		local shop = btn(P.Shop, C.Buy, "Shop")
		shop.Where = "Gems"
		self._wire(self, P.Shop, function()
			self:_shopPress(shop, "Gems")
		end, { OnHover = hoverOf(shop), OnTouchDown = touchOf(shop) })
	end
	-- the pager's arrows (D7-D9): a click turns (M16) with its pink splat centred (I11); hover lights it (D8)
	self._arrows = {}
	for j, obj in { P.Prev, P.Next } do
		local dir = if j == 1 then -1 else 1
		local a = btn(obj, pc("Pager", Color3.fromHex("f4b4b4")), "Arrow")
		a.Dir = dir
		a.Pop = newVal(self._k, 1) -- shown: UIScale 0 -> 1 (M20)
		a.Light = newVal(self._k, 0) -- a key / bumper / wheel turn lights it (M16)
		a.Parts = if j == 1 then self._prevParts else self._nextParts
		a.Glyph = obj:FindFirstChild("Glyph")
		a.GlyphParts = if j == 1 then self._prevGlyph else self._nextGlyph
		a.On = true
		self._arrows[j] = a
		self._wire(self, obj, function()
			self:_arrowClick(dir)
		end, { OnHover = hoverOf(a), OnTouchDown = touchOf(a) })
	end
	self._wire(self, self._catcher, function()
		self:_closePop("Outside")
	end, { Silent = true })

	-- the pop-up's own values
	local pop: any = {
		Open = false,
		Key = nil,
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
		ArtFit = 1,
		Show = newVal(self._k, 1),
		DescA = newVal(self._k, 0),
		DescS = newVal(self._k, 1),
		NoticeA = newVal(self._k, 0),
		NoticeUntil = -1e9,
		PreviewS = newVal(self._k, 1),
		PreviewUntil = nil,
		Rows = {},
		Amounts = {},
		Shown = 0,
		HidesAt = nil,
	}
	for j = 1, #P.Rows do
		pop.Rows[j] = { A = newVal(self._k, 0), DY = newVal(self._k, 0), Fill = newVal(self._k, 0), Share = 0, Used = false }
	end
	self._pop = pop
	-- the screen's groups (M1)
	self._g = {
		Back = back,
		Coins = { A = newVal(self._k, 1), DY = newVal(self._k, 0), Parts = self._coinParts, Frame = P.Coins.Frame },
		Gems = { A = newVal(self._k, 1), DY = newVal(self._k, 0), Parts = self._gemParts, Frame = P.Gems.Frame },
		Empty = { A = newVal(self._k, 1), DY = newVal(self._k, 0), Parts = self._emptyParts, Frame = P.Empty },
		Pager = { A = newVal(self._k, 1), DY = newVal(self._k, 0) },
	}
	-- the page count's roll (M16 / M20): LabelA rolls out, LabelB in, up for next, down for previous
	self._roll = { R = newVal(self._k, 0), Dir = 1, Text = "1/1", Seq = 0 }
	self._pillBumpAt = -1e9
	self._boardS = newVal(self._k, 1)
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
-- the console layout (board x0.92, title-safe) only on a ten-foot screen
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
	return h / geo.H
end

-- the whole layout for the current viewport and device (instant)
function Binder._layout(self: any)
	local vp = self:_viewport()
	self._vpUsed = if vp.X > 1 then vp else nil
	self._mode = layoutCall("mode", self._vpUsed, self:_deviceNow())
	local raw = layoutCall("pages", self._mode, self._vpUsed)
	if type(raw) ~= "table" or type(raw.Slot) ~= "function" then
		raw = LocalLayout.pages(self._mode, self._vpUsed)
	end
	local old = self._geo
	local geo = normGeo(raw)
	self._geo = geo
	self:_layoutStatic(geo)
	if old ~= nil and (old.Per ~= geo.Per or old.Pitch ~= geo.Pitch or old.W ~= geo.W or old.H ~= geo.H or old.K ~= geo.K) then
		-- another page size: the strip starts again on the page that holds the first card it showed
		local first = old.Per * imod(math.floor(self._target + 0.5), math.max(1, self:_pageCountFor(old.Per)))
		self:_rebuildWells()
		self._target = math.floor(first / geo.Per)
		self._pos:set(self._target)
		self:_normTarget()
	end
	self:_placeCards(false)
	self:_cardTexts()
	self:_ensureWells(self:_pageCount())
	self._wellPages = self:_pageCount()
	self._pagesShown = self:_pageCount()
	self:_setCountNow()
	self:_arrowsNow()
	self:_fitLabels()
	self:_padGrid()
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

function Binder._layoutStatic(self: any, geo: any)
	local P = self._p
	local W, H = geo.W, geo.H
	-- the board: the canvas's aspect, x0.92 on a TV (centred)
	if self._aspect ~= nil then
		setProp(self._aspect, "AspectRatio", geo.Aspect)
	end
	local bs = (geo.BoardScale or 1) * self._boardS.V
	setProp(P.Board, "Size", UDim2.fromScale(bs, bs))
	-- the strip's frames cover the canvas: cards and wells are placed in canvas px (no hard clip: they fade, §5)
	place(P.Band, bx(0, 0, W, H), W, H)
	if P.Wells ~= nil then
		place(P.Wells, bx(0, 0, W, H), W, H)
	end
	-- BACK, the bars, the empty state and the pager keep the template's layout (the Figma frame) on a board: on a wide
	-- screen Left / Right slide to the screen's edges; on touch each group is fitted (uniformly) into its touch box
	local pins = geo.Pins or { Left = 0, Right = 0 }
	local leftT = self:_tbox(P.Left, 1920, 1080)
	local rightT = self:_tbox(P.Right, 1920, 1080)
	local emptyT = self:_tbox(P.Empty, 1920, 1080)
	local pagerT = self:_tbox(P.Pager, 1920, 1080)
	local leftB, rightB, emptyB, pagerB = leftT, rightT, emptyT, pagerT
	if geo.Touch then
		if geo.Back ~= nil then
			leftB = fitBox(leftT, geo.Back, "Left")
		end
		local all = curBoxes(geo.Coins)
		for _, b in curBoxes(geo.Gems) do
			table.insert(all, b)
		end
		local bars = union(all)
		if bars ~= nil then
			rightB = fitBox(rightT, bars, "Right")
		end
		local E = geo.Empty
		if E ~= nil then
			local s = E.S or 1
			emptyB = fitBox(emptyT, bx(E.X, E.Y, E.W * s, 190 * s))
		end
		pagerB = bx(geo.Pager.X, geo.Pager.Y, geo.Pager.W, geo.Pager.H)
	else
		leftB = bx(leftT.X + (pins.Left or 0), leftT.Y, leftT.W, leftT.H)
		rightB = bx(rightT.X + (pins.Right or 0), rightT.Y, rightT.W, rightT.H)
	end
	place(P.Left, leftB, W, H)
	place(P.Right, rightB, W, H)
	place(P.Empty, emptyB, W, H)
	place(P.Pager, pagerB, W, H)
	for _, obj in { P.Back, P.Coins.Frame, P.Gems.Frame } do
		local s = self._snap[obj]
		if s ~= nil then
			setProp(obj, "Position", s[1])
			setProp(obj, "Size", s[2])
		end
		rebase(self, obj)
	end
	rebase(self, P.Empty)
	rebase(self, P.Pager)
	self._leftBox, self._rightBox, self._emptyBox, self._pagerBox = leftB, rightB, emptyB, pagerB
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
	self._popK = pk
	-- the fly layer covers the canvas
	if P.FlyLayer ~= nil then
		place(P.FlyLayer, bx(0, 0, W, H), W, H)
		P.FlyLayer:SetAttribute("DesignHeight", H)
	end
	-- rest positions of what the motion moves
	for _, obj in { P.Title, P.Art, P.Owned, P.Desc, P.Notice, P.Rarity, P.ArtView, P.PageA, P.PageB } do
		if obj ~= nil and self._rest[obj] == nil then
			rebase(self, obj)
		end
	end
	for _, row in P.Rows do
		if self._rest[row] == nil then
			rebase(self, row)
		end
	end
	-- console: the LB / RB glyphs beside the arrows
	for _, a in self._arrows or {} do
		if a.Glyph ~= nil then
			setVisible(a.Glyph, geo.Console)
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

------------------------------------------------------------------------------------------------
-- The strip (M16-M18) and the pager (D7-D9, M20)
------------------------------------------------------------------------------------------------

function Binder._pageCountFor(self: any, per: number): number
	return math.max(1, math.ceil(#self._order / math.max(1, per)))
end
function Binder._pageCount(self: any): number
	return self:_pageCountFor(if self._geo ~= nil then self._geo.Per else 15)
end
-- the page turned to (0-based)
function Binder._curPage(self: any): number
	return imod(math.floor(self._target + 0.5), self:_pageCount())
end
-- where page p sits, in pages from the strip's place (wraps with 2+ pages, D11)
function Binder._relOf(self: any, p: number): number
	local geo = self._geo
	local pitch = if geo ~= nil then geo.Pitch else 1200
	local r = p - (self._pos.V - self._dragX / pitch)
	local n = self:_pageCount()
	if n > 1 and wrapOn() then
		r = imod(r, n)
		-- the far page sits on the side it is reached from: with 2 pages the other one is to the RIGHT of page 1 and to
		-- the LEFT of page 2, so a card moving between them (M11 / M12) slides in from the band's edge, never across the
		-- rows (mid-slide values are fractional: turns are unaffected)
		if r > n / 2 or (r == n / 2 and p < self:_curPage()) then
			r -= n
		end
	end
	return r
end
-- a card's (or well's) visibility from its centre x on the canvas (smoothstep in the layout's fade zone, §5)
function Binder._fadeX(self: any, cx: number): number
	local z = self._geo.Fade
	if cx <= z.L0 or cx >= z.R0 then
		return 0
	elseif cx < z.L1 then
		return smooth((cx - z.L0) / (z.L1 - z.L0))
	elseif cx > z.R1 then
		return smooth((z.R0 - cx) / (z.R0 - z.R1))
	end
	return 1
end
function Binder._stripMoving(self: any): boolean
	return self._pos:moving() or self._dragX ~= 0 or (self._swipe ~= nil and self._swipe.Dragging == true)
end

-- `_target` kept in [0, n) under the page count it is set under (`count`, default now): moving it and the strip's value
-- by whole rounds of n pages changes nothing on screen (rel wraps by n), and a later change of the page count keeps the
-- page shown instead of re-reading a big `_target` under the new count (a wrap, then a page added while hidden, put
-- the return on another page under its open pop-up)
function Binder._normTarget(self: any, count: number?)
	local n = count or self:_pageCount()
	if n >= 1 then
		local k = math.floor(self._target / n)
		if k ~= 0 then
			local c = k * n
			self._target -= c
			local v = self._pos
			v.V -= c
			v.A -= c
			v.B -= c
		end
	end
	self._targetN = self:_pageCount()
end

-- the page count changed: `_target` stays the page it was (kept in [0, n) under the count it was set under), and the
-- strip moves off a page that closed (M11 / M20)
function Binder._rebaseStrip(self: any, nOld: number, nNew: number, animate: boolean)
	self:_normTarget(self._targetN or nOld)
	if self._target > nNew - 1 then
		local to = math.max(0, nNew - 1)
		local from = self._target
		self._target = to
		if animate then
			self._pos:to(to, PT().Turn)
		else
			self._pos:set(to)
		end
		self._targetN = nNew
		return from - to
	end
	return 0
end

-- M16: one page by `dir` (‹ › / Q E / LB RB / the wheel / the pad's edge); false = nothing to turn to (the pill bumps)
function Binder._turn(self: any, dir: number, via: string): boolean
	if self._destroyed or self._geo == nil then
		return false
	end
	local n = self:_pageCount()
	local cur = self:_curPage()
	if n < 2 or (not wrapOn() and (cur + dir < 0 or cur + dir > n - 1)) then
		self._pillBumpAt = self._k.t
		return false
	end
	self._target += dir
	self._pos:to(self._target, PT().Turn)
	self:_normTarget()
	self:_pageChanged(dir, via)
	return true
end

-- after a turn: the count rolls, the arrow lights (keys / bumpers / wheel / pad), the pad's grid follows the page
function Binder._pageChanged(self: any, dir: number, via: string)
	local n = self:_pageCount()
	self:_rollCount(self:_curPage() + 1, n, dir)
	if via == "key" or via == "wheel" or via == "pad" then
		self:_lightArrow(dir)
	end
	self._turnedAt = self._k.t
	self:_padGrid()
end

-- a page by number (1-based); `now` = no slide (the strip jumps there)
function Binder._goPage(self: any, page: number, now: boolean?): boolean
	local n = self:_pageCount()
	local want = math.clamp(math.floor(page) - 1, 0, n - 1)
	local cur = self:_curPage()
	local d = imod(want - cur, n)
	if d == 0 then
		return true
	end
	if now then
		self._target += d
		self._pos:set(self._target)
		self:_normTarget()
		self:_setCountNow()
		self:_padGrid()
		return true
	end
	local step = if wrapOn() and d > n / 2 then d - n elseif not wrapOn() then want - cur else d
	if step == 0 then
		return true
	end
	self._target += step
	self._pos:to(self._target, PT().Turn)
	self:_normTarget()
	self:_pageChanged(if step > 0 then 1 else -1, "api")
	return true
end

-- M17: one notch = one page (z < 0 = toward you = next), at most one per Wheel.Gap, never under a pop-up
function Binder._wheel(self: any, z: number): boolean
	if self._destroyed or self._pop.Open or self._closing or z == 0 then
		return false
	end
	local t = self._k.t
	local gap = (PM().Wheel and PM().Wheel.Gap) or 0.18
	if t - self._lastWheel < gap then
		return false
	end
	self._lastWheel = t
	return self:_turn(if z < 0 then 1 else -1, "wheel")
end

-- a wheel notch from either path: the ContextActionService action (over the background) or UserInputService.InputChanged
-- (everywhere, also over a card, whose Active button keeps the notch from the action); the 0.18 s gate makes one notch
-- one turn when both fire (2026-11-12 live playtest: the wheel did nothing over the cards)
function Binder._wheelInput(self: any, z: number): boolean
	if self._destroyed or not self._entered or not self:_shown() or z == 0 then
		return false
	end
	return self:_wheel(z)
end

-- the ContextActionService action above the camera's zoom, sunk while the screen shows, so the lobby camera never zooms
-- behind it (UpdateListController does the same); live client only (Edit and specs call _wheel / _wheelInput directly)
function Binder._bindWheel(self: any, on: boolean)
	if on == self._wheelBound or not (RunService:IsRunning() and RunService:IsClient()) then
		return
	end
	if on then
		local ok = pcall(function()
			ContextActionService:BindActionAtPriority(self._wheelAction, function(_name: string, _state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
				if self._destroyed or not self._entered or not self:_shown() then
					return Enum.ContextActionResult.Pass
				end
				self:_wheelInput(input.Position.Z)
				return Enum.ContextActionResult.Sink
			end, false, WHEEL_PRIORITY, Enum.UserInputType.MouseWheel)
		end)
		self._wheelBound = ok
	else
		self._wheelBound = false
		pcall(function()
			ContextActionService:UnbindAction(self._wheelAction)
		end)
	end
end

-- M18: the strip follows a finger 1 : 1 (canvas px), only with 2+ pages and no pop-up
function Binder._canSwipe(self: any): boolean
	return not self._destroyed and not self._pop.Open and not self._closing and self:_pageCount() >= 2
end
function Binder._dragTo(self: any, dx: number)
	self._dragX = dx
end
-- let go at `vx` canvas px / s: past Swipe.Threshold of a page (or a flick) turns from where it is (0.26 s), else it
-- springs back (0.22 s); returns the direction turned (0 = back)
function Binder._releaseDrag(self: any, vx: number): number
	local geo = self._geo
	if geo == nil then
		return 0
	end
	local pitch = geo.Pitch
	local moved = -self._dragX / pitch
	local p0 = self._pos.V + moved
	self._dragX = 0
	self._pos:set(p0)
	local sw = PM().Swipe or FALLBACK_PAGES.Swipe
	local dir = 0
	if math.abs(vx) >= (sw.Flick or 600) then
		dir = if vx < 0 then 1 else -1
	elseif math.abs(moved) > (sw.Threshold or 0.18) then
		dir = if moved > 0 then 1 else -1
	end
	local n = self:_pageCount()
	local cur = self:_curPage()
	if dir ~= 0 and n >= 2 and (wrapOn() or (cur + dir >= 0 and cur + dir <= n - 1)) then
		self._target += dir
		self._pos:to(self._target, PT().Flick)
		self:_normTarget()
		self:_pageChanged(dir, "swipe")
		return dir
	end
	self._pos:to(self._target, PT().SpringBack)
	return 0
end

-- screen px per canvas px for the touch handlers; not drawn (Edit, specs) = the test viewport's (SetViewport), so
-- the specs can drive them with plain input tables
function Binder._touchPx(self: any): number
	local px = self:_px()
	local geo = self._geo
	local vp = self._viewportOverride
	if px <= 0 and geo ~= nil and vp ~= nil then
		return math.min(vp.X / geo.W, vp.Y / geo.H)
	end
	return px
end

-- the band's rows on screen (a swipe starts there)
-- (2026-11-12, audit client_ui_meta#16) the pointer is over the card board (the same space as _inBand's touches)
function Binder._overBoard(self: any, p: Vector3): boolean
	local board = self._p.Board
	if board == nil then
		return true
	end
	local at, size = board.AbsolutePosition, board.AbsoluteSize
	return p.X >= at.X and p.X <= at.X + size.X and p.Y >= at.Y and p.Y <= at.Y + size.Y
end

function Binder._inBand(self: any, p: Vector2): boolean
	local geo = self._geo
	local px = self:_touchPx()
	if geo == nil or px <= 0 then
		return false
	end
	local _, y0 = geo.Slot(0)
	local _, yl = geo.Slot(geo.Per - 1)
	local top = self._p.Board.AbsolutePosition.Y + (y0 - 48 * geo.K) * px
	local bottom = self._p.Board.AbsolutePosition.Y + (yl + geo.CH + 48 * geo.K) * px
	return p.Y >= top and p.Y <= bottom
end
function Binder._touchBegan(self: any, input: InputObject)
	local sw = self._swipe
	if sw ~= nil then
		-- one finger owns the strip: a second one never takes it over (the first one's moves and release would be lost
		-- and the strip would stay off-centre); a swipe whose touch ended unseen lets go first
		local st = if sw.Input ~= nil then sw.Input.UserInputState else nil
		if st ~= Enum.UserInputState.End and st ~= Enum.UserInputState.Cancel then
			return
		end
		self:_touchEnded(sw.Input)
	end
	if not self:_shown() or not self._entered or not self:_canSwipe() then
		return
	end
	local p = Vector2.new(input.Position.X, input.Position.Y)
	if not self:_inBand(p) then
		return
	end
	self._swipe = { Input = input, X0 = p.X, Dragging = false, Samples = { { os.clock(), p.X } } }
end
function Binder._touchMoved(self: any, input: InputObject)
	local sw = self._swipe
	if sw == nil or sw.Input ~= input then
		return
	end
	local px = self:_touchPx()
	if px <= 0 then
		return
	end
	local x = input.Position.X
	local dx = (x - sw.X0) / px
	if not sw.Dragging then
		local slop = (PM().Swipe and PM().Swipe.Slop) or 10
		if math.abs(dx) < slop or not self:_canSwipe() then
			return
		end
		sw.Dragging = true
		sw.X0 = x -- the strip starts following from here (no jump)
		dx = 0
		-- the press that started on a card is a swipe now, not a tap
		for _, rec in self._cards do
			rec.PressAt = -1e9
			rec.TouchAt = -1e9
		end
	end
	local now = os.clock()
	table.insert(sw.Samples, { now, x })
	while #sw.Samples > 2 and now - sw.Samples[1][1] > 0.1 do
		table.remove(sw.Samples, 1)
	end
	self:_dragTo(dx)
end
function Binder._touchEnded(self: any, input: InputObject)
	local sw = self._swipe
	if sw == nil or sw.Input ~= input then
		return
	end
	self._swipe = nil
	if not sw.Dragging then
		return
	end
	local px = self:_touchPx()
	local first, last = sw.Samples[1], sw.Samples[#sw.Samples]
	local dt = last[1] - first[1]
	local vx = if dt > 1e-3 and px > 0 then (last[2] - first[2]) / px / dt else 0
	self:_releaseDrag(vx)
	self._dragUntil = self._k.t + 0.15 -- the tap a drag ends with never opens a card
end

-- the page count's label (D7 "page / pages"): at once, or rolling (E6: up for next, down for previous)
function Binder._setCountNow(self: any)
	local text = tostring(self:_curPage() + 1) .. "/" .. tostring(self._pagesShown)
	local roll = self._roll
	roll.Seq += 1
	roll.Text = text
	roll.R:set(0)
	setText(self._p.PageA, text)
	if self._p.PageB ~= nil then
		setText(self._p.PageB, "")
	end
end
function Binder._rollCount(self: any, page: number, n: number, dir: number)
	local text = tostring(page) .. "/" .. tostring(n)
	local roll = self._roll
	if text == roll.Text then
		return
	end
	roll.Text = text
	roll.Dir = if dir >= 0 then 1 else -1
	roll.Seq += 1
	local seq = roll.Seq
	local P = self._p
	if P.PageB == nil then
		setText(P.PageA, text)
		return
	end
	setText(P.PageB, text)
	roll.R:set(0)
	roll.R:to(1, PT().Count.Roll)
	self:_at(PT().Count.RollSwap or 0.20, function()
		if roll.Seq == seq then
			setText(P.PageA, text)
			setText(P.PageB, "")
			roll.R:set(0)
		end
	end)
end

-- the arrows show only when there is somewhere to go (D9): one page = "1/1" alone
function Binder._arrowsWanted(self: any): boolean
	return switch("PagerArrows", true) and self._pagesShown > 1
end
function Binder._arrowsNow(self: any)
	local on = self:_arrowsWanted()
	for _, a in self._arrows do
		a.On = on
		a.A:set(if on then 1 else 0)
		a.Pop:set(if on then 1 else 0.6)
	end
end
function Binder._arrowsPop(self: any, on: boolean, delay: number)
	local CT = PT().Count
	for j, a in self._arrows do
		if on == a.On then
			continue
		end
		a.On = on
		if on then
			local stagger = (CT.ArrowsIn.Stagger or 0.04) * (j - 1)
			a.Pop:set(CT.ArrowsIn.From or 0)
			a.A:set(0)
			a.Pop:to(1, CT.ArrowsIn, delay + stagger)
			a.A:to(1, CT.ArrowsInFade or CT.ArrowsIn, delay + stagger)
		else
			a.Pop:to(CT.ArrowsOut.To or 0.6, CT.ArrowsOut, delay)
			a.A:to(0, CT.ArrowsOut, delay)
			a.Hover, a.Focus = false, false
			self:_btnLook(a)
		end
	end
end
-- a key / bumper / wheel / pad turn lights that arrow to full for a moment (M16)
function Binder._lightArrow(self: any, dir: number)
	local a = self._arrows[if dir > 0 then 2 else 1]
	if a == nil or not a.On then
		return
	end
	local AR = PT().Arrow
	a.Light:to(1, AR.LightUp)
	a.LightSeq = (a.LightSeq or 0) + 1
	local seq = a.LightSeq
	self:_at(AR.LightHold or 0.22, function()
		if a.LightSeq == seq then
			a.Light:to(0, AR.LightDown)
		end
	end)
end

-- M20: the number of pages changed (cards came or went): wells follow at once, the pager after `delay`
function Binder._refreshPages(self: any, delay: number)
	local n = self:_pageCount()
	self:_ensureWells(n)
	local was = self._pagesShown
	if n == was then
		self._wellPages = n
		return
	end
	local moved = self:_rebaseStrip(was, n, true)
	self._pagesShown = n
	-- a page that closed keeps its wells only while the strip slides off it (it was the page shown); else they go at
	-- once (with fewer pages it would wrap onto the page shown)
	self._wellPages = if moved > 0 then math.max(was, n) else n
	self:_at(PT().Turn.Time + 0.05, function()
		self._wellPages = self:_pageCount()
	end)
	local function go()
		local nowN = self._pagesShown
		self:_rollCount(self:_curPage() + 1, nowN, if moved > 0 then -1 elseif nowN > was then 1 else -1)
		self._pillBumpAt = self._k.t
		if nowN > 1 and was <= 1 then
			self:_arrowsPop(true, 0.12)
		elseif nowN <= 1 and was > 1 then
			self:_arrowsPop(false, 0)
		end
		self:_padGrid()
	end
	if delay > 0 then
		self:_at(delay, go)
	else
		go()
	end
end

-- the wells (D20): the Empty Slot silhouette under every slot of every page there is
function Binder._ensureWells(self: any, n: number)
	local P = self._p
	if P.WellTemplate == nil or P.Wells == nil or self._geo == nil then
		return
	end
	local geo = self._geo
	for p = 0, n - 1 do
		if self._wells[p] == nil then
			local list = {}
			for j = 0, geo.Per - 1 do
				local w = P.WellTemplate:Clone()
				w.Name = "Well_" .. (p + 1) .. "_" .. (j + 1)
				mark(w)
				w.Visible = false
				local x, y = geo.Slot(j)
				w.Size = UDim2.fromScale(geo.CW / geo.W, geo.CH / geo.H)
				local parts = cloneParts(self._wellParts, P.WellTemplate, w)
				for _, part in parts do
					local inst: any = part.I
					inst[part.P] = part.B
				end
				w.Parent = P.Wells
				table.insert(list, { Obj = w, X = x, Y = y, Parts = parts })
			end
			self._wells[p] = list
		end
	end
end
function Binder._rebuildWells(self: any)
	for _, list in self._wells do
		for _, w in list do
			w.Obj:Destroy()
		end
	end
	table.clear(self._wells)
	self._wellPages = 0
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
	local stacks = {}
	for _, item in InventoryModel.items(s) do
		stacks[item.Id] = item
	end
	self._stacks = stacks
	self._modelList = pagesCards(s)
	self:_applyModel()
	self:_warmTitles()
	-- data now; what the screen shows changes only on screen (M12), at the next entrance (M1 / M10) otherwise
	local live = self._entered and self._entrance == nil and not self._holdCounts
	self:_sync(if live then "Live" elseif self._everShown then "Hidden" else "Rest")
	if self._pop.Open then
		self:_popData(false)
	end
end

-- the model's cards with an optimistic EQUIP on top (M19): the one pressed is worn, the one it replaces is not
function Binder._applyModel(self: any)
	local eq = self._equip
	local list = {}
	local byKey = {}
	for _, card in self._modelList or {} do
		local c = card
		if eq ~= nil and card.Kind == eq.Kind and (eq.Kind == "Title" or card.ItemId == eq.ItemId) then
			local worn = card.Key == eq.Key
			if worn ~= (card.Equipped == true) then
				c = table.clone(card)
				c.Equipped = worn
				c.Subtitle = wornSubtitle(card, worn)
			end
			-- the state now says what we said: the answer is in
			if worn and card.Equipped == true and eq.Confirmed then
				self._equip = nil
			end
		end
		table.insert(list, c)
		byKey[c.Key] = c
	end
	self._list = list
	self._byKey = byKey
end

-- reconciles the cards with the list. kind:
--   "Rest"   never shown yet: everything at its value at once
--   "Hidden" off screen: new cards wait at rest in their slots (D18: already in place for the return), cards that ran
--            out stay (the return rolls them to x0 and lets them leave), the shown counts / coins stay
--   "Open"   M1: what ran out goes at once, every count / coin shows its value
--   "Live" / "Return"   on screen (M12): counts roll, new cards pop in, cards that ran out leave (M11)
function Binder._sync(self: any, kind: string)
	local byKey = self._byKey
	local animate = kind == "Live" or kind == "Return"
	local structural = false
	local arrived = {}
	for _, card in self._list do
		local rec = self._cards[card.Key]
		if rec == nil then
			rec = self:_makeCard(card)
			self._cards[card.Key] = rec
			structural = true
			if animate then
				table.insert(arrived, rec)
			end
		elseif rec.Leaving then
			rec.Leaving = false
			rec.A:to(1, PT().Arrive.PopFade)
			rec.S:to(1, PT().Arrive.Pop)
			structural = true
		end
		rec.Data = card
		rec.Gone = false
		if rec.RunOut then
			-- back before it left (refilled): its pending leave is off, and running out again leaves again
			rec.RunOut = false
			rec.RunSeq += 1
		end
	end
	for key, rec in self._cards do
		if byKey[key] == nil and not rec.Leaving then
			if not rec.Gone then
				rec.Gone = true
				rec.Data = table.clone(rec.Data)
				rec.Data.Count = 0
			end
			if kind == "Rest" or kind == "Open" then
				self:_dropCard(rec)
				structural = true
			elseif animate then
				self:_runOut(rec)
			end
		end
	end
	if structural then
		self:_reorder(animate)
	end
	-- the new cards pop in at their slots (M12; the later ones have slid one slot on)
	for _, rec in arrived do
		local AR = PT().Arrive
		rec.A:set(0)
		rec.S:set(AR.Pop.From or 0)
		rec.S:to(1, AR.Pop, T.Arrive.PopDelay or 0.16)
		rec.A:to(1, AR.PopFade, T.Arrive.PopDelay or 0.16)
	end
	-- words that follow the data (EQUIP's subtitles, M19)
	for _, rec in self._cards do
		if not rec.Leaving then
			self:_cardWords(rec)
		end
	end
	-- counts and coins
	local s = self._state
	local coins = if type(s.Coins) == "number" then s.Coins else 0
	local gems = if type(s.Gems) == "number" then s.Gems else 0
	if kind == "Rest" or kind == "Open" or self._coinsShown == nil then
		for _, rec in self._cards do
			self:_showCount(rec, rec.Data.Count, false)
		end
		self:_showCoins(coins, gems, false)
	elseif animate then
		for _, rec in self._cards do
			if not rec.Leaving and rec.Shown ~= rec.Data.Count then
				self:_showCount(rec, rec.Data.Count, true)
			end
		end
		if kind == "Return" then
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
	for _, card in self._list do
		local rec = self._cards[card.Key]
		if rec ~= nil and not rec.Leaving then
			table.insert(order, card.Key)
			placed[card.Key] = true
		end
	end
	-- cards that ran out while hidden keep their slot until the return rolls them out
	for _, key in self._order do
		local rec = self._cards[key]
		if rec ~= nil and rec.Gone and not rec.Leaving and not placed[key] then
			local at = math.min(#order + 1, table.find(self._order, key) or (#order + 1))
			table.insert(order, at, key)
			placed[key] = true
		end
	end
	local changed = #order ~= #self._order
	if not changed then
		for i, key in order do
			if self._order[i] ~= key then
				changed = true
				break
			end
		end
	end
	self._order = order
	if changed then
		self:_placeCards(animate, PT().Arrive.Slide)
		if animate then
			self:_refreshPages(0.25)
		else
			self:_ensureWells(self:_pageCount())
			if not self._everShown then
				-- never shown yet: the pager says it at once (an entrance re-lays it anyway)
				self._wellPages = self:_pageCount()
				self._pagesShown = self:_pageCount()
				self:_setCountNow()
				self:_arrowsNow()
			end
		end
		self:_padGrid()
	end
end

------------------------------------------------------------------------------------------------
-- Cards
------------------------------------------------------------------------------------------------

function Binder._makeCard(self: any, card: any): any
	local P = self._p
	local template = P.CardTemplate
	local btn = template:Clone()
	btn.Name = "Card_" .. card.Key
	mark(btn)
	for _, d in btn:GetDescendants() do
		if d.Name == "UiFxHitArea" then
			d:Destroy()
		end
	end
	btn.Visible = false
	btn.AutoButtonColor = false
	btn.Selectable = true
	local count = btn:FindFirstChild("Count")
	local rec: any = {
		Key = card.Key,
		Data = card,
		Btn = btn,
		Pose = poseOf(btn),
		Body = btn:FindFirstChild("Body"),
		Selected = btn:FindFirstChild("SelectedArt") or btn:FindFirstChild("Selected"), -- a child "Selected" = GuiObject.Selected
		Shine = btn:FindFirstChild("Shine"),
		Item = btn:FindFirstChild("Item"),
		Wide = btn:FindFirstChild("ItemWide"),
		NameL = btn:FindFirstChild("ItemName"),
		SubL = btn:FindFirstChild("Subtitle"),
		Count = count,
		CountSplat = find(count, "Splat"),
		Clip = find(count, "Clip"),
		LabelA = find(count, "Clip.LabelA"),
		LabelB = find(count, "Clip.LabelB"),
		A = newVal(self._k, 1),
		DY = newVal(self._k, 0),
		S = newVal(self._k, 1),
		X = newVal(self._k, 0),
		Y = newVal(self._k, 0),
		Hov = newVal(self._k, 0),
		Lift = newVal(self._k, 0),
		Sel = newVal(self._k, 0),
		SelS = newVal(self._k, 1),
		CntA = newVal(self._k, 1),
		CntS = newVal(self._k, 1),
		Roll = newVal(self._k, 0),
		RollSeq = 0,
		SelOn = false,
		PressAt = -1e9,
		TouchAt = -1e9,
		BumpAt = -1e9,
		ShineAt = -1e9,
		Phase = phaseOf(card.Key),
		Shown = card.Count,
		Hover = false,
		Focus = false,
		Gone = false,
		Leaving = false,
		Dried = false,
		Placed = false,
		Page = 0,
		Slot = 0,
		Fade = 0,
		Alpha = 0,
		RunOut = false,
		RunSeq = 0,
		Conns = {},
	}
	rec.SelPose = if rec.Selected ~= nil then rec.Selected:FindFirstChildOfClass("UIScale") else nil
	rec.BodyParts = cloneParts(self._cardBody, template, btn)
	rec.LabelParts = cloneParts(self._cardLabel, template, btn)
	rec.LabelBParts = if rec.LabelA ~= nil then mirrorParts(rec.LabelParts, rec.LabelA, rec.LabelB) else {}
	rec.SplatParts = cloneParts(self._cardSplat, template, btn)
	-- authored transparencies, whatever a screen fade left on the template
	for _, list in { rec.BodyParts, rec.LabelParts, rec.SplatParts } do
		for _, part in list do
			local inst: any = part.I
			inst[part.P] = part.B
			part.L = part.B
		end
	end
	if rec.Selected ~= nil then
		rec.Selected.ImageTransparency = 1
		rec.Selected.Visible = false
	end
	if rec.LabelB ~= nil then
		rec.LabelB.TextTransparency = 1
		setText(rec.LabelB, "")
	end
	rec.ItemRest = if rec.Item ~= nil then rec.Item.Position else nil
	rec.WideRest = if rec.Wide ~= nil then rec.Wide.Position else nil
	rec.ClipRest = if rec.Clip ~= nil then rec.Clip.Size else nil
	rec.LabelARest = if rec.LabelA ~= nil then rec.LabelA.Position else nil
	rec.LabelBRest = if rec.LabelB ~= nil then rec.LabelB.Position else nil
	rec.SplatRest = if rec.CountSplat ~= nil then rec.CountSplat.Size else nil
	rec.NameRest = if rec.NameL ~= nil then { P = rec.NameL.Position, S = rec.NameL.Size } else nil
	-- the rarity card (D4): its body and Selected pictures from the template's attributes
	local rarity = RARITY_CARD[card.Rarity or ""] or "Common"
	rec.Rarity = rarity
	rec.Color = rarityColor(rarity)
	local body = template:GetAttribute("Body_" .. rarity)
	local sel = template:GetAttribute("Sel_" .. rarity)
	if rec.Body ~= nil and type(body) == "string" and body ~= "" then
		rec.Body.Image = body
	end
	if rec.Selected ~= nil and type(sel) == "string" and sel ~= "" then
		rec.Selected.Image = sel
	end
	-- the picture: a crate / boost picture, or the live art (a skin's gun, a title) on the shown page only (D23)
	local stack = card.Kind == "Crate" or card.Kind == "Use"
	if rec.Item ~= nil then
		rec.Item.Image = if stack and type(card.Icon) == "string" then card.Icon else ""
		rec.Item.Visible = stack
	end
	if rec.Wide ~= nil then
		rec.Wide.Visible = not stack
	end
	-- the CardShine band (M21 / M22): a white face with the moving gradient, in the template's Shine frame
	if rec.Shine ~= nil then
		local band = Instance.new("Frame")
		band.Name = "ShineBand"
		band.AnchorPoint = Vector2.new(0.5, 0.5)
		band.Position = UDim2.fromScale(0.5, 0.5)
		band.Size = UDim2.fromScale(1, 1)
		band.BorderSizePixel = 0
		band.BackgroundColor3 = Color3.new(1, 1, 1)
		band.BackgroundTransparency = 1 - (PT().Shine.Alpha or 0.9)
		band.Visible = false
		band.ZIndex = rec.Shine.ZIndex
		mark(band)
		pcall(CardShine.attach, band)
		band.Parent = rec.Shine
		rec.Band = band
	end
	self:_cardWords(rec)
	setText(rec.LabelA, countText(card.Count))
	btn.Parent = P.Band
	-- input: a click / tap opens its pop-up (M5); hover / pad focus = M2
	self:_wire(btn, function()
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
		Conns = rec.Conns,
	})
	return rec
end

-- the card's name, subtitle ("Equipped" in green, M19) and whether its count splat shows (D5: on every card)
function Binder._cardWords(self: any, rec: any)
	local card = rec.Data
	setText(rec.NameL, card.Name or "")
	if rec.SubL ~= nil then
		local worn = card.Equipped == true
		setText(rec.SubL, if worn then "Equipped" else (card.Subtitle or ""))
		setProp(rec.SubL, "TextColor3", if worn then pc("EquippedText", C.Green) else pc("Sub", C.Sub))
	end
	if rec.Count ~= nil then
		local stack = card.Kind == "Crate" or card.Kind == "Use"
		-- (2026-11-13, round 4 perf, audit client_ui_meta#14) kept on the card for _applyCards' change check
		-- (this is the only writer of the count's Visible)
		rec.CountVis = stack or switch("CountOnAll", true)
		setVisible(rec.Count, rec.CountVis)
	end
end

-- the card's text for the layout (touch: names on up to two lines at the layout's size, no subtitles; D15)
function Binder._cardText(self: any, rec: any)
	local geo = self._geo
	if geo == nil then
		return
	end
	if rec.SubL ~= nil then
		setVisible(rec.SubL, geo.Subtitles)
	end
	local name = rec.NameL
	if name == nil or rec.NameRest == nil then
		return
	end
	local constraint = name:FindFirstChild("PagesNameSize")
	if geo.NameLines > 1 then
		local h = geo.Text.Name * 2.1 / geo.K -- card px (the preview: nameFs x 2.1 canvas px)
		place(name, bx(9, 176, 176.4, h), CARD_W, CARD_H)
		name.TextWrapped = true
		local px = self:_px()
		if px > 0 then
			if constraint == nil then
				constraint = Instance.new("UITextSizeConstraint")
				constraint.Name = "PagesNameSize"
				mark(constraint)
				constraint.Parent = name
			end
			constraint.MaxTextSize = math.clamp(math.floor(geo.Text.Name * 1.155 * px + 0.5), 1, 100)
		end
	else
		setProp(name, "Position", rec.NameRest.P)
		setProp(name, "Size", rec.NameRest.S)
		if constraint ~= nil then
			constraint:Destroy()
		end
	end
end
-- every card's data and words again from the list (an EQUIP flipped, its answer came, or its wait ran out)
function Binder._rewords(self: any)
	for _, rec in self._cards do
		local card = self._byKey[rec.Key]
		if card ~= nil then
			rec.Data = card
		end
		if not rec.Leaving then
			self:_cardWords(rec)
		end
	end
end
function Binder._cardTexts(self: any)
	for _, rec in self._cards do
		self:_cardText(rec)
	end
end

function Binder._dropCard(self: any, rec: any)
	if self._cards[rec.Key] == rec then
		self._cards[rec.Key] = nil
	end
	local idx = table.find(self._order, rec.Key)
	if idx ~= nil then
		table.remove(self._order, idx)
	end
	if self._pop.Key == rec.Key and not self._pop.Open then
		self._pop.Key = nil
	end
	self:_killCard(rec)
end

-- a card goes for good: its live art, its own connections (kept on the card, not in `_conns`, so they never pile up
-- there), its button
function Binder._killCard(self: any, rec: any)
	self:_liveOff(rec)
	for _, c in rec.Conns do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(rec.Conns)
	rec.Btn:Destroy()
end

-- every card at its slot: page = slot // PerPage, place = slot % PerPage (animate: M11 / M12 slides, 30 ms apart; a
-- card crossing pages is first re-expressed on its new page, so it slides in from the strip's edge)
function Binder._placeCards(self: any, animate: boolean, slide: any?)
	local geo = self._geo
	if geo == nil then
		return
	end
	local sp = slide or PT().Reflow.Slide
	local order = 0
	for i, key in self._order do
		local rec = self._cards[key]
		if rec ~= nil then
			local s = i - 1
			local page = s // geo.Per
			local j = s % geo.Per
			local x, y = geo.Slot(j)
			if animate and rec.Placed and (rec.Page ~= page or math.abs(rec.X.B - x) > 0.5 or math.abs(rec.Y.B - y) > 0.5) then
				if rec.Page ~= page then
					-- it stays where it shows now, re-expressed on its new page (the strip as it is now: a page count that
					-- changed may have wrapped that page to the other side), then slides to its slot
					local c = if rec.LastX ~= nil
						then rec.LastX - self:_relOf(page) * geo.Pitch - rec.X.V
						else (rec.Page - page) * geo.Pitch
					rec.X.V += c
					rec.X.A += c
					rec.X.B += c
					rec.Page = page
				end
				order += 1
				local delay = (sp.Stagger or 0.03) * (order - 1)
				rec.X:to(x, sp, delay)
				rec.Y:to(y, sp, delay)
			elseif not animate or not rec.Placed then
				rec.X:set(x)
				rec.Y:set(y)
				rec.Page = page
			end
			rec.Placed = true
			rec.Slot = s
			rec.J = j
		end
	end
	self._slid = order
end

function Binder._showCount(self: any, rec: any, n: number, animate: boolean)
	local old = rec.Shown
	rec.Shown = n
	if rec.LabelA == nil then
		return
	end
	local text = countText(n)
	if animate and old ~= nil and old ~= n and rec.LabelB ~= nil then
		-- E6: the old number slides up and out, the new one in; the splat bumps; arrivals drop a green dot (I7)
		rec.RollSeq += 1
		local seq = rec.RollSeq
		setText(rec.LabelB, text)
		rec.Roll:set(0)
		rec.Roll:to(1, T.Arrive.Roll)
		self:_at(T.Arrive.RollSwap or 0.20, function()
			if rec.RollSeq == seq then
				setText(rec.LabelA, text)
				setText(rec.LabelB, "")
				rec.Roll:set(0)
			end
		end)
		rec.BumpAt = self._k.t
		local dotOn = rec.CountSplat or rec.Count
		if n > old and dotOn ~= nil then
			self:_inkDo("Dot", dotOn, C.Green, T.Arrive.Drops)
		end
	else
		rec.RollSeq += 1
		setText(rec.LabelA, text)
		if rec.LabelB ~= nil then
			setText(rec.LabelB, "")
		end
		rec.Roll:set(0)
	end
	if self._pop.Key == rec.Key and self._pop.Open then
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
		-- E7: count up (0.60 Cubic Out), "+N" rises, the icon bumps twice, a gold dot (I9)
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

-- M2: hover / focus = grow 4 %, the item lifts 8 px, the Selected picture POPS UP (0.85 -> 1, 0.22 s Back Out); leaving
-- = it fades (0.10) while it shrinks to 0.95. The card whose pop-up is open keeps it. No ink.
function Binder._cardLook(self: any, rec: any)
	local pointer = (rec.Hover and self._inputKind ~= "Touch") or (rec.Focus and self._inputKind == "Gamepad")
	local popOn = self._pop.Open and self._pop.Key == rec.Key
	local hov = if pointer and not rec.Leaving then 1 else 0
	local sel = (pointer or popOn) and not rec.Leaving
	local H_ = PT().Hover
	if rec.Hov.B ~= hov then
		rec.Hov:to(hov, if hov == 1 then H_.Grow else H_.Leave)
	end
	if rec.Lift.B ~= hov then
		rec.Lift:to(hov, if hov == 1 then H_.Lift else H_.LiftBack)
	end
	if sel ~= rec.SelOn then
		rec.SelOn = sel
		local SP = PT().SelectPop
		if switch("SelectPop", true) then
			if sel then
				rec.SelS:set(SP.Pop.From or 0.85)
				rec.SelS:to(1, SP.Pop)
				rec.Sel:set(0)
				rec.Sel:to(1, SP.FadeIn)
			else
				rec.Sel:to(0, SP.FadeOut)
				rec.SelS:to(SP.Shrink.To or 0.95, SP.Shrink)
			end
		else
			rec.SelS:set(1)
			rec.Sel:to(if sel then 1 else 0, SP.CrossFade)
		end
	end
end

function Binder._cardClick(self: any, rec: any)
	if self._closing or rec.Leaving or rec.Gone then
		return
	end
	if self._k.t < self._dragUntil or (self._swipe ~= nil and self._swipe.Dragging) then
		return -- the tap a swipe ended with
	end
	if self._pop.Open then
		self:_closePop("Outside")
		return
	end
	if rec.Fade < 0.5 then
		return -- a card sliding out of view
	end
	if self._k.t - rec.TouchAt > 0.3 then
		rec.PressAt = self._k.t
	end
	self:_popOpen(rec.Key, true)
end

-- M11: a stack ran out on screen (the pop-up on it closes first)
function Binder._runOut(self: any, rec: any)
	if rec.Leaving or rec.RunOut then
		return
	end
	rec.RunOut = true
	rec.RunSeq += 1
	local seq = rec.RunSeq
	-- still out when its moment comes (a stack refilled meanwhile stays: _sync turns RunOut off)
	local function still(): boolean
		return rec.RunSeq == seq and rec.Gone and self._cards[rec.Key] == rec
	end
	local onPop = self._pop.Open and self._pop.Key == rec.Key
	local closeAt = T.Return.EmptyClose - T.Return.CountsAt
	local leaveAt = T.Return.EmptyLeave - T.Return.CountsAt
	if onPop then
		self:_at(closeAt, function()
			if still() and self._pop.Open and self._pop.Key == rec.Key then
				self:_closePop("Empty")
			end
		end)
	end
	self:_at(if onPop then leaveAt else T.Arrive.Roll.Time + 0.05, function()
		if still() then
			self:_leave(rec)
		end
	end)
end

function Binder._leave(self: any, rec: any)
	if rec.Leaving or self._cards[rec.Key] ~= rec then
		return
	end
	rec.Leaving = true
	rec.Hover, rec.Focus = false, false
	-- the card shrinks and fades, its count fades, its splat dries (I8)
	rec.S:to(T.Leave.Card.To, T.Leave.Card)
	rec.A:to(0, T.Leave.Card)
	rec.CntA:to(0, T.Leave.CountFade)
	if rec.CountSplat ~= nil and rec.CountSplat.Visible then
		rec.Dried = true
		self:_inkDo("Dry", rec.CountSplat)
	end
	self:_cardLook(rec)
	-- everything after it moves back one slot, across pages (the next page's first card slides in from the edge)
	local idx = table.find(self._order, rec.Key)
	if idx ~= nil then
		table.remove(self._order, idx)
	end
	self:_placeCards(true, PT().Reflow.Slide)
	self:_padGrid()
	self:_emptyLook(true)
	self:_refreshPages(PT().Count.LeaveAfter or 0.30)
	local slide = PT().Reflow.Slide
	self:_at(math.max(T.Leave.Card.Time, (slide.Delay or 0) + slide.Time) + 0.05, function()
		if self._cards[rec.Key] == rec and rec.Leaving then
			self._cards[rec.Key] = nil
			self:_killCard(rec)
		end
	end)
end

function Binder._emptyLook(self: any, animate: boolean)
	local empty = #self._order == 0
	local g = self._g.Empty
	local O = PT().Open
	if empty and not g.On then
		g.On = true
		if animate then
			g.A:set(0)
			g.DY:set(O.EmptyDrop.From)
			g.A:to(1, O.EmptyFade)
			g.DY:to(0, O.EmptyDrop)
		else
			g.A:set(1)
			g.DY:set(0)
		end
	elseif not empty and g.On then
		g.On = false
		g.A:set(0)
	end
end

-- skins and titles draw live only on the shown page (+ the one sliding in or out): D23
function Binder._updateLive(self: any)
	local want: { [number]: boolean } = {}
	if self._everShown and self._geo ~= nil then
		local n = self:_pageCount()
		want[self:_curPage()] = true
		if self:_stripMoving() then
			local p = self._pos.V - self._dragX / self._geo.Pitch
			want[imod(math.floor(p), n)] = true
			want[imod(math.ceil(p), n)] = true
		end
	end
	for _, rec in self._cards do
		local kind = rec.Data.Kind
		if kind == "Skin" or kind == "Title" then
			local on = want[rec.Page] == true and not rec.Leaving
			if on and rec.Live == nil then
				self:_liveOn(rec)
			elseif not on and rec.Live ~= nil then
				self:_liveOff(rec)
			end
		end
	end
end
-- A title lays out with TextService:GetTextBoundsAsync, which yields until the look's font face has loaded (the first
-- time a face is used in the session), and TitleRender keeps the title hidden until then (Name.Ready): High Roller /
-- Gold Rush / Royal Fireworks / Hexfire (Oswald, TitilliumWeb, Merriweather, PermanentMarker) were blank in an Edit
-- preview. Each title is measured once in the background as soon as the state has it, at the card's and the pop-up's
-- size (TitleRender.Measure = the same layout key TitleRender.new looks up), one title a frame: its font is loaded and
-- its layout cached before its card or pop-up shows, so it is Ready the moment it is made.
function Binder._warmTitles(self: any)
	local TR = titleRender()
	if TR == nil or type(TR.Measure) ~= "function" then
		return
	end
	local jobs = {}
	for _, card in self._list do
		if card.Kind == "Title" then
			local key = tostring(card.Id) .. "\0" .. tostring(card.Name)
			if not self._warmed[key] then
				self._warmed[key] = true
				table.insert(jobs, card)
			end
		end
	end
	if #jobs == 0 then
		return
	end
	task.defer(function()
		for i, card in jobs do
			if self._destroyed then
				return
			end
			for _, size in { InventoryScreenPages.TitleSize, InventoryScreenPages.PopTitleSize } do
				pcall(TR.Measure, card.Id, card.Name or card.Id, size)
			end
			if i < #jobs then
				task.wait()
			end
		end
	end)
end

function Binder._liveOn(self: any, rec: any)
	local card = rec.Data
	local holder = rec.Wide
	rec.Live = { Kind = "None" }
	if holder == nil then
		return
	end
	if card.Kind == "Skin" then
		local WM = weaponModels()
		if WM ~= nil and type(WM.icon) == "function" then
			local ok, viewport = pcall(WM.icon, holder, card.ItemId, card.SkinId or card.Id, InventoryScreenPages.SkinTilt)
			if ok and viewport ~= nil then
				mark(viewport)
				viewport.ImageTransparency = 1
				rec.Live = { Kind = "Skin", Obj = viewport, L = -1 }
			elseif not ok then
				warnOnce("skin:" .. tostring(card.Id), "WeaponModels.icon failed: " .. tostring(viewport))
			end
		end
	elseif card.Kind == "Title" then
		local TR = titleRender()
		if TR ~= nil and type(TR.new) == "function" then
			local frame = Instance.new("Frame")
			frame.Name = "TitleHolder"
			frame.BackgroundTransparency = 1
			frame.BorderSizePixel = 0
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			frame.Position = UDim2.fromScale(0.5, 0.5)
			frame.Size = UDim2.fromScale(1, 1)
			frame.ZIndex = holder.ZIndex
			mark(frame)
			local fit = Instance.new("UIScale")
			fit.Name = "Fit"
			fit.Parent = frame
			frame.Parent = holder
			local ok, render = pcall(TR.new, frame, card.Id, card.Name or card.Id, { Size = InventoryScreenPages.TitleSize, Surface = "Preview" })
			if ok and render ~= nil then
				rec.Live = { Kind = "Title", Obj = render, Holder = frame, Fit = fit, Born = self._k.t }
			else
				frame:Destroy()
				warnOnce("title:" .. tostring(card.Id), "TitleRender.new failed: " .. tostring(render))
			end
		end
	end
end
function Binder._liveOff(self: any, rec: any)
	local live = rec.Live
	rec.Live = nil
	if live == nil then
		return
	end
	if live.Kind == "Skin" and live.Obj ~= nil then
		live.Obj:Destroy()
	elseif live.Kind == "Title" then
		pcall(function()
			live.Obj:Destroy()
		end)
		if live.Holder ~= nil then
			live.Holder:Destroy()
		end
	end
end

-- M21: a NEW card shines once, the first time it is on the shown page with no pop-up over it (80 ms apart); then the
-- server hears it was seen (actions.MarkNew)
function Binder._checkShine(self: any)
	if not switch("NewShine", true) or not self._entered or self._closing or self._entrance ~= nil then
		return
	end
	if self._pop.Open or self._pop.Closing or self:_stripMoving() then
		return
	end
	local t = self._k.t
	if self._moment == "Open" and t - self._momentAt < 0.75 then
		return -- page 1 is still landing
	end
	local page = self:_curPage()
	local fresh = {}
	for _, key in self._order do
		local rec = self._cards[key]
		if rec ~= nil and rec.Page == page and not rec.Leaving and not rec.Gone and rec.Data.New == true and not self._shone[key] then
			table.insert(fresh, rec)
		end
	end
	if #fresh == 0 then
		return
	end
	local gap = PT().Shine.Gap or 0.08
	local keys = {}
	for j, rec in fresh do
		self._shone[rec.Key] = true
		rec.ShineAt = t + gap * (j - 1)
		if type(rec.Data.SeenKey) == "string" then
			table.insert(keys, rec.Data.SeenKey)
		end
	end
	self:_markNew(keys)
end
function Binder._markNew(self: any, keys: { string })
	local out = {}
	for _, key in keys do
		if not self._marked[key] then
			self._marked[key] = true
			table.insert(out, key)
		end
	end
	if #out > 0 and type(self._actions.MarkNew) == "function" then
		safeCall(self._actions.MarkNew, out)
	end
end

------------------------------------------------------------------------------------------------
-- The pop-up (M5-M9, M12, M19; D17, D26, D29)
------------------------------------------------------------------------------------------------

function Binder._popCard(self: any): any
	local key = self._pop.Key
	if key == nil then
		return nil
	end
	local card = self._byKey[key]
	if card ~= nil then
		return card
	end
	local rec = self._cards[key]
	return if rec ~= nil then rec.Data else nil
end

-- a stack card's model Item (amounts, Desc, boosts), else a plain one from the card
function Binder._stackItem(self: any, card: any): any
	local item = self._stacks[card.Id]
	if item ~= nil then
		return item
	end
	return { Id = card.Id, Kind = if card.Kind == "Crate" then "Crate" else "Consumable", Name = card.Name, Count = card.Count or 0, Icon = card.Icon }
end

-- the pop-up's live picture in ArtView: a skin's gun (WeaponModels.icon) or a title (TitleRender "Preview", or
-- "Overhead" x1.3 while PREVIEW runs); nil clears it
function Binder._popLive(self: any, card: any?)
	local P = self._p
	local pop = self._pop
	local key = if card ~= nil then card.Key else nil
	local mode = if card ~= nil and card.Kind == "Title" and pop.PreviewUntil ~= nil then "Overhead" else "Preview"
	if pop.LiveKey == key and pop.LiveMode == mode and (key == nil or pop.Live ~= nil) then
		return
	end
	local old = pop.Live
	pop.Live = nil
	pop.LiveKey = key
	pop.LiveMode = mode
	if old ~= nil then
		if old.Kind == "Title" then
			pcall(function()
				old.Obj:Destroy()
			end)
		end
		if old.Holder ~= nil then
			old.Holder:Destroy()
		end
	end
	if card == nil or P.ArtView == nil or self._artViewBox == nil then
		return
	end
	local av = self._artViewBox
	local b = if card.Kind == "Skin" then SKIN_ART else TITLE_ART
	local k = self._boxK
	local holder = Instance.new("Frame")
	holder.Name = "LiveArt"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.ZIndex = P.ArtView.ZIndex
	mark(holder)
	-- the template's own box for it (ArtView attributes SkinBox / TitleBox: a Rect in ArtView px), else the preview's
	local r = P.ArtView:GetAttribute(if card.Kind == "Skin" then "SkinBox" else "TitleBox")
	if typeof(r) == "Rect" and r.Width > 0 and r.Height > 0 then
		place(holder, bx(r.Min.X, r.Min.Y, r.Width, r.Height), av.W / k, av.H / k)
	else
		place(holder, bx(self._boxOff.X + b.X * k, self._boxOff.Y + b.Y * k, b.W * k, b.H * k), av.W, av.H, av.X, av.Y)
	end
	holder.Parent = P.ArtView
	local live: any = { Kind = card.Kind, Holder = holder, Born = self._k.t }
	if card.Kind == "Skin" then
		local WM = weaponModels()
		if WM ~= nil and type(WM.icon) == "function" then
			local ok, viewport = pcall(WM.icon, holder, card.ItemId, card.SkinId or card.Id, InventoryScreenPages.SkinTilt)
			if ok and viewport ~= nil then
				mark(viewport)
				live.Obj = viewport
			end
		end
	elseif card.Kind == "Title" then
		local TR = titleRender()
		if TR ~= nil and type(TR.new) == "function" then
			local fit = Instance.new("UIScale")
			fit.Name = "Fit"
			fit.Parent = holder
			live.Fit = fit
			local ok, render = pcall(TR.new, holder, card.Id, card.Name or card.Id, {
				Size = InventoryScreenPages.PopTitleSize,
				Surface = mode,
			})
			if ok and render ~= nil then
				live.Obj = render
			end
		end
	end
	pop.Live = live
end

-- the pop-up's words, picture, rows and buttons for its card (`fresh`: buttons at rest at their new spots)
function Binder._popData(self: any, fresh: boolean)
	local P = self._p
	local pop = self._pop
	local card = self:_popCard()
	if card == nil then
		return
	end
	local rec = self._cards[card.Key]
	pop.Kind = card.Kind
	setText(P.Title, card.Name or "")
	local stack = card.Kind == "Crate" or card.Kind == "Use"
	if stack then
		local item = self:_stackItem(card)
		P.Art.Image = if type(card.Icon) == "string" then card.Icon else (item.Icon or "")
		pop.ArtFit = artFit(P.Art.Image)
		if fresh then
			pop.Shown = if rec ~= nil then rec.Shown else card.Count
			setText(P.Owned, countText(pop.Shown))
		end
		if card.Kind == "Crate" then
			-- the odds list, only with CONTENTS back on (Pages.Contents = true; removed by the user 11-11)
			if switch("Contents", false) and #P.Rows > 0 then
				local tiers = tiersOf(card.Id, self._state.OwnedSkins)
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
			end
		else
			local lines = descOf(item)
			setText(find(P.Desc, "Line1"), lines[1])
			setText(find(P.Desc, "Line2"), lines[2])
		end
		self:_popLive(nil)
	else
		pop.ArtFit = 1
		if P.Rarity ~= nil then
			setText(P.Rarity, rarityLine(card))
			setProp(P.Rarity, "TextColor3", rarityColor(card.Rarity).Face)
		end
		self:_popLive(card)
		local inspect = if P.Inspect ~= nil then self._btn[P.Inspect] else nil
		if inspect ~= nil then
			setText(inspect.Label, if card.Kind == "Title" then "PREVIEW" else "INSPECT")
		end
		local equip = if P.Equip ~= nil then self._btn[P.Equip] else nil
		if equip ~= nil and fresh then
			local worn = card.Equipped == true
			equip.IsDark = worn
			equip.Dark:set(if worn then 1 else 0)
			setText(equip.Label, if worn then "EQUIPPED" else "EQUIP")
		elseif equip ~= nil then
			self:_equipLook(true)
		end
	end
	self:_popAmounts(fresh)
end

-- the row for the card the pop-up shows: the amounts you can use (D8) centred (a crate: no CONTENTS since 11-11), a
-- boost's Desc first, a skin's / title's INSPECT (PREVIEW) + EQUIP. `fresh` = at once (an open), else M12's re-lay
-- (labels roll, gone ones shrink out, the row slides, new ones pop in)
function Binder._popAmounts(self: any, fresh: boolean)
	local P = self._p
	local pop = self._pop
	local card = self:_popCard()
	if card == nil then
		return
	end
	local stack = card.Kind == "Crate" or card.Kind == "Use"
	local have = pop.Shown or 0
	local amounts, dark = {}, false
	if stack then
		amounts, dark = amountsOf(self:_stackItem(card), have, self._state)
	end
	pop.Amounts = amounts
	local row = popupRow(card.Kind, amounts)
	pop.Row = row
	local contents = if P.Contents ~= nil then self._btn[P.Contents] else nil
	if contents ~= nil then
		local on = card.Kind == "Crate" and switch("Contents", false) and row.Contents ~= nil and #P.Rows > 0
		if on then
			if fresh then
				contents.X:set(row.Contents.X)
			else
				contents.X:to(row.Contents.X, T.Arrive.Slide)
			end
		end
		contents.Shown = on
		if fresh then
			contents.A:set(if on then 1 else 0)
		end
	end
	if row.Desc ~= nil then
		pop.DescX = row.Desc
	end
	if fresh then
		pop.DescA:set(if card.Kind == "Use" then 1 else 0)
	end
	for _, pair in { { P.Inspect, row.Inspect }, { P.Equip, row.Equip } } do
		local obj, box = pair[1], pair[2]
		local b = if obj ~= nil then self._btn[obj] else nil
		if b ~= nil then
			b.Shown = not stack and box ~= nil
			b.Box = box or b.Box
			if box ~= nil then
				b.X:set(box.X)
			end
			if fresh then
				b.A:set(if b.Shown then 1 else 0)
				b.S:set(1)
			end
		end
	end
	for j, b in self._openBtns do
		local box = row.Open[j]
		local show = stack and box ~= nil
		local label = "x" .. tostring(amounts[j] or 0)
		b.IsDark = dark and show and (amounts[j] or 0) > have
		if fresh then
			b.Shown = show
			b.Amount = amounts[j]
			b.A:set(if show then 1 else 0)
			b.S:set(1)
			if show then
				b.X:set(box.X)
				b.Box = box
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
			b.Box = box
			b.X:to(box.X, T.Arrive.Slide)
		elseif show and not b.Shown then
			-- a new amount pops up (UIScale 0 -> 1, 0.28 Back Out)
			b.Shown = true
			b.Amount = amounts[j]
			b.Box = box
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
		-- (the Final look's lesson, 2026-11-05) write the row's Visible before the pad focuses (Roblox won't select a
		-- hidden button)
		for _, b in self._btn do
			if b.Kind == "Open" or b.Kind == "Contents" or b.Kind == "Inspect" or b.Kind == "Equip" then
				setVisible(b.Obj, b.Shown or b.A.V > 0.001)
			end
		end
		self:_padPopup(false)
	end
end

-- the pop-up's "xN": the new number at once with a pop, then the buttons re-lay (M10 / M12)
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

-- M5: the pop-up grows out of its card, lands on two splats in the card's rarity colours (I1)
function Binder._popOpen(self: any, key: string, animate: boolean): boolean
	local rec = self._cards[key]
	local card = self._byKey[key] or (if rec ~= nil then rec.Data else nil)
	if card == nil then
		return false
	end
	local P = self._p
	local pop = self._pop
	local previous = pop.Key
	pop.Key = key
	pop.Open = true
	pop.Closing = false
	pop.HidesAt = nil
	pop.ListOn = false
	pop.PreviewUntil = nil
	pop.PreviewS:set(1)
	P.Popup.Visible = true
	self._catcher.Visible = true
	for _, b in self._btn do
		if b.Kind == "Contents" or b.Kind == "Open" or b.Kind == "Inspect" or b.Kind == "Equip" then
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
	if previous ~= nil and previous ~= key and self._cards[previous] ~= nil then
		self:_cardLook(self._cards[previous])
	end
	if rec ~= nil then
		self:_cardLook(rec)
	end
	local t0 = 0
	local stack = card.Kind == "Crate" or card.Kind == "Use"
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
		-- the insides stack in: title, the picture, its count / rarity line, then the buttons 35 ms apart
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
		local jj = 0
		local function popIn(b: any)
			local stagger = (T.Popup.BtnFade.Stagger or 0.035) * jj
			b.A:set(0)
			b.S:set(T.Popup.BtnPop.From)
			b.A:to(1, T.Popup.BtnFade, stagger)
			b.S:to(1, T.Popup.BtnPop, stagger)
			jj += 1
		end
		if card.Kind == "Use" then
			pop.DescA:set(0)
			pop.DescS:set(T.Popup.DescPop.From)
			pop.DescA:to(1, T.Popup.DescFade)
			pop.DescS:to(1, T.Popup.DescPop)
			jj = 1
		else
			pop.DescA:set(0)
		end
		local contents = if P.Contents ~= nil then self._btn[P.Contents] else nil
		if contents ~= nil and contents.Shown then
			popIn(contents)
		end
		if stack then
			for _, b in self._openBtns do
				if b.Shown then
					popIn(b)
				end
			end
		else
			for _, obj in { P.Inspect, P.Equip } do
				local b = if obj ~= nil then self._btn[obj] else nil
				if b ~= nil and b.Shown then
					popIn(b)
				end
			end
		end
		for _, r in pop.Rows do
			r.A:set(0)
			r.Fill:set(0)
		end
		-- I1: it lands on two splats in the card's rarity colours (plate, then face); I5: the X stamps in
		local color = if rec ~= nil then rec.Color else rarityColor(card.Rarity)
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
	-- NEW is seen once its pop-up opens (stacks: Seen; skins / titles: MarkNew, and it no longer needs its shine)
	if card.New == true then
		if stack then
			if self._actions.Seen ~= nil then
				safeCall(self._actions.Seen, card.Id)
			end
		elseif type(card.SeenKey) == "string" then
			self._shone[key] = true
			self:_markNew({ card.SeenKey })
		end
	end
	-- the pad: the ring moves to x1 / EQUIP (D27), the cards and the bars step out of the selection
	self:_padPopup(true)
	self._popOpenedFor = t0
	return true
end

-- shows the pop-up at rest on `key` (the return, M10, after the screen was away)
function Binder._popOpenNow(self: any, key: string)
	if not self._pop.Open or self._pop.Key ~= key then
		self:_popOpen(key, false)
	end
end

-- M8: X (its splat re-lands), B / Backspace / CloseCard, a tap outside, or a stack that ran out
function Binder._closePop(self: any, how: string)
	local P = self._p
	local pop = self._pop
	if not pop.Open then
		return
	end
	local rec = self._cards[pop.Key]
	local after = 0
	if how == "X" then
		local close = self._btn[P.Close]
		close.PressAt = self._k.t
		self:_inkDo("Press", P.Close, C.X, { Drops = T.Close.XDrops })
		after = T.Close.After
	end
	pop.Open = false
	pop.Closing = true
	pop.PreviewUntil = nil
	self._catcher.Visible = false
	for _, b in self._btn do
		if b.Kind == "Contents" or b.Kind == "Open" or b.Kind == "Inspect" or b.Kind == "Equip" then
			b.Hover, b.Focus = false, false
			self:_btnLook(b)
		end
	end
	if Motion.PopFrom ~= "Centre" and rec ~= nil and not rec.Leaving and rec.Btn.Parent ~= nil then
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
	if self._pad ~= nil then
		self:_call(self._pad, "Popup", nil)
		if rec ~= nil and not rec.Leaving and self._inputKind == "Gamepad" and rec.Page == self:_curPage() then
			self:_call(self._pad, "Focus", rec.Btn)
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
	pop.PreviewUntil = nil
	pop.A:set(0)
	self._p.Popup.Visible = false
	self._catcher.Visible = false
	local rec = if pop.Key ~= nil then self._cards[pop.Key] else nil
	pop.Key = nil
	self:_popLive(nil)
	if rec ~= nil then
		self:_cardLook(rec)
	end
	if wasOpen and self._pad ~= nil then
		self:_call(self._pad, "Popup", nil)
	end
end

-- M7 (only with Pages.Contents = true): CONTENTS toggles the crate for its odds and back
function Binder._contents(self: any): boolean
	local P = self._p
	local pop = self._pop
	local b = if P.Contents ~= nil then self._btn[P.Contents] else nil
	if b == nil or not pop.Open or not b.Shown or pop.Kind ~= "Crate" then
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
	local card = self:_popCard()
	if not pop.Open or card == nil or not b.Shown or b.Amount == nil then
		return false
	end
	if card.Kind ~= "Crate" and card.Kind ~= "Use" then
		return false -- never RequestUseItem for a skin or a title (CONTRACT §4.2)
	end
	b.PressAt = self._k.t
	if self._sending ~= nil or self._use ~= nil then
		return false -- one request at a time (its spinner is up)
	end
	local n = b.Amount :: number
	local isCrate = card.Kind == "Crate"
	if b.IsDark then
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
		self._sending = { Kind = "Open", Id = card.Id, N = n, Button = j, At = self._k.t }
		safeCall(self._actions.Open, card.Id, n)
	else
		-- a xN use = N RequestUseItem calls, each after the last one landed
		self._use = { Id = card.Id, N = n, Done = 0, Sent = 1, Button = j, At = self._k.t, LastAt = self._k.t, NextAt = nil }
		safeCall(self._actions.Use, card.Id, nil)
	end
	return true
end

-- INSPECT (a skin: the try-out room through actions.Inspect) / PREVIEW (a title: client only, its Overhead look x1.3
-- for 3 s in the pop-up; again = restarts). Its blue splat lands at its LEFT end.
function Binder._inspectPress(self: any): boolean
	local P = self._p
	local pop = self._pop
	local card = self:_popCard()
	local b = if P.Inspect ~= nil then self._btn[P.Inspect] else nil
	if b == nil or not pop.Open or card == nil or not b.Shown or (card.Kind ~= "Skin" and card.Kind ~= "Title") then
		return false
	end
	b.PressAt = self._k.t
	self:_inkDo("Press", P.Inspect, b.Color)
	if card.Kind == "Title" then
		local PV = PT().Preview
		pop.PreviewUntil = self._k.t + (PV.Hold or 3)
		pop.PreviewS:set(PV.In.From or 0.85)
		pop.PreviewS:to(1, PV.In)
		self:_popLive(card)
		self:_btnLook(b)
		return true
	end
	local action = self._actions.Inspect
	if type(action) == "function" then
		safeCall(action, "Skin", card.SkinId or card.Id)
	else
		self:_fxDo("Soon", P.Inspect)
	end
	return true
end

-- M19 EQUIP: the splat, the label rolls to EQUIPPED as it darkens, the cards' subtitles follow, all at once
-- (optimistic); actions.Equip asks the server; Feedback("EquipRefused") rolls it back. EQUIPPED takes no press.
function Binder._equipPress(self: any): boolean
	local P = self._p
	local pop = self._pop
	local card = self:_popCard()
	local b = if P.Equip ~= nil then self._btn[P.Equip] else nil
	if b == nil or not pop.Open or card == nil or not b.Shown or (card.Kind ~= "Skin" and card.Kind ~= "Title") then
		return false
	end
	if card.Equipped == true or b.IsDark then
		return false -- EQUIPPED is a state, not a button
	end
	local action = self._actions.Equip
	b.PressAt = self._k.t
	self:_inkDo("Press", P.Equip, b.Color)
	if type(action) ~= "function" then
		self:_fxDo("Soon", P.Equip)
		return true
	end
	-- the one it replaces (the same gun's skin / the worn title), for a refusal's rollback
	local prev: any = nil
	for _, c in self._list do
		if c.Kind == card.Kind and c.Equipped == true and c.Key ~= card.Key and (card.Kind == "Title" or c.ItemId == card.ItemId) then
			prev = c.Key
		end
	end
	self._equip = { Key = card.Key, Kind = card.Kind, Id = card.Id, ItemId = card.ItemId, Prev = prev, At = self._k.t, Confirmed = false }
	self:_applyModel()
	self:_rewords()
	self:_equipLook(true)
	safeCall(action, card.Kind, if card.Kind == "Skin" then (card.SkinId or card.Id) else card.Id)
	return true
end

-- EQUIP / EQUIPPED on the open pop-up follows its card: the label rolls, the button darkens (or back)
function Binder._equipLook(self: any, animate: boolean)
	local P = self._p
	local card = self:_popCard()
	local b = if P.Equip ~= nil then self._btn[P.Equip] else nil
	if b == nil or card == nil or (card.Kind ~= "Skin" and card.Kind ~= "Title") then
		return
	end
	local worn = card.Equipped == true
	if worn == b.IsDark then
		return
	end
	b.IsDark = worn
	local EQ = PT().Equip
	local from = if worn then "EQUIP" else "EQUIPPED"
	local to = if worn then "EQUIPPED" else "EQUIP"
	if animate and b.Label ~= nil then
		self:_fxDo("Roll", b.Label, from, to)
	end
	setText(b.Label, to)
	if animate then
		b.Dark:to(if worn then 1 else 0, if worn then EQ.Darken else EQ.Undo)
	else
		b.Dark:set(if worn then 1 else 0)
	end
	if worn then
		b.Sel:to(0, T.Select.TurnBack)
		b.Hov:to(0, T.Select.TurnBack)
	end
	self:_btnLook(b)
	if self._pad ~= nil and self._pop.Open then
		self:_padPopup(false)
	end
end

-- "+" (coins / gems) and the empty state's SHOP: the Shop at its packs (D22); a missing action = "Soon!"
function Binder._shopPress(self: any, b: any, where: string): boolean
	if self._closing then
		return false
	end
	b.PressAt = self._k.t
	self:_inkDo("Press", b.Obj, b.Color)
	local action = self._actions.Shop
	if type(action) == "function" then
		safeCall(action, where)
	else
		self:_fxDo("Soon", b.Obj)
	end
	return true
end

-- a pager arrow: M3 + its pink splat CENTRED on the square (I11: lands, holds 0.35, dries), then the turn (M16)
function Binder._arrowClick(self: any, dir: number): boolean
	local a = self._arrows[if dir > 0 then 2 else 1]
	if a == nil or not a.On or self._pop.Open or self._closing then
		return false
	end
	a.PressAt = self._k.t
	local splat = a.Splat
	if splat ~= nil then
		local SPL = PT().Arrow.Splat or {}
		self:_inkDo("Stamp", splat, { Drops = SPL.Drops or 6, Color = a.Color })
		a.SplatSeq = (a.SplatSeq or 0) + 1
		local seq = a.SplatSeq
		self:_at(SPL.Hold or T.Press.Hold, function()
			if a.SplatSeq == seq then
				self:_inkDo("Dry", splat, { Time = T.Press.Dry.Time, Style = T.Press.Dry.Style, Dir = T.Press.Dry.Dir, To = 0.85 })
			end
		end)
	end
	return self:_turn(dir, "click")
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

function Binder._touchPress(self: any, b: any)
	b.TouchAt = self._k.t
	b.PressAt = self._k.t
end

-- M6 on the pop-up's buttons (turn, halftone, +5 %); M2-style grow on BACK / X / "+" / SHOP / the arrows. No ink.
function Binder._btnLook(self: any, b: any)
	local pointer = (b.Hover and self._inputKind ~= "Touch") or (b.Focus and self._inputKind == "Gamepad")
	local sel = 0
	if b.Kind == "Contents" then
		sel = if (pointer or self._pop.ListOn) and b.Shown then 1 else 0
	elseif b.Kind == "Open" or b.Kind == "Equip" then
		sel = if pointer and b.Shown and not b.IsDark then 1 else 0
	elseif b.Kind == "Inspect" then
		sel = if (pointer or self._pop.PreviewUntil ~= nil) and b.Shown then 1 else 0
	end
	local hov = if pointer and not (b.Kind == "Equip" and b.IsDark) then 1 else 0
	if b.Sel.B ~= sel then
		b.Sel:to(sel, if sel == 1 then T.Select.Turn else T.Select.TurnBack)
	end
	if b.Hov.B ~= hov then
		local grow = if b.Kind == "Arrow" then PT().Arrow.Hover else T.Select.Grow
		b.Hov:to(hov, if hov == 1 then grow else T.Select.TurnBack)
	end
end

------------------------------------------------------------------------------------------------
-- BACK (M13) and the pad (D27)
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
	-- this page's cards fold up bottom-first, then UiScreens fades the screen (its transition owns transparency)
	local n = 0
	local sp = T.CloseScreen.CardFold
	local page = self:_curPage()
	for i = #self._order, 1, -1 do
		local rec = self._cards[self._order[i]]
		if rec ~= nil and rec.Page == page then
			local delay = (sp.Stagger or 0.02) * n
			rec.A:to(0, sp, delay)
			rec.DY:to(sp.To, sp, delay)
			n += 1
		end
	end
	local d = (sp.Stagger or 0.02) * n + (T.CloseScreen.AllAfter or 0.04)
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

-- Esc / B / Backspace from LobbyController once its CloseCard found no card open: M13 plays and the binder goes Back
-- itself when the fold ends. true = handled; false = not shown (LobbyController goes Back).
function Binder.HandleBack(self: any): boolean
	if self._closing then
		return true
	end
	if not self:_shown() then
		return false
	end
	return self:_back()
end

-- the shown page's cards, in slot order (the pad's grid, D27)
function Binder._pageCards(self: any, page: number): { any }
	local out = {}
	for _, key in self._order do
		local rec = self._cards[key]
		if rec ~= nil and not rec.Leaving and rec.Page == page then
			table.insert(out, rec)
		end
	end
	table.sort(out, function(a: any, b: any): boolean
		return a.Slot < b.Slot
	end)
	return out
end

function Binder._padGrid(self: any)
	local pad = self._pad
	if pad == nil or self._geo == nil then
		return
	end
	local list = {}
	for _, rec in self:_pageCards(self:_curPage()) do
		table.insert(list, rec.Btn)
	end
	local opts: any = nil
	if self:_pageCount() >= 2 then
		opts = {
			OnEdge = function(dir: number, row: number, _col: number): any
				return self:_padEdge(dir, row)
			end,
			Glide = PT().RingTurn.Time,
		}
	end
	self:_call(pad, "Grid", list, self._geo.Cols, opts)
	self:_padKeep(nil)
end

-- ▶ from a row's last card / ◀ from its first: the page turns and the ring lands on the same row's first / last card
-- of the new page (or its last card when that row is empty), riding the slide (M15)
function Binder._padEdge(self: any, dir: number, row: number): any
	if not self:_turn(dir, "pad") then
		return nil
	end
	local cols = self._geo.Cols
	local cards = self:_pageCards(self:_curPage())
	local want: any = nil
	for _, rec in cards do
		local r = rec.J // cols
		if r == row then
			if dir > 0 then
				want = want or rec
			else
				want = rec
			end
		end
	end
	want = want or cards[#cards]
	if want ~= nil then
		self:_padKeep(want.Btn)
	end
	return if want ~= nil then want.Btn else nil
end

-- Roblox's selection skips a card that is not Visible, and a turn hands the pad the next page's cards while they are
-- still off to the side (fade 0): the card the pad focuses is kept Visible (fully transparent until it slides in, so
-- nothing shows and a click on it is refused: Fade < 0.5) for the turn and selected now, so the selection never stays
-- behind on the pad's edge frame (A did nothing) or on a card that hides (which cleared it and the ring)
function Binder._padKeep(self: any, want: any?)
	local pad = self._pad
	if pad == nil or self._inputKind ~= "Gamepad" then
		return
	end
	local obj = want
	if obj == nil then
		local info = self:_call(pad, "Inspect")
		obj = if type(info) == "table" then info.FocusObject else nil
	end
	if typeof(obj) ~= "Instance" or obj.Parent ~= self._p.Band or obj.Visible then
		return
	end
	self._padHold = obj
	obj.Visible = true
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) written here, not in _applyCards: that card's change
	-- check starts over, so its next pass writes it again
	for _, rec in self._cards do
		if rec.Btn == obj then
			rec.Memo = nil
		end
	end
	self:_call(pad, "Focus", obj, PT().RingTurn.Time)
end

function Binder._padPopup(self: any, focus: boolean)
	local pad = self._pad
	if pad == nil then
		return
	end
	local P = self._p
	local row = {}
	local first: any = nil
	local contents = if P.Contents ~= nil then self._btn[P.Contents] else nil
	if contents ~= nil and contents.Shown then
		table.insert(row, contents.Obj)
	end
	for _, b in self._openBtns do
		if b.Shown then
			table.insert(row, b.Obj)
			first = first or b.Obj
		end
	end
	local inspect = if P.Inspect ~= nil then self._btn[P.Inspect] else nil
	local equip = if P.Equip ~= nil then self._btn[P.Equip] else nil
	local x: any = nil
	if inspect ~= nil and inspect.Shown then
		table.insert(row, inspect.Obj)
		x = inspect.Obj
	end
	if equip ~= nil and equip.Shown then
		table.insert(row, equip.Obj)
		-- D27: the ring on EQUIP (on INSPECT / PREVIEW when it is already worn)
		first = first or (if equip.IsDark then (if x ~= nil then x else equip.Obj) else equip.Obj)
	end
	local rec = if self._pop.Key ~= nil then self._cards[self._pop.Key] else nil
	local card = if rec ~= nil then rec.Btn else nil
	local opts: any = { Card = card, X = x, OnX = function(btn: any)
		self:_padX(btn)
	end }
	if focus then
		opts.Focus = first or row[1]
	end
	self:_call(pad, "Popup", row, opts)
end

-- the pad's X (CONTRACT §4.5): INSPECT / PREVIEW on a skin / title pop-up; CONTENTS when it is back on
function Binder._padX(self: any, btn: any)
	local P = self._p
	if btn ~= nil and btn == P.Contents then
		self:_contents()
	else
		self:_inspectPress()
	end
end

-- the pad's focus moved (gamepad): M2 on a card, M6 on a pop-up button
function Binder._padFocus(self: any, obj: any, kind: string, _index: number?)
	for _, rec in self._cards do
		local on = kind == "Card" and rec.Btn == obj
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
end

------------------------------------------------------------------------------------------------
-- Entrances: M1 (a fresh open, page 1: D14) and M10 (back from the crate frame)
------------------------------------------------------------------------------------------------

function Binder._startOpen(self: any)
	local t = self._k.t
	self._moment = "Open"
	self._momentAt = t
	self._closing = false
	self._holdCounts = false
	self:_popHideNow()
	self:_sync("Open")
	-- D14: page 1 on every open
	self._target = 0
	self._pos:set(0)
	self._targetN = self:_pageCount()
	self._padHold = nil
	self._dragX = 0
	self._swipe = nil
	self:_layout()
	local O = PT().Open
	for _, key in self._order do
		local rec = self._cards[key]
		if rec ~= nil then
			rec.S:set(1)
			rec.Hover, rec.Focus = false, false
			rec.Hov:set(0)
			rec.Lift:set(0)
			rec.Sel:set(0)
			rec.SelS:set(1)
			rec.SelOn = false
			rec.PressAt = -1e9
			rec.Dried = false
			local counted = rec.Count ~= nil and rec.Count.Visible
			if rec.Page == 0 then
				-- the shown page drops in slot by slot, 35 ms apart; each count splat stamps in as its card lands (I2)
				local d = Motion.start(O.CardFade, (rec.J or 0) + 1)
				rec.A:set(0)
				rec.DY:set(O.CardDrop.From)
				rec.A:to(1, O.CardFade, d - (O.CardFade.Delay or 0))
				rec.DY:to(0, O.CardDrop, d - (O.CardDrop.Delay or 0))
				rec.CntA:set(0)
				rec.CntS:set(O.CountPop.From)
				rec.CntA:to(1, O.CountFade, d + (O.CountFade.After or 0.10))
				rec.CntS:to(1, O.CountPop, d + (O.CountPop.After or 0.10))
				if rec.CountSplat ~= nil and counted then
					rec.CountSplat.Visible = false
					self:_inkDo("Stamp", rec.CountSplat, { Delay = d + (O.CountSplat.After or 0.08), Drops = 0 })
				end
			else
				-- the other pages wait at rest, out of view
				rec.A:set(1)
				rec.DY:set(0)
				rec.CntA:set(1)
				rec.CntS:set(1)
				if rec.CountSplat ~= nil then
					rec.CountSplat.Visible = counted
				end
			end
		end
	end
	-- coins, gems, BACK, the pager, the empty state
	for i, key in { "Coins", "Gems" } do
		local g = self._g[key]
		g.A:set(0)
		g.DY:set(O.CurDrop.From)
		g.A:to(1, O.CurFade, (O.CurFade.Stagger or 0.05) * (i - 1))
		g.DY:to(0, O.CurDrop, (O.CurDrop.Stagger or 0.05) * (i - 1))
	end
	local back = self._g.Back
	back.A:set(0)
	back.DX:set(O.BackSlide.From)
	back.A:to(1, O.BackFade)
	back.DX:to(0, O.BackSlide)
	local pager = self._g.Pager
	pager.A:set(0)
	pager.DY:set((O.PagerRise and O.PagerRise.From) or 18)
	pager.A:to(1, O.PagerFade or O.BackFade)
	pager.DY:to(0, O.PagerRise or O.BackSlide)
	local empty = self._g.Empty
	empty.On = false
	self:_emptyLook(true)
	self._boardS:set(1)
	-- the ring starts on page 1's first card (D27)
	if self._pad ~= nil and self._inputKind == "Gamepad" then
		local first = self:_call(self._pad, "Default")
		if first ~= nil then
			self:_call(self._pad, "Focus", first)
		end
	end
	self:_applyAll(true)
end

function Binder._startReturn(self: any, key: string)
	local t = self._k.t
	self._moment = "Return"
	self._momentAt = t
	self._closing = false
	self._dragX = 0
	self._swipe = nil
	-- the screen as it was: no drop-in, the pop-up at rest on that crate (D11 / D18); UiScreens' fade brings it in
	for _, rec in self._cards do
		if not rec.Leaving then
			rec.A:set(1)
			rec.DY:set(0)
			rec.S:set(1)
			rec.CntA:set(1)
			rec.CntS:set(1)
			if rec.CountSplat ~= nil and not rec.Dried and rec.Count ~= nil and rec.Count.Visible then
				rec.CountSplat.Visible = true
			end
		end
	end
	for _, name in { "Coins", "Gems", "Empty", "Pager" } do
		local g = self._g[name]
		g.A:set(if name == "Empty" and not g.On then 0 else 1)
		g.DY:set(0)
	end
	self._g.Back.A:set(1)
	self._g.Back.DX:set(0)
	-- the strip under the page count as it is now (a page may have closed while the crate frame was up), then that
	-- card's page
	self:_normTarget(self._targetN)
	local n = self:_pageCount()
	if self._target > n - 1 then
		self._target = n - 1
		self._pos:set(self._target)
		self._targetN = n
	end
	local rec = self._cards[key]
	if rec ~= nil then
		if rec.Page ~= self:_curPage() then
			self:_goPage(rec.Page + 1, true)
		end
		self:_popOpenNow(key)
	end
	-- the board settles 0.985 -> 1 (position / scale only: the fade is UiScreens')
	self._boardS:set(T.Return.Scale.From)
	self._boardS:to(1, T.Return.Scale)
	-- +0.25: the counts roll, the buttons re-lay, a refund counts up (+0.10); a stack that ran out leaves (M11); +0.40
	-- the pager follows a page that opened (M20). Until then a SetState only updates the data.
	self._holdCounts = true
	self:_at(T.Return.CountsAt, function()
		self._holdCounts = false
		if self._moment ~= "Return" then
			return
		end
		self:_sync("Return")
	end)
	self:_at(PT().Count.ReturnAfter or 0.40, function()
		if self._moment == "Return" then
			self:_refreshPages(0)
		end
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
	self:_bindWheel(true)
end

function Binder.PunchCount(self: any, itemId: string)
	if self._destroyed then
		return
	end
	local entrance = self._entrance
	if entrance ~= nil then
		entrance.Punch = keyIn(self._cards, itemId) or itemId -- the return (M10): the next Step plays it
		return
	end
	if self._entered then
		self:_sync("Live")
	end
end

function Binder.Throw(self: any, _itemId: string): number
	-- an opening was accepted: the crate frame takes over; the button keeps its splat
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
		if use == nil or (use.Id ~= itemId and "Use:" .. use.Id ~= itemId) then
			return
		end
		use.Done += 1
		if use.Done >= use.N then
			self._use = nil
			self:_free(use.Button, false)
			self:_usedNotice(use.Id, use.N)
		else
			-- the next call: at once for the first UseBurst, then UseGap s apart (the server's own limit, Remotes)
			local now = self._k.t
			use.NextAt = if use.Sent >= InventoryScreenPages.UseBurst then math.max(now, use.LastAt + InventoryScreenPages.UseGap) else now
		end
	elseif kind == "Equipped" then
		local eq = self._equip
		if eq ~= nil and (itemId == nil or itemId == eq.Key or itemId == eq.Id) then
			-- the server said yes: the look stays; the state takes over as soon as it says the same
			eq.Confirmed = true
			self:_applyModel()
		end
	elseif kind == "EquipRefused" then
		local eq = self._equip
		if eq ~= nil and (itemId == nil or itemId == eq.Key or itemId == eq.Id) then
			self._equip = nil
			self:_applyModel()
			self:_rewords()
			self:_equipLook(true)
			local P = self._p
			local b = if P.Equip ~= nil then self._btn[P.Equip] else nil
			if b ~= nil and self._pop.Open and self._pop.Key == eq.Key then
				self:_deny(b, text or "Couldn't equip it. Try again.")
			elseif text ~= nil and self._pop.Open then
				self:_notice(text)
			end
		end
	elseif kind == "InspectRefused" then
		-- the try-out room could not open: INSPECT denies and says why (nothing to roll back)
		local P = self._p
		local b = if P.Inspect ~= nil then self._btn[P.Inspect] else nil
		if b ~= nil and self._pop.Open then
			self:_deny(b, text or "Couldn't open the try-out room. Try again.")
		elseif text ~= nil and self._pop.Open then
			self:_notice(text)
		end
	elseif kind == "ShopRefused" then
		-- the Shop could not open there: "Soon!" on the button that asked
		local P = self._p
		local obj = if itemId == "Coins" then P.Coins.Plus elseif self._g.Empty.On and P.Shop ~= nil then P.Shop else P.Gems.Plus
		if obj ~= nil then
			self:_fxDo("Soon", obj)
		end
	end
end

function Binder._usedNotice(self: any, itemId: string, n: number)
	local item = self._stacks[itemId]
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

-- a card's pop-up by its key ("Crate:KoiCrate", "Skin:<SkinId>") or a stack's id ("KoiCrate"); its page shows first
function Binder.OpenCard(self: any, itemId: string): boolean
	if self._destroyed then
		return false
	end
	local key = keyIn(self._cards, itemId)
	local rec = if key ~= nil then self._cards[key] else nil
	if key == nil or rec == nil or rec.Gone or rec.Leaving then
		return false
	end
	if self._entrance ~= nil then
		-- PlayEntrance + OpenCard in one frame (back from the try-out room): the entrance comes back on this card's
		-- page with its pop-up at rest, as the return from the crate frame does (M10)
		self._entrance.Open = key
		return true
	end
	if self._pop.Open and self._pop.Key == key then
		return true
	end
	if self._pop.Open then
		self:_popHideNow()
	end
	if rec.Page ~= self:_curPage() then
		self:_goPage(rec.Page + 1, true)
	end
	return self:_popOpen(key, self._entered)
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
	return if self._pop.Open then self._pop.Key else nil
end

function Binder.SetTab(_self: any, _tab: any) end

-- Q / E, LB / RB (InputRouting -> LobbyController -> InventoryController:CycleTab): a page turn (M16, D13)
function Binder.CycleTab(self: any, direction: number)
	if self._destroyed or self._pop.Open or self._closing then
		return
	end
	self:_turn(if direction < 0 then -1 else 1, "key")
end

function Binder.TurnPage(self: any, direction: number): boolean
	if self._destroyed or self._pop.Open or self._closing then
		return false
	end
	return self:_turn(if direction < 0 then -1 else 1, "key")
end

function Binder.GoPage(self: any, page: number, now: boolean?): boolean
	if self._destroyed then
		return false
	end
	return self:_goPage(page, now)
end

function Binder.Page(self: any): number
	return self:_curPage() + 1
end

function Binder.PageCount(self: any): number
	return self:_pageCount()
end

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

-- test hook (specs, previews): lay out as if the screen were `size` GUI px (nil = the gui's own size)
function Binder.SetViewport(self: any, size: Vector2?)
	self._viewportOverride = if typeof(size) == "Vector2" and size.X > 1 and size.Y > 1 then size else nil
	self:Refit()
end

function Binder.GetDefault(self: any): GuiObject?
	local P = self._p
	if self._pop.Open then
		for _, b in self._openBtns do
			if b.Shown then
				return b.Obj
			end
		end
		local equip = if P.Equip ~= nil then self._btn[P.Equip] else nil
		local inspect = if P.Inspect ~= nil then self._btn[P.Inspect] else nil
		if equip ~= nil and equip.Shown and not equip.IsDark then
			return equip.Obj
		elseif inspect ~= nil and inspect.Shown then
			return inspect.Obj
		end
		return P.Close
	end
	if self._pad ~= nil then
		local d = self:_call(self._pad, "Default")
		if d ~= nil then
			return d
		end
	end
	local cards = self:_pageCards(self:_curPage())
	if cards[1] ~= nil then
		return cards[1].Btn
	end
	if P.Shop ~= nil and self._g.Empty.On then
		return P.Shop
	end
	return P.Back
end

function Binder.Reset(self: any)
	if self._destroyed then
		return
	end
	-- the screen is going away (UiScreens' fade-out has just started): keep the look until it is over
	self._entered = false
	self._entrance = nil
	self._resetPending = true
	self:_bindWheel(false)
	if not self:_shown() or not self:_fadeRunning() then
		self:_applyReset()
	end
end

-- after the fade-out: the request waits end, every look back at rest, the pop-up kept on its card for the return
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
	self._swipe = nil
	self._dragX = 0
	self._padHold = nil
	self:_normTarget(self._targetN)
	self._pos:set(self._target)
	local pop = self._pop
	if pop.Closing then
		self:_popHideNow()
	end
	for _, rec in self._cards do
		rec.Hover, rec.Focus = false, false
		rec.PressAt = -1e9
		rec.Hov:set(0)
		rec.Lift:set(0)
		-- its scheduled leave went with `_after`: the return (M10) rolls a stack that is still out away again
		rec.RunOut = false
		rec.RunSeq += 1
		local keep = pop.Open and pop.Key == rec.Key
		rec.SelOn = keep
		rec.Sel:set(if keep then 1 else 0)
		rec.SelS:set(1)
		rec.RollSeq += 1
		rec.Roll:set(0)
		if rec.LabelA ~= nil then
			setText(rec.LabelA, countText(rec.Shown or 0))
		end
		if rec.LabelB ~= nil then
			setText(rec.LabelB, "")
		end
		if rec.Leaving then
			self._cards[rec.Key] = nil
			self:_killCard(rec)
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
		if b.Kind == "Arrow" then
			b.Light:set(0)
		end
	end
	if pop.Open then
		-- back to the card's view at rest (the return shows its count roll there)
		pop.ListOn = false
		pop.PreviewUntil = nil
		pop.PreviewS:set(1)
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
		for _, b in self._btn do
			if b.Kind == "Open" or b.Kind == "Inspect" or b.Kind == "Equip" or b.Kind == "Contents" then
				b.A:set(if b.Shown then 1 else 0)
				b.S:set(1)
			end
		end
		self:_popLive(self:_popCard())
	end
	pop.NoticeA:set(0)
	pop.NoticeUntil = -1e9
	local pager = self._g.Pager
	pager.A:set(1)
	pager.DY:set(0)
	self._roll.Seq += 1
	self._roll.R:set(0)
	setText(self._p.PageA, self._roll.Text)
	if self._p.PageB ~= nil then
		setText(self._p.PageB, "")
	end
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
		local punch = entrance.Punch or entrance.Open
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
			local item = self._stacks[use.Id]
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
	-- an EQUIP that never got its answer: the state decides again
	local eq = self._equip
	if eq ~= nil and t - eq.At > InventoryScreenPages.EquipWait then
		self._equip = nil
		self:_applyModel()
		self:_rewords()
		self:_equipLook(true)
	end
	-- the notice line fades after its time; a closed pop-up hides; PREVIEW ends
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
			pop.Key = nil
			self:_popLive(nil)
		end
	end
	if pop.PreviewUntil ~= nil and t >= pop.PreviewUntil then
		pop.PreviewUntil = nil
		if pop.Open then
			self:_popLive(self:_popCard())
		end
		local inspect = if self._p.Inspect ~= nil then self._btn[self._p.Inspect] else nil
		if inspect ~= nil then
			self:_btnLook(inspect)
		end
	end
	self:_updateLive()
	self:_checkShine()
	-- a fade that just ended may have written back old values: everything once more
	local fading = self:_fadeRunning()
	local force = self._fading and not fading
	self._fading = fading
	self:_applyAll(force)
	if self._padHold ~= nil and not self:_stripMoving() then
		self._padHold = nil -- the turn is over: the card shows by itself now (or was turned away from)
	end
	self:_stepTitles(d)
	self:_fxDo("Step", d)
	if self._pad ~= nil then
		self:_call(self._pad, "Step", d)
	end
	self:_inkDo("Step", d)
end

-- titles draw only while their card shows (D23), their pop-up's while it shows
function Binder._stepTitles(self: any, d: number)
	local t = self._k.t
	for _, rec in self._cards do
		local live = rec.Live
		if live ~= nil and live.Kind == "Title" and live.Obj ~= nil then
			local vis = rec.Btn.Visible and rec.Alpha > 0.5
			pcall(live.Obj.Step, live.Obj, if vis then t - live.Born else -1, d, if vis then "Full" else "Off")
		end
	end
	local pl = self._pop.Live
	if pl ~= nil and pl.Kind == "Title" and pl.Obj ~= nil then
		local vis = self._p.Popup.Visible and self._pop.A.V > 0.3
		pcall(pl.Obj.Step, pl.Obj, if vis then t - pl.Born else -1, d, if vis then "Full" else "Off")
	end
end

-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the currency groups _applyAll walks every frame (one table)
local CURRENCIES = table.freeze({ "Coins", "Gems" })

-- writes every look of the current values (`force`: every transparency too, not just the changed ones)
function Binder._applyAll(self: any, force: boolean?)
	local t = self._k.t
	local P = self._p
	local geo = self._geo
	if geo == nil then
		return
	end
	local W, H = geo.W, geo.H
	local bs = (geo.BoardScale or 1) * self._boardS.V
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) on change only: this binder is the Board's only Size
	-- writer (a layout writes it too, under a new geo, so it is written here again then); `force` writes as before
	if force or self._boardMemo ~= bs or self._boardGeo ~= geo then
		setProp(P.Board, "Size", UDim2.fromScale(bs, bs))
		self._boardMemo, self._boardGeo = bs, geo
	end
	-- a forced re-write waits while UiScreens fades the screen (it would flash full strength for a frame)
	if force and self:_fadeRunning() then
		force = false
		self._fading = true
	end
	self:_applyCards(t, force)
	self:_applyWells(force)
	-- BACK, coins, gems, the empty state (M1)
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) their Positions through _restPos (on change only)
	local back = self._g.Back
	local backRest = rest(self, P.Back)
	local leftW = if self._leftBox ~= nil then math.max(self._leftBox.W, 1) else W
	self:_restPos(P.Back, backRest, back.DX.V / leftW, 0, false, force)
	fade(self._backParts, back.A.V, force)
	self:_applyButton(back, t, 1, force)
	local rightH = if self._rightBox ~= nil then math.max(self._rightBox.H, 1) else H
	for _, key in CURRENCIES do
		local g = self._g[key]
		local r = rest(self, g.Frame)
		self:_restPos(g.Frame, r, 0, g.DY.V / rightH, false, force)
		fade(g.Parts, g.A.V, force)
	end
	for _, b in self._btn do
		if b.Kind == "Plus" or b.Kind == "Shop" then
			self:_applyButton(b, t, 1, force)
		end
	end
	local empty = self._g.Empty
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) its Visible written on change only (this binder is
	-- its only writer) and not read back (it is the value just written)
	local emptyOn = empty.On or empty.A.V > 0.001
	if force or self._emptyMemo ~= emptyOn then
		setVisible(P.Empty, emptyOn)
		self._emptyMemo = emptyOn
	end
	if emptyOn then
		local r = rest(self, P.Empty)
		self:_restPos(P.Empty, r, 0, empty.DY.V / H, false, force)
		fade(empty.Parts, empty.A.V, force)
	end
	self:_applyPager(t, force)
	self:_applyPop(t, force)
end

-- a transparency this binder owns outright (not in a captured parts list): written only when its own value changes,
-- like fade(), so a UiScreens fade that owns the live value meanwhile is not undone every frame (`force` after it)
function Binder._ownT(self: any, obj: any, prop: string, v: number, force: boolean?)
	local last = self._tcache[obj]
	if force or last == nil or math.abs(last - v) > 1e-4 then
		self._tcache[obj] = v
		obj[prop] = v
	end
end

-- the screen's own fade (UiScreens.Transitions) while one runs, else 1: for what Transitions does not capture (a skin's
-- ViewportFrame), so the guns fade with the screen instead of popping (M9 / M10)
function Binder._screenVis(self: any): number
	if not self._fading or Transitions == nil or type(Transitions.GetVisibility) ~= "function" then
		return 1
	end
	local ok, v = pcall(Transitions.GetVisibility, self.Gui)
	return if ok and type(v) == "number" then clamp01(v) else 1
end

-- the shine band (M21 once for a NEW card, M22 every 2 s on a Legendary card)
-- (2026-11-13, round 4 perf, audit client_ui_meta#14) one step for both of _applyCards' paths; a band off
-- at its last step and off again is not stepped (CardShine.step would only hide it again; only it shows a card's band)
function Binder._cardShine(self: any, rec: any, t: number, a: number, shine: any, force: boolean?)
	if rec.Band == nil then
		return
	end
	local since: number? = nil
	local once = t - rec.ShineAt
	if once >= 0 and once < (shine.Time or 0.8) then
		since = once
	elseif rec.Rarity == "Legendary" then
		since = t + rec.Phase
	end
	-- (off while UiScreens fades the screen: a moving band would be re-written over the fade every frame)
	local on = since ~= nil and a > 0.01 and not self._fading
	if on or force or rec.ShineOn ~= false then
		local ok = pcall(CardShine.step, rec.Band, since or 0, on)
		rec.ShineOn = if ok then on else nil
	end
	if on then
		self:_ownT(rec.Band, "BackgroundTransparency", 1 - (shine.Alpha or 0.9) * a, force)
	end
end

function Binder._applyCards(self: any, t: number, force: boolean?)
	local geo = self._geo
	local W, H = geo.W, geo.H
	local pitch = geo.Pitch
	local cw, ch = geo.CW, geo.CH
	local px = self:_px()
	local screenVis = self:_screenVis()
	local shine = PT().Shine
	local grow = (PT().Hover.Grow.Peak or 1.04) - 1
	local liftTo = PT().Hover.Lift.To or -8
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) each page's place on the strip once a frame, not
	-- once a card (nothing below moves the strip)
	local rels = self._relMemo
	table.clear(rels)
	for _, rec in self._cards do
		local rel = rels[rec.Page]
		if rel == nil then
			rel = self:_relOf(rec.Page)
			rels[rec.Page] = rel
		end
		local cx = rel * pitch + rec.X.V
		local cy = rec.Y.V + rec.DY.V
		rec.LastX = cx -- where it shows (a re-flow across pages starts from here)
		local f = self:_fadeX(cx + cw / 2)
		local a = clamp01(rec.A.V) * f
		rec.Fade = f
		rec.Alpha = a
		local vis = a > 0.002 or rec.Btn == self._padHold
		-- (2026-11-13, round 4 perf, audit client_ui_meta#14) write on change: what every write below reads, as
		-- at this card's last write (rec.Memo, kept at the end); all the same, no force = each write would be a no-op
		-- (this binder is the only writer of what it writes on its own card clones, and the transparencies write on
		-- change already), so only the shine band steps
		local s = if vis then rec.S.V * (1 + grow * rec.Hov.V) * pressScale(t - rec.PressAt, T.Press.CardTo) else 0
		local liftV = if vis then liftTo * rec.Lift.V else 0
		local bump = if vis then popAt(T.Arrive.Bump, t - rec.BumpAt) else 0
		local m = rec.Memo
		local same = not force and m ~= nil and m.Vis == vis
		if same and vis then
			same = m.Geo == geo and m.X == cx and m.Y == cy and m.S == s and m.Lift == liftV and m.A == a
				and m.Sel == rec.Sel.V and m.SelS == rec.SelS.V and m.Count == rec.CountVis and m.CntA == rec.CntA.V
				and m.Roll == rec.Roll.V and m.CntS == rec.CntS.V and m.Dried == rec.Dried and m.Bump == bump
				and m.Live == rec.Live and m.Screen == screenVis and m.Px == px
		end
		if same then
			if vis then
				self:_cardShine(rec, t, a, shine, force)
			end
			continue
		end
		setVisible(rec.Btn, vis)
		if vis then
			setProp(rec.Btn, "Position", UDim2.fromScale((cx + cw / 2) / W, (cy + ch / 2) / H))
			setProp(rec.Btn, "Size", UDim2.fromScale(cw / W, ch / H))
			if rec.Pose ~= nil then
				setProp(rec.Pose, "Scale", math.max(0, s))
			end
			local lift = UDim2.fromScale(0, liftV / CARD_H)
			if rec.Item ~= nil and rec.ItemRest ~= nil then
				setProp(rec.Item, "Position", rec.ItemRest + lift)
			end
			if rec.Wide ~= nil and rec.WideRest ~= nil then
				setProp(rec.Wide, "Position", rec.WideRest + lift)
			end
			fade(rec.BodyParts, a, force)
			-- the Selected picture (M2: it pops up)
			if rec.Selected ~= nil then
				local sv = clamp01(rec.Sel.V)
				setVisible(rec.Selected, sv > 0.001)
				if sv > 0.001 then
					self:_ownT(rec.Selected, "ImageTransparency", 1 - sv * a, force)
					if rec.SelPose ~= nil then
						setProp(rec.SelPose, "Scale", math.max(0, rec.SelS.V))
					end
				end
			end
			-- the count (D5): its two labels roll (E6), its splat bumps (M12)
			if rec.Count ~= nil and rec.Count.Visible then
				local ca = a * clamp01(rec.CntA.V)
				local r = clamp01(rec.Roll.V)
				fade(rec.LabelParts, ca * (1 - r), force)
				fade(rec.LabelBParts, ca * r, force)
				if rec.LabelA ~= nil and rec.LabelARest ~= nil then
					setProp(rec.LabelA, "Position", rec.LabelARest - UDim2.fromScale(0, r * CARD_ROLL))
				end
				if rec.LabelB ~= nil and rec.LabelBRest ~= nil then
					setProp(rec.LabelB, "Position", rec.LabelBRest + UDim2.fromScale(0, (1 - r) * CARD_ROLL))
				end
				if rec.Clip ~= nil and rec.ClipRest ~= nil then
					local cs = rec.CntS.V
					local cr = rec.ClipRest
					setProp(rec.Clip, "Size", UDim2.new(cr.X.Scale * cs, cr.X.Offset * cs, cr.Y.Scale * cs, cr.Y.Offset * cs))
				end
				if not rec.Dried then
					fade(rec.SplatParts, a, force)
				end
				if rec.CountSplat ~= nil and rec.SplatRest ~= nil then
					local b = 1 + popAt(T.Arrive.Bump, t - rec.BumpAt)
					local sr = rec.SplatRest
					setProp(rec.CountSplat, "Size", UDim2.new(sr.X.Scale * b, sr.X.Offset * b, sr.Y.Scale * b, sr.Y.Offset * b))
				end
			end
			-- the shine band (M21 once for a NEW card, M22 every 2 s on a Legendary card)
			-- (2026-11-13, round 4 perf, audit client_ui_meta#14) one method for both paths
			self:_cardShine(rec, t, a, shine, force)
			-- the live art fades with its card (a title shows from half way, D23)
			local live = rec.Live
			if live ~= nil then
				if live.Kind == "Skin" and live.Obj ~= nil then
					self:_ownT(live.Obj, "ImageTransparency", 1 - a * screenVis, force)
				elseif live.Kind == "Title" and live.Fit ~= nil then
					setProp(live.Fit, "Scale", geo.K * (if px > 0 then px else 1))
				end
			end
		end
		-- (2026-11-13, round 4 perf, audit client_ui_meta#14) what this card's writes read this frame (the
		-- change check above), kept once they are done
		if m == nil then
			m = {}
			rec.Memo = m
		end
		m.Vis, m.Geo, m.X, m.Y, m.S, m.Lift, m.A = vis, geo, cx, cy, s, liftV, a
		m.Sel, m.SelS, m.Count, m.CntA = rec.Sel.V, rec.SelS.V, rec.CountVis, rec.CntA.V
		m.Roll, m.CntS, m.Dried, m.Bump = rec.Roll.V, rec.CntS.V, rec.Dried, bump
		m.Live, m.Screen, m.Px = rec.Live, screenVis, px
	end
end

function Binder._applyWells(self: any, force: boolean?)
	local geo = self._geo
	local W, H = geo.W, geo.H
	for p, list in self._wells do
		local on = p < self._wellPages
		local rel = if on then self:_relOf(p) else 0
		-- (2026-11-13, round 4 perf, audit client_ui_meta#14) a page's wells move only with its place on the
		-- strip: as at their last write and no force = every write below would be a no-op (they are this binder's own
		-- clones; their transparencies write on change already)
		local memo = self._wellMemo[list]
		if not force and memo ~= nil and memo[1] == on and memo[2] == rel and memo[3] == geo then
			continue
		end
		for _, w in list do
			local f = 0
			local x = 0
			if on then
				x = rel * geo.Pitch + w.X
				f = self:_fadeX(x + geo.CW / 2)
			end
			local vis = f > 0.003
			setVisible(w.Obj, vis)
			if vis then
				setProp(w.Obj, "Position", UDim2.fromScale((x + geo.CW / 2) / W, (w.Y + geo.CH / 2) / H))
				fade(w.Parts, f, force)
			end
		end
		if memo == nil then
			memo = {}
			self._wellMemo[list] = memo
		end
		memo[1], memo[2], memo[3] = on, rel, geo
	end
end

-- the pager (D7-D9): its parts at their 35 % look; an arrow lights to full + 6 % (hover, a key turn), pops in / out
-- (M20); the count rolls (E6); the pill bumps when the number of pages changes
function Binder._applyPager(self: any, t: number, force: boolean?)
	local P = self._p
	local g = self._g.Pager
	local pr = rest(self, P.Pager)
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the Positions here through _restPos (on change only)
	self:_restPos(P.Pager, pr, 0, g.DY.V / self._geo.H, false, force)
	local a = clamp01(g.A.V)
	local grow = (PT().Arrow.Hover.Peak or 1.06) - 1
	for _, ar in self._arrows do
		local aa = a * clamp01(ar.A.V)
		local on = aa > 0.001
		-- (2026-11-13, round 4 perf, audit client_ui_meta#14) its Visible and its Pose written on change only
		-- (this binder is their only writer); `force` writes as before
		if force or ar.VisMemo ~= on then
			setVisible(ar.Obj, on)
			ar.VisMemo = on
		end
		if on then
			local light = math.max(clamp01(ar.Hov.V), clamp01(ar.Light.V))
			local s = ar.Pop.V * (1 + grow * light) * pressScale(t - ar.PressAt, T.Press.Down.To or 0.94)
			if ar.Pose ~= nil and (force or ar.PoseS ~= s) then
				setProp(ar.Pose, "Scale", math.max(0, s))
				ar.PoseS = s
			end
			fadeLit(ar.Parts, aa, light, force)
			if ar.Glyph ~= nil then
				fade(ar.GlyphParts, aa, force)
			end
		end
	end
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the count's bump on change only (its only writer)
	local bumpS = 1 + popAt(PT().Count.PillBump, t - self._pillBumpAt)
	if force or self._countMemo ~= bumpS then
		setProp(self._countPose, "Scale", bumpS)
		self._countMemo = bumpS
	end
	fade(self._pillParts, a, force)
	local roll = self._roll
	local r = clamp01(roll.R.V)
	local ra = rest(self, P.PageA)
	self:_restPos(P.PageA, ra, 0, roll.Dir * r * PILL_ROLL, true, force)
	fade(self._pageAParts, a * (1 - r), force)
	if P.PageB ~= nil then
		local rb = rest(self, P.PageB)
		self:_restPos(P.PageB, rb, 0, roll.Dir * (1 - r) * PILL_ROLL, false, force)
		fade(self._pageBParts, a * r, force)
	end
end

-- a button's scale (press x hover grow x its own pop), turn and halftone (M3, M6); EQUIPPED's dark look (M19)
function Binder._applyButton(self: any, b: any, t: number, popA: number, force: boolean?)
	local s = b.S.V * (1 + 0.05 * b.Hov.V) * pressScale(t - b.PressAt, T.Press.Down.To or 0.94)
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) its Pose written on change only (this binder is the
	-- only writer of a button's Pose: UiFx scales its own UiFxScale); `force` writes as before
	if b.Pose ~= nil and (force or b.PoseS ~= s) then
		setProp(b.Pose, "Scale", math.max(0, s))
		b.PoseS = s
	end
	local kind = b.Kind
	if kind == "Contents" or kind == "Open" or kind == "Inspect" or kind == "Equip" then
		local dark = if kind == "Equip" then clamp01(b.Dark.V) elseif b.IsDark then 1 else 0
		local turn = (T.Select.Turn.To or -2) * b.Sel.V * (1 - dark)
		setProp(b.Obj, "Rotation", turn)
		if b.Texture ~= nil then
			local on = switch("Textures", Motion.Textures ~= false)
			local v = if on then 1 - 0.25 * clamp01(b.Sel.V) * (1 - dark) * clamp01(popA * b.A.V) else 1
			setProp(b.Texture, "ImageTransparency", v)
		end
		if kind == "Open" and b.Art ~= nil and b.DarkApplied ~= b.IsDark then
			b.DarkApplied = b.IsDark
			b.Art.ImageColor3 = if b.IsDark then C.Owned else (b.ArtColor or b.Color)
		elseif kind == "Equip" then
			if b.Art ~= nil and b.ArtColor ~= nil then
				setProp(b.Art, "ImageColor3", b.ArtColor:Lerp(pc("Equipped", Color3.fromHex("2e2e2e")), dark))
			end
			if b.Label ~= nil and b.LabelColor ~= nil then
				setProp(b.Label, "TextColor3", b.LabelColor:Lerp(EQUIPPED_TEXT, dark))
			end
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

-- (2026-11-13, round 4 perf, audit client_ui_meta#14) `obj` at its rest Position plus (`minus`: less) (sx, sy)
-- scale, written only when the rest or the offset differs from this binder's last write of it (it is the only writer
-- of the Positions this is used for; a layout re-bases a rest = a new `r`); `force` writes as before
function Binder._restPos(self: any, obj: any, r: any, sx: number, sy: number, minus: boolean, force: boolean?)
	if obj == nil then
		return
	end
	local memo = self._posMemo[obj]
	if not force and memo ~= nil and memo[1] == r and memo[2] == sx and memo[3] == sy then
		return
	end
	setProp(obj, "Position", if minus then r.P - UDim2.fromScale(sx, sy) else r.P + UDim2.fromScale(sx, sy))
	if memo == nil then
		memo = {}
		self._posMemo[obj] = memo
	end
	memo[1], memo[2], memo[3] = r, sx, sy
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
	local W, H = geo.W, geo.H
	local popRest = rest(self, P.Popup)
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) on change only (this binder is the only writer of both)
	self:_restPos(P.Popup, popRest, pop.DX.V / W, pop.DY.V / H, false, force)
	if P.PopPose ~= nil and (force or self._popPoseMemo ~= pop.S.V) then
		setProp(P.PopPose, "Scale", math.max(0, pop.S.V))
		self._popPoseMemo = pop.S.V
	end
	local a = pop.A.V
	local pw, ph = self._popPx.X, self._popPx.Y
	local k = self._boxK
	fade(self._popBody, a, force)
	local stack = pop.Kind == "Crate" or pop.Kind == "Use"
	local show = clamp01(pop.Show.V)
	local tr = rest(self, P.Title)
	-- (2026-11-13, round 4 perf, audit client_ui_meta#14) on change only (this binder is its only writer)
	self:_restPos(P.Title, tr, 0, pop.TitleDY.V * k / ph, false, force)
	fade(self._popTitle, a * pop.TitleA.V, force)
	-- the count (stacks) or the rarity line (skins, titles) rides the count line's motion
	setVisible(P.Owned, stack)
	if stack then
		local orr = rest(self, P.Owned)
		-- (2026-11-13, round 4 perf, audit client_ui_meta#14) on change only (its only writer; its Size as before)
		self:_restPos(P.Owned, orr, 0, (pop.OwnedDY.V * k + OWNED_DROP) / ph, false, force)
		local ownedPop = 1 + popAt(pop.OwnedPopSpec or T.Return.OwnedPop, t - pop.OwnedPopAt)
		setProp(P.Owned, "Size", UDim2.new(orr.S.X.Scale * ownedPop, orr.S.X.Offset, orr.S.Y.Scale * ownedPop, orr.S.Y.Offset))
		fade(self._popOwnedParts, a * pop.OwnedA.V * show, force)
	end
	if P.Rarity ~= nil then
		setVisible(P.Rarity, not stack)
		if not stack then
			local rr = rest(self, P.Rarity)
			-- (2026-11-13, round 4 perf, audit client_ui_meta#14) on change only (its only writer)
			self:_restPos(P.Rarity, rr, 0, pop.OwnedDY.V * k / ph, false, force)
			fade(self._popRarity, a * pop.OwnedA.V, force)
		end
	end
	-- the picture: a stack's (drawn to end above its count) or the live art (a skin's gun, a title)
	setVisible(P.Art, stack)
	if stack then
		local ar = rest(self, P.Art)
		local fit = pop.ArtFit or 1
		local artS = pop.ArtS.V * fit
		setProp(P.Art, "Size", UDim2.new(ar.S.X.Scale * artS, ar.S.X.Offset, ar.S.Y.Scale * artS, ar.S.Y.Offset))
		setProp(P.Art, "Position", ar.P - UDim2.new(0, 0, ar.S.Y.Scale * (1 - fit) / 2, ar.S.Y.Offset * (1 - fit) / 2))
		fade(self._popArt, a * pop.ArtA.V * show, force)
	end
	if P.ArtView ~= nil then
		setVisible(P.ArtView, not stack)
		if not stack then
			local avr = rest(self, P.ArtView)
			local s = pop.ArtS.V
			setProp(P.ArtView, "Size", UDim2.new(avr.S.X.Scale * s, avr.S.X.Offset, avr.S.Y.Scale * s, avr.S.Y.Offset))
			local live = pop.Live
			if live ~= nil then
				local la = clamp01(a * pop.ArtA.V)
				if live.Kind == "Skin" and live.Obj ~= nil then
					self:_ownT(live.Obj, "ImageTransparency", 1 - la * self:_screenVis(), force)
				elseif live.Kind == "Title" and live.Fit ~= nil then
					local px = self:_px()
					local base = (self._popK or 1) * (if px > 0 then px else 1)
					local pv = if pop.PreviewUntil ~= nil then (PT().Preview.Scale or 1.3) * pop.PreviewS.V else 1
					setProp(live.Fit, "Scale", base * pv)
				end
			end
		end
	end
	-- the odds list (Pages.Contents = true only)
	local listOn = false
	for j, row in P.Rows do
		local r = pop.Rows[j]
		local rowA = if r ~= nil and r.Used then r.A.V else 0
		if rowA > 0.001 then
			listOn = true
		end
		setVisible(row, rowA > 0.001)
		if rowA > 0.001 then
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
		fade(self._popRows[j], a * rowA, force)
	end
	if P.List ~= nil then
		setVisible(P.List, listOn)
	end
	-- the row (Box px from popupRow, x the Box's scale in the frame)
	local function placeRowBox(obj: any, x: number, box: any, s: number?)
		local sc = s or 1
		local w, h = box.W * k * sc, box.H * k * sc
		local cx = self._boxOff.X + (x + box.W / 2) * k
		local cy = self._boxOff.Y + (box.Y + box.H / 2) * k
		self:_placeOwn(obj, bx(cx - w / 2, cy - h / 2, w, h), pw, ph, force)
	end
	local row = pop.Row
	local contents = if P.Contents ~= nil then self._btn[P.Contents] else nil
	if contents ~= nil then
		if contents.Shown and row ~= nil and row.Contents ~= nil then
			placeRowBox(P.Contents, contents.X.V, row.Contents)
		end
		setVisible(P.Contents, contents.Shown or contents.A.V > 0.001)
		fade(contents.Body, a * contents.A.V, force)
		fade(contents.LabelParts, a * contents.A.V, force)
		self:_applyButton(contents, t, a, force)
	end
	-- a boost's description where CONTENTS was (D3), 64 px before its amounts; it pops in (0.8 -> 1)
	local isDesc = pop.Kind == "Use"
	setVisible(P.Desc, isDesc and pop.DescA.V > 0.001)
	if isDesc then
		local box = if row ~= nil then row.Desc else nil
		if box ~= nil then
			placeRowBox(P.Desc, box.X, box, math.max(0, pop.DescS.V))
		end
		fade(self._popDesc, a * pop.DescA.V, force)
	end
	for _, b in self._btn do
		if b.Kind == "Open" or b.Kind == "Inspect" or b.Kind == "Equip" then
			local on = b.Shown or b.A.V > 0.001
			setVisible(b.Obj, on)
			if on then
				local box = b.Box
				if box ~= nil then
					placeRowBox(b.Obj, b.X.V, box)
				end
				fade(b.Body, a * b.A.V, force)
				if not b.Wait then
					fade(b.LabelParts, a * b.A.V, force)
				end
				self:_applyButton(b, t, a, force)
			end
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

-- a card's centre in canvas px (with the strip, its slide and its drop)
function Binder._cardCentre(self: any, rec: any): Vector2
	local geo = self._geo
	local x = self:_relOf(rec.Page) * geo.Pitch + rec.X.V + geo.CW / 2
	local y = rec.Y.V + rec.DY.V + geo.CH / 2
	return Vector2.new(x, y)
end

------------------------------------------------------------------------------------------------
-- Test hooks (specs, previews): exactly what a click / a hover / the wheel / a finger does; false for a hidden or
-- unusable part
------------------------------------------------------------------------------------------------

function Binder._press(self: any, name: string): boolean
	local P = self._p
	local pop = self._pop
	if string.sub(name, 1, 5) == "Card_" then
		local rec = self._cards[string.sub(name, 6)]
		if rec == nil or rec.Leaving or rec.Gone or pop.Open or rec.Fade < 0.5 or not rec.Btn.Visible then
			return false
		end
		self:_cardClick(rec)
		return pop.Open
	elseif name == "Contents" then
		return self:_contents()
	elseif string.sub(name, 1, 4) == "Open" then
		local j = tonumber(string.sub(name, 5))
		if j == nil or self._openBtns[j] == nil then
			return false
		end
		return self:_amount(j)
	elseif name == "Inspect" then
		return self:_inspectPress()
	elseif name == "Equip" then
		return self:_equipPress()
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
		return self:_shopPress(b, if name == "CoinsPlus" then "Coins" else "Gems")
	elseif name == "Shop" then
		local b = if P.Shop ~= nil then self._btn[P.Shop] else nil
		if b == nil or not self._g.Empty.On or pop.Open then
			return false
		end
		return self:_shopPress(b, "Gems")
	elseif name == "Prev" or name == "Next" then
		return self:_arrowClick(if name == "Next" then 1 else -1)
	end
	return false
end

function Binder._hover(self: any, name: string, on: boolean): boolean
	local P = self._p
	if string.sub(name, 1, 5) == "Card_" then
		local rec = self._cards[string.sub(name, 6)]
		if rec == nil or rec.Leaving or not rec.Btn.Visible then
			return false
		end
		rec.Hover = on
		self:_cardLook(rec)
		return true
	end
	local obj = if name == "Contents" then P.Contents
		elseif string.sub(name, 1, 4) == "Open" then P.Open[tonumber(string.sub(name, 5)) or 0]
		elseif name == "Inspect" then P.Inspect
		elseif name == "Equip" then P.Equip
		elseif name == "Close" then P.Close
		elseif name == "Back" then P.Back
		elseif name == "CoinsPlus" then P.Coins.Plus
		elseif name == "GemsPlus" then P.Gems.Plus
		elseif name == "Shop" then P.Shop
		elseif name == "Prev" then P.Prev
		elseif name == "Next" then P.Next
		else nil
	local b = if obj ~= nil then self._btn[obj] else nil
	if b == nil then
		return false
	end
	local inRow = b.Kind == "Open" or b.Kind == "Contents" or b.Kind == "Inspect" or b.Kind == "Equip"
	if inRow and not (self._pop.Open and b.Shown) then
		return false
	end
	if b.Kind == "Arrow" and not b.On then
		return false
	end
	b.Hover = on
	self:_btnLook(b)
	return true
end

-- a finger `dx` canvas px from where it went down (M18); false when there is nothing to swipe
function Binder._drag(self: any, dx: number): boolean
	if not self:_canSwipe() then
		return false
	end
	if self._swipe == nil then
		self._swipe = { Hook = true, Dragging = true, Samples = {} }
	end
	self._swipe.Dragging = true
	self:_dragTo(dx)
	return true
end
-- the finger lets go at `vx` canvas px / s: the direction turned (0 = sprang back)
function Binder._release(self: any, vx: number?): number
	if self._swipe == nil then
		return 0
	end
	self._swipe = nil
	local dir = self:_releaseDrag(tonumber(vx) or 0)
	self._dragUntil = self._k.t + 0.15
	return dir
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
	for i, key in self._order do
		local rec = self._cards[key]
		if rec ~= nil then
			local cx = self:_relOf(rec.Page) * geo.Pitch + rec.X.V
			table.insert(cards, {
				Key = key,
				Kind = rec.Data.Kind,
				Id = rec.Data.Id,
				Count = if rec.LabelA ~= nil then rec.LabelA.Text else nil,
				CountShown = rec.Count ~= nil and rec.Count.Visible,
				Shown = rec.Shown,
				Rarity = rec.Rarity,
				Name = if rec.NameL ~= nil then rec.NameL.Text else nil,
				Subtitle = if rec.SubL ~= nil then rec.SubL.Text else nil,
				SubtitleShown = rec.SubL ~= nil and rec.SubL.Visible,
				Equipped = rec.Data.Equipped == true,
				New = rec.Data.New == true,
				Page = rec.Page + 1,
				Slot = i - 1,
				Place = rec.J,
				Box = { X = cx, Y = rec.Y.V + rec.DY.V, W = geo.CW, H = geo.CH },
				Fade = rec.Fade,
				Alpha = rec.Alpha,
				Visible = rec.Btn.Visible,
				Scale = if rec.Pose ~= nil then rec.Pose.Scale else nil,
				Selected = rec.SelOn == true,
				SelectScale = rec.SelS.V,
				SelectAlpha = rec.Sel.V,
				Live = if rec.Live ~= nil then rec.Live.Kind else nil,
				Shining = rec.Band ~= nil and rec.Band.Visible,
				ShineAt = rec.ShineAt,
				Body = if rec.Body ~= nil then rec.Body.Image else nil,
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
	local wellsShown = 0
	for _, list in self._wells do
		for _, w in list do
			if w.Obj.Visible then
				wellsShown += 1
			end
		end
	end
	local amounts = {}
	for _, b in self._openBtns do
		if b.Shown then
			table.insert(amounts, {
				Text = if b.Label ~= nil then b.Label.Text else "",
				Amount = b.Amount,
				Dark = b.IsDark,
				Selected = b.Sel.B > 0.5,
				Waiting = b.Wait,
				X = b.X.B,
				W = if b.Box ~= nil then b.Box.W else nil,
			})
		end
	end
	local buttons = {}
	for _, obj in { P.Contents, P.Inspect, P.Equip, P.Open[1], P.Open[2], P.Open[3] } do
		local b = if obj ~= nil then self._btn[obj] else nil
		if b ~= nil and b.Shown then
			table.insert(buttons, {
				Name = obj.Name,
				Kind = b.Kind,
				Text = if b.Label ~= nil then b.Label.Text else "",
				Dark = if b.Kind == "Equip" then b.IsDark else b.IsDark == true,
				Selected = b.Sel.B > 0.5,
				X = b.X.B,
				W = if b.Box ~= nil then b.Box.W else nil,
			})
		end
	end
	local rows = {}
	for j, row in P.Rows do
		local r = pop.Rows[j]
		if r ~= nil and r.Used then
			table.insert(rows, {
				Tier = find(row, "Tier") and find(row, "Tier").Text or nil,
				Chance = find(row, "Chance") and find(row, "Chance").Text or nil,
				Shown = row.Visible,
			})
		end
	end
	local arrows = {}
	for j, a in self._arrows do
		arrows[j] = { On = a.On, Visible = a.Obj.Visible, Scale = if a.Pose ~= nil then a.Pose.Scale else nil, Light = math.max(a.Hov.V, a.Light.V) }
	end
	local stack = pop.Kind == "Crate" or pop.Kind == "Use"
	local focus = GuiService.SelectedObject
	local moving = 0
	for _ in self._k.live do
		moving += 1
	end
	return {
		Design = "Pages",
		Version = InventoryScreenPages.Version,
		Mode = self._mode,
		Device = self:_deviceNow(),
		Input = self._inputKind,
		Canvas = { W = geo.W, H = geo.H },
		Page = self:_curPage() + 1,
		Pages = self:_pageCount(),
		PagesShown = self._pagesShown,
		PerPage = geo.Per,
		Pitch = geo.Pitch,
		Fade = { L0 = geo.Fade.L0, L1 = geo.Fade.L1, R1 = geo.Fade.R1, R0 = geo.Fade.R0 },
		Strip = { Pos = self._pos.V, Target = self._target, Moving = self:_stripMoving(), Drag = self._dragX },
		Cards = cards,
		Order = table.clone(self._order),
		Leaving = leaving,
		Wells = { Pages = self._wellPages, Shown = wellsShown },
		Pager = {
			Text = P.PageA.Text,
			Rolling = self._roll.R.V > 0,
			Arrows = self._arrows[1].On and self._arrows[2].On,
			ArrowList = arrows,
			Alpha = self._g.Pager.A.V,
			Bump = self._countPose.Scale,
		},
		Popup = {
			Open = pop.Open,
			Closing = pop.Closing,
			Visible = P.Popup.Visible,
			Key = pop.Key,
			Kind = pop.Kind,
			Title = P.Title.Text,
			Owned = if stack then P.Owned.Text else nil,
			Rarity = if not stack and P.Rarity ~= nil and pop.Kind ~= nil then P.Rarity.Text else nil,
			Buttons = buttons,
			Amounts = amounts,
			ContentsShown = P.Contents ~= nil and self._btn[P.Contents].Shown,
			Contents = pop.ListOn,
			Rows = rows,
			Desc = if pop.Kind == "Use"
				then { find(P.Desc, "Line1") and find(P.Desc, "Line1").Text or "", find(P.Desc, "Line2") and find(P.Desc, "Line2").Text or "" }
				else nil,
			DescBox = if pop.Kind == "Use" and pop.Row ~= nil then boxOf(pop.Row.Desc) else nil,
			Notice = if P.Notice ~= nil and pop.NoticeA.B > 0 then P.Notice.Text else nil,
			Live = if pop.Live ~= nil then pop.Live.Kind else nil,
			LiveMode = pop.LiveMode,
			Preview = pop.PreviewUntil ~= nil,
			Scale = pop.S.V,
			Alpha = pop.A.V,
			BoxMeasured = boxOf(self._boxMeasured),
		},
		Catcher = self._catcher.Visible,
		Empty = if self._g.Empty.On
			then {
				Title = find(P.Empty, "Title") and find(P.Empty, "Title").Visible and find(P.Empty, "Title").Text or nil,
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
		Equip = if self._equip ~= nil then { Key = self._equip.Key, Prev = self._equip.Prev, Confirmed = self._equip.Confirmed } else nil,
		Focus = if focus ~= nil and focus:IsDescendantOf(self._root) then focus.Name else nil,
		Pad = if self._pad ~= nil then self:_call(self._pad, "Inspect") else nil,
		Moment = self._moment,
		MomentAge = self._k.t - self._momentAt,
		Entered = self._entered,
		ResetPending = self._resetPending,
		Closing = self._closing,
		Ink = { Real = self._inkReal, Count = self:_call(self._ink, "Count") },
		Fx = { Real = getmetatable(self._fx) ~= LocalFx, Count = self:_call(self._fx, "Count") },
		Helpers = {
			Layout = LayoutModule ~= nil and type(LayoutModule.pages) == "function",
			Pad = self._pad ~= nil,
			Ink = self._inkReal,
			Fx = getmetatable(self._fx) ~= LocalFx,
			Model = type(InventoryModel.pagesCards) == "function",
			Motion = type(Motion.Pages) == "table",
		},
		Moving = moving,
		ScreenHidden = (function()
			for _, name in { "Screen", "Minimal", "Final" } do
				local look = self.Gui:FindFirstChild(name)
				if look ~= nil and look:IsA("GuiObject") and look.Visible then
					return false
				end
			end
			return true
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
	self:_bindWheel(false)
	for _, c in self._conns do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(self._conns)
	table.clear(self._after)
	self:_popLive(nil)
	for _, rec in self._cards do
		self:_liveOff(rec)
	end
	self:_call(self._ink, "Destroy")
	self:_call(self._fx, "Destroy")
	self:_call(self._pad, "Destroy")
	for _, rec in self._cards do
		self:_killCard(rec)
	end
	table.clear(self._cards)
	self:_rebuildWells()
	-- the template as it was: transparencies, boxes, words, z-order
	for _, list in {
		self._popBody, self._popTitle, self._popArt, self._popOwnedParts, self._popDesc, self._popNotice, self._popRarity,
		self._backParts, self._coinParts, self._gemParts, self._emptyParts,
		self._prevParts, self._nextParts, self._prevGlyph, self._nextGlyph, self._pillParts, self._pageAParts,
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
	-- the page count's second label is authored invisible: its mirrored parts go back to 1
	for _, part in self._pageBParts do
		local inst: any = part.I
		if inst.Parent ~= nil then
			inst[part.P] = 1
		end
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
			label.TextColor3 = self._snapColor[label] or label.TextColor3
		end
	end
	for _, b in self._btn do
		if b.Art ~= nil and b.ArtColor ~= nil and b.Art.Parent ~= nil then
			b.Art.ImageColor3 = b.ArtColor
		end
		if b.Pose ~= nil and b.Pose.Parent ~= nil then
			b.Pose.Scale = 1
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
	if self._p.FlyLayer ~= nil then
		self._p.FlyLayer:SetAttribute("DesignHeight", self._flyHeightWas)
	end
	if self._p.PopPose ~= nil and self._p.PopPose.Parent ~= nil then
		self._p.PopPose.Scale = 1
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

return table.freeze(InventoryScreenPages)
