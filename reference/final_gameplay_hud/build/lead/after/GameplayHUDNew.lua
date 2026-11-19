--!strict
--[[
	GameplayHUDNew (2026-10-16; plan reference/gameplay_hud_new/PLAN.md, build record reference/gameplay_hud_new/build/lead/
	CHANGES.md) — the binder of the user's Figma GameplayHUDNew match HUD (Splatoon UI › InkShot, 965:1066).
	GameplayScreen keeps everything else on the same ScreenGui (kill feed, crosshair + ink gauge, minimap card, banners,
	toast, overlays, the KeyBar's device / open-map visibility); HudCallouts draws Countdown / Callout / SpecialPrompt,
	DamageArcs the IncomingShot arc. MatchHud binds this module only when the GameplayHUDScreen template has the attribute
	Layout = "GameplayHUDNew" (into the screens.GameplayNew slot); the parked GameplayNew template
	(StarterGui.UI.Drafts.GameplayHUDScreen_GameplayNew) has none of these parts, so swapping it back is the rollback.

	Parts (under the clone's Screen):
	  Top.Score            Bar, Pill, Clock.Icon / Clock.Time (m:ss; yellow under 1:00, the clock red #ff4b4b in the
	                       last 10 s with a per-second punch: the same red as the countdown ring)
	  Top.Ally1-6 / Enemy1-6   (D11) each team's top 6 by kills, you always shown with your real rank, #1 next to the
	                       clock: Splat (RimEdge / Rim / Body / Drop1-4 grey shading painted in the team ink + white Gloss),
	                       Splat.Well.Avatar (headshot) + Well.X, Rank, Kills, HP.Track / Trail / Fill
	  AllyPoints / EnemyPoints   your team's score left: RimEdge / Rim / Body / Drop1-4 in the team ink, Score, Label;
	                       (M11) the ink splat on load-in and every score
	  Leading              (D17) at the leader's end of the roster, hidden on a tie, in the leader's ink
	  CoinFeed.Line1 / Line2   (D12, C10) line prototypes: [+5 Coins] Kill, [+3 Coins] Headshot / Assist, [+5 Coins]
	                       Dominating; lines stamp in at the bottom, older ones spring up, each drips away after 3 s
	  Player               Track / Trail / Fill, Cur / Slash / Max: (2026-10-18, Figma 1042:600) native pills, Fill / Trail
	                       sized by width (the round end stays) and the fill's UIGradient painted by fillColors; the older
	                       one-colour pictures cropped by a UIGradient "Crop" still work (fix7_rollback.lua)
	  GunSlots.Slot1-3     (§3) the held slot is 110, the others 100 (a critically damped spring, no overshoot), the row's
	                       right edge fixed; Render = the gun model (WeaponIcon), oversized and tilted as drawn;
	                       Numbers.Num1-3 above every slot at its top-right; WeaponName.<Tier>.Bar / Text = the held gun's
	                       name in its rarity's look (D1 / D2 / D3; ItemRarity), a 0.15 s cross-fade on a switch
	  Abilities.AbilityX / G / Z   (§4) X = the Special, G = the Ink Grenade (or the RPG: no cooldown), Z = Ability 2
	                       (SOON): Base, Clip.Liquid (Cooldown + Wave bumps) + Clip.Bubble1-3, Icon (oversized), Names.<Tier>,
	                       Count, Key; the cooldown counts down from the ServerTime attributes SpecialLockedUntil /
	                       GrenadeLockedUntil (10 s); a press while cooling (or SOON) shakes and flashes red
	  KeyBar.BoardBtn / MeleeBtn / EmoteBtn / MenuBtn   Label + Keycap.Key: Score (TAB), Melee (F), Emote ↔ Drop (B, while
	                       carrying the flag: InputController.FlagCarry), Menu (K = Settings)
	  Version              (D13) "v<PlaceVersion> (BETA) • <country> • <ping>ms"
	Every button calls options.Actions (MatchHud wires them to the same functions as the keys).
	(2026-10-19, Trythis: reference/gameplay_hud_trythis/build/lead/CHANGES.md) A template with Design = "Trythis"
	(Layout stays "GameplayHUDNew") has the Figma Trythis top bar, Leading / LeadingR badges, round Minimap and the
	Settings / Leaderboard / Grenade / Lobby key hints instead of Top.Score / the Points splats / Leading.Bg / the old
	KeyBar rows: the child module Trythis binds and steps those (info.LobbyTone drives the L hint); the guns, abilities,
	HP bar, coin feed and version line stay here. The parked GameplayHUDNew template has no Design: swapping it back
	is the rollback.
	(2026-10-19, WeaponSlots: reference/gameplay_hud_trythis/build/weapons/CHANGES.md) A GunSlots with SlotStyle = "Cards" is
	the Figma WeaponSlots card row (1098:2766): the child module Cards binds and steps its Slot1-3 cards and keeps the name
	states (WeaponName) 8 px left of them, their look untouched; the plate code here stands down. Slot keys / taps reach it
	through :SlotPressed (W6 refusals). The parked plate template has no SlotStyle: swapping it back is the rollback.

	  GameplayHUDNew.new(options) -> GameplayHUDNew?   (nil when the screen has no Abilities.AbilityX: not this template)
	  :Step(frame, info)   frame = GameplayScreen.FrameInfo; info { Visible, MapOpen, BoardOpen }
	  :OnReward(lines, now)   the coins the viewer earned: { { Kind, Label, Amount } } (KillRewards' Lines)
	  :Refused(key, now)      a press the cooldown refuses ("X" / "G" / "Z"): shake + red flash
	  :SlotPressed(index, now) / :SlotRefused(index, now)   (2026-10-19) the card row's W6 (no-ops on the plate row)
	  :Reset() / :Inspect() -> { Design = "GameplayHUDNew", ... } / :Destroy()
	Pure helpers (specs): GameplayHUDNew.tierOf, slotLayout, cropSequence, healthColor, fillColors, liquidLevel, coinText,
	flagLine
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

local GameplayHUDNew = {}
GameplayHUDNew.__index = GameplayHUDNew

local RUNTIME = "HudNewRuntime" -- every instance this binder makes carries it (Destroy removes them)
local WHITE = Color3.new(1, 1, 1)
local YELLOW = Color3.fromRGB(255, 226, 64)
local CLOCK_RED = Color3.fromRGB(255, 75, 75) -- (M12) the clock's red = the countdown ring's red
local REFUSED_RED = Color3.fromRGB(255, 90, 90)
local CARD_GREY = Color3.fromRGB(118, 116, 132)
local OUTLINE = Color3.fromRGB(10, 7, 18)

GameplayHUDNew.CritAt = 0.3 -- the live HP_LOW
GameplayHUDNew.TrailHold = 0.35
GameplayHUDNew.TrailRate = 1.3
GameplayHUDNew.CardGreyIn = 0.25
GameplayHUDNew.CardGreyOut = 0.3
GameplayHUDNew.EnemyHpWindow = 4 -- an enemy card shows its real HP for 4 s after losing some (the live rule)
GameplayHUDNew.CardsPerTeam = 6 -- (D11)
GameplayHUDNew.SlotIdle = 100 -- (D4) design px
GameplayHUDNew.SlotHeld = 110
GameplayHUDNew.SlotGap = 18
GameplayHUDNew.SlotSpring = { K = 420, C = 41 } -- critically damped (no overshoot), about 0.2 s
GameplayHUDNew.NameFade = 0.15 -- (M3) s
GameplayHUDNew.CoinLife = 3 -- (M15) s a coin line stays
GameplayHUDNew.CoinStep = 36 -- design px older lines spring up
GameplayHUDNew.CoinMax = 4
GameplayHUDNew.Cooldown = 10 -- (D9 / D10) s, when the configs can't be read
GameplayHUDNew.TouchSlots = UDim2.fromScale(0.5, 0.925) -- (D18) the gun row's spot on touch, bottom centre
GameplayHUDNew.TouchAbilities = UDim2.fromScale(0.5, 0.79)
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
-- (C10) the coin feed's words and icons per reward line
GameplayHUDNew.CoinWords = { Splat = "Kill", Headshot = "Headshot", Dominating = "Dominating", Assist = "Assist" }
local COIN_ICON: { [string]: string } = { Splat = "Line1", Headshot = "Line2", Dominating = "Line1", Assist = "Line2" }
-- (D20) the CTF call-outs: <the team's ink name> + the rest
GameplayHUDNew.FlagRest = { -- (HudCallouts:TeamCallout puts the space between the word and the rest)
	FlagTaken = { Mine = "Took Your Flag!", Other = "Took The Flag!" },
	FlagCaptured = "Captured The Flag!",
	FlagDropped = "Dropped The Flag!",
	FlagReturned = "Flag Returned!",
}
-- (D14) key-cap text for the hint rows when KeyHints has none yet
local KEY_FALLBACK: { [string]: { KeyboardMouse: string, Gamepad: string } } = {
	Emote = { KeyboardMouse = "B", Gamepad = "\u{2193}" },
	Drop = { KeyboardMouse = "B", Gamepad = "\u{2193}" },
	Melee = { KeyboardMouse = "F", Gamepad = "R3" },
	Menu = { KeyboardMouse = "K", Gamepad = "MENU" },
	Settings = { KeyboardMouse = "K", Gamepad = "MENU" },
	Special = { KeyboardMouse = "X", Gamepad = "Y" },
	SubWeapon = { KeyboardMouse = "G", Gamepad = "B" },
	Ability2 = { KeyboardMouse = "Z", Gamepad = "" },
}

export type FrameInfo = { Dt: number, Now: number, ServerNow: number, Device: string, Camera: Camera? }
export type StepInfo = { Visible: boolean, MapOpen: boolean, BoardOpen: boolean?, LobbyText: string?, LobbyTone: string? }
export type Options = {
	Gui: ScreenGui,
	Store: any,
	Motion: any?,
	Actions: { [string]: any }?,
	Input: any?,
	Feats: any?, -- (2026-10-21, FinalGameplayHUD D11) MatchHud's KillFeats: everyone's streak (the record's Streak first)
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

local function config(name: string): any
	local folder = ReplicatedStorage:FindFirstChild("Shared")
	folder = if folder ~= nil then folder:FindFirstChild("Config") else nil
	local module = if folder ~= nil then folder:FindFirstChild(name) else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require, module)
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

-- (§3) the three slots' left edges and sizes in design px (row right edge `right`, bottom `bottom`, `gap` apart), given
-- each slot's current size: x3 = right - w3, x2 = x3 - gap - w2, x1 = x2 - gap - w1.
function GameplayHUDNew.slotLayout(sizes: { number }, right: number, bottom: number, gap: number): { { X: number, Y: number, W: number } }
	local out = {}
	local x = right
	for index = #sizes, 1, -1 do
		local w = sizes[index]
		x -= w
		out[index] = { X = x, Y = bottom - w, W = w }
		x -= gap
	end
	return out
end

-- (2026-10-16, user: "Add another player slot next to #5 to show last place") a team's cards: with 6+ players, slots
-- 1..count-1 are the top of the team and slot `count` (the outermost) is always its LAST place, with the real rank (#10
-- in a 10v10); the viewer stays on screen (between #count and the last place they take slot count-1 with their rank).
-- With fewer players than `count`, everyone shows in rank order (in a 5v5, #5 is the last place).
function GameplayHUDNew.rosterSlots(entries: { any }, localId: number?, count: number?): { { Rank: number, Entry: any, IsLocal: boolean } }
	local slotsWanted = math.max(2, math.floor(count or GameplayHUDNew.CardsPerTeam))
	local sorted = KillBarModel.sort(entries :: any)
	local n = #sorted
	local localRank: number? = nil
	for index, entry in sorted do
		if entry.Id == localId then
			localRank = index
			break
		end
	end
	local out = {}
	local function slot(rank: number)
		local entry = sorted[rank]
		return { Rank = rank, Entry = entry, IsLocal = entry.Id == localId }
	end
	if n < slotsWanted then
		for rank = 1, n do
			out[rank] = slot(rank)
		end
		return out
	end
	for rank = 1, slotsWanted - 1 do
		out[rank] = slot(rank)
	end
	out[slotsWanted] = slot(n)
	if localRank ~= nil and localRank >= slotsWanted and localRank < n then
		out[slotsWanted - 1] = slot(localRank)
	end
	return out
end

-- (2026-10-16, user, with a screenshot: "The leading should show across the last player on the topbar … and same with
-- the opposite team") the badge sits at the outer end of the leading team's roster, just past its outermost shown card
-- (#5 in a 5v5, the last-place card in bigger rounds), across the bar's end, at the cards' height. `outerEdge` = that
-- card's outer edge, `badgeWidth` = the badge's width, `overlap` = how far it reaches back over the edge (any unit).
GameplayHUDNew.LeadOverlap = 12 -- design px the badge reaches back over the last card's edge
function GameplayHUDNew.leadSpot(side: number, outerEdge: number, badgeWidth: number, overlap: number?): number
	local o = overlap or 0
	if side == 1 then
		return outerEdge - badgeWidth / 2 + o
	end
	return outerEdge + badgeWidth / 2 - o
end

-- A UIGradient transparency that shows 0..fraction of a bar (left to right) and hides the rest.
function GameplayHUDNew.cropSequence(fraction: number): NumberSequence
	local f = math.clamp(if fraction == fraction then fraction else 0, 0, 1)
	if f <= 0.001 then
		return NumberSequence.new(1)
	elseif f >= 0.999 then
		return NumberSequence.new(0)
	end
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(f, 0),
		NumberSequenceKeypoint.new(math.min(f + 0.002, 0.999), 1),
		NumberSequenceKeypoint.new(1, 1),
	})
end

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

-- "[+5 Coins] Kill"
function GameplayHUDNew.coinText(kind: string, amount: number): string
	local word = GameplayHUDNew.CoinWords[kind] or kind
	return string.format("[+%d Coins] %s", math.floor(amount + 0.5), word)
end

-- (D20) a CTF banner -> (team word, the rest, the team whose ink the word wears) or nil
function GameplayHUDNew.flagLine(id: string?, teamName: (number) -> string, myTeam: number, teamId: number?, flagTeamId: number?): (string?, string?, number?)
	local rest = if id ~= nil then GameplayHUDNew.FlagRest[id] else nil
	if rest == nil then
		return nil, nil, nil
	end
	local who = if id == "FlagReturned" then (flagTeamId or teamId) else (teamId or (if flagTeamId ~= nil then 3 - flagTeamId else nil))
	if who == nil or who <= 0 then
		return nil, nil, nil
	end
	local text: string
	if type(rest) == "table" then
		text = if flagTeamId == myTeam then rest.Mine else rest.Other
	else
		text = rest :: string
	end
	return teamName(who), text, who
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
local function inkGradient(color: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, lighten(color, 0.45)),
		ColorSequenceKeypoint.new(0.5, color),
		ColorSequenceKeypoint.new(1, darken(color, 0.25)),
	})
end
local function outBack(u: number, s: number?): number
	local k = s or 1.7
	local v = u - 1
	return 1 + (k + 1) * v * v * v + k * v * v
end
local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

------------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------------

-- (playtest 2026-10-16) the authored transparencies, read at bind: UiScreens' fades set every transparency to 1 while a
-- screen fades in, so a value read on the first Step would be 1 (the key letters and names stayed invisible)
local BASE: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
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
-- a runtime clone takes its source's authored transparencies (the source may be mid-fade when it is copied)
local function inherit(source: Instance, copy: Instance)
	local a, b = source:GetDescendants(), copy:GetDescendants()
	local pairs_ = { { source, copy } }
	for i = 1, math.min(#a, #b) do
		table.insert(pairs_, { a[i], b[i] })
	end
	for _, pair in pairs_ do
		local base = BASE[pair[1]]
		if base ~= nil and pair[2].ClassName == pair[1].ClassName then
			BASE[pair[2]] = base
			local d = pair[2]
			if d:IsA("TextLabel") then
				d.TextTransparency = base
			elseif d:IsA("UIStroke") then
				d.Transparency = base
			elseif d:IsA("ImageLabel") then
				d.ImageTransparency = base
			end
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
local function getText(node: Instance?): string
	local label = Ui.textLabel(node)
	return if label ~= nil then label.Text else ""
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
-- the ink-tinted pictures of a splat (grey shading painted in the ink; their Gloss children stay white)
local function inkParts(root: Instance?): { ImageLabel }
	local out: { ImageLabel } = {}
	if root == nil then
		return out
	end
	for _, d in root:GetDescendants() do
		if d:IsA("ImageLabel") and d:GetAttribute("InkTint") == true then
			table.insert(out, d)
		end
	end
	return out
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

type Card = {
	Name: string,
	Team: string,
	Index: number,
	Frame: GuiObject,
	Key: string,
	Pose: UIScale?,
	Home: number,
	Inks: { ImageLabel },
	Avatar: ImageLabel?,
	X: TextLabel?,
	Rank: Instance?,
	Kills: Instance?,
	Fill: GuiObject?,
	Trail: GuiObject?,
	FillLeft: number,
	FillHome: UDim2?,
	TrackW: number,
	Id: number?,
	ShownKills: number?,
	KillAt: number,
	Grey: number,
	GreyFrom: number,
	GreyTo: number,
	GreyAt: number,
	XAt: number,
	Alive: boolean?,
	Hp: number,
	TrailV: number,
	TrailHoldUntil: number,
	HurtAt: number,
	LastHp: number?,
	DrawKey: string,
}

type Points = {
	Side: number,
	Frame: GuiObject,
	Pose: UIScale?,
	Inks: { ImageLabel },
	Score: Instance?,
	ScorePose: UIScale?,
	ScoreHome: number,
	Drops: { { Part: GuiObject, Home: UDim2 } },
	Shown: number,
	SplatAt: number,
	Ink: string,
	Spray: { { Part: ImageLabel, Born: number, From: Vector2, To: Vector2, Size: number } },
}

type Slot = {
	Index: number,
	Frame: GuiObject,
	Render: ImageLabel?,
	Num: Instance?,
	Size: number,
	Vel: number,
	Weapon: string?,
}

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

type Key = {
	Name: string,
	Action: string,
	Button: GuiButton,
	Keycap: GuiObject?,
	KeyText: Instance?,
	Label: Instance?,
	LabelPose: UIScale?,
	Word: string?,
	SwapAt: number,
}

type CoinLine = { Frame: GuiObject, Born: number, Index: number, Kind: string, Text: string }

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
	_top: GuiObject?,
	_score: GuiObject?,
	_scorePose: UIScale?,
	_clock: GuiObject?,
	_clockPose: UIScale?,
	_time: Instance?,
	_timePose: UIScale?,
	_timeKey: string,
	_timeSec: number?,
	_timeAt: number,
	_cards: { Card },
	_points: { Points },
	_lead: GuiObject?,
	_leadPose: UIScale?,
	_leadHome: UDim2?,
	_leadSide: number,
	_leadAt: number,
	_leadFrom: number,
	_leadBg: GuiObject?,
	_leadLabel: GuiObject?,
	_leadBgRot: number,
	_leadLabelRot: number,
	_modeLabel: GuiObject?,
	_coinFeed: GuiObject?,
	_killFeed: GuiObject?,
	_coinProto: { [string]: GuiObject },
	_coinHome: { [string]: UDim2 },
	_coins: { CoinLine },
	_coinCount: number,
	_player: GuiObject?,
	_playerPose: UIScale?,
	_playerHome: UDim2?,
	_fill: GuiObject?,
	_trail: GuiObject?,
	_fillCrop: UIGradient?,
	_trailCrop: UIGradient?,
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
	_slotsHome: UDim2?,
	_slotsPose: UIScale?,
	_slots: { Slot },
	_numbers: GuiObject?,
	_held: number?,
	_weaponName: GuiObject?,
	_nameText: string,
	_nameTier: string,
	_nameNext: { Text: string, Tier: string }?,
	_nameAt: number,
	_abilitiesFrame: GuiObject?,
	_abilitiesHome: UDim2?,
	_abilitiesPose: UIScale?,
	_abilities: { [string]: Ability },
	_keys: { Key },
	_keyBar: GuiObject?,
	_keyBarPose: UIScale?,
	_version: GuiObject?,
	_versionAt: number,
	_country: string?,
	_inspect: { [string]: any },
	_try: any?, -- (2026-10-19) the Trythis parts' binder on a Design = "Trythis" template
	_final: any?, -- (2026-10-21, FinalGameplayHUD) the Final parts' binder on a Design = "Final" template
	_gunCards: any?, -- (2026-10-19, WeaponSlots) the card row's binder on a GunSlots with SlotStyle = "Cards"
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

local CARD_KEYS = { [1] = { "Card5", "Card6" }, [2] = { "Card4", "Card7" }, [3] = { "Card3", "Card8" }, [4] = { "Card2", "Card9" }, [5] = { "Card1", "Card10" }, [6] = { "Card1", "Card10" } }

local function bindCard(frame: GuiObject, team: string, index: number): Card
	local splat = Ui.gui(frame, "Splat")
	local well = Ui.gui(splat, "Well")
	local fill = Ui.gui(frame, "HP.Fill")
	local track = Ui.gui(frame, "HP.Track")
	local card: Card = {
		Name = frame.Name,
		Team = team,
		Index = index,
		Frame = frame,
		Key = (CARD_KEYS[index] or CARD_KEYS[6])[if team == "Ally" then 1 else 2],
		Pose = scaleOf(frame),
		Home = frame.Rotation,
		Inks = inkParts(splat),
		Avatar = Ui.image(well, "Avatar"),
		X = Ui.textLabel(Ui.find(well, "X")),
		Rank = Ui.find(frame, "Rank"),
		Kills = Ui.find(frame, "Kills"),
		Fill = fill,
		Trail = Ui.gui(frame, "HP.Trail"),
		FillLeft = if fill ~= nil then leftEdge(fill) else 0,
		FillHome = if fill ~= nil then fill.Size else nil,
		TrackW = if track ~= nil then track.Size.X.Scale else 1,
		Id = nil,
		ShownKills = nil,
		KillAt = -math.huge,
		Grey = 0,
		GreyFrom = 0,
		GreyTo = 0,
		GreyAt = -math.huge,
		XAt = -math.huge,
		Alive = nil,
		Hp = 1,
		TrailV = 1,
		TrailHoldUntil = 0,
		HurtAt = -math.huge,
		LastHp = nil,
		DrawKey = "",
	}
	if card.X ~= nil then
		(card.X :: TextLabel).Visible = false
	end
	frame.Visible = false
	return card
end

local function bindPoints(frame: GuiObject, side: number): Points
	local drops = {}
	for index = 1, 4 do
		local drop = Ui.gui(frame, "Drop" .. index)
		if drop ~= nil then
			table.insert(drops, { Part = drop, Home = drop.Position })
		end
	end
	local score = Ui.find(frame, "Score")
	return {
		Side = side,
		Frame = frame,
		Pose = scaleOf(frame),
		Inks = inkParts(frame),
		Score = score,
		ScorePose = scaleOf(score, "HudNewPop"),
		ScoreHome = if score ~= nil and score:IsA("GuiObject") then score.Rotation else 0,
		Drops = drops,
		Shown = -1,
		SplatAt = -math.huge,
		Ink = "",
		Spray = {},
	}
end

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
		warn("[GameplayHUDNew] a Trythis template but no GameplayHUDNew.Trythis module: the top bar stays still")
	end
	if Ui.gui(root, "Abilities.AbilityX") == nil or (Ui.gui(root, "AllyPoints") == nil and not trythis) then
		return nil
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
		_top = Ui.gui(root, "Top"),
		_score = Ui.gui(root, "Top.Score"),
		_scorePose = nil,
		_clock = Ui.gui(root, "Top.Score.Clock"),
		_clockPose = nil,
		_time = Ui.find(root, "Top.Score.Clock.Time"),
		_timePose = nil,
		_timeKey = "",
		_timeSec = nil,
		_timeAt = -math.huge,
		_cards = {},
		_points = {},
		_lead = if trythis then nil else Ui.gui(root, "Leading"),
		_leadPose = nil,
		_leadHome = nil,
		_leadSide = 0,
		_leadAt = -math.huge,
		_leadFrom = 0,
		_leadBg = if trythis then nil else Ui.gui(root, "Leading.Bg"),
		_leadLabel = if trythis then nil else Ui.gui(root, "Leading.Label"),
		_leadBgRot = 0,
		_leadLabelRot = 0,
		_modeLabel = Ui.gui(root, "ModeLabel"),
		_coinFeed = Ui.gui(root, "CoinFeed"),
		_killFeed = Ui.gui(root, "KillFeed"),
		_coinProto = {},
		_coinHome = {},
		_coins = {},
		_coinCount = 0,
		_player = Ui.gui(root, "Player"),
		_playerPose = nil,
		_playerHome = nil,
		_fill = Ui.gui(root, "Player.Fill"),
		_trail = Ui.gui(root, "Player.Trail"),
		_fillCrop = nil,
		_trailCrop = nil,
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
		_slotsHome = nil,
		_slotsPose = nil,
		_slots = {},
		_numbers = Ui.gui(root, "GunSlots.Numbers"),
		_held = nil,
		_weaponName = Ui.gui(root, "GunSlots.WeaponName"),
		_nameText = "",
		_nameTier = "",
		_nameNext = nil,
		_nameAt = -math.huge,
		_abilitiesFrame = Ui.gui(root, "Abilities"),
		_abilitiesHome = nil,
		_abilitiesPose = nil,
		_abilities = {},
		_keys = {},
		_keyBar = if trythis then nil else Ui.gui(root, "KeyBar"),
		_keyBarPose = nil,
		_version = Ui.gui(root, "Version"),
		_versionAt = -math.huge,
		_country = nil,
		_inspect = {},
		_try = nil,
		_gunCards = nil,
	} :: Fields, GameplayHUDNew)

	snapshot(root)
	self._scorePose = scaleOf(self._score)
	self._clockPose = scaleOf(self._clock)
	self._timePose = scaleOf(self._time, "HudNewPop")
	self._playerPose = scaleOf(self._player)
	self._slotsPose = scaleOf(self._slotsFrame)
	self._abilitiesPose = scaleOf(self._abilitiesFrame)
	self._keyBarPose = scaleOf(self._keyBar)
	self._leadPose = scaleOf(self._lead)
	self._curPose = scaleOf(self._cur, "HudNewPop")
	if self._player ~= nil then
		self._playerHome = (self._player :: GuiObject).Position
	end
	if self._slotsFrame ~= nil then
		self._slotsHome = (self._slotsFrame :: GuiObject).Position
	end
	if self._abilitiesFrame ~= nil then
		self._abilitiesHome = (self._abilitiesFrame :: GuiObject).Position
	end
	if self._lead ~= nil then
		self._leadHome = (self._lead :: GuiObject).Position
		;(self._lead :: GuiObject).Visible = false
	end
	if self._leadBg ~= nil then
		self._leadBgRot = (self._leadBg :: GuiObject).Rotation
	end
	if self._leadLabel ~= nil then
		self._leadLabelRot = (self._leadLabel :: GuiObject).Rotation
	end
	for _, name in { "Fill", "Trail" } do
		local bar = if name == "Fill" then self._fill else self._trail
		local crop = if bar ~= nil then bar:FindFirstChild("Crop") else nil
		if crop ~= nil and crop:IsA("UIGradient") then
			if name == "Fill" then
				self._fillCrop = crop
			else
				self._trailCrop = crop
			end
		end
	end
	-- (2026-10-18) the Figma bar: native pills sized by width from the track's left edge
	local fillBar = self._fill
	if fillBar ~= nil and self._fillCrop == nil and not fillBar:IsA("ImageLabel") then
		local track = Ui.gui(root, "Player.Track")
		self._barLeft = leftEdge(fillBar)
		self._barHome = fillBar.Size
		self._barW = if track ~= nil then track.Size.X.Scale else fillBar.Size.X.Scale
		self._fillPaint = fillBar:FindFirstChildOfClass("UIGradient")
	end
	-- the roster (the Trythis cards are Trythis'')
	for _, team in if trythis then {} else { "Ally", "Enemy" } do
		for index = 1, GameplayHUDNew.CardsPerTeam do
			local frame = Ui.gui(root, "Top." .. team .. "." .. team .. index)
			if frame ~= nil then
				table.insert(self._cards, bindCard(frame, team, index))
			end
		end
	end
	-- the Points splats
	for side, name in { "AllyPoints", "EnemyPoints" } do
		local frame = Ui.gui(root, name)
		if frame ~= nil then
			table.insert(self._points, bindPoints(frame, side))
		end
	end
	-- the coin feed's prototypes (hidden; lines are clones)
	for _, name in { "Line1", "Line2" } do
		local line = Ui.gui(self._coinFeed, name)
		if line ~= nil then
			self._coinProto[name] = line
			self._coinHome[name] = line.Position
			line.Visible = false
		end
	end
	-- the gun slots (the plates; the card row's Slot1-3 are the Cards binder's)
	local cardRow = self._slotsFrame ~= nil and (self._slotsFrame :: GuiObject):GetAttribute("SlotStyle") == "Cards"
	if cardRow and Cards == nil then
		warn("[GameplayHUDNew] a card row (GunSlots.SlotStyle = Cards) but no GameplayHUDNew.Cards module: the guns stay still")
	end
	for index = 1, if cardRow then 0 else 3 do
		local frame = Ui.gui(self._slotsFrame, "Slot" .. index)
		if frame == nil then
			continue
		end
		local render = Ui.image(frame, "Render")
		if render ~= nil then
			render.ImageTransparency = 1 -- the Figma placeholder; the gun model shows (WeaponIcon)
		end
		local size = frame.Size.Y.Scale * 110
		table.insert(self._slots, {
			Index = index,
			Frame = frame,
			Render = render,
			Num = Ui.find(self._numbers, "Num" .. index),
			Size = if size > 1 then size else GameplayHUDNew.SlotIdle,
			Vel = 0,
			Weapon = nil,
		})
		button(self, frame, function()
			act(self, "Slot", index)
		end)
	end
	-- the weapon name's states
	local name = self._weaponName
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
				if ability.Locked then
					self:Refused("G", self._now)
				else
					act(self, "Grenade")
				end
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
		if not processed and io.KeyCode == Enum.KeyCode.Z and self._visible then
			self:Refused("Z", self._now)
		end
	end))
	-- the key hints
	local function bindKey(path: string, action: string, actionName: string)
		local gui = Ui.find(root, path)
		if gui == nil or not gui:IsA("GuiButton") then
			return
		end
		local keycap = Ui.gui(gui, "Keycap")
		local label = Ui.find(gui, "Label")
		table.insert(self._keys, {
			Name = gui.Name,
			Action = action,
			Button = gui :: GuiButton,
			Keycap = keycap,
			KeyText = Ui.find(keycap, "Key"),
			Label = label,
			LabelPose = scaleOf(label, "HudNewPop"),
			Word = nil,
			SwapAt = -math.huge,
		})
		button(self, gui, function()
			act(self, actionName)
		end)
	end
	if not trythis then
		bindKey("KeyBar.BoardBtn", "Scoreboard", "Board")
		bindKey("KeyBar.MeleeBtn", "Melee", "Melee")
		bindKey("KeyBar.EmoteBtn", "Emote", "Emote")
		bindKey("KeyBar.MenuBtn", "Menu", "Settings")
	else
		-- (2026-10-19) the Trythis top bar, badges, round map and key hints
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
-- Steps: the top (clock, roster, Points, Leading!)
------------------------------------------------------------------------------------------------

local function sides(store: any): (number, number)
	local mine = store:LocalTeam()
	local leftId = if mine == 2 then 2 else 1
	return leftId, if leftId == 1 then 2 else 1
end

local function stepClock(self: GameplayHUDNew, frame: FrameInfo, now: number)
	local store = self._store
	setScale(self._scorePose, pose(self, "ScoreL", now).Scale)
	setScale(self._clockPose, pose(self, "Timer", now).Scale)
	local remaining: number? = GameplayScreen.remaining(store, frame.ServerNow)
	local text = if remaining ~= nil then TimerModel.format(remaining) else "--:--"
	if store.Match.Overtime then
		text = "+" .. text
	end
	if text ~= self._timeKey then
		self._timeKey = text
		setText(self._time, text)
	end
	local color = WHITE
	if remaining ~= nil and not store.Match.Overtime then
		if remaining <= 10 then
			color = CLOCK_RED
		elseif remaining <= 60 then
			color = YELLOW
		end
	end
	setColor(self._time, color)
	local whole = if remaining ~= nil then math.ceil(remaining - 1e-6) else nil
	if whole ~= self._timeSec then
		if self._timeSec ~= nil and whole ~= nil and whole > 0 and (whole <= 10 or whole == 60 or whole == 30) then
			self._timeAt = now
		end
		self._timeSec = whole
	end
	setScale(self._timePose, kick(now - self._timeAt, 0.22, 0.28))
	self._inspect.ClockColor = color:ToHex()
end

local function cardInk(color: Color3, grey: number): Color3
	return color:Lerp(CARD_GREY, 0.9 * math.clamp(grey, 0, 1))
end

local function stepCards(self: GameplayHUDNew, frame: FrameInfo, now: number)
	local store = self._store
	local localId = store.Player.CombatantId
	local leftId, rightId = sides(store)
	local all: { [number]: { any } } = { [leftId] = {}, [rightId] = {} }
	for _, entry in store:Participants() do
		local list = all[entry.TeamId]
		if list ~= nil then
			table.insert(list, { Id = entry.Id, Name = store:Name(entry.Id), TeamId = entry.TeamId, Kills = entry.Kills, Deaths = entry.Deaths, Assists = entry.Assists })
		end
	end
	local views = {
		Ally = GameplayHUDNew.rosterSlots(all[leftId] :: any, localId, GameplayHUDNew.CardsPerTeam),
		Enemy = GameplayHUDNew.rosterSlots(all[rightId] :: any, localId, GameplayHUDNew.CardsPerTeam),
	}
	local shown = {}
	for _, card in self._cards do
		local view = views[card.Team]
		local slot = if view ~= nil then view[card.Index] else nil
		local entry = if slot ~= nil then store:Get(slot.Entry.Id) else nil
		local p = pose(self, card.Key, now)
		if entry == nil then
			card.Frame.Visible = false
			card.Id = nil
			continue
		end
		card.Frame.Visible = p.Shown ~= false
		if card.Id ~= entry.Id then
			card.Id = entry.Id
			card.ShownKills = nil
			card.Alive = nil
			card.LastHp = nil
			card.Grey = if entry.Alive then 0 else 1
			card.GreyFrom, card.GreyTo = card.Grey, card.Grey
			card.DrawKey = ""
		end
		if card.ShownKills ~= nil and entry.Kills > (card.ShownKills :: number) then
			card.KillAt = now
		end
		card.ShownKills = entry.Kills
		if card.Alive ~= entry.Alive then
			if card.Alive ~= nil then
				card.GreyFrom = card.Grey
				card.GreyTo = if entry.Alive then 0 else 1
				card.GreyAt = now
				if not entry.Alive then
					card.XAt = now
				else
					card.KillAt = now
				end
			end
			card.Alive = entry.Alive
		end
		local length = if card.GreyTo > card.GreyFrom then GameplayHUDNew.CardGreyIn else GameplayHUDNew.CardGreyOut
		local u = math.clamp((now - card.GreyAt) / length, 0, 1)
		card.Grey = card.GreyFrom + (card.GreyTo - card.GreyFrom) * u
		-- HP: teammates live; an enemy shows its real HP only for a while after losing some, else full
		local fraction = if entry.MaxHP > 0 then math.clamp(entry.HP / entry.MaxHP, 0, 1) else 1
		if card.LastHp ~= nil and entry.HP < (card.LastHp :: number) then
			card.HurtAt = now
			card.TrailHoldUntil = now + GameplayHUDNew.TrailHold
		end
		card.LastHp = entry.HP
		if card.Team == "Enemy" and now - card.HurtAt > GameplayHUDNew.EnemyHpWindow and entry.Alive then
			fraction = 1
		end
		if not entry.Alive then
			fraction = 0
		end
		card.Hp = fraction * pour(self, card.Key, now)
		if card.TrailV < card.Hp then
			card.TrailV = card.Hp
		elseif now >= card.TrailHoldUntil then
			card.TrailV = math.max(card.Hp, card.TrailV - GameplayHUDNew.TrailRate * frame.Dt)
		end
		local home = card.FillHome
		for _, pair in { { card.Fill, card.Hp }, { card.Trail, card.TrailV } } do
			local bar = pair[1] :: GuiObject?
			if bar ~= nil and home ~= nil then
				local f = math.max(pair[2] :: number, 0) * card.TrackW
				bar.Size = UDim2.new(f, 0, home.Y.Scale, home.Y.Offset)
				bar.Position = UDim2.new(card.FillLeft + f * bar.AnchorPoint.X, 0, bar.Position.Y.Scale, bar.Position.Y.Offset)
				bar.Visible = f > 0.005
			end
		end
		if card.Fill ~= nil then
			local gradient = (card.Fill :: GuiObject):FindFirstChildOfClass("UIGradient")
			local color = GameplayHUDNew.healthColor(fraction)
			if gradient ~= nil then
				gradient.Color = ColorSequence.new(lighten(color, 0.3), darken(color, 0.05))
			end
		end
		local ink = store:TeamColor(entry.TeamId)
		local isLocal = slot ~= nil and slot.IsLocal
		local avatar = if entry.AvatarUserId > 0 then entry.AvatarUserId elseif entry.UserId > 0 then entry.UserId else 0
		local drawKey = table.concat({ tostring(slot and slot.Rank), tostring(entry.Kills), ink:ToHex(), tostring(avatar), if isLocal then "L" else "", string.format("%.2f", card.Grey) }, "|")
		if drawKey ~= card.DrawKey then
			card.DrawKey = drawKey
			local paint = cardInk(ink, card.Grey)
			for _, part in card.Inks do
				part.ImageColor3 = paint
			end
			if card.Avatar ~= nil then
				local photo = card.Avatar :: ImageLabel
				if avatar > 0 then
					photo.Image = Ui.headshot(avatar)
				end
				photo.ImageColor3 = WHITE:Lerp(Color3.fromRGB(110, 110, 120), card.Grey)
			end
			setText(card.Rank, KillBarModel.rankText(if slot ~= nil then slot.Rank else card.Index))
			setText(card.Kills, tostring(math.floor(entry.Kills)))
			setColor(card.Rank, if isLocal then YELLOW else WHITE)
			setColor(card.Kills, if isLocal then YELLOW else WHITE)
		end
		local x = card.X
		if x ~= nil then
			local dead = not entry.Alive or card.Grey > 0.01
			x.Visible = dead
			if dead then
				local age = now - card.XAt
				local s = if age < 0.12 then 1.8 + (0.95 - 1.8) * (1 - (1 - age / 0.12) ^ 4) elseif age < 0.22 then 0.95 + 0.05 * ((age - 0.12) / 0.1) else 1
				setScale(scaleOf(x, "HudNewPop"), s)
				x.TextTransparency = 1 - card.Grey
			end
		end
		-- (M10) kills punch x1.12; a splatted card droops 7 deg
		setScale(card.Pose, p.Scale * kick(now - card.KillAt, 0.12, 0.3))
		card.Frame.Rotation = card.Home + p.Rotation + 7 * card.Grey * (if card.Team == "Ally" then -1 else 1)
		shown[card.Name] = { Id = entry.Id, Rank = slot and slot.Rank, Kills = entry.Kills, Grey = card.Grey, Hp = card.Hp, Local = isLocal, Ink = ink:ToHex() }
	end
	self._inspect.Cards = shown
end

-- A part's design rect (1920 x 1080 px) from the Scale chain up to the screen root (specs: nothing is laid out there).
local function designRect(part: GuiObject, root: Instance): (number, number, number, number)
	local chain = {}
	local node: Instance? = part
	while node ~= nil and node ~= root and node:IsA("GuiObject") do
		table.insert(chain, 1, node)
		node = node.Parent
	end
	local x, y, w, h = 0, 0, 1920, 1080
	for _, g in chain do
		local gw = g.Size.X.Scale * w
		local gh = g.Size.Y.Scale * h
		x = x + g.Position.X.Scale * w - g.AnchorPoint.X * gw
		y = y + g.Position.Y.Scale * h - g.AnchorPoint.Y * gh
		w, h = gw, gh
	end
	return x, y, w, h
end

-- (user, 2026-10-16) Leading! at the outer end of the leading team's roster: past its outermost shown card, at the
-- cards' height. Laid out from the real on-screen boxes when there are some (aspect locks), else from the design rects.
local function placeLead(self: GameplayHUDNew, lead: GuiObject, side: number)
	local team = if side == 1 then "Ally" else "Enemy"
	local outer: Card? = nil
	for _, card in self._cards do
		if card.Team == team and card.Frame.Visible and (outer == nil or card.Index > (outer :: Card).Index) then
			outer = card
		end
	end
	if outer == nil then
		return
	end
	local frame = (outer :: Card).Frame
	local root = self._root :: GuiObject
	local rootSize = if root:IsA("GuiObject") then root.AbsoluteSize else Vector2.zero
	local x, y
	if frame.AbsoluteSize.X > 1 and rootSize.X > 1 and lead.AbsoluteSize.X > 1 then
		-- the boxes without their poses (a card's punch, the badge's stamp scale them about their centres)
		local cardScale = math.max((outer :: Card).Pose and ((outer :: Card).Pose :: UIScale).Scale or 1, 0.05)
		local leadScale = math.max(if self._leadPose ~= nil then (self._leadPose :: UIScale).Scale else 1, 0.05)
		local cardW = frame.AbsoluteSize.X / cardScale
		local k = frame.AbsoluteSize.Y / cardScale / 147 -- screen px per design px (the card is 147 tall)
		local centreX = frame.AbsolutePosition.X + frame.AbsoluteSize.X / 2
		local edge = if side == 1 then centreX - cardW / 2 else centreX + cardW / 2
		local cx = GameplayHUDNew.leadSpot(side, edge, lead.AbsoluteSize.X / leadScale, GameplayHUDNew.LeadOverlap * k)
		local cy = frame.AbsolutePosition.Y + frame.AbsoluteSize.Y / 2
		x = (cx - root.AbsolutePosition.X) / rootSize.X
		y = (cy - root.AbsolutePosition.Y) / rootSize.Y
	else
		local fx, fy, fw, fh = designRect(frame, root)
		local _, _, lw, _ = designRect(lead, root)
		local edge = if side == 1 then fx else fx + fw
		x = GameplayHUDNew.leadSpot(side, edge, lw, GameplayHUDNew.LeadOverlap) / 1920
		y = (fy + fh / 2) / 1080
	end
	local want = UDim2.fromScale(x, y)
	if lead.Position ~= want then
		lead.Position = want
	end
end

local SPRAY = 8
local function stepPoints(self: GameplayHUDNew, frame: FrameInfo, now: number)
	local store = self._store
	local leftId, rightId = sides(store)
	local out = {}
	for _, points in self._points do
		local teamId = if points.Side == 1 then leftId else rightId
		local score = math.floor(store.Match.TeamScores[teamId] or 0)
		local ink = store:TeamColor(teamId)
		local p = pose(self, if points.Side == 1 then "ScoreL" else "ScoreR", now)
		points.Frame.Visible = p.Shown ~= false
		if score ~= points.Shown then
			if points.Shown >= 0 and score > points.Shown then
				points.SplatAt = now
				-- 8 ink droplets in the team's ink spray out from the middle and fade
				local proto = points.Drops[1] and points.Drops[1].Part
				if proto ~= nil and proto:IsA("ImageLabel") then
					for index = 1, SPRAY do
						local drop = proto:Clone()
						drop.Name = "Spray" .. index
						inherit(proto, drop)
						for _, d in drop:GetDescendants() do
							if d:IsA("UIScale") then
								d:Destroy()
							end
						end
						mark(drop)
						local angle = (index / SPRAY) * math.pi * 2 + (score % 7) * 0.37
						local reach = 0.55 + 0.5 * ((index * 37 + score) % 10) / 10
						drop.Position = UDim2.fromScale(0.5, 0.5)
						drop.ZIndex = points.Frame.ZIndex + 20
						drop.Parent = points.Frame
						table.insert(points.Spray, { Part = drop :: ImageLabel, Born = now, From = Vector2.new(0.5, 0.5), To = Vector2.new(0.5 + math.cos(angle) * reach * 0.62, 0.5 + math.sin(angle) * reach * 0.62), Size = 0.6 + 0.6 * ((index * 13) % 5) / 5 })
					end
				end
			end
			points.Shown = score
			setText(points.Score, tostring(score))
		end
		local key = ink:ToHex()
		if key ~= points.Ink then
			points.Ink = key
			for _, part in points.Inks do
				part.ImageColor3 = ink
			end
		end
		-- (M11) the ink splat: squash x1.14, the drawn droplets thrown out from the middle land with a little overshoot,
		-- the number punches x1.38 with a +-4 deg wobble
		local age = now - points.SplatAt
		local squash = kick(age, 0.14, 0.32)
		setScale(points.Pose, p.Scale * squash)
		points.Frame.Rotation = p.Rotation
		for index, drop in points.Drops do
			local t = age - (index - 1) * 0.035
			local home = drop.Home
			if t >= 0 and t < 0.34 then
				local u = outBack(math.clamp(t / 0.34, 0, 1), 1.4)
				drop.Part.Position = UDim2.new(0.5 + (home.X.Scale - 0.5) * u, 0, 0.5 + (home.Y.Scale - 0.5) * u, 0)
			elseif drop.Part.Position ~= home then
				drop.Part.Position = home
			end
		end
		setScale(points.ScorePose, kick(age, 0.38, 0.36))
		local score0 = points.Score
		if score0 ~= nil and score0:IsA("GuiObject") then
			score0.Rotation = points.ScoreHome + (if age >= 0 and age < 0.36 then 4 * math.sin(age * 40) * (1 - age / 0.36) else 0)
		end
		for i = #points.Spray, 1, -1 do
			local s = points.Spray[i]
			local t = (now - s.Born) / 0.55
			if t >= 1 then
				s.Part:Destroy()
				table.remove(points.Spray, i)
			else
				local u = outCubic(t)
				local at = s.From:Lerp(s.To, u)
				s.Part.Position = UDim2.fromScale(at.X, at.Y + 0.08 * t * t)
				s.Part.ImageColor3 = ink
				imageAlpha(s.Part, 1 - t)
				local scale = scaleOf(s.Part, "HudNewPop")
				setScale(scale, s.Size * (1 - 0.4 * t))
			end
		end
		out[points.Side] = { Score = score, Ink = key, Spray = #points.Spray }
	end
	self._inspect.Points = out
	-- (D17) Leading! at the leader's end of the roster, hidden on a tie, in the leader's ink
	local lead = self._lead
	if lead ~= nil then
		local a = math.floor(store.Match.TeamScores[leftId] or 0)
		local b = math.floor(store.Match.TeamScores[rightId] or 0)
		local side = if a > b then 1 elseif b > a then 2 else 0
		if side ~= self._leadSide then
			self._leadFrom = self._leadSide
			self._leadSide = side
			self._leadAt = now
			if side ~= 0 then
				-- placed every frame below (placeLead): the end of the leading team's roster
				if self._leadBg ~= nil then
					(self._leadBg :: GuiObject).Rotation = if side == 1 then self._leadBgRot else -self._leadBgRot
				end
				if self._leadLabel ~= nil then
					(self._leadLabel :: GuiObject).Rotation = if side == 1 then self._leadLabelRot else -self._leadLabelRot
				end
				local teamId = if side == 1 then leftId else rightId
				local gradient = if self._leadBg ~= nil then (self._leadBg :: GuiObject):FindFirstChildOfClass("UIGradient") else nil
				if gradient ~= nil then
					gradient.Color = inkGradient(store:TeamColor(teamId))
				end
			end
		end
		if side ~= 0 then
			placeLead(self, lead, side)
		end
		local age = now - self._leadAt
		local p = pose(self, "Goal", now)
		lead.Visible = side ~= 0 and p.Shown ~= false
		setScale(self._leadPose, p.Scale * (if side ~= 0 then stampAt(age, 1.5) else 1))
		self._inspect.Leading = side
	end
end

------------------------------------------------------------------------------------------------
-- Steps: coin feed, HP bar, gun slots, abilities, keys, version
------------------------------------------------------------------------------------------------

-- (2026-10-21, FinalGameplayHUD) every MatchHud event (MatchHud._onEvent forwards it): the Final parts take what they
-- need (eliminations for everyone's streaks and the top 10's sprays, flag banners); other designs ignore it
function GameplayHUDNew.OnEvent(self: GameplayHUDNew, name: string, payload: any, now: number?, extra: any)
	if self._final ~= nil then
		self._final:OnEvent(name, payload, now or self._now, extra)
	end
end

function GameplayHUDNew.OnReward(self: GameplayHUDNew, lines: { any }, now: number?)
	local at = now or self._now
	-- (2026-10-21, FinalGameplayHUD) the Final coin feed (Final.Coins) shows the coins
	if self._final ~= nil then
		self._final:OnReward(lines, at)
		return
	end
	local feed = self._coinFeed
	if feed == nil or type(lines) ~= "table" then
		return
	end
	for _, line in lines do
		local kind = if type(line) == "table" and type(line.Kind) == "string" then line.Kind else "Splat"
		local amount = if type(line) == "table" and type(line.Amount) == "number" then line.Amount else 0
		if amount <= 0 then
			continue
		end
		local protoName = COIN_ICON[kind] or "Line1"
		local proto = self._coinProto[protoName]
		local bottom = self._coinProto.Line2 or proto
		if proto == nil or bottom == nil then
			continue
		end
		self._coinCount += 1
		local copy = proto:Clone()
		copy.Name = "Coin_" .. self._coinCount
		inherit(proto, copy)
		mark(copy)
		for _, d in copy:GetDescendants() do
			if d:IsA("UIScale") then
				d:Destroy()
			end
		end
		local bottomHome = self._coinHome.Line2 or proto.Position
		copy.Position = UDim2.new(proto.Position.X.Scale, 0, bottomHome.Y.Scale, 0)
		copy.Visible = true
		local text = GameplayHUDNew.coinText(kind, amount)
		setText(Ui.find(copy, "Text"), text)
		copy.Parent = feed
		table.insert(self._coins, 1, { Frame = copy, Born = at, Index = self._coinCount, Kind = kind, Text = text })
	end
	while #self._coins > GameplayHUDNew.CoinMax do
		local old = table.remove(self._coins) :: CoinLine
		old.Frame:Destroy()
	end
end

local function stepCoins(self: GameplayHUDNew, frame: FrameInfo, now: number)
	local feed = self._coinFeed
	if feed == nil then
		return
	end
	local follow = 1 - math.exp(-14 * math.clamp(frame.Dt, 0, 0.25))
	local step = GameplayHUDNew.CoinStep / 70 -- the feed is 70 design px tall
	local home = self._coinHome.Line2
	local texts = {}
	for i = #self._coins, 1, -1 do
		local line = self._coins[i]
		local age = now - line.Born
		if age >= GameplayHUDNew.CoinLife + 0.4 then
			line.Frame:Destroy()
			table.remove(self._coins, i)
			continue
		end
		-- (M15) stamp in at the bottom, older lines spring up 36 px, drip away (sink + fade) after 3 s
		local rank = i - 1
		local target = if home ~= nil then home.Y.Scale - rank * step else 0.5
		local current = line.Frame.Position.Y.Scale
		local y = current + (target - current) * follow
		local drip = math.clamp((age - GameplayHUDNew.CoinLife) / 0.4, 0, 1)
		line.Frame.Position = UDim2.new(line.Frame.Position.X.Scale, 0, y + 0.25 * drip * drip, 0)
		setScale(scaleOf(line.Frame, "HudNewPop"), stampAt(age, 1.45))
		textAlpha(Ui.find(line.Frame, "Text"), 1 - drip)
		imageAlpha(Ui.image(line.Frame, "Icon.Art"), 1 - drip)
		table.insert(texts, line.Text)
	end
	setScale(scaleOf(feed), pose(self, "Feed", now).Scale)
	-- newest (the bottom line) first
	local newest = {}
	for i = #texts, 1, -1 do
		table.insert(newest, texts[i])
	end
	self._inspect.Coins = newest
end

local function stepPlayer(self: GameplayHUDNew, frame: FrameInfo, now: number, entry: any)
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
	if self._fillCrop ~= nil then
		(self._fillCrop :: UIGradient).Transparency = GameplayHUDNew.cropSequence(self._hpShown)
	end
	if self._trailCrop ~= nil then
		(self._trailCrop :: UIGradient).Transparency = GameplayHUDNew.cropSequence(self._trailShown)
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
	elseif self._fill ~= nil and (self._fill :: GuiObject):IsA("ImageLabel") then
		(self._fill :: ImageLabel).ImageColor3 = lighten(GameplayHUDNew.healthColor(fraction), glow)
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

-- (2026-10-19, Trythis H4) the G slot's item and the ServerTime its cooldown ends (0: none; the RPG has none), as the
-- ability slot reads them
function GameplayHUDNew.grenadeOf(entry: any): (string?, number)
	if entry == nil then
		return nil, 0
	end
	local item = slotWeapon(entry, 3) or (if entry.SubWeaponId ~= "" then entry.SubWeaponId else "InkGrenade")
	return item, if item == "InkRPG" then 0 else (tonumber(entry.GrenadeLockedUntil) or 0)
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

-- the name in its tier's look (the five state layers; the Bar is sized to the text)
local function showName(self: GameplayHUDNew, text: string, tier: string, alpha: number)
	local frame = self._weaponName
	if frame == nil then
		return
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
	if cards ~= nil then
		-- (2026-10-19, WeaponSlots) the card row lands, sizes, paints and names itself (Cards W1-W9): no panel pose / slide
		setScale(self._slotsPose, 1)
		cards:Step(frame, now, entry)
		self._inspect.Slots = cards:Inspect()
		return
	end
	local device = frame.Device
	local touch = device == "Touch"
	setScale(self._slotsPose, pose(self, "Weapons", now).Scale)
	local slotsFrame, home = self._slotsFrame, self._slotsHome
	local slide = 0
	if self._motion ~= nil then
		local ok, value = pcall(self._motion.Slide, self._motion, "Weapons", now)
		slide = if ok and type(value) == "number" then value else 0
	end
	if slotsFrame ~= nil and home ~= nil then
		slotsFrame.Position = (if touch then GameplayHUDNew.TouchSlots else home) + UDim2.fromScale(slide / 1920, 0)
	end
	if entry == nil then
		return
	end
	local held = entry.ActiveSlot or 1
	if held ~= self._held then
		self._held = held
	end
	-- (§3) the held slot springs to 110, the others to 100; the row keeps its right edge and 18 px gaps
	local spring = GameplayHUDNew.SlotSpring
	local dt = math.clamp(if frame.Dt == frame.Dt then frame.Dt else 0, 0, 0.25)
	local sizes = {}
	for _, slot in self._slots do
		local target = if slot.Index == held then GameplayHUDNew.SlotHeld else GameplayHUDNew.SlotIdle
		-- (playtest 2026-10-16) the exact critically damped step (explicit Euler blew up at 2 fps: C * dt > 2)
		local w = math.sqrt(spring.K)
		local d = slot.Size - target
		local e = math.exp(-w * dt)
		local k = (slot.Vel + w * d) * dt
		slot.Size = target + (d + k) * e
		slot.Vel = (slot.Vel - w * k) * e
		if slot.Size ~= slot.Size or math.abs(slot.Size - target) > 200 then
			slot.Size, slot.Vel = target, 0 -- never let a bad frame leave a slot off screen
		end
		if math.abs(target - slot.Size) < 0.01 and math.abs(slot.Vel) < 0.01 then
			slot.Size, slot.Vel = target, 0
		end
		sizes[slot.Index] = slot.Size
	end
	local W, H = 529, 110 -- GunSlots in design px
	local layout = GameplayHUDNew.slotLayout(sizes, W, H, GameplayHUDNew.SlotGap)
	local weapons = {}
	for _, slot in self._slots do
		local r = layout[slot.Index]
		if r == nil then
			continue
		end
		slot.Frame.Size = UDim2.fromScale(r.W / W, r.W / H)
		slot.Frame.Position = UDim2.fromScale((r.X + r.W / 2) / W, (r.Y + r.W / 2) / H)
		local num = slot.Num
		if num ~= nil and num:IsA("GuiObject") then
			-- the number at the slot's top-right, on the layer above every slot
			num.Position = UDim2.fromScale((r.X + r.W - 13.5) / W, (r.Y + 17) / H)
			local text = keyText("Slot" .. slot.Index, device)
			num.Visible = text ~= "" and not touch
			if text ~= "" then
				setText(num, text)
			end
		end
		local weaponId = slotWeapon(entry, slot.Index)
		weapons[slot.Index] = weaponId
		local render = slot.Render
		if render ~= nil and weaponId ~= slot.Weapon then
			slot.Weapon = weaponId
			local okIcon, shown = pcall(WeaponIcon.Set, render, weaponId, Vector2.new(1, 1), "Model")
			render.ImageTransparency = if okIcon and shown then 1 else 0
		end
	end
	-- (M3) the name: the old one fades out, the new one fades in (0.15 s), in the held gun's tier
	local id = weapons[held]
	local text = itemName(id)
	local tier = GameplayHUDNew.tierOf(id)
	local fade = GameplayHUDNew.NameFade / 2
	if (text ~= self._nameText or tier ~= self._nameTier) and (self._nameNext == nil or self._nameNext.Text ~= text or self._nameNext.Tier ~= tier) then
		if self._nameText == "" then
			self._nameText, self._nameTier = text, tier
			self._nameAt = now - fade
			self._nameNext = nil
		else
			self._nameNext = { Text = text, Tier = tier }
			self._nameAt = now
		end
	end
	local age = now - self._nameAt
	local alpha = 1
	if self._nameNext ~= nil then
		if age < fade then
			alpha = 1 - age / fade
		else
			self._nameText = self._nameNext.Text
			self._nameTier = self._nameNext.Tier
			self._nameNext = nil
			self._nameAt = now - (age - fade)
			alpha = math.clamp((age - fade) / fade, 0, 1)
		end
	elseif age < fade then
		alpha = math.clamp(age / fade, 0, 1)
	end
	showName(self, self._nameText, self._nameTier, alpha)
	if self._weaponName ~= nil then
		(self._weaponName :: GuiObject).Visible = not touch
	end
	self._inspect.Slots = {
		Held = held,
		Weapons = weapons,
		Sizes = sizes,
		Name = self._nameText,
		Tier = self._nameTier,
	}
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
			elseif key == "G" then
				local utility = slotWeapon(entry, 3)
				item = utility or (if entry.SubWeaponId ~= "" then entry.SubWeaponId else "InkGrenade")
				if item ~= "InkRPG" then
					lockedUntil = entry.GrenadeLockedUntil or 0
				end
				total = grenadeTotal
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

local function stepKeys(self: GameplayHUDNew, frame: FrameInfo, now: number, info: StepInfo)
	local device = frame.Device
	setScale(self._keyBarPose, pose(self, "KeyBar", now).Scale)
	local flag: any = nil
	local input = self._input
	if input ~= nil then
		flag = (input :: any).FlagCarry
	end
	local keys = {}
	for _, key in self._keys do
		local action = key.Action
		local word: string? = nil
		if action == "Emote" then
			-- (D6) Emote, or Drop while you carry the flag (B drops it)
			local okHint, hint = if flag ~= nil and type(flag.Hint) == "function" then pcall(flag.Hint) else false, nil
			word = if okHint and hint == "Drop" then "Drop" else "Emote"
			action = word :: string
		end
		local text = keyText(action, device)
		local visible = text ~= "" or device == "Touch"
		if key.Button.Visible ~= visible then
			key.Button.Visible = visible
		end
		if text ~= "" then
			setText(key.KeyText, text)
		end
		if word ~= nil and word ~= key.Word then
			if key.Word ~= nil then
				key.SwapAt = now -- (M9) the Emote <-> Drop swap punches x1.25
			end
			key.Word = word
			setText(key.Label, word)
		end
		setScale(key.LabelPose, kick(now - key.SwapAt, 0.25, 0.3))
		keys[key.Name] = { Text = text, Visible = visible, Word = getText(key.Label) }
	end
	self._inspect.Keys = keys
	self._inspect.BoardOpen = info.BoardOpen
end

local function stepVersion(self: GameplayHUDNew, now: number)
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
	-- InkShot map's X close button (GameplayScreen only fills its rows; nothing else sets the frame's Visible)
	local mapOpen = info.MapOpen == true
	for _, part in { self._player, self._slotsFrame, self._abilitiesFrame, self._coinFeed, self._version, self._killFeed } :: { any } do
		if part ~= nil and (part :: GuiObject).Visible == mapOpen then
			(part :: GuiObject).Visible = not mapOpen
		end
	end
	for _, part in { self._points[1] and self._points[1].Frame, self._points[2] and self._points[2].Frame } :: { any } do
		if part ~= nil and mapOpen then
			(part :: GuiObject).Visible = false
		end
	end
	-- the old "TEAM DEATHMATCH" label stays in the template (the toast copies its look) but never shows
	if self._modeLabel ~= nil and (self._modeLabel :: GuiObject).Visible then
		(self._modeLabel :: GuiObject).Visible = false
	end
	local entry = self._store:Local()
	local try = self._try
	local fin = self._final -- (2026-10-21, FinalGameplayHUD) the Final parts (their coin feed replaces stepCoins)
	local stages: { any } = if try ~= nil
		then {
			-- (2026-10-19) the Trythis top bar, badges, round map and key hints
			{ "trythis", function() try:Step(frame, info, entry) end },
			{ "final", function()
				if fin ~= nil then
					fin:Step(frame, info, entry)
				end
			end },
			{ "coins", function()
				if fin == nil then
					stepCoins(self, frame, now)
				end
			end },
			{ "player", function() stepPlayer(self, frame, now, entry) end },
			{ "slots", function() stepSlots(self, frame, now, entry) end },
			{ "abilities", function() stepAbilities(self, frame, now, entry) end },
			{ "version", function() stepVersion(self, now) end },
		}
		else {
			{ "clock", function() stepClock(self, frame, now) end },
			{ "cards", function() stepCards(self, frame, now) end },
			{ "points", function()
				if not mapOpen then
					stepPoints(self, frame, now)
				end
			end },
			{ "coins", function() stepCoins(self, frame, now) end },
			{ "player", function() stepPlayer(self, frame, now, entry) end },
			{ "slots", function() stepSlots(self, frame, now, entry) end },
			{ "abilities", function() stepAbilities(self, frame, now, entry) end },
			{ "keys", function() stepKeys(self, frame, now, info) end },
			{ "version", function() stepVersion(self, now) end },
		}
	for _, stage in stages do
		local ok, err = pcall(stage[2])
		if not ok then
			warn("[GameplayHUDNew] " .. stage[1] .. ": " .. tostring(err))
		end
	end
end

function GameplayHUDNew.Reset(self: GameplayHUDNew)
	for _, card in self._cards do
		card.Id = nil
		card.ShownKills = nil
		card.Alive = nil
		card.LastHp = nil
		card.DrawKey = ""
		card.Grey = 0
		card.Frame.Visible = false
	end
	for _, points in self._points do
		points.Shown = -1
		points.Ink = ""
		for _, s in points.Spray do
			s.Part:Destroy()
		end
		table.clear(points.Spray)
	end
	for _, line in self._coins do
		line.Frame:Destroy()
	end
	table.clear(self._coins)
	self._timeKey = ""
	self._timeSec = nil
	self._hp = 1
	self._hpShown = 1
	self._trailShown = 1
	self._held = nil
	self._leadSide = 0
	self._nameText = ""
	self._nameTier = ""
	self._nameNext = nil
	for _, slot in self._slots do
		slot.Weapon = nil
	end
	for _, ability in self._abilities do
		ability.Locked = false
		ability.UseAt = -math.huge
		ability.IconKey = nil
	end
	if self._lead ~= nil then
		(self._lead :: GuiObject).Visible = false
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
	out.Visible = self._visible
	out.Time = self._timeKey
	out.CardCount = #self._cards
	out.SlotCount = if self._gunCards ~= nil then 3 else #self._slots
	out.SlotStyle = if self._gunCards ~= nil then "Cards" else "Plates"
	out.KeyCount = #self._keys
	out.AbilityCount = 0
	for _ in self._abilities do
		out.AbilityCount += 1
	end
	if self._try ~= nil then
		local t = self._try:Inspect()
		out.Design = "Trythis"
		out.Trythis = t
		out.Time = t.Time
		out.Cards = t.Cards
		out.Keys = t.Keys
		out.Leading = t.Leading
		out.CardCount = t.CardCount
		out.KeyCount = t.HintCount
	end
	if self._final ~= nil then
		-- (2026-10-21, FinalGameplayHUD)
		out.Design = "Final"
		out.Final = self._final:Inspect()
	end
	return out
end

function GameplayHUDNew.Destroy(self: GameplayHUDNew)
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
	for _, slot in self._slots do
		if slot.Render ~= nil then
			pcall(WeaponIcon.Clear, slot.Render :: ImageLabel)
		end
	end
	local g = self._abilities.G
	if g ~= nil and g.Icon ~= nil then
		pcall(WeaponIcon.Clear, g.Icon :: ImageLabel)
	end
	for _, d in self._root:GetDescendants() do
		if d:GetAttribute(RUNTIME) == true then
			d:Destroy()
		end
	end
	table.clear(self._coins)
end

return GameplayHUDNew
