--!strict
--[[
	GameplayHUDNew (2026-10-16; plan reference/gameplay_hud_new/PLAN.md, build record reference/gameplay_hud_new/build/lead/
	CHANGES.md) — the binder of the match HUD on a GameplayHUDScreen template with Layout = "GameplayHUDNew" (MatchHud binds
	it into the screens.GameplayNew slot). GameplayScreen keeps everything else on the same ScreenGui (kill feed, crosshair +
	ink gauge, minimap card, banners, toast, overlays, the KeyBar's device / open-map visibility); HudCallouts draws
	Countdown / Callout / SpecialPrompt, DamageArcs the IncomingShot arc.
	(2026-10-21, FinalGameplayHUD: reference/final_gameplay_hud/build/CHANGES.md) The live template has Design = "Final": the
	child module Final binds and steps its parts (the clock + mode, the Points splats, the top 10, the tag counter, the
	announcement plate, the XP Feed, the currency pill and the flying coins) and gets every MatchHud event and the viewer's
	coins; the child module Trythis binds only the round map and the key hints there (its MapAndKeys mode).

	Parts drawn here (under the clone's Screen):
	  Player               Track / Trail / Fill, Cur / Slash / Max: (2026-10-18, Figma 1042:600) native pills, Fill / Trail
	                       sized by width from the track's left edge (the round end stays), the fill's UIGradient painted by
	                       fillColors; the number pulses at 30 % and below, the bar shakes on a hit (M16)
	  GunSlots.WeaponName  the held gun's name states (<Tier>.Bar / Text; D1 / D2 / D3, ItemRarity), shown for the card row
	                       (Cards' ShowName = showName: the state's look untouched, its glow fitted to the words)
	  Abilities.AbilityX / G / Z   (§4) X = the Special, G = the Ink Grenade (or the RPG: no cooldown), Z = Ability 2
	                       (SOON): Base, Clip.Liquid (Cooldown + Wave bumps) + Clip.Bubble1-3, Icon (oversized), Names.<Tier>,
	                       Count, Key; the cooldown counts down from the ServerTime attributes SpecialLockedUntil /
	                       GrenadeLockedUntil (10 s); a press while cooling (or SOON) shakes and flashes red; a lock ending
	                       is Final's ready banner (N8)
	  Version              (D13) "v<PlaceVersion> (BETA) • <country> • <ping>ms"
	  ModeLabel            the old "TEAM DEATHMATCH" label, kept hidden (the toast copies its look; MobileController measures it)
	Under the open big map the HP bar, the gun row, the abilities, the version line and the kill feed step aside.
	Every button calls options.Actions (MatchHud wires them to the same functions as the keys).
	(2026-10-19, Trythis: reference/gameplay_hud_trythis/build/lead/CHANGES.md) A template with Design = "Trythis" has the
	Figma Trythis top bar, Leading / LeadingR badges, round Minimap and key hints: the child module Trythis binds and steps
	all of them (info.LobbyTone drives the L hint).
	(2026-10-19, WeaponSlots: reference/gameplay_hud_trythis/build/weapons/CHANGES.md) A GunSlots with SlotStyle = "Cards" is
	the Figma WeaponSlots card row (1098:2766): the child module Cards binds and steps its Slot1-3 cards and keeps the name
	states 8 px left of them; slot keys / taps reach it through :SlotPressed (W6 refusals).
	(2026-10-28, old HUD cleanup stage 4: reference/final_gameplay_hud/build/cleanup/strip/stage4/NOTES.md) The old designs'
	own drawing is gone: the 10-16 HUDNew top (Top.Score's clock, the Top.Ally / Top.Enemy roster cards, the AllyPoints /
	EnemyPoints splats, Leading!) and its key rows (KeyBar Board / Melee / Emote / Menu), the coin lines (CoinFeed.Line1 /
	Line2), the gun plates (a GunSlots without SlotStyle = "Cards"), the pre-10-18 picture HP bar's Crop gradients and the
	CTF call-out words (flagLine: on Final the announcement plate shows the flags). Only the deleted templates had them
	(build/cleanup/backup/templates). An old template still binds without an error and shows nothing half-drawn: the HP bar,
	the abilities and the version line work as on Final, and what nothing draws any more is hidden at bind (without a
	Design: the HUDNew top's parts and key rows; without the Final binder: the coin feed; without the card binder: the gun
	row). A Design = "Trythis" template keeps Trythis' own parts; coins only reach the Final binder; a picture fill is sized
	like the pills.
	(2026-10-29, old HUD cleanup stage 5: reference/final_gameplay_hud/build/cleanup/strip/stage5/NOTES.md) Trythis
	keeps only the round map and the key hints (what it bound on Final): the Trythis top bar (Top.TimerPill,
	Top.AllyScore / EnemyScore, Top.Meter / Tick, the Top.Ally / Enemy player cards) and its Leading / LeadingR badges
	are gone. A Design = "Trythis" template binds Trythis for its map and hints as Final does; those parts are hidden at
	bind.

	  GameplayHUDNew.new(options) -> GameplayHUDNew?   (nil when the screen has no Abilities.AbilityX, or no AllyPoints
	                       without Design "Trythis" / "Final": not this template)
	  :Step(frame, info)   frame = GameplayScreen.FrameInfo; info { Visible, MapOpen, BoardOpen, LobbyText?, LobbyTone?,
	                       InspectActive?, InspectStartedAt?, InspectRefusedAt? } ((2026-11-10, weapon inspect) the local
	                       gun inspect for the key row's Inspect pill, on frame.Now's clock: Trythis reads them)
	  :LastPill() -> "Inspect" | "Lobby" | nil   (2026-11-10, weapon inspect D2) the key row's last pill (Trythis:LastPill:
	                       the KeyBar's LastPill switch); nil without the key hints. MatchHud's Lobby key reads it
	  :OnEvent(name, payload, now?, extra?) / :OnReward(lines, now)   (2026-10-21) for Final: every MatchHud event, and the
	                       coins the viewer earned ({ { Kind, Label, Amount } }: KillRewards' Lines); nothing without it
	  :Refused(key, now)      a press the cooldown refuses ("X" / "G" / "Z"): shake + red flash
	  :PressG(now)            (2026-11-13, #62) a G press on the HUD (the G slot's tap; with SameGPress the G hint's click)
	  :SlotPressed(index, now) / :SlotRefused(index, now)   (2026-10-19) the card row's W6 (no-ops without one)
	  :Reset() / :Inspect() -> { Design = "GameplayHUDNew" / "Trythis" / "Final", ... } / :Destroy()
	Pure helpers (specs): GameplayHUDNew.tierOf, itemName, healthColor, fillColors, liquidLevel, glowBox, grenadeOf
	(2026-11-18, FinalV5: reference/gameplay_ui_build/CONTRACT.md piece A, plan reference/gameplay_ui_plan/PLAN.md D1-D10,
	M4 / M5 / M11; record reference/gameplay_ui_build/hud/CHANGES.md) A template with Screen.HealthBar (FinalV5) draws the
	slanted bar in place of Player (hidden): Outline / Missing (red) / LastHit (white) / Fill (green) / Dots, pictures cut
	by ImageRect so the slant stays (showCrop), and one number (Value). A hit sets the number and the green edge at once;
	the white chunk (the hit, from the new edge to the old) holds LastHitHold s, then fades over LastHitFade s (Quad In); a
	rise (regen) moves the edge to each new HP over RiseTime s; no overheal (D5); the live entrance (pose + pour), the map
	rule and the <= 30 % number pulse stay (no hit kick or shake). Screen.QuickPill (D9, M11): "F Quick Melee" with the
	live Melee key (the pad's stick glyph), hidden on touch (the live MELEE button) and under the map; a swing
	(WeaponController.MeleeChanged; specs: options.Melee) pops it, flashes its panel and drains the key's shade over the
	melee cooldown. Ability keys with Badge = true (D10) are badges under their cards: their background dims with the key.
	GunSlots CardLook = "Showcase": the weapon name is the Cards binder's (showName does nothing). Screen DuelReland = false
	(D1): in Duels the respawn's re-land is held (HudMotion:SetRelandHold), so the HUD stays on between the rounds.
]]

local GuiService = game:GetService("GuiService") -- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) TopbarInset
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService") -- (2026-11-18, FinalV5) the swing source is required only in a running game
local UserInputService = game:GetService("UserInputService")

local Catalog = require(script.Parent.Parent.Parent.Catalog)
local TimerModel = require(script.Parent.Parent.Parent.ViewModels.TimerModel)
local KeyHints = require(script.Parent.Parent.KeyHints)
local KillBarModel = require(script.Parent.Parent.Models.KillBarModel)
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local HudMotion = require(script.Parent.Parent.HudMotion)
local WeaponIcon = require(script.Parent.Parent.WeaponIcon)
local GameplayScreen = require(script.Parent.GameplayScreen) -- pure helpers only (remaining)
-- (2026-10-19) the Trythis parts' binder (a child module) and the key-cap keys it reads for its held labels
local function optional(node: Instance?): any
	if node == nil or not node:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require, node)
	return if ok then value else nil
end
local Trythis: any = optional(script:FindFirstChild("Trythis"))
-- (2026-10-19, WeaponSlots) the card row's binder (a child module), bound on a GunSlots with SlotStyle = "Cards"
local Cards: any = optional(script:FindFirstChild("Cards"))
-- (2026-10-21, FinalGameplayHUD; reference/final_gameplay_hud/build/CHANGES.md) the Final parts' binder (a child module).
-- On a Design = "Final" template it runs beside Trythis, which then binds only the round map and the key hints.
local Final: any = optional(script:FindFirstChild("Final"))
if Final ~= nil and type(Final.new) ~= "function" then
	Final = nil -- the placeholder before the first push
end
local HudKeycaps: any = optional(script.Parent.Parent:FindFirstChild("HudKeycaps"))
-- (2026-11-09, GameplayShowcase; reference/gameplay_showcase/build/CHANGES.md) the Figma Server Status row's binder (a child
-- module), bound on a template with Screen.ServerStatus: it replaces the bottom version line
local ServerStatus: any = optional(script:FindFirstChild("ServerStatus"))

local GameplayHUDNew = {}
GameplayHUDNew.__index = GameplayHUDNew

local RUNTIME = "HudNewRuntime" -- every instance this binder makes carries it (Destroy removes them)
local WHITE = Color3.new(1, 1, 1)
local REFUSED_RED = Color3.fromRGB(255, 90, 90)
-- (2026-10-28, old HUD cleanup stage 4) YELLOW, CLOCK_RED and CARD_GREY went with the HUDNew clock and roster;
-- OUTLINE was never read

GameplayHUDNew.CritAt = 0.3 -- the live HP_LOW
GameplayHUDNew.TrailHold = 0.35
GameplayHUDNew.TrailRate = 1.3
-- (2026-10-28, old HUD cleanup stage 4) the HUDNew roster's CardGreyIn / CardGreyOut / EnemyHpWindow / CardsPerTeam, the
-- plates' SlotIdle / SlotHeld / SlotGap / SlotSpring / NameFade and the coin lines' CoinLife / CoinStep / CoinMax went
GameplayHUDNew.Cooldown = 10 -- (D9 / D10) s, when the configs can't be read
GameplayHUDNew.TouchSlots = UDim2.fromScale(0.5, 0.925) -- (D18) the gun row's spot on touch, bottom centre
GameplayHUDNew.TouchAbilities = UDim2.fromScale(0.5, 0.79)
-- (2026-11-13, audit client_ui_hud#62; DECISIONS_OVERNIGHT R5-1) one answer to one G press, whichever way it comes (the G
-- key, a tap on the G slot, a click on the G hint). false = the old answers: a tap on the G slot is refused while the Ink
-- RPG cools although the G key picks the RPG then, and a refused click on the G hint shakes only the hint, silently.
-- true: the Ink RPG's G press is never refused (it picks the RPG's slot, as the key does: the cooldown stops only its
-- shots), and a refused click on the G hint is the G slot's refusal (the slot shakes red with the error sound, the hint
-- shakes with it)
GameplayHUDNew.SameGPress = true -- (2026-11-13, R5-1) the recommended option, under the user's standing permission
-- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) the top row against Roblox's own top bar. The HUD ScreenGui
-- (DeviceSafeInsets, IgnoreGuiInset) shares the top bar's band; Roblox's buttons take only its top-left corner
-- (GuiService.TopbarInset: 208 x 58 px measured on PC, nothing at the right), so on a short screen (a phone) the full
-- top-10 roster's left end reaches them. true: when the HUD binds, each TopRow part whose box reaches Roblox's buttons
-- starts TopBarGap px below the band (the parts in its free middle keep their place); false (default) = today's places
GameplayHUDNew.TopBarClear = false
GameplayHUDNew.TopBarGap = 4
GameplayHUDNew.TopRow = { "Timer", "PointsL", "PointsR", "Top10", "ServerStatus", "TagCounter", "ModeLabel" }
GameplayHUDNew.HealthStops = {
	{ 0, Color3.fromRGB(226, 40, 66) },
	{ 0.2, Color3.fromRGB(244, 78, 52) },
	{ 0.4, Color3.fromRGB(255, 150, 44) },
	{ 0.6, Color3.fromRGB(250, 214, 64) },
	{ 0.8, Color3.fromRGB(154, 251, 74) },
	{ 1, Color3.fromRGB(154, 251, 74) },
}
-- (2026-10-18) the Figma HP bar's fill gradient, top -> bottom (fillColors blends it toward HealthStops below 80 %)
GameplayHUDNew.FillTop = Color3.fromRGB(218, 250, 25)
GameplayHUDNew.FillBottom = Color3.fromRGB(106, 241, 5)
-- (2026-11-18, FinalV5 M4 / M5) the Slant HP bar (Screen.HealthBar): a hit's white chunk holds LastHitHold s, then fades
-- over LastHitFade s (Quad In); a rise (regen's 0.1 s updates) moves the green edge to each new HP over RiseTime s,
-- linearly; a cut piece thinner than CropMin (of its picture) is hidden
GameplayHUDNew.LastHitHold = 0.3
GameplayHUDNew.LastHitFade = 0.11
GameplayHUDNew.RiseTime = 0.1
GameplayHUDNew.CropMin = 0.002
-- (2026-11-18, FinalV5 M11) the Quick Melee pill (Screen.QuickPill): a swing pops it PillPop -> 1 over PillPopTime s (Back
-- Out), flashes its panel to PillFlash (alpha) and back over PillFlashTime s (Quad Out) and drains the key's shade over the
-- melee cooldown (MeleeConfig.Cooldown; MeleeCooldown s when it can't be read)
GameplayHUDNew.PillPop = 1.1
GameplayHUDNew.PillPopTime = 0.22
GameplayHUDNew.PillFlash = 0.22
GameplayHUDNew.PillFlashTime = 0.3
GameplayHUDNew.MeleeCooldown = 0.9
-- (D1) the held gun's tier (LoadoutSelect D5 A, 2026-10-17: Shared/Config/ItemRarity, each item's ItemCatalog Rarity
-- field; see tierOf); this copy is used only when neither ItemRarity nor LoadoutModel can be required
GameplayHUDNew.Tiers = {
	InkAK = "Common",
	InkPistol = "Common",
	InkGrenade = "Common",
	InkBurstRifle = "Uncommon",
	InkShotgun = "Rare",
	InkSniper = "Epic",
	InkRPG = "Legendary",
	TidalSlam = "Rare",
	InkTempest = "Epic",
	RainCloud = "Uncommon", -- (plan §4) Ability 2 has no tier yet
}
GameplayHUDNew.TierOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }
local NAMES: { [string]: string } = {
	TidalSlam = "Tidal Slam",
	InkTempest = "Ink Tempest",
	InkGrenade = "Ink Grenade",
	InkRPG = "Ink RPG",
	RainCloud = "Rain Cloud",
}
-- (D14) key-cap text when KeyHints has none yet: the Trythis hints' Settings / SubWeapon, the ability keys.
-- (2026-10-28, old HUD cleanup stage 4) the HUDNew key rows' Emote / Drop / Melee / Menu went with them (and so did the
-- coin lines' CoinWords and the call-outs' FlagRest)
local KEY_FALLBACK: { [string]: { KeyboardMouse: string, Gamepad: string } } = {
	Settings = { KeyboardMouse = "K", Gamepad = "MENU" },
	Special = { KeyboardMouse = "X", Gamepad = "Y" },
	SubWeapon = { KeyboardMouse = "G", Gamepad = "B" },
	Ability2 = { KeyboardMouse = "Z", Gamepad = "" },
}

export type FrameInfo = { Dt: number, Now: number, ServerNow: number, Device: string, Camera: Camera? }
export type StepInfo = {
	Visible: boolean,
	MapOpen: boolean,
	BoardOpen: boolean?,
	LobbyText: string?,
	LobbyTone: string?,
	-- (2026-11-10, weapon inspect) the local gun inspect for the key row's Inspect pill (Trythis), on frame.Now's clock
	InspectActive: boolean?,
	InspectStartedAt: number?,
	InspectRefusedAt: number?,
}
export type Options = {
	Gui: ScreenGui,
	Store: any,
	Motion: any?,
	Actions: { [string]: any }?,
	Input: any?,
	Feats: any?, -- (2026-10-21, FinalGameplayHUD D11) MatchHud's KillFeats: everyone's streak (the record's Streak first)
	Melee: any?, -- (2026-11-18, FinalV5) swings { Changed: signal (true per swing), Cooldown: () -> (left, total) } (specs); else WeaponController's
}

------------------------------------------------------------------------------------------------
-- Pure
------------------------------------------------------------------------------------------------

local function requireSibling(path: { string }): any
	local node: Instance? = script
	for _, name in path do
		if node == nil then
			return nil
		end
		if name == ".." then
			node = node.Parent
		else
			node = node:FindFirstChild(name)
		end
	end
	if node == nil or not node:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require, node)
	return if ok then value else nil
end
-- Client.Controllers.LobbyController.LoadoutModel (the Loadout screen's tiers); nil in a bare clone
local LoadoutModel: any = requireSibling({ "..", "..", "..", "..", "LobbyController", "LoadoutModel" })

local CONFIGS: { [string]: any } = {} -- (2026-11-12, audit client_ui_hud#1) each config module required once: the HUD reads two or three a frame
local function config(name: string): any
	local cached = CONFIGS[name]
	if cached ~= nil then
		return cached
	end
	local folder = ReplicatedStorage:FindFirstChild("Shared")
	folder = if folder ~= nil then folder:FindFirstChild("Config") else nil
	local module = if folder ~= nil then folder:FindFirstChild(name) else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require, module)
	if ok and value ~= nil then
		CONFIGS[name] = value
	end
	return if ok then value else nil
end

-- (LoadoutSelect D5 A) Shared/Config/ItemRarity: every weapon's and ability's tier (its ItemCatalog Rarity field)
local ItemRarity: any = config("ItemRarity")

-- (D1 A) an item's tier: ItemRarity's (the ItemCatalog Rarity field, else its price tier), else LoadoutModel's (the
-- Loadout screen's: the same tiers + Random), else the copy above (RainCloud), else Common.
function GameplayHUDNew.tierOf(id: string?): string
	if id == nil or id == "" then
		return "Common"
	end
	if ItemRarity ~= nil and type(ItemRarity.Tiers) == "table" and ItemRarity.Tiers[id] ~= nil then
		return ItemRarity.Tiers[id]
	end
	if LoadoutModel ~= nil and type(LoadoutModel.Tiers) == "table" and LoadoutModel.Tiers[id] ~= nil then
		return LoadoutModel.Tiers[id]
	end
	if GameplayHUDNew.Tiers[id] ~= nil then
		return GameplayHUDNew.Tiers[id]
	end
	if LoadoutModel ~= nil and type(LoadoutModel.tierOf) == "function" then
		local ok, tier = pcall(LoadoutModel.tierOf, id, {})
		if ok and type(tier) == "string" and table.find(GameplayHUDNew.TierOrder, tier) ~= nil then
			return tier
		end
	end
	return "Common"
end

local function itemName(id: string?): string
	if id == nil or id == "" then
		return ""
	end
	if NAMES[id] ~= nil then
		return NAMES[id]
	end
	local ok, entry = pcall(Catalog.weapon, id)
	if ok and type(entry) == "table" and type(entry.Name) == "string" and entry.Name ~= "" then
		return entry.Name
	end
	if LoadoutModel ~= nil and type(LoadoutModel.name) == "function" then
		local ok2, name = pcall(LoadoutModel.name, id, {})
		if ok2 and type(name) == "string" and name ~= "" then
			return name
		end
	end
	return id
end
GameplayHUDNew.itemName = itemName

-- (2026-10-28, old HUD cleanup stage 4) slotLayout (the plates), rosterSlots and leadSpot (the HUDNew roster and
-- Leading!), cropSequence (the picture HP bar), coinText and flagLine went with what they drew

function GameplayHUDNew.healthColor(fraction: number): Color3
	local stops = GameplayHUDNew.HealthStops
	local f = math.clamp(if fraction == fraction then fraction else 0, 0, 1)
	for index = 2, #stops do
		local a, b = stops[index - 1], stops[index]
		if f <= b[1] then
			local u = (f - a[1]) / math.max(b[1] - a[1], 1e-6)
			return (a[2] :: Color3):Lerp(b[2] :: Color3, u)
		end
	end
	return stops[#stops][2] :: Color3
end

-- (§4) the liquid's level 0..1 for `remaining` seconds of a `total` cooldown (the 5 s spawn lock starts at half).
function GameplayHUDNew.liquidLevel(remaining: number?, total: number?): number
	if remaining == nil or total == nil or total <= 0 or remaining ~= remaining or remaining <= 0 then
		return 0
	end
	return math.clamp(remaining / total, 0, 1)
end

local function lighten(color: Color3, amount: number): Color3
	return color:Lerp(WHITE, amount)
end
local function darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

-- The player's HP fill, top and bottom: the Figma lime at 80 % and up, the HealthStops colour (lightened on top,
-- darkened below) at 60 % and down, a blend between.
function GameplayHUDNew.fillColors(fraction: number): (Color3, Color3)
	local f = math.clamp(if fraction == fraction then fraction else 0, 0, 1)
	local color = GameplayHUDNew.healthColor(f)
	local u = math.clamp((f - 0.6) / 0.2, 0, 1)
	return lighten(color, 0.25):Lerp(GameplayHUDNew.FillTop, u), darken(color, 0.1):Lerp(GameplayHUDNew.FillBottom, u)
end
local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

------------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------------

-- (playtest 2026-10-16) the authored transparencies, read at bind: UiScreens' fades set every transparency to 1 while a
-- screen fades in, so a value read on the first Step would be 1 (the key letters and names stayed invisible)
-- (2026-11-12, audit client_ui_hud#19) strong keys: a weak table keyed by Instance loses an entry whenever the part's Lua
-- wrapper is collected while the part lives (a half see-through label then drew opaque); Destroy forgets this HUD's parts
local BASE: { [Instance]: number } = {}
local function snapshot(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") then
			BASE[d] = d.TextTransparency
		elseif d:IsA("UIStroke") then
			BASE[d] = d.Transparency
		elseif d:IsA("ImageLabel") then
			BASE[d] = d.ImageTransparency
		end
	end
end

local function mark(instance: Instance): Instance
	instance:SetAttribute(RUNTIME, true)
	instance.Archivable = false
	return instance
end

-- every TextLabel of a designer text (a TextLabel, or a Frame { Shadow, Text })
local function labelsOf(node: Instance?): { TextLabel }
	local out: { TextLabel } = {}
	if node == nil then
		return out
	end
	if node:IsA("TextLabel") then
		table.insert(out, node)
		return out
	end
	for _, child in node:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(out, child)
		end
	end
	return out
end
local function setText(node: Instance?, text: string)
	for _, label in labelsOf(node) do
		if label.Text ~= text then
			label.Text = text
		end
	end
end
-- the main label's colour (the Shadow copy keeps its own)
local function setColor(node: Instance?, color: Color3)
	local label = Ui.textLabel(node)
	if label ~= nil and label.TextColor3 ~= color then
		label.TextColor3 = color
	end
end
-- a designer text's alpha (TextTransparency and its strokes), from its authored transparencies
local function textAlpha(node: Instance?, alpha: number)
	for _, label in labelsOf(node) do
		local base = BASE[label] or 0
		local t = 1 - (1 - base) * alpha
		if math.abs(label.TextTransparency - t) > 1e-3 then
			label.TextTransparency = t
		end
		for _, s in label:GetChildren() do
			if s:IsA("UIStroke") then
				local sb = BASE[s] or 0
				s.Transparency = 1 - (1 - sb) * alpha
			end
		end
	end
end
local function imageAlpha(image: ImageLabel?, alpha: number)
	if image == nil then
		return
	end
	local base = BASE[image] or 0
	local t = 1 - (1 - base) * alpha
	if math.abs(image.ImageTransparency - t) > 1e-3 then
		image.ImageTransparency = t
	end
end
local function setScale(scale: UIScale?, value: number)
	if scale ~= nil and math.abs(scale.Scale - value) > 1e-4 then
		scale.Scale = math.max(value, 0.001)
	end
end
local function scaleOf(part: Instance?, name: string?): UIScale?
	if part == nil then
		return nil
	end
	local existing = part:FindFirstChild(name or "HudNewPose")
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = name or "HudNewPose"
	mark(scale)
	scale.Parent = part
	return scale
end
local function kick(age: number, amount: number, length: number): number
	if age < 0 or age >= length then
		return 1
	end
	return HudMotion.kick(age, amount, length)
end
local function stampAt(age: number, from: number?): number
	if age < 0 then
		return 1
	end
	return HudMotion.stamp(age, from)
end

------------------------------------------------------------------------------------------------
-- Records
------------------------------------------------------------------------------------------------

type Ability = {
	Key: string,
	Frame: GuiObject,
	Pose: UIScale?,
	Home: UDim2,
	Icon: ImageLabel?,
	IconPose: UIScale?,
	Names: GuiObject?,
	Count: Instance?,
	CountPose: UIScale?,
	KeyText: Instance?,
	Liquid: CanvasGroup?,
	Body: GuiObject?,
	Wave: GuiObject?,
	Bumps: { GuiObject },
	Bubbles: { GuiObject },
	Item: string?,
	Tier: string?,
	Level: number,
	Locked: boolean,
	LockUntil: number,
	UseAt: number,
	SecondAt: number,
	Whole: number?,
	ReadyAt: number,
	RefusedAt: number,
	Soon: boolean,
	IconKey: string?,
}

type Fields = {
	_gui: ScreenGui,
	_root: Instance,
	_store: any,
	_motion: any?,
	_actions: { [string]: any },
	_input: any?,
	_connections: { any },
	_device: string?,
	_now: number,
	_serverNow: number,
	_visible: boolean,
	_modeLabel: GuiObject?,
	_killFeed: GuiObject?,
	_player: GuiObject?,
	_playerPose: UIScale?,
	_playerHome: UDim2?,
	_fill: GuiObject?,
	_trail: GuiObject?,
	_fillPaint: UIGradient?,
	_barLeft: number,
	_barHome: UDim2?,
	_barW: number,
	_cur: Instance?,
	_curPose: UIScale?,
	_max: Instance?,
	_hp: number,
	_hpShown: number,
	_trailShown: number,
	_trailHoldUntil: number,
	_hitAt: number,
	_slotsFrame: GuiObject?,
	_slotsPose: UIScale?,
	_weaponName: GuiObject?,
	_abilitiesFrame: GuiObject?,
	_abilitiesHome: UDim2?,
	_abilitiesPose: UIScale?,
	_abilities: { [string]: Ability },
	_version: GuiObject?,
	_status: any?, -- (2026-11-09) the Server Status row; nil: the bottom version line
	_versionAt: number,
	_country: string?,
	_inspect: { [string]: any },
	_try: any?, -- (2026-10-19) the Trythis parts' binder on a Design = "Trythis" template
	_final: any?, -- (2026-10-21, FinalGameplayHUD) the Final parts' binder on a Design = "Final" template
	_gunCards: any?, -- (2026-10-19, WeaponSlots) the card row's binder on a GunSlots with SlotStyle = "Cards"
	_slant: any?, -- (2026-11-18, FinalV5) the Slant HP bar (Screen.HealthBar); nil: the pill bar (Player)
	_pill: any?, -- (2026-11-18, FinalV5) the Quick Melee pill (Screen.QuickPill)
	_nameToCards: boolean, -- (2026-11-18, FinalV5) GunSlots CardLook = "Showcase": the weapon name is the Cards binder's
	_relandHold: boolean, -- (2026-11-18, FinalV5 D1) this HUD holds HudMotion's re-land in Duels
}

export type GameplayHUDNew = typeof(setmetatable({} :: Fields, GameplayHUDNew))

local function act(self: GameplayHUDNew, name: string, ...: any)
	local fn = self._actions[name]
	if type(fn) == "function" then
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("[GameplayHUDNew] action " .. name .. " failed: " .. tostring(err))
		end
	end
end

local function button(self: GameplayHUDNew, gui: Instance?, call: () -> ())
	if gui == nil or not gui:IsA("GuiButton") then
		return
	end
	local b = gui :: GuiButton
	b.Selectable = false
	local ok, handle = pcall(UiFx.Button, b, { HoverSound = false })
	local signal: any = if ok and handle ~= nil and (handle :: any).Activated ~= nil then (handle :: any).Activated else b.Activated
	table.insert(self._connections, signal:Connect(function()
		call()
	end))
end

local function keyText(action: string, device: string): string
	local ok, text = pcall(KeyHints.text, action, device :: any)
	text = if ok and type(text) == "string" then text else ""
	if text == "" and device ~= "Touch" then
		local row = KEY_FALLBACK[action]
		if row ~= nil then
			return if device == "Gamepad" then row.Gamepad else row.KeyboardMouse
		end
	end
	return text
end

local function leftEdge(part: GuiObject): number
	return part.Position.X.Scale - part.Size.X.Scale * part.AnchorPoint.X
end

local function pose(self: GameplayHUDNew, key: string, now: number): any
	local motion = self._motion
	if motion == nil then
		return { Scale = 1, Rotation = 0, Shown = true, Busy = false }
	end
	local ok, p = pcall(motion.Pose, motion, key, now)
	return if ok and type(p) == "table" then p else { Scale = 1, Rotation = 0, Shown = true, Busy = false }
end
local function pour(self: GameplayHUDNew, key: string, now: number): number
	local motion = self._motion
	if motion == nil then
		return 1
	end
	local ok, value = pcall(motion.Pour, motion, key, now)
	return if ok and type(value) == "number" then value else 1
end

------------------------------------------------------------------------------------------------
-- Binding
------------------------------------------------------------------------------------------------

local function bindAbility(frame: GuiObject, key: string): Ability
	local clip = Ui.gui(frame, "Clip")
	local liquid = Ui.find(clip, "Liquid")
	local wave = Ui.gui(liquid, "Wave")
	local bumps = {}
	if wave ~= nil then
		for index = 1, 7 do
			local bump = Ui.gui(wave, "Bump" .. index)
			if bump ~= nil then
				table.insert(bumps, bump)
			end
		end
	end
	local bubbles = {}
	for index = 1, 3 do
		local bubble = Ui.gui(clip, "Bubble" .. index)
		if bubble ~= nil then
			table.insert(bubbles, bubble)
		end
	end
	local count = Ui.find(frame, "Count")
	local icon = Ui.image(frame, "Icon")
	return {
		Key = key,
		Frame = frame,
		Pose = scaleOf(frame),
		Home = frame.Position,
		Icon = icon,
		IconPose = scaleOf(icon, "HudNewPop"),
		Names = Ui.gui(frame, "Names"),
		Count = count,
		CountPose = scaleOf(count, "HudNewPop"),
		KeyText = Ui.find(frame, "Key"),
		Liquid = if liquid ~= nil and liquid:IsA("CanvasGroup") then liquid else nil,
		Body = Ui.gui(liquid, "Cooldown"),
		Wave = wave,
		Bumps = bumps,
		Bubbles = bubbles,
		Item = nil,
		Tier = nil,
		Level = 0,
		Locked = false,
		LockUntil = 0,
		UseAt = -math.huge,
		SecondAt = -math.huge,
		Whole = nil,
		ReadyAt = -math.huge,
		RefusedAt = -math.huge,
		Soon = key == "Z",
		IconKey = nil,
	}
end

-- (2026-10-19, WeaponSlots) the card row's binder, made at bind (it reads the authored transparencies before any screen
-- fade); assigned below the slot helpers it hands over
local makeCards: (self: any, options: Options) -> any

-- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) a part's box (px) in its parent's box: scale + offset, its
-- AnchorPoint, then its UIAspectRatioConstraint (as the engine lays it out; no rotation)
type TopBox = { X: number, Y: number, W: number, H: number }
function GameplayHUDNew.layoutBox(object: GuiObject, parent: TopBox): TopBox
	local w = parent.W * object.Size.X.Scale + object.Size.X.Offset
	local h = parent.H * object.Size.Y.Scale + object.Size.Y.Offset
	local x = parent.X + parent.W * object.Position.X.Scale + object.Position.X.Offset
	local y = parent.Y + parent.H * object.Position.Y.Scale + object.Position.Y.Offset
	local c = object:FindFirstChildOfClass("UIAspectRatioConstraint")
	if c ~= nil and c.AspectRatio > 0 and w > 0 and h > 0 then
		local ratio = c.AspectRatio
		if c.AspectType == Enum.AspectType.FitWithinMaxSize then
			if w / h > ratio then
				w = h * ratio
			else
				h = w / ratio
			end
		elseif c.DominantAxis == Enum.DominantAxis.Width then
			h = w / ratio
		else
			w = h * ratio
		end
	end
	return { X = x - w * object.AnchorPoint.X, Y = y - h * object.AnchorPoint.Y, W = w, H = h }
end

-- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) how far down (px) a box (screen px) must move to clear
-- Roblox's buttons: they take the band (y under inset.Max.Y) left of inset.Min.X and right of inset.Max.X; 0 when the
-- box does not reach them (or there is no top bar)
function GameplayHUDNew.topBarPush(box: TopBox, inset: Rect, gap: number): number
	local band = inset.Max.Y
	if band <= 0 or box.Y >= band then
		return 0
	end
	if box.X >= inset.Min.X and box.X + box.W <= inset.Max.X then
		return 0
	end
	return band + gap - box.Y
end

-- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) TopBarClear: the TopRow parts of `root` that reach Roblox's
-- buttons move below the band (their Position's Y offset; each keeps its push in a TopBarPush attribute). `screen` =
-- the HUD ScreenGui's box in screen px (AbsolutePosition / AbsoluteSize), `inset` = GuiService.TopbarInset. Returns
-- the pushes made (part name -> px).
function GameplayHUDNew.clearTopBar(root: GuiObject, screen: TopBox, inset: Rect, gap: number?): { [string]: number }
	local pushed: { [string]: number } = {}
	local rootBox = GameplayHUDNew.layoutBox(root, screen)
	for _, name in GameplayHUDNew.TopRow do
		local part = root:FindFirstChild(name)
		if part ~= nil and part:IsA("GuiObject") and part.Visible then
			local push = math.ceil(GameplayHUDNew.topBarPush(GameplayHUDNew.layoutBox(part, rootBox), inset, gap or GameplayHUDNew.TopBarGap))
			if push > 0 then
				local p = part.Position
				part.Position = UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset + push)
				part:SetAttribute("TopBarPush", push)
				pushed[name] = push
			end
		end
	end
	return pushed
end

-- (2026-11-18, FinalV5) a cut picture of the Slant bar: its authored box in its parent's scale (left edge, width, the centre's
-- Y, the height) and its whole picture rect in px (the template sets ImageRectSize to the picture's size)
type Crop = { Part: ImageLabel, Left: number, Width: number, Y: number, H: number, Px: Vector2 }
local function cropOf(part: Instance?): Crop?
	if part == nil or not part:IsA("ImageLabel") then
		return nil
	end
	local image = part :: ImageLabel
	local px = image.ImageRectSize
	if px.X <= 0 or px.Y <= 0 then
		return nil
	end
	return {
		Part = image,
		Left = image.Position.X.Scale - image.Size.X.Scale * image.AnchorPoint.X,
		Width = image.Size.X.Scale,
		Y = image.Position.Y.Scale,
		H = image.Size.Y.Scale,
		Px = px,
	}
end

-- (2026-11-18, FinalV5) shows [a, b] (fractions of the picture's width) of a cut picture: its box and its ImageRect take the
-- same span, so the slant stays where it was drawn; hidden when thinner than CropMin
function GameplayHUDNew.showCrop(c: Crop?, a: number, b: number)
	if c == nil then
		return
	end
	local part = c.Part
	local lo, hi = math.clamp(a, 0, 1), math.clamp(b, 0, 1)
	local on = hi - lo > GameplayHUDNew.CropMin
	if part.Visible ~= on then
		part.Visible = on
	end
	if not on then
		return
	end
	local size = UDim2.fromScale(c.Width * (hi - lo), c.H)
	if part.Size ~= size then
		part.Size = size
	end
	local position = UDim2.fromScale(c.Left + c.Width * (lo + (hi - lo) * part.AnchorPoint.X), c.Y)
	if part.Position ~= position then
		part.Position = position
	end
	local offset = Vector2.new(c.Px.X * lo, 0)
	if part.ImageRectOffset ~= offset then
		part.ImageRectOffset = offset
	end
	local rect = Vector2.new(c.Px.X * (hi - lo), c.Px.Y)
	if part.ImageRectSize ~= rect then
		part.ImageRectSize = rect
	end
end

-- (2026-11-18, FinalV5 M4 / M5) the Slant HP bar's parts (Screen.HealthBar); nil without one (FinalV4: the pill bar)
local function bindSlant(root: Instance): any
	local frame = Ui.gui(root, "HealthBar")
	if frame == nil then
		return nil
	end
	local fill, dots = cropOf(frame:FindFirstChild("Fill")), cropOf(frame:FindFirstChild("Dots"))
	local value = Ui.find(frame, "Value")
	local slant = {
		Frame = frame,
		Pose = scaleOf(frame),
		Fill = fill,
		LastHit = cropOf(frame:FindFirstChild("LastHit")),
		Dots = dots,
		-- the dots' cut for a green edge f: their right edge on the fill's (DotsA + DotsB * f of the dots' width)
		DotsA = if fill ~= nil and dots ~= nil and dots.Width > 0 then (fill.Left - dots.Left) / dots.Width else 0,
		DotsB = if fill ~= nil and dots ~= nil and dots.Width > 0 then fill.Width / dots.Width else 1,
		Value = value,
		ValuePose = scaleOf(value, "HudNewPop"),
		Hp = -1, -- the last HP fraction read (-1: none yet, so the first read is no hit)
		Shown = 1, -- the green edge
		RiseFrom = 1,
		RiseTo = 1,
		RiseAt = -math.huge,
		HitFrom = 1,
		HitTo = 1,
		HitAt = -math.huge,
	}
	if slant.LastHit ~= nil then
		(slant.LastHit :: Crop).Part.Visible = false
	end
	return slant
end

-- (2026-11-18, FinalV5 M11) the Quick Melee pill's parts (Screen.QuickPill); nil without one
local function bindPill(root: Instance): any
	local frame = Ui.gui(root, "QuickPill")
	if frame == nil then
		return nil
	end
	local shade = Ui.gui(frame, "Cooldown")
	local flash = Ui.gui(frame, "Flash")
	local pill = {
		Frame = frame,
		Pose = scaleOf(frame, "Pose"),
		Key = Ui.find(frame, "Key"),
		Flash = flash,
		Shade = shade,
		Drain = if shade ~= nil then shade:FindFirstChildOfClass("UIGradient") else nil,
		DrainAt = -1,
		SwingAt = -math.huge,
		Total = GameplayHUDNew.MeleeCooldown,
		Text = nil :: string?,
	}
	if flash ~= nil then
		flash.Visible = false
	end
	if shade ~= nil then
		shade.Visible = false
	end
	return pill
end

-- (2026-11-18, FinalV5 M11) where the swings come from: options.Melee (specs), else WeaponController's MeleeChanged and
-- GetMeleeCooldown (required only in a running game, never in Edit)
local function meleeSource(options: Options): any
	if options.Melee ~= nil then
		return options.Melee
	end
	if not RunService:IsRunning() then
		return nil
	end
	local unit = requireSibling({ "..", "..", "..", "..", "WeaponController" })
	if type(unit) ~= "table" or unit.MeleeChanged == nil then
		return nil
	end
	return {
		Changed = unit.MeleeChanged,
		Cooldown = function(): (number?, number?)
			if type(unit.GetMeleeCooldown) ~= "function" then
				return nil, nil
			end
			return unit:GetMeleeCooldown()
		end,
	}
end

-- (2026-11-18, FinalV5) the template's FinalV5 parts, each found by name (FinalV4 has none of them: it binds as before)
local function bindFinalV5(self: GameplayHUDNew, root: Instance, options: Options)
	-- the Slant HP bar takes over from the pill bar, which stays hidden (and out of the map rule)
	self._slant = bindSlant(root)
	if self._slant ~= nil and self._player ~= nil then
		(self._player :: GuiObject).Visible = false
		self._player = nil
	end
	-- the Quick Melee pill and its swings
	local pill = bindPill(root)
	self._pill = pill
	if pill ~= nil then
		local source = meleeSource(options)
		local signal = if type(source) == "table" then source.Changed else nil
		if type(signal) == "table" and type(signal.Connect) == "function" then
			local ok, connection = pcall(function()
				return signal:Connect(function(active: any)
					if active ~= true then
						return
					end
					local total: number? = nil
					if type(source.Cooldown) == "function" then
						local okCooldown, _, all = pcall(source.Cooldown)
						total = if okCooldown and type(all) == "number" and all > 0 then all else nil
					end
					if total == nil then
						local melee = config("MeleeConfig")
						total = if type(melee) == "table" and type(melee.Cooldown) == "number" and melee.Cooldown > 0 then melee.Cooldown else GameplayHUDNew.MeleeCooldown
					end
					pill.SwingAt = self._now
					pill.Total = total
				end)
			end)
			if ok and connection ~= nil and (typeof(connection) == "RBXScriptConnection" or (type(connection) == "table" and type(connection.Disconnect) == "function")) then
				table.insert(self._connections, connection)
			end
		end
	end
	-- (D1) in Duels the respawn's re-land is held: the HUD stays on between the rounds
	local motion = self._motion
	if root:GetAttribute("DuelReland") == false and motion ~= nil and type(motion.SetRelandHold) == "function" then
		local store = self._store
		local ok = pcall(motion.SetRelandHold, motion, function(): boolean
			local match = if store ~= nil then store.Match else nil
			return type(match) == "table" and match.ModeId == "Duel"
		end)
		self._relandHold = ok
	end
end

function GameplayHUDNew.new(options: Options): GameplayHUDNew?
	local gui = options.Gui
	local root = gui:FindFirstChild("Screen") or gui
	-- (2026-10-21, FinalGameplayHUD) a Final template takes every Trythis branch (Trythis then binds only the map and
	-- the key hints) plus the Final parts' binder
	local designFinal = gui:GetAttribute("Design") == "Final"
	local final = designFinal and Final ~= nil
	if designFinal and Final == nil then
		warn("[GameplayHUDNew] a Final template but no GameplayHUDNew.Final module: the Final parts stay still")
	end
	local trythis = (gui:GetAttribute("Design") == "Trythis" or designFinal) and Trythis ~= nil
	if gui:GetAttribute("Design") == "Trythis" and Trythis == nil then
		warn("[GameplayHUDNew] a Trythis template but no GameplayHUDNew.Trythis module: the round map and the key hints stay still")
	end
	if Ui.gui(root, "Abilities.AbilityX") == nil or (Ui.gui(root, "AllyPoints") == nil and not trythis) then
		return nil
	end
	-- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) TopBarClear (off by default): before any part's home is
	-- read, the top-row parts that reach Roblox's top-bar buttons move below them (the top bar up, the screen laid out)
	if GameplayHUDNew.TopBarClear == true and root:IsA("GuiObject") then
		local inset = GuiService.TopbarInset
		local at, size = gui.AbsolutePosition, gui.AbsoluteSize
		if inset.Max.Y > 0 and size.X > 0 and size.Y > 0 then
			GameplayHUDNew.clearTopBar(root, { X = at.X, Y = at.Y, W = size.X, H = size.Y }, inset)
		end
	end
	local self = setmetatable({
		_gui = gui,
		_root = root,
		_store = options.Store,
		_motion = options.Motion,
		_actions = options.Actions or {},
		_input = options.Input,
		_connections = {},
		_device = nil,
		_now = 0,
		_serverNow = 0,
		_visible = true,
		_modeLabel = Ui.gui(root, "ModeLabel"),
		_killFeed = Ui.gui(root, "KillFeed"),
		_player = Ui.gui(root, "Player"),
		_playerPose = nil,
		_playerHome = nil,
		_fill = Ui.gui(root, "Player.Fill"),
		_trail = Ui.gui(root, "Player.Trail"),
		_fillPaint = nil,
		_barLeft = 0,
		_barHome = nil,
		_barW = 1,
		_cur = Ui.find(root, "Player.Cur"),
		_curPose = nil,
		_max = Ui.find(root, "Player.Max"),
		_hp = 1,
		_hpShown = 1,
		_trailShown = 1,
		_trailHoldUntil = 0,
		_hitAt = -math.huge,
		_slotsFrame = Ui.gui(root, "GunSlots"),
		_slotsPose = nil,
		_weaponName = Ui.gui(root, "GunSlots.WeaponName"),
		_abilitiesFrame = Ui.gui(root, "Abilities"),
		_abilitiesHome = nil,
		_abilitiesPose = nil,
		_abilities = {},
		_version = Ui.gui(root, "Version"),
		_status = nil,
		_versionAt = -math.huge,
		_country = nil,
		_inspect = {},
		_try = nil,
		_gunCards = nil,
		_slant = nil,
		_pill = nil,
		_nameToCards = false,
		_relandHold = false,
	} :: Fields, GameplayHUDNew)

	snapshot(root)
	self._playerPose = scaleOf(self._player)
	self._slotsPose = scaleOf(self._slotsFrame)
	self._abilitiesPose = scaleOf(self._abilitiesFrame)
	self._curPose = scaleOf(self._cur, "HudNewPop")
	if self._player ~= nil then
		self._playerHome = (self._player :: GuiObject).Position
	end
	if self._abilitiesFrame ~= nil then
		self._abilitiesHome = (self._abilitiesFrame :: GuiObject).Position
	end
	-- (2026-10-18) the Figma bar: native pills sized by width from the track's left edge. (2026-10-28, old HUD cleanup
	-- stage 4) the only bar now: the pre-10-18 picture bar's Crop gradients are gone (a picture fill is sized the same way)
	local fillBar = self._fill
	if fillBar ~= nil then
		local track = Ui.gui(root, "Player.Track")
		self._barLeft = leftEdge(fillBar)
		self._barHome = fillBar.Size
		self._barW = if track ~= nil then track.Size.X.Scale else fillBar.Size.X.Scale
		self._fillPaint = fillBar:FindFirstChildOfClass("UIGradient")
	end
	-- the gun row: a card row (GunSlots SlotStyle = "Cards") is the Cards binder's (bound below). (2026-10-28, old HUD cleanup
	-- stage 4) the plates are gone; so are the HUDNew roster, Points splats and coin lines' prototypes bound here
	local cardRow = self._slotsFrame ~= nil and (self._slotsFrame :: GuiObject):GetAttribute("SlotStyle") == "Cards"
	if cardRow and Cards == nil then
		warn("[GameplayHUDNew] a card row (GunSlots.SlotStyle = Cards) but no GameplayHUDNew.Cards module: the gun row stays hidden")
	end
	-- the weapon name's states. (2026-11-18, FinalV5) a GunSlots with CardLook = "Showcase" leaves the name's text and looks
	-- to the Cards binder (showName does nothing there)
	self._nameToCards = self._slotsFrame ~= nil and (self._slotsFrame :: GuiObject):GetAttribute("CardLook") == "Showcase"
	local name = if self._nameToCards then nil else self._weaponName
	if name ~= nil then
		for _, tier in GameplayHUDNew.TierOrder do
			local state = Ui.gui(name, tier)
			if state ~= nil then
				state.Visible = false
				setText(Ui.find(state, "Text"), "")
			end
		end
	end
	-- the abilities
	for _, key in { "X", "G", "Z" } do
		local frame = Ui.gui(self._abilitiesFrame, "Ability" .. key)
		if frame == nil then
			continue
		end
		local ability = bindAbility(frame, key)
		self._abilities[key] = ability
		button(self, frame, function()
			if key == "X" then
				if ability.Locked then
					self:Refused("X", self._now)
				else
					act(self, "Special")
				end
			elseif key == "G" then
				self:PressG(self._now) -- (2026-11-13, audit client_ui_hud#62) the same rule; the G hint's click shares it (SameGPress)
			else
				self:Refused("Z", self._now)
			end
		end)
	end
	-- presses the cooldown refuses (the keys): X (SpecialPressed), G (SubWeaponPressed), Z (read here: unbound)
	local input = self._input
	local function hook(signalName: string, key: string)
		local signal = if input ~= nil then (input :: any)[signalName] else nil
		if signal ~= nil and type(signal) == "table" and type(signal.Connect) == "function" then
			local ok, connection = pcall(function()
				return signal:Connect(function()
					local ability = self._abilities[key]
					if ability ~= nil and ability.Locked and ability.Item ~= "InkRPG" then
						self:Refused(key, self._now)
					end
				end)
			end)
			if ok and connection ~= nil and (typeof(connection) == "RBXScriptConnection" or (type(connection) == "table" and type(connection.Disconnect) == "function")) then
				table.insert(self._connections, connection)
			end
		end
	end
	hook("SpecialPressed", "X")
	hook("SubWeaponPressed", "G")
	table.insert(self._connections, UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		-- (2026-11-12, audit client_ui_hud#18) only while the HUD is on screen: MatchHud stops stepping it in the lobby, on the
		-- death screen and the results (Visible is always true there), and UiScreens turns the ScreenGui off
		if not processed and io.KeyCode == Enum.KeyCode.Z and self._visible and self._gui.Enabled then
			self:Refused("Z", self._now)
		end
	end))
	-- (2026-10-19) the Trythis top bar, badges, round map and key hints (on Final only the map and the key hints).
	-- (2026-10-28, old HUD cleanup stage 4) the HUDNew key rows (KeyBar Board / Melee / Emote / Menu, bindKey) are gone
	-- (2026-10-29, stage 5) and so are the Trythis top bar and badges: Trythis binds the map and the hints on either
	-- design (MapAndKeys is no longer read)
	if trythis then
		self._try = Trythis.new({
			Gui = gui,
			Root = root,
			Store = options.Store,
			Motion = options.Motion,
			Lib = {
				Ui = Ui,
				TimerModel = TimerModel,
				KillBarModel = KillBarModel,
				Remaining = GameplayScreen.remaining,
				HudKeycaps = HudKeycaps,
			},
			Act = function(name: string)
				act(self, name)
			end,
			Button = function(target: Instance?, call: () -> ())
				button(self, target, call)
			end,
			KeyText = keyText,
			Config = config,
			Grenade = function(entry: any): (string?, number)
				return GameplayHUDNew.grenadeOf(entry)
			end,
			Refuse = function()
				pcall(UiFx.PlaySound, UiFx.Sounds.Error)
			end,
			-- (2026-11-13, audit client_ui_hud#62) with SameGPress the G hint's click is the G slot's press (true = handled)
			PressG = function(now: number): boolean
				if GameplayHUDNew.SameGPress ~= true or self._abilities.G == nil then
					return false
				end
				self:PressG(now)
				return true
			end,
			MapAndKeys = designFinal, -- (2026-10-21, FinalGameplayHUD)
		})
	end
	-- (2026-10-21, FinalGameplayHUD) the Final parts: clock + mode, Points splats, top 10, tag counter, M MAP plate, the
	-- announcement plate + ability banner (Final.Announce), the coin feed + currency pill (Final.Coins)
	if final then
		local okFinal, built = pcall(Final.new, {
			Gui = gui,
			Root = root,
			Store = options.Store,
			Motion = options.Motion,
			Feats = options.Feats,
			Lib = {
				Ui = Ui,
				TimerModel = TimerModel,
				KillBarModel = KillBarModel,
				Remaining = GameplayScreen.remaining,
				TierOf = GameplayHUDNew.tierOf,
			},
			Refuse = function()
				pcall(UiFx.PlaySound, UiFx.Sounds.Error)
			end,
		})
		if okFinal then
			self._final = built
		else
			warn("[GameplayHUDNew] Final.new: " .. tostring(built))
		end
	end
	-- (2026-10-19, WeaponSlots) the card row
	if cardRow and Cards ~= nil then
		local ok, made = pcall(makeCards, self, options)
		if ok and made ~= nil then
			self._gunCards = made
		elseif not ok then
			warn("[GameplayHUDNew] the card row did not bind: " .. tostring(made))
		end
	end
	-- (2026-10-28, old HUD cleanup stage 4) the old designs' parts nothing draws any more stay hidden, so an old template
	-- shows nothing half-drawn (once: GameplayScreen only shows Top and the KeyBar themselves, nothing in them)
	local retired: { string } = { "AllyPoints", "EnemyPoints" } -- the 10-16 HUDNew Points splats
	if not trythis then
		-- the HUDNew top (its clock, roster and Leading!) and key rows; on Trythis / Final, Trythis binds the KeyBar
		for _, path in { "Top.Score", "Top.Ally", "Top.Enemy", "Leading" } do
			table.insert(retired, path)
		end
		for _, row in { "BoardBtn", "MeleeBtn", "EmoteBtn", "MenuBtn" } do
			table.insert(retired, "KeyBar." .. row)
		end
	elseif not designFinal then
		-- (2026-10-29, old HUD cleanup stage 5) a Design = "Trythis" template: the Trythis top bar (its clock pill,
		-- score pills, meter + tick and player cards) and its Leading! badges; Trythis binds only the map and the hints
		for _, name in { "TimerPill", "AllyScore", "EnemyScore", "Meter", "Tick", "Ally", "Enemy" } do
			table.insert(retired, "Top." .. name)
		end
		table.insert(retired, "Leading")
		table.insert(retired, "LeadingR")
	end
	if self._final == nil then
		table.insert(retired, "CoinFeed") -- the coin lines' box (on Final, Final.Coins keeps it hidden)
	end
	if self._gunCards == nil then
		table.insert(retired, "GunSlots") -- the gun plates: only a card row is drawn
		self._slotsFrame = nil -- (the map rule below never shows it again)
	end
	for _, path in retired do
		local part = Ui.gui(root, path)
		if part ~= nil then
			part.Visible = false
		end
	end
	-- (2026-11-09, GameplayShowcase) the Server Status row takes over from the bottom version line
	local statusRoot = Ui.gui(root, "ServerStatus")
	if statusRoot ~= nil and ServerStatus ~= nil then
		local ok, status = pcall(ServerStatus.new, {
			Root = statusRoot,
			Motion = options.Motion,
			Country = function(): string?
				return self._country
			end,
		})
		if ok then
			self._status = status
			if self._version ~= nil then
				(self._version :: GuiObject).Visible = false
				self._version = nil
			end
		else
			warn("[GameplayHUDNew] ServerStatus: " .. tostring(status))
		end
	end
	-- (2026-11-18, FinalV5) the Slant HP bar, the Quick Melee pill, D1 (none of them on FinalV4)
	local okV5, errV5 = pcall(bindFinalV5, self, root, options)
	if not okV5 then
		warn("[GameplayHUDNew] FinalV5 parts: " .. tostring(errV5))
	end
	-- the version line's country (async; the line shows without it until it arrives)
	task.spawn(function()
		local player = Players.LocalPlayer
		if player == nil then
			return
		end
		local ok, code = pcall(function()
			return game:GetService("LocalizationService"):GetCountryRegionForPlayerAsync(player)
		end)
		if ok and type(code) == "string" and code ~= "" then
			self._country = code
		end
	end)
	return self
end

------------------------------------------------------------------------------------------------
-- Steps: events and coins (for Final), HP bar, gun row, abilities, version
------------------------------------------------------------------------------------------------

-- (2026-10-21, FinalGameplayHUD) every MatchHud event (MatchHud._onEvent forwards it): the Final parts take what they
-- need (eliminations for everyone's streaks and the top 10's sprays, flag banners); other designs ignore it
function GameplayHUDNew.OnEvent(self: GameplayHUDNew, name: string, payload: any, now: number?, extra: any)
	if self._final ~= nil then
		self._final:OnEvent(name, payload, now or self._now, extra)
	end
end

-- the coins the viewer earned (KillRewards' Lines): (2026-10-21, FinalGameplayHUD) the Final parts show them (Final.XPFeed's
-- lines, Final.Coins' pill and flying coins). (2026-10-28, old HUD cleanup stage 4) no coin lines of their own here any
-- more: without the Final binder nothing shows them
function GameplayHUDNew.OnReward(self: GameplayHUDNew, lines: { any }, now: number?)
	if self._final ~= nil then
		self._final:OnReward(lines, now or self._now)
	end
end

-- (2026-11-18, FinalV5 M4 / M5) the Slant bar: the live entrance (pose + pour) and number; a hit cuts the green at once and
-- shows the white chunk (LastHitHold, then LastHitFade Quad In); a rise moves the edge linearly; Missing (red) is the rest
local function stepSlant(self: GameplayHUDNew, now: number, entry: any)
	local s = self._slant :: any
	setScale(s.Pose, pose(self, "Health", now).Scale)
	if entry == nil then
		return
	end
	local max = if entry.MaxHP > 0 then entry.MaxHP else 200
	local hp = if entry.Alive then math.clamp(entry.HP, 0, max) else 0 -- (D5) no overheal: the bar ends at MaxHP
	local fraction = hp / max
	local fill = pour(self, "Health", now)
	local target = fraction * fill
	if s.Hp >= 0 and fraction < s.Hp - 1e-4 then
		-- (M4) a hit: the white chunk from the new edge to the old (the edge as it was drawn)
		s.HitFrom, s.HitTo, s.HitAt = target, math.max(s.Shown, target), now
	end
	s.Hp = fraction
	if target < s.Shown or fill < 1 then
		s.Shown = target
		s.RiseTo = target
		s.RiseAt = -math.huge
	elseif target > s.Shown then
		-- (M5) a rise (regen's 0.1 s updates): to each new value over RiseTime s, linearly
		if target ~= s.RiseTo or s.RiseAt == -math.huge then
			s.RiseFrom, s.RiseTo, s.RiseAt = s.Shown, target, now
		end
		local u = math.clamp((now - s.RiseAt) / GameplayHUDNew.RiseTime, 0, 1)
		s.Shown = s.RiseFrom + (s.RiseTo - s.RiseFrom) * u
	end
	local shown = s.Shown
	GameplayHUDNew.showCrop(s.Fill, 0, shown)
	GameplayHUDNew.showCrop(s.Dots, 0, if shown > GameplayHUDNew.CropMin then s.DotsA + s.DotsB * shown else 0)
	local age = now - s.HitAt
	local hold, fade = GameplayHUDNew.LastHitHold, GameplayHUDNew.LastHitFade
	local alpha = if age < 0 then 0 elseif age < hold then 1 elseif age < hold + fade then 1 - ((age - hold) / fade) ^ 2 else 0
	local chunk = s.LastHit :: Crop?
	if chunk ~= nil then
		if alpha > 0.001 then
			GameplayHUDNew.showCrop(chunk, math.max(s.HitFrom, shown), s.HitTo)
			imageAlpha(chunk.Part, alpha)
		elseif chunk.Part.Visible then
			chunk.Part.Visible = false
		end
	end
	local shownHp = if fill < 1 then math.floor(max * shown + 0.5) else math.floor(hp + 0.5)
	setText(s.Value, tostring(shownHp))
	local low = fraction <= GameplayHUDNew.CritAt and entry.Alive
	setScale(s.ValuePose, if low then 1 + 0.06 * math.max(0, math.sin(now * 7.5)) else 1)
	self._inspect.Hp = {
		Look = "Slant",
		Fraction = fraction,
		Shown = shown,
		Low = low,
		Value = shownHp,
		LastHit = if alpha > 0.001 then { From = math.max(s.HitFrom, shown), To = s.HitTo, Alpha = alpha } else nil,
	}
end

local function stepPlayer(self: GameplayHUDNew, frame: FrameInfo, now: number, entry: any)
	if self._slant ~= nil then
		stepSlant(self, now, entry) -- (2026-11-18, FinalV5) the Slant bar instead
		return
	end
	setScale(self._playerPose, pose(self, "Health", now).Scale)
	if entry == nil then
		return
	end
	local max = if entry.MaxHP > 0 then entry.MaxHP else 200
	local hp = if entry.Alive then math.clamp(entry.HP, 0, max) else 0
	local fraction = hp / max
	if fraction < self._hp - 1e-4 then
		self._hitAt = now
		self._trailHoldUntil = now + GameplayHUDNew.TrailHold
	end
	self._hp = fraction
	local fill = pour(self, "Health", now)
	local target = fraction * fill
	if target > self._hpShown then
		self._hpShown = math.min(target, self._hpShown + math.max(1.2, (target - self._hpShown) * 8) * frame.Dt)
	else
		self._hpShown = target
	end
	if self._trailShown < self._hpShown then
		self._trailShown = self._hpShown
	elseif now >= self._trailHoldUntil then
		self._trailShown = math.max(self._hpShown, self._trailShown - GameplayHUDNew.TrailRate * frame.Dt)
	end
	local home = self._barHome
	if home ~= nil then
		for _, pair in { { self._fill, self._hpShown }, { self._trail, self._trailShown } } do
			local bar = pair[1] :: GuiObject?
			if bar ~= nil then
				local w = math.clamp(pair[2] :: number, 0, 1) * self._barW
				bar.Size = UDim2.new(w, 0, home.Y.Scale, home.Y.Offset)
				bar.Position = UDim2.new(self._barLeft + w * bar.AnchorPoint.X, 0, bar.Position.Y.Scale, bar.Position.Y.Offset)
				bar.Visible = w > 0.002
			end
		end
	end
	local low = fraction <= GameplayHUDNew.CritAt and entry.Alive
	local glow = if low then 0.1 + 0.1 * math.sin(now * 8) else 0
	if self._fillPaint ~= nil then
		local top, bottom = GameplayHUDNew.fillColors(fraction)
		;(self._fillPaint :: UIGradient).Color = ColorSequence.new(lighten(top, glow), lighten(bottom, glow))
	end
	local shownHp = if fill < 1 then math.floor(max * self._hpShown + 0.5) else math.floor(hp + 0.5)
	setText(self._cur, tostring(shownHp))
	setText(self._max, tostring(math.floor(max)))
	local pulse = if low then 1 + 0.06 * math.max(0, math.sin(now * 7.5)) else 1
	setScale(self._curPose, pulse * kick(now - self._hitAt, 0.12, 0.3))
	-- (M16) the bar shakes on a hit (5 design px, 0.22 s)
	local player, home = self._player, self._playerHome
	if player ~= nil and home ~= nil then
		local age = now - self._hitAt
		if age >= 0 and age < 0.22 then
			local amount = 1 - age / 0.22
			player.Position = home + UDim2.fromScale(amount * 5 / 1920 * math.sin(age * 90), amount * 4 / 1080 * math.cos(age * 70))
		elseif player.Position ~= home then
			player.Position = home
		end
	end
	self._inspect.Hp = {
		Fraction = fraction,
		Shown = self._hpShown,
		Trail = self._trailShown,
		Low = low,
		Native = home ~= nil,
		Width = if home ~= nil and self._fill ~= nil then (self._fill :: GuiObject).Size.X.Scale else nil,
	}
end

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

-- (2026-10-19, Trythis H4) the G slot's item and the ServerTime its cooldown ends (0: none), as the ability slot reads
-- them; (2026-11-03, weapon balance) the Ink RPG has a cooldown too (WeaponService writes the same GrenadeLockedUntil)
function GameplayHUDNew.grenadeOf(entry: any): (string?, number)
	if entry == nil then
		return nil, 0
	end
	local item = slotWeapon(entry, 3) or (if entry.SubWeaponId ~= "" then entry.SubWeaponId else "InkGrenade")
	return item, tonumber(entry.GrenadeLockedUntil) or 0
end

-- (2026-10-16, user: "Make sure the background glow gets scaled correctly to the name") a tier state's blurred Bar over
-- its name as in Figma: exactly the rendered text's width plus the blur's margin (16 design px a side), centred on the
-- words (right-aligned or centred labels alike); `designHeight` = the state frame's design height (29 weapon, 15 ability).
GameplayHUDNew.GlowPad = 16
function GameplayHUDNew.glowBox(textLeft: number, textWidth: number, frameLeft: number, frameWidth: number, k: number): (number, number)
	local width = textWidth + 2 * GameplayHUDNew.GlowPad * k
	local centre = textLeft + textWidth / 2
	return (centre - frameLeft) / frameWidth, width / frameWidth
end
local function fitGlow(state: GuiObject, bar: ImageLabel?, label: TextLabel?, designHeight: number)
	if bar == nil or label == nil then
		return
	end
	local size = state.AbsoluteSize
	local bounds = label.TextBounds.X
	if size.X <= 1 or size.Y <= 1 or bounds <= 0 or label.AbsoluteSize.X <= 0 then
		return -- not laid out yet (specs, the first frame)
	end
	local left: number
	if label.TextXAlignment == Enum.TextXAlignment.Right then
		left = label.AbsolutePosition.X + label.AbsoluteSize.X - bounds
	elseif label.TextXAlignment == Enum.TextXAlignment.Left then
		left = label.AbsolutePosition.X
	else
		left = label.AbsolutePosition.X + (label.AbsoluteSize.X - bounds) / 2
	end
	local x, w = GameplayHUDNew.glowBox(left, bounds, state.AbsolutePosition.X, size.X, size.Y / designHeight)
	local want = UDim2.new(x, 0, bar.Position.Y.Scale, 0)
	if math.abs(bar.Size.X.Scale - w) > 1e-3 then
		bar.Size = UDim2.new(w, 0, bar.Size.Y.Scale, 0)
	end
	if bar.Position ~= want then
		bar.Position = want
	end
end

-- (2026-11-07, Weapons Frame & Settings: reference/weapons_frame_settings/build/CHANGES.md) a name's colour gradient
-- across its words, as Figma draws it: a UIGradient spans the label's whole box (525 design px for a right-aligned name),
-- so the authored keys are squeezed into the words' span (the end colour outside it). Only with WeaponName attribute
-- GradientFit = true (the new template). The authored keys live on the gradient (attribute FitBase): a weak table keyed by
-- the gradient lost them whenever its Lua wrapper was collected, and the fit then squeezed its own output frame after
-- frame (live playtest 2026-11-07: 9 keys, the middle colour pushed to 0.9999).
function GameplayHUDNew.fitKeys(keys: { ColorSequenceKeypoint }, lo: number, span: number): ColorSequence
	local out: { ColorSequenceKeypoint } = {}
	local last = -1
	local function add(t: number, value: Color3)
		t = math.clamp(t, 0, 1)
		if t > last + 1e-4 then
			table.insert(out, ColorSequenceKeypoint.new(t, value))
			last = t
		end
	end
	add(0, keys[1].Value)
	for _, k in keys do
		add(lo + k.Time * span, k.Value)
	end
	if last < 1 then
		if last > 1 - 1e-4 then
			out[#out] = ColorSequenceKeypoint.new(1, keys[#keys].Value)
		else
			table.insert(out, ColorSequenceKeypoint.new(1, keys[#keys].Value))
		end
	end
	return ColorSequence.new(out)
end
local function fitGradient(label: TextLabel?)
	local g = if label ~= nil then label:FindFirstChildOfClass("UIGradient") else nil
	if label == nil or g == nil then
		return
	end
	local width, bounds = label.AbsoluteSize.X, label.TextBounds.X
	if width <= 1 or bounds <= 0 then
		return -- not laid out yet
	end
	local keys = g:GetAttribute("FitBase")
	if typeof(keys) ~= "ColorSequence" then
		keys = g.Color
		g:SetAttribute("FitBase", keys)
	end
	local span = math.clamp(bounds / width, 0.01, 1)
	local lo = if label.TextXAlignment == Enum.TextXAlignment.Right then 1 - span elseif label.TextXAlignment == Enum.TextXAlignment.Left then 0 else (1 - span) / 2
	local want = GameplayHUDNew.fitKeys(keys.Keypoints, lo, span)
	if g.Color ~= want then
		g.Color = want
	end
end

-- the name in its tier's look (the five state layers; the Bar is sized to the text)
local function showName(self: GameplayHUDNew, text: string, tier: string, alpha: number)
	local frame = self._weaponName
	if frame == nil or self._nameToCards then
		return -- (2026-11-18, FinalV5) a Showcase row draws its own name (Cards)
	end
	for _, t in GameplayHUDNew.TierOrder do
		local state = Ui.gui(frame, t)
		if state == nil then
			continue
		end
		local on = t == tier and text ~= ""
		state.Visible = on
		if on then
			local label = Ui.find(state, "Text")
			setText(label, text)
			textAlpha(label, alpha)
			local bar = Ui.image(state, "Bar")
			imageAlpha(bar, alpha)
			fitGlow(state, bar, Ui.textLabel(label), 29)
			if frame:GetAttribute("GradientFit") == true then
				fitGradient(Ui.textLabel(label)) -- (2026-11-07)
			end
		end
	end
end

makeCards = function(self: any, options: Options): any
	return Cards.new({
		Root = self._slotsFrame,
		Name = self._weaponName,
		Motion = options.Motion,
		Input = options.Input,
		Lib = {
			Ui = Ui,
			HudMotion = HudMotion,
			WeaponIcon = WeaponIcon,
			TierOf = GameplayHUDNew.tierOf,
			ItemName = itemName,
			KeyText = keyText,
			SlotWeapon = slotWeapon,
			-- the name in its tier's look: the live states, alpha and glow fit (showName), untouched
			ShowName = function(text: string, tier: string, alpha: number)
				showName(self, text, tier, alpha)
			end,
			Sound = function(name: string)
				local sound = UiFx.Sounds[name]
				if sound ~= nil then
					pcall(UiFx.PlaySound, sound)
				end
			end,
			Button = function(target: Instance?, call: () -> ())
				button(self, target, call)
			end,
			Act = function(name: string, ...: any)
				act(self, name, ...)
			end,
			TouchSlots = GameplayHUDNew.TouchSlots,
		},
	})
end

local function stepSlots(self: GameplayHUDNew, frame: FrameInfo, now: number, entry: any)
	local cards = self._gunCards
	if cards == nil then
		return -- (2026-10-28, old HUD cleanup stage 4) no card row: the gun row stays hidden (the plates went)
	end
	-- (2026-10-19, WeaponSlots) the card row lands, sizes, paints and names itself (Cards W1-W9): no panel pose / slide
	setScale(self._slotsPose, 1)
	cards:Step(frame, now, entry)
	self._inspect.Slots = cards:Inspect()
end

local function abilityIcon(self: GameplayHUDNew, ability: Ability, item: string?)
	local icon = ability.Icon
	if icon == nil or item == ability.IconKey then
		return
	end
	ability.IconKey = item
	local frame = self._abilitiesFrame
	if ability.Key == "G" then
		pcall(WeaponIcon.Clear, icon)
		local ok, shown = pcall(WeaponIcon.Set, icon, item, Vector2.new(1, 1), "Model")
		icon.Image = ""
		icon.ImageTransparency = if ok and shown then 1 else 0
	else
		local image = if frame ~= nil then (frame:GetAttribute("Icon_" .. tostring(item)) or frame:GetAttribute("IconDefault")) else nil
		if type(image) == "string" and image ~= "" then
			icon.Image = image
		end
	end
end

local function setTier(group: GuiObject?, tier: string, text: string, alpha: number)
	if group == nil then
		return
	end
	for _, t in GameplayHUDNew.TierOrder do
		local state = Ui.gui(group, t)
		if state ~= nil then
			state.Visible = t == tier
			if t == tier then
				local label = Ui.find(state, "Text")
				setText(label, text)
				textAlpha(label, alpha)
				local bar = Ui.image(state, "Bar")
				imageAlpha(bar, alpha)
				fitGlow(state, bar, Ui.textLabel(label), 15)
			end
		end
	end
end

local function stepAbilities(self: GameplayHUDNew, frame: FrameInfo, now: number, entry: any)
	local device = frame.Device
	local touch = device == "Touch"
	local abilities, home = self._abilitiesFrame, self._abilitiesHome
	if abilities ~= nil and home ~= nil then
		abilities.Position = if touch then GameplayHUDNew.TouchAbilities else home
	end
	local specialConfig = config("SpecialConfig")
	local subConfig = config("SubWeaponConfig")
	local lockCfg = if type(specialConfig) == "table" then specialConfig.Lock else nil
	local specialTotal = if type(lockCfg) == "table" and type(lockCfg.UseSeconds) == "number" then lockCfg.UseSeconds elseif type(lockCfg) == "table" and type(lockCfg.Seconds) == "number" then lockCfg.Seconds else GameplayHUDNew.Cooldown
	local grenadeTotal = if type(subConfig) == "table" and type(subConfig.GrenadeCooldown) == "number" and subConfig.GrenadeCooldown > 0 then subConfig.GrenadeCooldown else GameplayHUDNew.Cooldown
	local out = {}
	for index, key in { "X", "G", "Z" } do
		local ability = self._abilities[key]
		if ability == nil then
			continue
		end
		local p = pose(self, "Ability" .. index, now)
		-- what's in the slot and its cooldown
		local item: string?, lockedUntil: number, total: number = nil, 0, GameplayHUDNew.Cooldown
		if entry ~= nil then
			if key == "X" then
				item = if entry.SpecialId ~= "" then entry.SpecialId else nil
				lockedUntil = entry.SpecialLockedUntil or 0
				total = specialTotal
				-- (2026-11-03, weapon balance) a special with its own Cooldown (BalanceConfig) counts down from it
				local specials = if type(specialConfig) == "table" then specialConfig.Specials else nil
				local own = if item ~= nil and type(specials) == "table" and type(specials[item]) == "table" then specials[item].Cooldown else nil
				if type(own) == "number" and own > 0 then
					total = own
				end
			elseif key == "G" then
				local utility = slotWeapon(entry, 3)
				item = utility or (if entry.SubWeaponId ~= "" then entry.SubWeaponId else "InkGrenade")
				-- (2026-11-03, weapon balance) the Ink RPG has a cooldown too (WeaponService writes GrenadeLockedUntil)
				lockedUntil = entry.GrenadeLockedUntil or 0
				total = grenadeTotal
				if item == "InkRPG" then
					local weaponConfig = config("WeaponConfig")
					local weapons = if type(weaponConfig) == "table" then weaponConfig.Weapons else nil
					local rpg = if type(weapons) == "table" then weapons.InkRPG else nil
					if type(rpg) == "table" and type(rpg.Cooldown) == "number" and rpg.Cooldown > 0 then
						total = rpg.Cooldown
					end
				end
			end
		end
		if key == "Z" then
			item = "RainCloud"
		end
		local remaining = lockedUntil - frame.ServerNow
		local locked = remaining > 0
		if locked and not ability.Locked then
			-- a new cooldown: a use (a lock that starts near full) floods in; a spawn lock just shows its level
			ability.UseAt = now
		elseif not locked and ability.Locked then
			ability.ReadyAt = now
			-- (2026-10-21, FinalGameplayHUD N8, D13) the Final HUD's ready banner for the special and the grenade
			if self._final ~= nil and (key == "X" or key == "G") and item ~= nil then
				local okReady, errReady = pcall(self._final.AbilityReady, self._final, key, item, GameplayHUDNew.tierOf(item), now)
				if not okReady then
					warn("[GameplayHUDNew] Final:AbilityReady: " .. tostring(errReady))
				end
			end
		end
		ability.Locked = locked
		ability.LockUntil = lockedUntil
		ability.Item = item
		abilityIcon(self, ability, item)
		-- the level (0..1): floods to the level in 0.18 s after a use, then drains with the time left
		local level = GameplayHUDNew.liquidLevel(remaining, total)
		local flood = math.clamp((now - ability.UseAt) / 0.18, 0, 1)
		ability.Level = level * outCubic(flood)
		local whole = if locked then math.ceil(remaining - 1e-6) else nil
		if whole ~= ability.Whole then
			if whole ~= nil then
				ability.SecondAt = now
			end
			ability.Whole = whole
		end
		local body, wave, liquid = ability.Body, ability.Wave, ability.Liquid
		local showLiquid = ability.Level > 0.004
		if liquid ~= nil then
			liquid.Visible = showLiquid
		end
		if body ~= nil then
			body.Size = UDim2.fromScale(1, ability.Level)
			body.Position = UDim2.fromScale(0.5, 1 - ability.Level / 2)
		end
		if wave ~= nil and showLiquid then
			-- (§4) a wavy, sloshing surface: 1.3 px idle, +4.5 at the use, +2.2 on each second
			local amp = 1.3 + 4.5 * math.exp(-(now - ability.UseAt) * 3) + 2.2 * math.exp(-(now - ability.SecondAt) * 4)
			wave.Position = UDim2.fromScale(0.5, 1 - ability.Level)
			for i, bump in ability.Bumps do
				local y = 0.5 + (amp / 33) * math.sin(now * 5.2 + i * 1.1)
				bump.Position = UDim2.fromScale((i - 1) / 6, y)
			end
		end
		for i, bubble in ability.Bubbles do
			local period = 1.4 + i * 0.27
			local phase = ((now + i * 0.53) % period) / period
			local top = 1 - ability.Level
			local y = 1 - phase * (1 - top)
			bubble.Visible = showLiquid and ability.Level > 0.12 and y > top + 0.04
			bubble.Position = UDim2.fromScale(0.25 + 0.25 * (i - 1) + 0.04 * math.sin(now * 3 + i), y)
		end
		-- the number, the key, the name, the icon
		local refusedAge = now - ability.RefusedAt
		local countText = if ability.Soon then "SOON" elseif locked then tostring(whole) else ""
		setText(ability.Count, countText)
		if ability.Count ~= nil and ability.Count:IsA("GuiObject") then
			(ability.Count :: GuiObject).Visible = countText ~= ""
		end
		setColor(ability.Count, if refusedAge >= 0 and refusedAge < 0.32 then REFUSED_RED else WHITE)
		setScale(ability.CountPose, (if ability.Soon then 0.6 else 1) * (if locked then stampAt(now - ability.SecondAt, 1.35) else 1))
		local keyLabel = keyText(if key == "X" then "Special" elseif key == "G" then "SubWeapon" else "Ability2", device)
		setText(ability.KeyText, keyLabel)
		if ability.KeyText ~= nil and ability.KeyText:IsA("GuiObject") then
			(ability.KeyText :: GuiObject).Visible = keyLabel ~= ""
		end
		textAlpha(ability.KeyText, if locked or ability.Soon then 0.45 else 1)
		-- (2026-11-18, FinalV5 D10) a key drawn as a badge under its card (Badge = true): its background dims with its letter
		local badge = ability.KeyText
		if badge ~= nil and badge:IsA("GuiObject") and badge:GetAttribute("Badge") == true then
			local base = tonumber(badge:GetAttribute("BadgeBg")) or 0.1
			local t = 1 - (1 - base) * (if locked or ability.Soon then 0.45 else 1)
			if math.abs(badge.BackgroundTransparency - t) > 1e-3 then
				badge.BackgroundTransparency = t
			end
		end
		local tier = GameplayHUDNew.tierOf(item)
		ability.Tier = tier
		setTier(ability.Names, tier, itemName(item), if locked or ability.Soon then 0.35 else 1)
		local icon = ability.Icon
		if icon ~= nil then
			-- gone while cooling; it stamps back when ready (a light shine is the pop); SOON stays dim
			icon.Visible = not locked
			if ability.Key ~= "G" then
				icon.ImageTransparency = if ability.Soon then 0.5 else 0
				icon.ImageColor3 = if ability.Soon then Color3.fromRGB(170, 170, 180) else WHITE
			end
			setScale(ability.IconPose, if not locked then stampAt(now - ability.ReadyAt, 1.3) else 1)
		end
		-- the slot: a small press on use (0.93 -> 1.06 -> 1); a refused press shakes +-7 px for 0.32 s
		local press = if now - ability.UseAt < HudMotion.pressEnd() then HudMotion.press(now - ability.UseAt) else 1
		setScale(ability.Pose, p.Scale * press)
		local shake = if refusedAge >= 0 and refusedAge < 0.32 then 7 * math.sin(refusedAge * 60) * (1 - refusedAge / 0.32) else 0
		ability.Frame.Position = ability.Home + UDim2.fromScale(shake / 364, 0)
		ability.Frame.Rotation = p.Rotation
		out[key] = { Item = item, Tier = tier, Locked = locked, Remaining = if locked then remaining else 0, Level = ability.Level, Count = countText, Soon = ability.Soon }
	end
	setScale(self._abilitiesPose, 1)
	self._inspect.Abilities = out
end

-- (2026-11-13, audit client_ui_hud#62) a G press on the HUD: the G slot's tap and, with SameGPress, the G hint's click.
-- Refused while the slot is locked (with SameGPress not the Ink RPG's: its G press picks its slot, as the G key does),
-- else the Grenade action (MatchHud: a tap of G = a quick throw, or the RPG's slot)
function GameplayHUDNew.PressG(self: GameplayHUDNew, now: number?)
	local ability = self._abilities.G
	local rpgFree = GameplayHUDNew.SameGPress == true and ability ~= nil and ability.Item == "InkRPG"
	if ability ~= nil and ability.Locked and not rpgFree then
		self:Refused("G", now or self._now)
	else
		act(self, "Grenade")
	end
end

function GameplayHUDNew.Refused(self: GameplayHUDNew, key: string, now: number?)
	local ability = self._abilities[key]
	if ability ~= nil then
		ability.RefusedAt = now or self._now
		pcall(UiFx.PlaySound, UiFx.Sounds.Error)
	end
	if self._try ~= nil then
		self._try:Refused(key, now or self._now) -- (H4) the G hint shakes with the slot
	end
end

-- (2026-10-19, WeaponSlots W6) a slot key or tap on the card row (refused when the game can't switch to it) / a refusal now
function GameplayHUDNew.SlotPressed(self: GameplayHUDNew, index: number, now: number?)
	if self._gunCards ~= nil then
		self._gunCards:Pressed(index, now or self._now)
	end
end
function GameplayHUDNew.SlotRefused(self: GameplayHUDNew, index: number, now: number?)
	if self._gunCards ~= nil then
		self._gunCards:Refused(index, now or self._now)
	end
end

-- (2026-11-18, FinalV5 M11) the Quick Melee pill: the live Melee key (none on touch: the live MELEE button there), shown
-- while melee is on (MeleeConfig.Enabled) and the map is shut; a swing pops it PillPop -> 1 (Back Out), flashes its panel
-- (Quad Out) and drains the key's shade top-down over the cooldown (Linear)
local function outBack(u: number): number
	local k = 1.70158
	return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end
local function stepPill(self: GameplayHUDNew, frame: FrameInfo, now: number, info: StepInfo)
	local p = self._pill :: any
	if p == nil then
		return
	end
	local device = frame.Device
	local key = if device == "Touch" then "" else keyText("Melee", device)
	local enabled = true
	local melee = config("MeleeConfig")
	if type(melee) == "table" and type(melee.Enabled) == "function" then
		local ok, on = pcall(melee.Enabled)
		enabled = not ok or on ~= false
	end
	local shown = key ~= "" and enabled and info.MapOpen ~= true
	if p.Frame.Visible ~= shown then
		p.Frame.Visible = shown
	end
	if key ~= p.Text then
		p.Text = key
		setText(p.Key, key)
	end
	local age = now - p.SwingAt
	local popTime, flashTime = GameplayHUDNew.PillPopTime, GameplayHUDNew.PillFlashTime
	local pop = if age >= 0 and age < popTime then GameplayHUDNew.PillPop + (1 - GameplayHUDNew.PillPop) * outBack(age / popTime) else 1
	setScale(p.Pose, pose(self, "Weapons", now).Scale * pop)
	local flash = if age >= 0 and age < flashTime then (1 - age / flashTime) ^ 2 else 0
	local glow = p.Flash :: GuiObject?
	if glow ~= nil then
		local on = flash > 0.001
		if glow.Visible ~= on then
			glow.Visible = on
		end
		local t = 1 - GameplayHUDNew.PillFlash * flash
		if on and math.abs(glow.BackgroundTransparency - t) > 1e-3 then
			glow.BackgroundTransparency = t
		end
	end
	local left = if age >= 0 and age < p.Total then 1 - age / p.Total else 0
	local shade = p.Shade :: GuiObject?
	if shade ~= nil then
		local on = left > 0.002
		if shade.Visible ~= on then
			shade.Visible = on
		end
		local drain = p.Drain :: UIGradient?
		if on and drain ~= nil then
			-- the shade's top edge moves down: clear above 1 - left, its 55 % black below (a hard step)
			local edge = math.floor((1 - left) * 1000 + 0.5) / 1000
			if edge ~= p.DrainAt then
				p.DrainAt = edge
				local cut = math.min(edge, 0.998)
				drain.Transparency = if edge <= 0.001
					then NumberSequence.new(0)
					else NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(cut, 1),
						NumberSequenceKeypoint.new(cut + 0.001, 0),
						NumberSequenceKeypoint.new(1, 0),
					})
			end
		end
	end
	self._inspect.Pill = { Shown = shown, Key = key, Pop = pop, Flash = flash, Cooldown = left }
end

local function stepVersion(self: GameplayHUDNew, now: number, frame: FrameInfo)
	if self._status ~= nil then -- (2026-11-09) the Server Status row
		self._status:Step(frame)
		return
	end
	local version = self._version
	if version == nil then
		return
	end
	setScale(scaleOf(version), pose(self, "Mode", now).Scale)
	if now - self._versionAt < 1 then
		return
	end
	self._versionAt = now
	local ping = 0
	local player = Players.LocalPlayer
	if player ~= nil then
		local ok, value = pcall(function()
			return player:GetNetworkPing()
		end)
		ping = if ok and type(value) == "number" then math.floor(value * 1000 + 0.5) else 0
	end
	local parts = { "v" .. tostring(game.PlaceVersion) .. " (BETA)" }
	if self._country ~= nil then
		table.insert(parts, self._country :: string)
	end
	table.insert(parts, tostring(ping) .. "ms")
	local text = table.concat(parts, " \u{2022} ")
	setText(Ui.find(version, "Label"), text)
	self._inspect.Version = text
end

function GameplayHUDNew.Step(self: GameplayHUDNew, frame: FrameInfo, info: StepInfo)
	local now = frame.Now
	self._now = now
	self._serverNow = frame.ServerNow
	self._device = frame.Device
	self._visible = info.Visible ~= false
	-- under the open map the player's own parts step aside (the map's Super Jump bar sits there); Top and the KeyBar
	-- are GameplayScreen's (SetMapOpen / _showParts). (2026-10-16, Teleporting build) the kill feed too: it sat under the
	-- InkShot map's X close button (GameplayScreen only fills its rows; nothing else sets the frame's Visible).
	-- (2026-10-28, old HUD cleanup stage 4) not the coin feed any more: shown here every frame, it was hidden again by
	-- Final.Coins in the same Step (it shows no line on any template now); Final.Coins keeps it hidden on its own
	local mapOpen = info.MapOpen == true
	for _, part in { self._player, self._slotsFrame, self._abilitiesFrame, self._version, self._killFeed, if self._status ~= nil then self._status:Frame() else nil, if self._slant ~= nil then self._slant.Frame else nil } :: { any } do
		if part ~= nil and (part :: GuiObject).Visible == mapOpen then
			(part :: GuiObject).Visible = not mapOpen
		end
	end
	-- the old "TEAM DEATHMATCH" label stays in the template (the toast copies its look) but never shows
	if self._modeLabel ~= nil and (self._modeLabel :: GuiObject).Visible then
		(self._modeLabel :: GuiObject).Visible = false
	end
	local entry = self._store:Local()
	local try = self._try -- (2026-10-19) Trythis: the round map and the key hints (2026-10-29: its top bar went)
	local fin = self._final -- (2026-10-21, FinalGameplayHUD) the Final parts
	-- (2026-10-28, old HUD cleanup stage 4) one list for every design (the HUDNew stages went: clock, cards, points, coins,
	-- keys); a missing binder's stage does nothing
	local stages: { any } = {
		{ "trythis", function()
			if try ~= nil then
				try:Step(frame, info, entry)
			end
		end },
		{ "final", function()
			if fin ~= nil then
				fin:Step(frame, info, entry)
			end
		end },
		{ "player", function() stepPlayer(self, frame, now, entry) end },
		{ "slots", function() stepSlots(self, frame, now, entry) end },
		{ "abilities", function() stepAbilities(self, frame, now, entry) end },
		{ "pill", function() stepPill(self, frame, now, info) end }, -- (2026-11-18, FinalV5)
		{ "version", function() stepVersion(self, now, frame) end },
	}
	for _, stage in stages do
		local ok, err = pcall(stage[2])
		if not ok then
			warn("[GameplayHUDNew] " .. stage[1] .. ": " .. tostring(err))
		end
	end
end

-- (2026-11-10, weapon inspect D2; reference/weapon_inspect/build/hud/CHANGES.md) The key row's last pill on this screen:
-- "Inspect" or "Lobby" (Trythis:LastPill: the KeyBar's LastPill switch; "Lobby" on a template without the Inspect pill),
-- nil without the key hints' binder. MatchHud's Lobby key reads it: L leaves a running match only beside the Lobby pill.
function GameplayHUDNew.LastPill(self: GameplayHUDNew): string?
	local try = self._try
	if try == nil or type(try.LastPill) ~= "function" then
		return nil
	end
	return try:LastPill()
end

function GameplayHUDNew.Reset(self: GameplayHUDNew)
	self._hp = 1
	self._hpShown = 1
	self._trailShown = 1
	local slant = self._slant
	if slant ~= nil then
		-- (2026-11-18, FinalV5) the Slant bar starts over: no chunk, no rise, the next HP read as it is
		slant.Hp, slant.Shown, slant.RiseAt, slant.HitAt = -1, 1, -math.huge, -math.huge
	end
	if self._pill ~= nil then
		self._pill.SwingAt = -math.huge
	end
	for _, ability in self._abilities do
		ability.Locked = false
		ability.UseAt = -math.huge
		ability.IconKey = nil
	end
	if self._try ~= nil then
		self._try:Reset()
	end
	if self._final ~= nil then
		self._final:Reset() -- (2026-10-21, FinalGameplayHUD)
	end
	if self._gunCards ~= nil then
		self._gunCards:Reset()
	end
end

function GameplayHUDNew.Inspect(self: GameplayHUDNew): { [string]: any }
	local out = table.clone(self._inspect)
	out.Design = "GameplayHUDNew"
	out.Device = self._device
	out.ServerStatus = if self._status ~= nil then self._status:Inspect() else nil -- (2026-11-09)
	out.Visible = self._visible
	out.SlotCount = if self._gunCards ~= nil then 3 else 0
	out.SlotStyle = if self._gunCards ~= nil then "Cards" else nil -- (2026-10-28, old HUD cleanup stage 4) no "Plates"
	out.NameToCards = self._nameToCards -- (2026-11-18, FinalV5)
	out.RelandHold = self._relandHold
	out.AbilityCount = 0
	for _ in self._abilities do
		out.AbilityCount += 1
	end
	if self._try ~= nil then
		local t = self._try:Inspect()
		out.Design = "Trythis"
		out.Trythis = t
		out.Keys = t.Keys
		out.CardCount = t.CardCount
		out.KeyCount = t.HintCount -- (2026-10-29, old HUD cleanup stage 5) no Time / Cards / Leading: the top bar went
		out.LastPill = t.LastPill -- (2026-11-10, weapon inspect) "Inspect" | "Lobby"
	end
	if self._final ~= nil then
		-- (2026-10-21, FinalGameplayHUD)
		out.Design = "Final"
		out.Final = self._final:Inspect()
	end
	return out
end

function GameplayHUDNew.Destroy(self: GameplayHUDNew)
	-- (2026-11-18, FinalV5 D1) the re-land hold goes with this HUD
	local motion = self._motion
	if self._relandHold and motion ~= nil and type(motion.SetRelandHold) == "function" then
		pcall(motion.SetRelandHold, motion, nil)
		self._relandHold = false
	end
	if self._try ~= nil then
		self._try:Destroy()
	end
	if self._final ~= nil then
		self._final:Destroy() -- (2026-10-21, FinalGameplayHUD)
	end
	if self._gunCards ~= nil then
		self._gunCards:Destroy()
	end
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	local g = self._abilities.G
	if g ~= nil and g.Icon ~= nil then
		pcall(WeaponIcon.Clear, g.Icon :: ImageLabel)
	end
	for _, d in self._root:GetDescendants() do
		BASE[d] = nil -- (2026-11-12, audit client_ui_hud#19) the strong table forgets this HUD's parts
		if d:GetAttribute(RUNTIME) == true then
			d:Destroy()
		end
	end
end

return GameplayHUDNew
