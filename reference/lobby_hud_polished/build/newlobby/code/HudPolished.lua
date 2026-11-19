--!strict
--[[
	LobbyScreen.HudPolished (2026-11-02, LobbyHUDNewPolished build; reference/lobby_hud_polished/PLAN.md,
	build/CONTRACT.md §3.1, build/hud/CHANGES.md) — the binder of the polished lobby HUD (Figma "Splatoon UI" › InkShot ›
	LobbyHUDNewPolished 1256:83; runtime template Drafts.LobbyScreen_Polished from build/import/template_v3.lua).
	LobbyScreen.new hands it a screen whose gui attribute Version is "LobbyHUDNewPolished"; LobbyHUDNew (HudNew) and LobyHUD
	(Hud) keep their templates, so rollback is a template swap. Same Binder interface as HudNew: LobbyController needs no
	change. The user's choices (PLAN §10 ★ and the 11-02 corrections):
	  Screen.Hotbar     the icon tab bar. One tab lit (LOADOUT at rest; gui LitRest = a tab, "Last", "All" or "None"); the lit
	                    splat follows hover / pad focus and glides back 0.5 s after leaving the bar (D1). (2026-11-03, the
	                    user: "only appear hovering when a player clicks on them or hovers over the button": the template
	                    sets LitRest = "None": nothing lit at rest, the splat pops in on hover / pad focus / a press, glides
	                    between tabs and dries away 0.5 s after leaving the bar; "Loadout" = D1 again. Later: "make the
                    bottom middle buttons visible at all times remove the transparency": the template sets DimTabs =
                    false, so resting icons stay full strength and labels light; true / unset = Figma's 27 % + grey.)
                    In each tab's own
	                    ink (D2; gui LightInk = "Blue": always blue) with a taffy stretch (D15; gui Glide = false: it
	                    jumps). Badges count real things only, full strength on dim tabs (D3; gui BadgeDim = true: 27 %),
	                    FredokaOne labels (D4; gui LabelFont = "Figma": Luckiest Guy on SHOP / GAMEMODES / PASS).
	                    Loadout / Inventory / Shop open their screens, Gamemodes the Gamemodes screen (the map vote while
	                    one runs), Pass this week's quests; a screen that isn't there answers "Soon!".
	  Screen.SpawnBtn   SPAWN: gui SpawnAction "Matchmaking" opens Gamemodes, "Deploy" the Equip frame + deploy, a press
	                    between rounds is queued (SPAWNING with its dots); its breath, shine and hover drips (M3, M6, M7).
	                    No key cap (gui SpawnKeycap = true shows it). (2026-11-08, PartyUI round 2, D7) a party member who isn't
	                    the leader: PLAY's own pop + a bubble "Your party leader starts the match", Gamemodes stays shut.
	  Screen.Party      your headshot + the "+" (Soon!: parties aren't built).
	  Screen.Currency   coins / gems at x0.8 of the frame from the bottom-left corner (gui CurrencyScale): count-up, coin
	                    flip, "+N", gem twinkle; the + tiles say Soon! (M9).
	  Screen.Scrim      today's soft dark fade under the bottom row; a notice line at y 628.
	  Screen.Status / Players / TopBar  hosted LobbyScreen.HudCorner (lhp-corner) when it is there: Layout / Step /
	                    PlayIntro / QuickPop / PlayExit / SetFocus / Inspect / Destroy forwarded, pcall-guarded.
	  Screen.Missions   (2026-11-12, Missions Panel build; build/missions/CHANGES.md) hosted LobbyScreen.HudMissions the same
	                    way when the template has it (Layout also gets { CoinsTop, Play, CoinsAdd }; Step gets AlphaOk).
	  Screen.Quests     (2026-11-18, New lobby build; build/newlobby/CHANGES.md) the new lobby's Quest Progress: hosted
	                    LobbyScreen.HudQuests the same way (it wins over Screen.Missions); gui LabelFont "Luckiest" sets
	                    Luckiest Guy on all five tab labels; the green PLAY's plate (a picture) carries a ShineMask.
	Devices (PLAN §8): TV = GuiService:IsTenFootInterface() (x1.12 = gui TvScale inside the gui TvSafe 90 % title-safe
	area); touch under gui PhoneHeight (500) px = Phone: the touch layout (bottom row x1.5 from the bottom centre, coins
	x1.4 of their x0.8, the coins row moves up until the two + touch areas clear; gui PhoneLayout = "Scale": everything
	x gui PhoneScale); other touch = Tablet; else PC. Every touch target >= 44 pt (invisible TouchHit frames). gui
	ForceDevice ("PC" | "TV" | "Tablet" | "Phone" | "Touch") overrides the detection (specs, previews).
	Sizes (2026-11-03, build/size/CHANGES.md: "scale them to be a little bigger"): gui HotbarSize / SpawnSize / PartySize
	(1 = the Figma size; the template sets 1.25) grow the bar from the bottom centre, SPAWN standing on it (its body's
	bottom stays where the bar puts it) and the party beside SPAWN (its left edge stays by SPAWN's right). A phone keeps
	the bigger of its touch size and these; the bar never grows into the coins (it stops 12 px short). Changing one of
	them refits at once.
	Motion (HudPolished.Motion, ported from the plan's preview engine): the full opening on arrival and after a match
	(M1, ~1.9 s), the quick pop back from a menu (M2), the calm rest (M3), the deploy exit (M15), the focus step-back
	while the Equip frame is open (M14), touch = the press on touch-down and the light jumps to the tapped tab (M16).
	One RenderStepped loop while the screen is enabled; Step(now) and Refit(view?) for specs and previews (Edit fires no
	AbsoluteSize signals). The screen's own Fade transition owns transparencies while it runs (UiScreens.Transitions),
	so the binder writes transparencies only between transitions and otherwise hides by scale.
	Extra actions it uses when LobbyController gives them (as HudNew): Has(screenId), Focus(), SpawnAction().
	Owner: lhp-hud (LobbyHUDNewPolished build), 2026-11-02.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Common = require(script.Parent.Parent.Parent.Common)
local ShopModel = require(script.Parent.Parent.Parent.ShopModel)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local SoonBubble = require(script.Parent.Parent.Parent.Parent.Parent.UI.SoonBubble)
local Motion = require(script.Motion)

local HudPolished = {}

HudPolished.Motion = Motion
HudPolished.Design = "LobbyHUDNewPolished"
HudPolished.SpawnTitle = "SPAWN"
HudPolished.SpawningTitle = "SPAWNING..."
HudPolished.SpawningStem = "SPAWNING"
HudPolished.VoteTitle = "VOTE"
HudPolished.Attribute = "LobbyRuntime"
HudPolished.Headshot = "rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"
HudPolished.TouchTarget = 44 -- pt (GUI px on touch devices)
HudPolished.PhoneHeight = 500 -- px: a shorter touch screen is a phone (gui PhoneHeight overrides)
HudPolished.NudgeEvery = 6 -- s between badge nudges (one badge at a time)
HudPolished.AddShineEvery = 8 -- s between + tile shines (the gem one 4 s after the coin one)
HudPolished.SoonText = table.freeze({
	Gamemodes = "Game modes",
	Pass = "Pass",
	Gems = "Gems",
	Coins = "Buying coins",
	Party = "Party",
} :: { [string]: string })
-- (D2) the inks of the rings / drops (the preview's) and the lit splat's tints (the white splat x this = the drawn
-- splat; the template's Hotbar.Light attributes Ink<Tab> win, build/import/TREE.md)
HudPolished.Inks = table.freeze({
	Loadout = Color3.fromRGB(37, 140, 247),
	Inventory = Color3.fromRGB(249, 62, 76),
	Shop = Color3.fromRGB(253, 207, 58),
	Gamemodes = Color3.fromRGB(255, 157, 72),
	Pass = Color3.fromRGB(182, 92, 246),
	Spawn = Color3.fromRGB(152, 229, 25),
	Coins = Color3.fromRGB(255, 201, 40),
	Gems = Color3.fromRGB(63, 210, 255),
} :: { [string]: Color3 })
HudPolished.LightTints = table.freeze({
	Loadout = Color3.fromRGB(20, 176, 255),
	Inventory = Color3.fromRGB(255, 23, 39),
	Shop = Color3.fromRGB(255, 207, 11),
	Gamemodes = Color3.fromRGB(255, 130, 23),
	Pass = Color3.fromRGB(171, 35, 255),
} :: { [string]: Color3 })
HudPolished.IconShadowLit = 0.55 -- the lit icon's black shadow (IconShadow attribute LitTransparency); 1 on dim tabs
HudPolished.LabelLit = Color3.fromRGB(232, 244, 255) -- #E8F4FF
HudPolished.LabelDim = Color3.fromRGB(108, 109, 115) -- #6C6D73
HudPolished.PlusColors = table.freeze({ Coins = Color3.fromRGB(255, 216, 74), Gems = Color3.fromRGB(127, 227, 255) } :: { [string]: Color3 })
-- (2026-11-04, Shop build D11; reference/shop/build/CONTRACT.md §4.6) the coin / gem "+" open the Shop at CURRENCY PACKS
-- through Controllers.ShopController (required lazily, so the HUD never depends on it). false (no ShopController, or the
-- live Shop isn't the Final design) = today's shake + "Soon!"
-- (2026-11-11, Shop v2 D44; reference/shop_v2/build/CONTRACT.md §4.6) `which` = the row ("Coins" | "Gems"): each "+" points
-- at its own row of the new Shop page (COIN PACKS / GEM PACKS); the 11-05 Shop ignores it.
function HudPolished.openShopAtPacks(which: string?): boolean
	local ok, opened = pcall(function(): boolean
		local controllers = script:FindFirstAncestor("Controllers")
		local module = if controllers ~= nil then controllers:FindFirstChild("ShopController") else nil
		if module == nil or not module:IsA("ModuleScript") then
			return false
		end
		local shop = require(module) :: any
		return type(shop.OpenAtPacks) == "function" and shop:OpenAtPacks(which) == true
	end)
	return ok and opened == true
end
-- (2026-11-08, PartyUI build; reference/party_ui/build/CHANGES.md) the "+" next to your headshot opens the party screen
-- through Controllers.PartyController (required lazily, so the HUD never depends on it). false (no PartyController, it is
-- switched off with its Enabled attribute, or the party screen isn't bound yet) = today's shake + "Soon!"
function HudPolished.openParty(): boolean
	local ok, opened = pcall(function(): boolean
		local controllers = script:FindFirstAncestor("Controllers")
		local module = if controllers ~= nil then controllers:FindFirstChild("PartyController") else nil
		if module == nil or not module:IsA("ModuleScript") then
			return false
		end
		local party = require(module) :: any
		return type(party.Open) == "function" and party:Open() == true
	end)
	return ok and opened == true
end
-- (2026-11-08, PartyUI round 2, D7 / PLAN M18; reference/party_ui/build/r2/party-client/CHANGES.md) only your party leader starts
-- a match: a party member who isn't the leader pressing PLAY gets PLAY's own press pop + a bubble (the SoonBubble look, M18's
-- numbers) and the Gamemodes screen stays shut. Asks Controllers.PartyController lazily (as openParty): no controller, its
-- Enabled = false, no party or you lead = false = PLAY as today. The binder's step moves the bubble (S.LeaderBubble).
HudPolished.LeaderStartsText = "Your party leader starts the match"
HudPolished.LeaderBubble = table.freeze({ Fade = 0.12, Grow = 0.18, From = 0.8, Hold = 1.9, Out = 0.15, OutScale = 0.9, MinText = 14 })
function HudPolished.leaderStarts(): boolean
	local ok, starts = pcall(function(): boolean
		local controllers = script:FindFirstAncestor("Controllers")
		local module = if controllers ~= nil then controllers:FindFirstChild("PartyController") else nil
		if module == nil or not module:IsA("ModuleScript") then
			return false
		end
		local party = require(module) :: any
		return type(party.LeaderStartsMatch) == "function" and party:LeaderStartsMatch() == true
	end)
	return ok and starts == true
end
-- pure: the bubble `t` s after the press (fade + Back Out grow, hold, out); nil = gone
function HudPolished.leaderBubblePose(t: number): { Alpha: number, Scale: number }?
	local B = HudPolished.LeaderBubble
	local out = B.Grow + B.Hold
	if t < 0 or t >= out + B.Out then
		return nil
	end
	if t >= out then
		local u = (t - out) / B.Out
		return { Alpha = 1 - u, Scale = 1 + (B.OutScale - 1) * u * u }
	end
	return { Alpha = math.clamp(t / B.Fade, 0, 1), Scale = B.From + (1 - B.From) * Motion.outBack(math.clamp(t / B.Grow, 0, 1)) }
end
function HudPolished.clearLeaderBubble(S: any)
	local bubble = S.LeaderBubble
	S.LeaderBubble = nil
	if bubble ~= nil then
		bubble.Holder:Destroy()
	end
end
-- shows (or restarts) the bubble over `button`: SoonBubble's build (a dark pill with its gradient, a tail, yellow
-- FredokaOne, ink strokes; never Active, runtime only), its numbers read live so the look stays one
function HudPolished.showLeaderBubble(S: any, button: GuiObject, now: number)
	HudPolished.clearLeaderBubble(S)
	local layer = button:FindFirstAncestorWhichIsA("LayerCollector")
	if layer == nil then
		return
	end
	local text = HudPolished.LeaderStartsText
	-- (2026-11-18, build/newlobby) gui TextFont "Luckiest": Luckiest Guy, like every other lobby text
	local lg = layer:GetAttribute("TextFont") == "Luckiest"
	local okSize, size = pcall(function(): Vector2
		return game:GetService("TextService"):GetTextSize(text, SoonBubble.TextSize, if lg then Enum.Font.LuckiestGuy else Enum.Font.FredokaOne, Vector2.new(1000, 200))
	end)
	local holder = Instance.new("Frame")
	holder.Name = "LeaderBubble"
	holder.Archivable = false
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Active = false
	holder.ZIndex = SoonBubble.ZIndex
	holder:SetAttribute(HudPolished.Attribute, true)
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local tail = Instance.new("Frame")
	tail.Name = "Tail"
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Rotation = 45
	tail.BorderSizePixel = 0
	tail.BackgroundColor3 = SoonBubble.TailColor
	tail.ZIndex = SoonBubble.ZIndex
	tail.Parent = holder
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromScale(1, 1)
	pill.BorderSizePixel = 0
	pill.BackgroundColor3 = Color3.new(1, 1, 1)
	pill.ZIndex = SoonBubble.ZIndex + 1
	pill.Parent = holder
	local gradient = Instance.new("UIGradient")
	gradient.Color = SoonBubble.Fill
	gradient.Rotation = 90
	gradient.Parent = pill
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.45, 0)
	corner.Parent = pill
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.47)
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = if lg then Font.fromEnum(Enum.Font.LuckiestGuy) else Font.new("rbxasset://fonts/families/FredokaOne.json")
	label.Text = text
	label.TextColor3 = SoonBubble.TextColor
	label.ZIndex = SoonBubble.ZIndex + 2
	label.Parent = holder
	local strokes: { UIStroke } = {}
	for _, target in { pill, tail } :: { GuiObject } do
		local stroke = Instance.new("UIStroke")
		stroke.Color = SoonBubble.Ink
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = target
		table.insert(strokes, stroke)
	end
	local textStroke = Instance.new("UIStroke")
	textStroke.Color = SoonBubble.Ink
	textStroke.Parent = label
	table.insert(strokes, textStroke)
	holder.Parent = layer
	S.LeaderBubble = {
		Holder = holder, Scale = scale, Pill = pill, Tail = tail, Label = label, Strokes = strokes, Layer = layer, Button = button, At = now,
		Width = (if okSize then size.X else #text * SoonBubble.TextSize * 0.62) + SoonBubble.PadX * 2,
	}
	HudPolished.stepLeaderBubble(S, now)
end
-- every frame (the binder's step): over the button, in SoonBubble's px rule with a floor so the sentence stays readable on
-- phones (PLAN §6: text >= 14 pt)
function HudPolished.stepLeaderBubble(S: any, now: number)
	local bubble = S.LeaderBubble
	if bubble == nil then
		return
	end
	local pose = HudPolished.leaderBubblePose(now - bubble.At)
	if pose == nil or bubble.Button.Parent == nil or bubble.Holder.Parent == nil then
		HudPolished.clearLeaderBubble(S)
		return
	end
	local layer = bubble.Layer
	local origin = Vector2.zero
	local height = 1080
	if layer:IsA("GuiBase2d") then
		origin = layer.AbsolutePosition
		height = math.max(layer.AbsoluteSize.Y, 1)
	end
	local px = math.max(height / 1080, HudPolished.LeaderBubble.MinText / SoonBubble.TextSize)
	local w, h, tail = bubble.Width * px, SoonBubble.Height * px, SoonBubble.Tail * px
	local button: GuiObject = bubble.Button
	local corner = button.AbsolutePosition - origin
	bubble.Holder.Size = UDim2.fromOffset(w, h)
	bubble.Holder.Position = UDim2.fromOffset(corner.X + button.AbsoluteSize.X / 2, corner.Y - SoonBubble.Rise * px - (h / 2 + tail * 0.5) * pose.Scale)
	bubble.Tail.Position = UDim2.new(0.5, 0, 1, -tail * 0.15)
	bubble.Tail.Size = UDim2.fromOffset(tail, tail)
	bubble.Scale.Scale = math.max(pose.Scale, 0.001)
	bubble.Label.TextSize = math.max(1, math.floor(SoonBubble.TextSize * px + 0.5))
	local fade = 1 - pose.Alpha
	bubble.Pill.BackgroundTransparency = fade
	bubble.Tail.BackgroundTransparency = fade
	bubble.Label.TextTransparency = fade
	for index, stroke in bubble.Strokes do
		stroke.Thickness = (if index == 3 then 2.5 else 3) * px
		stroke.Transparency = fade
	end
end
HudPolished.Outline = Color3.fromRGB(10, 7, 18)
-- (PLAN §8) section factors per device (TV multiplies everything by gui TvScale inside the title-safe area)
HudPolished.Factors = table.freeze({
	PC = table.freeze({ Bottom = 1, Currency = 1 }),
	TV = table.freeze({ Bottom = 1, Currency = 1 }),
	Tablet = table.freeze({ Bottom = 1, Currency = 1 }),
	Phone = table.freeze({ Bottom = 1.5, Currency = 1.4 }),
} :: { [string]: { Bottom: number, Currency: number } })
-- the template's switches and their defaults (CONTRACT §2)
HudPolished.Defaults = table.freeze({
	CurrencyScale = 0.8,
	LitRest = "Loadout",
	LightInk = "Tab",
	BadgeDim = false,
	LabelFont = "Fredoka",
	PhoneLayout = "Touch",
	PhoneScale = 1.2,
	TvSafe = 0.9,
	TvScale = 1.12,
	Glide = true,
	FocusStepBack = true,
	SoonStyle = "Bubble",
	SpawnKeycap = false,
	DimTabs = true, -- (2026-11-03) the template sets false: resting tabs full strength
	HotbarSize = 1, -- (2026-11-03) the template sets 1.25
	SpawnSize = 1, -- (2026-11-03) the template sets 1.25
	PartySize = 1, -- (2026-11-03) the template sets 1.25
} :: { [string]: any })
HudPolished.SizeSwitches = table.freeze({ "Hotbar", "Spawn", "Party" }) -- gui <Name>Size

export type LayoutInfo = {
	Device: string, -- "PC" | "TV" | "Tablet" | "Phone"
	ViewSize: Vector2, -- the Screen's px (1920 x 1080 while nothing is measured)
	Unit: number, -- px per design px = ViewSize.Y / 1080
	Safe: number, -- TV: the share of each edge outside the title-safe area (0.05), else 0
	Factor: number, -- every section's extra size: TV gui TvScale (1.12) x the UI Scale setting (UiScale), else UiScale
	UiScale: number, -- the FinalSettings UI SCALE setting (0.8 - 1.2) as applied (capped so the coins never meet the bar)
	Touch: boolean,
	Measured: boolean,
	Insets: { L: number, R: number, T: number, B: number }, -- px: Safe of each edge
}

local DW, DH = 1920, 1080
local SCALE_NAME = "LobbyMotion"
local HIDDEN = Motion.Hidden
local NOTICE_POSITION = UDim2.fromScale(0.5, 628 / DH) -- above the party row and SPAWN
local NOTICE_SIZE = UDim2.fromScale(0.5, 0.04)
local HOTBAR_PIVOT = Vector2.new(961, 1050) -- the bar pops from its bottom centre (preview gBar)
local SPAWN_PIVOT = Vector2.new(956.55, 912) -- SPAWN lands / squashes from its body's bottom (preview SPAWN_PIV)
HudPolished.SpawnPivot = SPAWN_PIVOT -- (2026-11-03) SpawnSize grows SPAWN about it (specs)
HudPolished.LightPop = 0.18 -- (2026-11-03, LitRest "None") s: the splat pops in (outBack) / dries away (inCubic)
local TWINKLE_AT = Vector2.new(80, 982) -- the gem's star (frame px)
local PLUS_LEFT = 300 -- frame px: "+N" floats right of the coin / gem bars
local PRESS_KEEP = 0.3 -- s: a touch-down press already playing is not restarted by its activation

type Part = {
	Inst: GuiObject,
	Size: UDim2,
	Position: UDim2,
	Rotation: number,
	Scale: UIScale?,
	Last: { [string]: any },
	Centre: Vector2, -- design px (frame) of the authored part
	DSize: Vector2,
	PSize: Vector2, -- its parent's design size (moves are Scale of it)
}

type Hover = { Hot: boolean, Since: number, LeftAt: number }

type Section = {
	Name: string,
	Part: Part,
	Anchor: string, -- "Bottom" | "BottomLeft"
	Group: string, -- "Bottom" | "Currency"
	Pivot: Vector2?, -- design px it pops / lands about (nil: its centre)
	Home: Vector2?, -- px centre on the view (nil: unmeasured, the authored place)
	F: number, -- device x section factor (x CurrencyScale)
}

local function near(a: any, b: number): boolean
	return type(a) == "number" and math.abs(a - b) < 1e-4
end

local function mixColor(a: Color3, b: Color3, u: number): Color3
	return a:Lerp(b, math.clamp(u, 0, 1))
end

local function keyOfPrompt(prompt: string): string?
	return string.match(prompt, "^Press%s+(.+)$")
end

local function mark(inst: Instance)
	inst.Archivable = false
	inst:SetAttribute(HudPolished.Attribute, true)
end

local function attr(gui: Instance?, name: string): any
	local value = if gui ~= nil then gui:GetAttribute(name) else nil
	if value == nil then
		return HudPolished.Defaults[name]
	end
	return value
end

local function number(gui: Instance?, name: string, fallback: number): number
	local value = attr(gui, name)
	return if type(value) == "number" then value else fallback
end

-- (2026-11-06, build/play/CHANGES.md) gui SpawnTitle / SpawningStem: the button's words (SPAWN / SPAWNING by default;
-- the PLAY button: PLAY / JOINING); a SpawnBtn Vector2 attribute Pivot: the point it lands and grows from
function HudPolished.spawnWords(gui: Instance?): (string, string)
	local title, stem = attr(gui, "SpawnTitle"), attr(gui, "SpawningStem")
	return if type(title) == "string" and title ~= "" then title else HudPolished.SpawnTitle,
		if type(stem) == "string" and stem ~= "" then stem else HudPolished.SpawningStem
end
function HudPolished.spawnPivot(button: Instance?): Vector2
	local pivot = if button ~= nil then button:GetAttribute("Pivot") else nil
	return if typeof(pivot) == "Vector2" then pivot else SPAWN_PIVOT
end

-- An authored part's centre and size in design px (1920 x 1080), composed from the template's layout under `root`.
function HudPolished.designRect(inst: Instance, root: Instance): (Vector2, Vector2)
	local chain: { GuiObject } = {}
	local cur: Instance? = inst
	while cur ~= nil and cur ~= root do
		if cur:IsA("GuiObject") then
			table.insert(chain, 1, cur)
		end
		cur = cur.Parent
	end
	local min, size = Vector2.zero, Vector2.new(DW, DH)
	local centre = size / 2
	for _, node in chain do
		local s = Vector2.new(node.Size.X.Scale * size.X + node.Size.X.Offset, node.Size.Y.Scale * size.Y + node.Size.Y.Offset)
		local p = min + Vector2.new(node.Position.X.Scale * size.X + node.Position.X.Offset, node.Position.Y.Scale * size.Y + node.Position.Y.Offset)
		centre = p + (Vector2.new(0.5, 0.5) - node.AnchorPoint) * s
		min = centre - s / 2
		size = s
	end
	return centre, size
end

-- The device rule (CONTRACT §3.1): (device, touch).
function HudPolished.detect(gui: Instance?, view: Vector2): (string, boolean)
	local forced = if gui ~= nil then gui:GetAttribute("ForceDevice") else nil
	if forced == "PC" or forced == "TV" then
		return forced, false
	elseif forced == "Tablet" or forced == "Phone" then
		return forced, true
	end
	if forced ~= "Touch" then
		local ok, tv = pcall(function(): boolean
			return GuiService:IsTenFootInterface()
		end)
		if ok and tv == true then
			return "TV", false
		end
	end
	if forced == "Touch" or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) then
		local height = number(gui, "PhoneHeight", HudPolished.PhoneHeight)
		return if view.Y > 0 and view.Y < height then "Phone" else "Tablet", true
	end
	return "PC", false
end

-- The LayoutInfo for a view of `view` px and the UI Scale setting `uiScale` (CONTRACT §3.1; HudCorner gets the same).
function HudPolished.layoutInfo(gui: Instance?, view: Vector2, uiScale: number?): LayoutInfo
	local device, touch = HudPolished.detect(gui, view)
	local measured = view.X > 1 and view.Y > 1
	local size = if measured then view else Vector2.new(DW, DH)
	local safe = if device == "TV" then math.clamp((1 - number(gui, "TvSafe", 0.9)) / 2, 0, 0.25) else 0
	local k = if type(uiScale) == "number" and uiScale == uiScale and uiScale > 0 then math.clamp(uiScale, 0.5, 2) else 1
	return {
		Device = device,
		ViewSize = size,
		Unit = size.Y / DH,
		Safe = safe,
		Factor = (if device == "TV" then number(gui, "TvScale", 1.12) else 1) * k,
		UiScale = k,
		Touch = touch,
		Measured = measured,
		Insets = { L = safe * size.X, R = safe * size.X, T = safe * size.Y, B = safe * size.Y },
	}
end

-- A section group's factor on this layout: "Bottom" (the bar, SPAWN, the party) or "Currency" (x CurrencyScale).
function HudPolished.factor(info: LayoutInfo, gui: Instance?, group: string): number
	local f = info.Factor
	if info.Device == "Phone" then
		if attr(gui, "PhoneLayout") == "Scale" then
			f *= number(gui, "PhoneScale", 1.2)
		else
			local row = HudPolished.Factors.Phone
			f *= if group == "Currency" then row.Currency else row.Bottom
		end
	end
	if group == "Currency" then
		f *= number(gui, "CurrencyScale", 0.8)
	end
	return f
end

-- (2026-11-03) a bottom-row section's own size switch (gui HotbarSize / SpawnSize / PartySize, 1 = the Figma size, 0.5
-- - 2), on top of factor(): a phone keeps the bigger of its touch size and the switch (never smaller than today).
function HudPolished.size(info: LayoutInfo, gui: Instance?, name: string): number
	local m = number(gui, name .. "Size", 1)
	if m ~= m or m <= 0 then
		return 1
	end
	m = math.clamp(m, 0.5, 2)
	if info.Device == "Phone" then
		local touch = if attr(gui, "PhoneLayout") == "Scale" then number(gui, "PhoneScale", 1.2) else HudPolished.Factors.Phone.Bottom
		m = math.max(1, m / touch)
	end
	return m
end

-- Where a section's centre goes (px) for its design centre, anchored to an edge of the view (scale f about it).
function HudPolished.home(info: LayoutInfo, anchor: string, centre: Vector2, f: number): Vector2
	local view, ins = info.ViewSize, info.Insets
	local a, design
	if anchor == "BottomLeft" then
		a, design = Vector2.new(ins.L, view.Y - ins.B), Vector2.new(0, DH)
	elseif anchor == "TopRight" then
		a, design = Vector2.new(view.X - ins.R, ins.T), Vector2.new(DW, 0)
	elseif anchor == "Top" then
		a, design = Vector2.new(view.X / 2, ins.T), Vector2.new(DW / 2, 0)
	else -- "Bottom": the bottom centre
		a, design = Vector2.new(view.X / 2, view.Y - ins.B), Vector2.new(DW / 2, DH)
	end
	return a + (centre - design) * info.Unit * f
end

local function hoverValue(h: Hover, t: number, inTime: number, outTime: number): number
	if h.Hot then
		return Motion.outCubic(Motion.u01(t - h.Since, inTime))
	end
	if h.LeftAt < -1e8 then
		return 0
	end
	local reached = Motion.outCubic(Motion.u01(h.LeftAt - h.Since, inTime))
	return reached * (1 - Motion.outCubic(Motion.u01(t - h.LeftAt, outTime)))
end

-- a soft light band (UIGradient) over a white mask image or a rounded tile; moved by its Offset
local function bandOverlay(host: GuiObject, name: string, mask: string?, corner: number?): GuiObject
	local overlay: GuiObject
	if mask ~= nil then
		local image = Instance.new("ImageLabel")
		image.Image = mask
		image.ImageColor3 = Color3.new(1, 1, 1)
		image.BackgroundTransparency = 1
		overlay = image
	else
		local frame = Instance.new("Frame")
		frame.BackgroundColor3 = Color3.new(1, 1, 1)
		frame.BackgroundTransparency = 0
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(corner or 0.16, 0)
		round.Parent = frame
		overlay = frame
	end
	overlay.Name = name
	overlay.BorderSizePixel = 0
	overlay.AnchorPoint = Vector2.new(0.5, 0.5)
	overlay.Position = UDim2.fromScale(0.5, 0.5)
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.ZIndex = host.ZIndex
	overlay.Active = false
	overlay.Visible = false
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.34, 1),
		NumberSequenceKeypoint.new(0.45, 0.3),
		NumberSequenceKeypoint.new(0.5, 0.15),
		NumberSequenceKeypoint.new(0.55, 0.3),
		NumberSequenceKeypoint.new(0.66, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Rotation = 20
	gradient.Offset = Vector2.new(-1, 0)
	gradient.Parent = overlay
	mark(overlay)
	overlay.Parent = host
	return overlay
end

-- a band's pass: u 0..1 across, nil = off
local function stepBand(overlay: GuiObject?, u: number?)
	if overlay == nil then
		return
	end
	local on = u ~= nil and u >= 0 and u <= 1
	if overlay.Visible ~= on then
		overlay.Visible = on
	end
	if on then
		local gradient = overlay:FindFirstChildOfClass("UIGradient")
		if gradient ~= nil then
			gradient.Offset = Vector2.new(-1 + 2 * (u :: number), 0)
		end
	end
end

function HudPolished.new(gui: ScreenGui, actions: any, _closeArt: GuiButton?, options: { [string]: any }?): any
	local opts: { [string]: any } = options or {}
	local screen = gui:WaitForChild("Screen", 5) :: GuiObject
	local clock: () -> number = if type(opts.Clock) == "function" then opts.Clock else os.clock
	local function find(path: string): any
		return Common.find(gui, "Screen." .. path)
	end
	local function switch(name: string): any
		return attr(gui, name)
	end
	local reduced = UiFx.IsReducedMotion
	local connections: { any } = {}
	local parts: { [Instance]: Part } = {}
	local runtime: { Instance } = {} -- everything made here (Destroy removes it)
	local S: { [string]: any } = { -- state (keeps new()'s locals under Luau's 200)
		Cue = { Kind = "None", At = -1e9 },
		FullNext = true,
		LastStep = -1e9,
		SpawnState = "Ready",
		SpawnEnabled = true,
		SpawnPrompt = nil,
		Queued = false,
		TitleText = (HudPolished.spawnWords(gui)),
		Word = (HudPolished.spawnWords(gui)), -- (2026-11-06) gui SpawnTitle ("PLAY" on the PLAY button)
		Stem = select(2, HudPolished.spawnWords(gui)), -- gui SpawningStem ("JOINING")
		TitleAt = -1e9,
		SpawnPressAt = -1e9,
		KeyPressAt = -1e9,
		DripFrom = nil,
		DripStop = 1e9,
		ShineFrom = clock() + Motion.Open.Shine,
		VoteShown = false,
		VoteText = nil,
		VoteAt = -1e9,
		VoteSecondAt = -1e9,
		VoteSeconds = "",
		Focus = Motion.val(0),
		FocusWanted = false,
		Lit = "Loadout" :: string?, -- nil: no tab lit (LitRest "None")
		LightOn = Motion.val(1), -- (2026-11-03) the splat's show scale: 0 while nothing is lit (LitRest "None")
		OffAt = nil,
		NextNudge = 0,
		NudgeIndex = 0,
		NudgeAt = {},
		InvitePressAt = -1e9,
		AlphaOk = true,
		Fading = false,
		SeenSize = Vector2.new(-1, -1),
		View = nil, -- a view size given to Refit (specs / previews)
		Info = nil,
		CoinShift = 0,
		SettingsKey = "K",
		CornerError = nil,
		OwnedBaseline = nil,
		OwnedNow = {},
		Roster = {},
	}

	-- ------------------------------------------------------------------ parts
	local function track(inst: Instance?, withScale: boolean?): Part?
		if inst == nil or not inst:IsA("GuiObject") then
			return nil
		end
		local existing = parts[inst]
		if existing ~= nil and (existing.Scale ~= nil or not withScale) then
			return existing
		end
		local scale: UIScale? = nil
		if withScale then
			local found = inst:FindFirstChild(SCALE_NAME)
			if found ~= nil and found:IsA("UIScale") then
				scale = found
			else
				local made = Instance.new("UIScale")
				made.Name = SCALE_NAME
				mark(made)
				made.Parent = inst
				table.insert(runtime, made)
				scale = made
			end
		end
		if existing ~= nil then
			existing.Scale = scale
			return existing
		end
		local centre, size = HudPolished.designRect(inst, screen)
		local parent = inst.Parent
		local psize = Vector2.new(DW, DH)
		if parent ~= nil and parent ~= screen and parent:IsA("GuiObject") then
			local _, ps = HudPolished.designRect(parent, screen)
			psize = ps
		end
		local p: Part = {
			Inst = inst,
			Size = inst.Size,
			Position = inst.Position,
			Rotation = inst.Rotation,
			Scale = scale,
			Last = {},
			Centre = centre,
			DSize = size,
			PSize = Vector2.new(math.max(psize.X, 1e-3), math.max(psize.Y, 1e-3)),
		}
		parts[inst] = p
		return p
	end
	local function setScale(p: Part?, s: number)
		if p == nil or p.Scale == nil then
			return
		end
		s = math.max(s, HIDDEN)
		if near(p.Last.Scale, s) then
			return
		end
		p.Last.Scale = s;
		(p.Scale :: UIScale).Scale = s
	end
	local function setRotation(p: Part?, r: number)
		if p == nil then
			return
		end
		r = math.floor(r * 100 + 0.5) / 100
		if near(p.Last.R, r) then
			return
		end
		p.Last.R = r
		p.Inst.Rotation = p.Rotation + r
	end
	-- moves a part by (dx, dy) design px from its authored place (Scale of its parent: no whole-pixel steps)
	local function setMove(p: Part?, dx: number, dy: number)
		if p == nil then
			return
		end
		dx = math.floor(dx * 100 + 0.5) / 100
		dy = math.floor(dy * 100 + 0.5) / 100
		if near(p.Last.DX, dx) and near(p.Last.DY, dy) then
			return
		end
		p.Last.DX = dx
		p.Last.DY = dy
		p.Inst.Position = p.Position + UDim2.fromScale(dx / p.PSize.X, dy / p.PSize.Y)
	end
	-- scales a part's authored size (x, y)
	local function setSize(p: Part?, sx: number, sy: number)
		if p == nil then
			return
		end
		sx = math.max(sx, HIDDEN)
		sy = math.max(sy, HIDDEN)
		if near(p.Last.SX, sx) and near(p.Last.SY, sy) then
			return
		end
		p.Last.SX = sx
		p.Last.SY = sy
		local b = p.Size
		p.Inst.Size = UDim2.new(b.X.Scale * sx, b.X.Offset * sx, b.Y.Scale * sy, b.Y.Offset * sy)
	end
	local function setVisible(inst: Instance?, on: boolean)
		if inst ~= nil and inst:IsA("GuiObject") and inst.Visible ~= on then
			inst.Visible = on
		end
	end
	-- transparencies only between the screen's own transitions (they record and restore them)
	local alphaCache: { [Instance]: { [string]: number } } = {}
	local function setAlpha(inst: Instance?, prop: string, value: number, force: boolean?)
		if inst == nil or (not S.AlphaOk and not force) then
			return
		end
		value = math.floor(math.clamp(value, 0, 1) * 1000 + 0.5) / 1000
		local cache = alphaCache[inst]
		if cache == nil then
			cache = {}
			alphaCache[inst] = cache
		end
		if (cache :: any)[prop] == value then
			return
		end
		(cache :: any)[prop] = value;
		(inst :: any)[prop] = value
	end
	local function setColor(target: Instance?, color: Color3)
		if target == nil then
			return
		end
		local inner = if target:IsA("TextLabel") or target:IsA("TextButton") then target else target:FindFirstChild("Text")
		if inner ~= nil and (inner:IsA("TextLabel") or inner:IsA("TextButton")) and inner.TextColor3 ~= color then
			inner.TextColor3 = color
		end
	end

	local sections: { [string]: Section } = {}
	local function section(name: string, inst: Instance?, anchor: string, group: string, pivot: Vector2?, withScale: boolean): Section?
		local p = track(inst, withScale)
		if p == nil then
			return nil
		end
		local sec: Section = { Name = name, Part = p, Anchor = anchor, Group = group, Pivot = pivot, Home = nil, F = 1 }
		sections[name] = sec
		return sec
	end

	-- ------------------------------------------------------------------ the template (tracked before anything moves)
	local hotbarSec = section("Hotbar", find("Hotbar"), "Bottom", "Bottom", HOTBAR_PIVOT, true)
	local platePart = track(find("Hotbar.Plate"), false)
	local light = {
		Part = track(find("Hotbar.Light"), false),
		Glow = find("Hotbar.Light.Glow"),
		Shadow = find("Hotbar.Light.Shadow"),
		Holder = find("Hotbar.Light.Holder"),
		From = 0,
		To = 0,
		At = -1e9,
		Dur = 0,
		Home = "Loadout", -- the tab the template draws the light under
		Pivot = Vector2.zero, -- the holder's centre (the splat stretches about it)
		Base = {} :: { [Instance]: number }, -- authored ImageTransparency
		Color = HudPolished.LightTints.Loadout,
		Weights = {} :: { number },
		X = 0,
		SX = 1,
		SY = 1,
	}
	local tabs: { any } = {}
	local tabBy: { [string]: any } = {}
	for index, name in Motion.Tabs do
		local path = "Hotbar.Categories." .. name .. "Btn"
		local inst = find(path)
		local tab = {
			Name = name,
			Index = index,
			Button = if inst ~= nil and inst:IsA("GuiButton") then inst else nil,
			Part = track(inst, false),
			Icon = track(find(path .. ".Icon"), true),
			Shadow = track(find(path .. ".IconShadow"), true), -- Figma's lit-icon shadow: follows the icon
			ShadowLit = HudPolished.IconShadowLit,
			Title = track(find(path .. ".Title"), false),
			TitleInst = find(path .. ".Title"),
			TitleBase = 0,
			RestText = nil :: string?,
			Badge = track(find(path .. ".Badge"), true),
			Dot = find(path .. ".Badge.Dot"),
			Count = track(find(path .. ".Badge.Count"), true),
			CountInst = find(path .. ".Badge.Count"),
			Hover = { Hot = false, Since = -1e9, LeftAt = -1e9 } :: Hover,
			Lit = Motion.val(if name == "Loadout" then 1 else 0),
			PressAt = -1e9,
			RestDy = 0, -- design px: the icon's rest slot below its authored place (the frame draws LOADOUT raised)
			X = 0, -- design x of the icon's centre (frame px)
			Y = 0, -- design y of the icon's rest centre
		}
		tabs[index] = tab
		tabBy[name] = tab
	end
	S.SpawnPivot = HudPolished.spawnPivot(find("SpawnBtn")) -- (2026-11-06) the PLAY button grows from its bottom centre
	local spawnSec = section("Spawn", find("SpawnBtn"), "Bottom", "Bottom", S.SpawnPivot, false) -- a UiFx button: Size
	-- (2026-11-06, build/play) the PLAY button: Body { Border (a white picture, tinted), Fill (a dark frame) }
	S.PlayBody = track(find("SpawnBtn.Body"), false)
	S.PlayBorder = find("SpawnBtn.Body.Border")
	S.PlayFill = find("SpawnBtn.Body.Fill")
	S.PlayBorderBase = if S.PlayBorder ~= nil and S.PlayBorder:IsA("ImageLabel") then S.PlayBorder.ImageColor3 else Color3.new(1, 1, 1)
	S.PlayFillBase = if S.PlayFill ~= nil and S.PlayFill:IsA("GuiObject") then S.PlayFill.BackgroundColor3 else Color3.new(0, 0, 0)
	local spawnButton: GuiButton? = find("SpawnBtn")
	local blobPart = track(find("SpawnBtn.Blob"), false)
	local spawnBody = find("SpawnBtn.Blob.Body")
	local titlePart = track(find("SpawnBtn.Title"), true)
	local titleInst = find("SpawnBtn.Title")
	local keycap = find("SpawnBtn.Keycap")
	local keyLabel: TextLabel? = if keycap ~= nil then keycap:FindFirstChild("Key") :: any else nil
	local bubbles: { Part } = {}
	for k = 1, 6 do
		local p = track(find("SpawnBtn.Blob.Bubble" .. k), false)
		if p ~= nil then
			bubbles[k] = p
		end
	end
	local partySec = section("Party", find("Party"), "Bottom", "Bottom", nil, true)
	local mePart = track(find("Party.Me"), true)
	local headshot = find("Party.Me.Headshot")
	local inviteButton: GuiButton? = find("Party.InviteBtn")
	local invitePart = track(inviteButton, false)
	local inviteHover: Hover = { Hot = false, Since = -1e9, LeftAt = -1e9 }
	if inviteButton ~= nil and inviteButton.BackgroundTransparency < 1 then
		S.InviteColor = inviteButton.BackgroundColor3
	end
	local currencySec = section("Currency", find("Currency"), "BottomLeft", "Currency", nil, true)
	local rowOrder = { "Coins", "Gems" }
	local rows: { [string]: any } = {}
	for _, name in rowOrder do
		local add = find("Currency." .. name .. ".AddBtn")
		local counter = find("Currency." .. name .. ".Counter")
		rows[name] = {
			Name = name,
			Inst = find("Currency." .. name),
			Part = track(find("Currency." .. name), true),
			Icon = track(find("Currency." .. name .. ".Icon"), true),
			Counter = track(counter, true),
			CounterInst = counter,
			Add = if add ~= nil and add:IsA("GuiButton") then add else nil,
			AddPart = track(add, false),
			Hover = { Hot = false, Since = -1e9, LeftAt = -1e9 } :: Hover,
			PressAt = -1e9,
			EventAt = -1e9,
			Shown = nil :: number?,
			Count = nil :: { From: number, To: number, At: number }?,
			ShineAt = -1e9,
			Shine = nil :: GuiObject?,
		}
	end
	local scrim = find("Scrim")
	local scrimPart = track(scrim, false)
	local scrimGradient: UIGradient? = if scrim ~= nil then scrim:FindFirstChildOfClass("UIGradient") else nil
	local scrimBase: NumberSequence? = if scrimGradient ~= nil then scrimGradient.Transparency else nil

	-- (2026-11-05, build/v2/CHANGES.md) gui LightLift: design px the lit icon rises (the 11-05 Figma bar draws LOADOUT
	-- 29.3 px up; unset = Motion.Light.Lift, 24.5)
	local function lightLift(): number
		local value = switch("LightLift")
		if type(value) == "number" and value == value and value >= 0 and value <= 80 then
			return value
		end
		return Motion.Light.Lift
	end

	-- the frame's lit tab is raised and its light sits under it: find both (an Icon attribute RestOffsetY overrides)
	do
		local ys: { number } = {}
		for _, tab in tabs do
			if tab.Icon ~= nil then
				table.insert(ys, tab.Icon.Centre.Y)
			end
		end
		table.sort(ys)
		local median = ys[math.max(1, math.ceil(#ys / 2))] or 0
		for _, tab in tabs do
			local icon = tab.Icon :: Part?
			if icon ~= nil then
				local authored = icon.Inst:GetAttribute("RestOffsetY")
				if type(authored) == "number" then
					tab.RestDy = authored
				elseif icon.Centre.Y < median - lightLift() * 0.5 then
					tab.RestDy = lightLift()
				end
				tab.X = icon.Centre.X
				tab.Y = icon.Centre.Y + tab.RestDy
			elseif tab.Part ~= nil then
				tab.X = tab.Part.Centre.X
				tab.Y = tab.Part.Centre.Y
			end
		end
		local holder = light.Holder
		if holder ~= nil and holder:IsA("GuiObject") and light.Part ~= nil then
			local hc = HudPolished.designRect(holder, screen)
			light.Pivot = hc
			local best, bestD = "Loadout", math.huge
			for _, tab in tabs do
				local d = math.abs(tab.X - hc.X)
				if d < bestD then
					best, bestD = tab.Name, d
				end
			end
			light.Home = best
		elseif light.Part ~= nil then
			light.Pivot = light.Part.Centre
		end
		for _, image in { light.Glow, light.Shadow, light.Holder } do
			if image ~= nil and image:IsA("ImageLabel") then
				light.Base[image] = image.ImageTransparency
			end
		end
	end

	-- ------------------------------------------------------------------ switches applied at bind (before any fade records)
	-- (2026-11-03) a resting tab's icon opacity and label colour: gui DimTabs = false keeps them at full strength (the
	-- user: "visible at all times"); true / unset = Figma's 27 % icons and grey labels
	local function restOpacity(): number
		return if switch("DimTabs") == false then 1 else Motion.Light.Dim
	end
	local function restLabel(): Color3
		return if switch("DimTabs") == false then HudPolished.LabelLit else HudPolished.LabelDim
	end
	local restTab = function(): string?
		local rest = switch("LitRest")
		if rest == "None" then
			return nil -- (2026-11-03) nothing lit at rest
		end
		if type(rest) == "string" and tabBy[rest] ~= nil then
			return rest
		end
		return "Loadout"
	end
	S.Lit = restTab()
	for _, tab in tabs do
		Motion.valSet(tab.Lit, if tab.Name == S.Lit or switch("LitRest") == "All" then 1 else 0)
		local lit = Motion.valAt(tab.Lit, 0)
		if tab.Icon ~= nil and tab.Icon.Inst:IsA("ImageLabel") then
			setAlpha(tab.Icon.Inst, "ImageTransparency", 1 - (restOpacity() + (1 - restOpacity()) * lit), true)
		end
		if tab.Shadow ~= nil then
			local authored = tab.Shadow.Inst:GetAttribute("LitTransparency")
			if type(authored) == "number" then
				tab.ShadowLit = authored
			end
			setAlpha(tab.Shadow.Inst, "ImageTransparency", 1 - (1 - tab.ShadowLit) * lit, true)
		end
		local label = tab.TitleInst
		if label ~= nil then
			tab.RestText = Common.labelText(label)
			if label:IsA("TextLabel") then
				tab.TitleBase = label.TextTransparency
			end
			setColor(label, mixColor(restLabel(), HudPolished.LabelLit, lit))
			-- (D4) FredokaOne on all five; gui LabelFont "Figma" = the frame's Luckiest Guy on SHOP / GAMEMODES / PASS;
			-- (2026-11-18, build/newlobby) "Luckiest" = the new lobby's Luckiest Guy on all five
			local inner = if label:IsA("TextLabel") then label else label:FindFirstChild("Text")
			if inner ~= nil and inner:IsA("TextLabel") then
				local labelFont = switch("LabelFont")
				if labelFont == "Luckiest" or (labelFont == "Figma" and (tab.Name == "Shop" or tab.Name == "Gamemodes" or tab.Name == "Pass")) then
					inner.Font = Enum.Font.LuckiestGuy
				elseif inner.FontFace.Family ~= Common.Font.Family then
					inner.FontFace = Common.Font
				end
			end
		end
		-- (D12) the frame's placeholder "2"s never show: badges count real things only; (D3) full strength
		if tab.Badge ~= nil then
			tab.Badge.Inst.Visible = false
		end
		local dot = tab.Dot
		if dot ~= nil and dot:IsA("GuiObject") then
			setAlpha(dot, "BackgroundTransparency", 0, true)
			local stroke = dot:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				setAlpha(stroke, "Transparency", 0, true)
			end
		end
		if tab.CountInst ~= nil and tab.CountInst:IsA("TextLabel") then
			setAlpha(tab.CountInst, "TextTransparency", 0, true)
		end
	end
	local voteRestTitle = tabBy.Gamemodes.RestText or "GAMEMODES"
	if keycap ~= nil then
		keycap.Visible = false -- (D10) shown by SetSpawn only when gui SpawnKeycap is true
	end
	do
		local player = Players.LocalPlayer
		if headshot ~= nil and headshot:IsA("ImageLabel") and player ~= nil and player.UserId > 0 then
			headshot.Image = string.format(HudPolished.Headshot, player.UserId)
		end
	end

	-- ------------------------------------------------------------------ runtime parts
	-- SPAWN's shine: a band through the body's ShineMask (a white silhouette), stepped by Step
	local spawnShine: GuiObject? = nil
	if spawnBody ~= nil and spawnBody:IsA("GuiObject") then
		local mask = spawnBody:GetAttribute("ShineMask")
		if type(mask) == "string" and mask ~= "" then
			spawnShine = bandOverlay(spawnBody, "SweepShine", mask, nil)
			table.insert(runtime, spawnShine :: GuiObject)
		end
	end
	if spawnShine == nil and S.PlayFill ~= nil and S.PlayFill:IsA("GuiObject") then
		-- (2026-11-06) the PLAY button: a soft band across its dark fill; (2026-11-18, build/newlobby) the green PLAY's
		-- plate is a picture: the band runs through its ShineMask (a white silhouette), so it stays inside the slant
		local mask = S.PlayFill:GetAttribute("ShineMask")
		local masked = type(mask) == "string" and mask ~= ""
		local band = bandOverlay(S.PlayFill, "SweepShine", if masked then mask else nil, 0)
		if masked and band:IsA("ImageLabel") then
			band.ImageTransparency = 1 - Motion.Play.Shine
		else
			band.BackgroundTransparency = 1 - Motion.Play.Shine
		end
		spawnShine = band
		table.insert(runtime, band)
	end
	-- the + tiles' shines (their ShineMask, else a rounded white tile)
	for _, name in rowOrder do
		local row = rows[name]
		if row.Add ~= nil then
			local mask = row.Add:GetAttribute("ShineMask")
			row.Shine = bandOverlay(row.Add, "SweepShine", if type(mask) == "string" and mask ~= "" then mask else nil, 0.18)
			table.insert(runtime, row.Shine)
		end
	end
	-- SPAWN's falling droplets: copies of the drop art (made at bind, never mid-fade)
	local falling: { [number]: ImageLabel } = {}
	for _, k in { 5, 6 } do
		local source = bubbles[k]
		if source ~= nil and source.Inst:IsA("ImageLabel") and blobPart ~= nil then
			local copy = Instance.new("ImageLabel")
			copy.Name = "FallingDrop"
			copy.BackgroundTransparency = 1
			copy.BorderSizePixel = 0
			copy.AnchorPoint = Vector2.new(0.5, 0.5)
			copy.Image = (source.Inst :: ImageLabel).Image
			copy.ImageColor3 = (source.Inst :: ImageLabel).ImageColor3
			copy.ScaleType = (source.Inst :: ImageLabel).ScaleType
			copy.Size = source.Size
			copy.ZIndex = source.Inst.ZIndex
			copy.Visible = false
			mark(copy)
			copy.Parent = blobPart.Inst
			table.insert(runtime, copy)
			falling[k] = copy
		end
	end
	-- the gem's four-point star: two crossed rays
	local twinkle: Frame? = nil
	do
		local gems = rows.Gems
		if gems.Part ~= nil then
			local p = gems.Part :: Part
			local frame = Instance.new("Frame")
			frame.Name = "Twinkle"
			frame.BackgroundTransparency = 1
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			local rel = (TWINKLE_AT - (p.Centre - p.DSize / 2))
			frame.Position = UDim2.fromScale(rel.X / p.DSize.X, rel.Y / p.DSize.Y)
			frame.Size = UDim2.fromScale(28 / p.DSize.X, 28 / p.DSize.Y)
			frame.ZIndex = 30
			frame.Visible = false
			local ratio = Instance.new("UIAspectRatioConstraint")
			ratio.AspectRatio = 1
			ratio.Parent = frame
			for index, turn in { 0, 90 } do
				local ray = Instance.new("Frame")
				ray.Name = "Ray" .. index
				ray.AnchorPoint = Vector2.new(0.5, 0.5)
				ray.Position = UDim2.fromScale(0.5, 0.5)
				ray.Size = UDim2.fromScale(1, 0.2)
				ray.Rotation = turn
				ray.BackgroundColor3 = Color3.new(1, 1, 1)
				ray.BorderSizePixel = 0
				ray.ZIndex = 30
				local round = Instance.new("UICorner")
				round.CornerRadius = UDim.new(1, 0)
				round.Parent = ray
				local fade = Instance.new("UIGradient")
				fade.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0),
					NumberSequenceKeypoint.new(1, 1),
				})
				fade.Parent = ray
				ray.Parent = frame
			end
			mark(frame)
			frame.Parent = p.Inst
			table.insert(runtime, frame)
			twinkle = frame
		end
	end
	local twinklePart = track(twinkle, true)

	-- "+N" rising from a bar (M9): runtime labels, gone after 1.3 s
	local floaters: { { Label: TextLabel, Row: any, At: number } } = {}
	local function floatGain(row: any, amount: number)
		local p = row.Part :: Part?
		local counter = row.Counter :: Part?
		if reduced() or p == nil or amount <= 0 then
			return
		end
		local label = Instance.new("TextLabel")
		label.Name = "GainFloat"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		local cy = if counter ~= nil then counter.Centre.Y else p.Centre.Y
		local left = p.Centre.X - p.DSize.X / 2
		local top = p.Centre.Y - p.DSize.Y / 2
		label.Position = UDim2.fromScale((PLUS_LEFT + 60 - left) / p.DSize.X, (cy - top) / p.DSize.Y)
		label.Size = UDim2.fromScale(120 / p.DSize.X, 36 / p.DSize.Y)
		label.FontFace = if switch("TextFont") == "Luckiest" then Font.fromEnum(Enum.Font.LuckiestGuy) else Common.Font -- (2026-11-18)
		label.Text = "+" .. ShopModel.formatCoins(amount)
		label.TextColor3 = HudPolished.PlusColors[row.Name] or HudPolished.PlusColors.Coins
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextTransparency = 1
		label.ZIndex = 30
		local stroke = Instance.new("UIStroke")
		stroke.Color = HudPolished.Outline
		stroke.Thickness = 2.5 * (if S.Info ~= nil then (S.Info :: LayoutInfo).Unit else 1)
		stroke.Transparency = 1
		stroke.Parent = label
		mark(label)
		label.Parent = p.Inst
		table.insert(floaters, { Label = label, Row = row, At = clock() })
	end

	-- ------------------------------------------------------------------ ink rings and drops (E2), stepped by Step
	local layer = InkSplat.layer(gui, "LobbyInkFx", 60)
	local fxLive: { any } = {}
	local ringPool: { Frame } = {}
	local dropPool: { Frame } = {}
	local fxFrames: { Frame } = {}
	local function takeRing(): Frame
		local frame = table.remove(ringPool)
		if frame ~= nil then
			return frame
		end
		local made = Instance.new("Frame")
		made.Name = "InkRing"
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.Active = false
		made.Visible = false
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = made
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = made
		mark(made)
		made.Parent = layer
		table.insert(fxFrames, made)
		return made
	end
	local function takeDrop(): Frame
		local frame = table.remove(dropPool)
		if frame ~= nil then
			return frame
		end
		local made = Instance.new("Frame")
		made.Name = "InkDrop"
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.BorderSizePixel = 0
		made.Active = false
		made.Visible = false
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = made
		local stroke = Instance.new("UIStroke")
		stroke.Color = HudPolished.Outline
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = made
		local gloss = Instance.new("Frame")
		gloss.Name = "Gloss"
		gloss.AnchorPoint = Vector2.new(0.5, 0.5)
		gloss.Position = UDim2.fromScale(0.38, 0.32)
		gloss.Size = UDim2.fromScale(0.32, 0.28)
		gloss.BackgroundColor3 = Color3.new(1, 1, 1)
		gloss.BorderSizePixel = 0
		local roundGloss = Instance.new("UICorner")
		roundGloss.CornerRadius = UDim.new(0.5, 0)
		roundGloss.Parent = gloss
		gloss.Parent = made
		mark(made)
		made.Parent = layer
		table.insert(fxFrames, made)
		return made
	end
	-- a design point of a section -> view px
	local function screenOf(sec: Section?, point: Vector2): Vector2
		local info = S.Info :: LayoutInfo?
		if sec == nil or info == nil or sec.Home == nil then
			return point
		end
		return (sec.Home :: Vector2) + (point - sec.Part.Centre) * info.Unit * sec.F
	end
	local function pxOf(sec: Section?): number
		local info = S.Info :: LayoutInfo?
		if sec == nil or info == nil then
			return 1
		end
		return info.Unit * sec.F
	end
	local function ring(sec: Section?, point: Vector2, radius: number, color: Color3, at: number, ts: number, width: number)
		if reduced() then
			return
		end
		table.insert(fxLive, { Kind = "Ring", Sec = sec, Point = point, R = radius, Color = color, At = at, Ts = ts, W = width, Frame = nil })
	end
	local function spray(sec: Section?, point: Vector2, radius: number, color: Color3, at: number, count: number, seed: number, o: { [string]: any })
		if reduced() then
			return
		end
		local n = InkSplat.dropletCount(count)
		if n <= 0 then
			return
		end
		local options: { [string]: any } = { Distance = { 0.25, 0.9 }, Size = { 9, 20 }, Gravity = 0 }
		for key, value in o do
			options[key] = value
		end
		for _, d in InkSplat.drops(n, options :: any, seed) do
			table.insert(fxLive, { Kind = "Drop", Sec = sec, Point = point, R = radius, Color = color, At = at, Ts = options.Ts or 1.6, Drop = d, O = options, Frame = nil })
		end
	end
	local function stepFx(t: number)
		for index = #fxLive, 1, -1 do
			local fx = fxLive[index]
			local age = t - fx.At
			local px = pxOf(fx.Sec)
			local centre = screenOf(fx.Sec, fx.Point)
			local done = false
			if fx.Kind == "Ring" then
				if age >= Motion.burstEnd(fx.Ts) then
					done = true
				elseif age > 0 then
					local s, a = Motion.burst(age, fx.Ts)
					local frame = fx.Frame or takeRing()
					fx.Frame = frame
					local d = 2 * fx.R * s * px
					frame.Position = UDim2.fromOffset(centre.X, centre.Y)
					frame.Size = UDim2.fromOffset(d, d)
					local stroke = frame:FindFirstChildOfClass("UIStroke")
					if stroke ~= nil then
						stroke.Color = fx.Color
						stroke.Thickness = math.max(1, fx.W * (0.4 + 0.6 * a) * px)
						stroke.Transparency = 1 - a
					end
					frame.Visible = a > 0.005
				end
			else
				if age >= Motion.dropEnd(fx.Drop, fx.O, fx.Ts) then
					done = true
				elseif age > 0 then
					local pose = Motion.drop(age, fx.Drop, fx.R, fx.O, fx.Ts)
					local frame = fx.Frame or takeDrop()
					fx.Frame = frame
					if pose == nil then
						frame.Visible = false
					else
						frame.Position = UDim2.fromOffset(centre.X + pose.X * px, centre.Y + pose.Y * px)
						frame.Size = UDim2.fromOffset(math.max(1, pose.Width * px), math.max(1, pose.Height * px))
						frame.Rotation = pose.Rotation
						frame.BackgroundColor3 = fx.Color
						frame.BackgroundTransparency = 1 - pose.Alpha
						local stroke = frame:FindFirstChildOfClass("UIStroke")
						if stroke ~= nil then
							stroke.Thickness = math.max(1, 2 * px)
							stroke.Transparency = 1 - pose.Alpha
						end
						local gloss = frame:FindFirstChild("Gloss")
						if gloss ~= nil and gloss:IsA("Frame") then
							gloss.BackgroundTransparency = 1 - 0.7 * pose.Alpha
						end
						frame.Visible = true
					end
				end
			end
			if done then
				local frame = fx.Frame
				if frame ~= nil then
					frame.Visible = false
					table.insert(if fx.Kind == "Ring" then ringPool else dropPool, frame)
				end
				table.remove(fxLive, index)
			end
		end
	end

	-- ------------------------------------------------------------------ the corner (HudCorner, lhp-corner)
	local corner: any = nil
	do
		local module: any = opts.CornerModule
		if module == nil and opts.Corner ~= false then
			local found = script.Parent:FindFirstChild("HudCorner")
			if found ~= nil and found:IsA("ModuleScript") then
				local ok, loaded = pcall(require, found)
				if ok then
					module = loaded
				else
					S.CornerError = "require: " .. tostring(loaded)
				end
			end
		end
		if type(module) == "table" and type(module.new) == "function" then
			local ok, made = pcall(module.new, screen, { Actions = actions, Players = opts.Players, Clock = clock })
			if ok and made ~= nil then
				corner = made
			else
				S.CornerError = "new: " .. tostring(made)
			end
		end
	end
	local cornerWarned: { [string]: boolean } = {}
	local function cornerCall(method: string, ...: any): any
		local c = corner
		if c == nil then
			return nil
		end
		local fn = c[method]
		if type(fn) ~= "function" then
			return nil
		end
		local result = table.pack(pcall(fn, c, ...))
		if not result[1] then
			S.CornerError = method .. ": " .. tostring(result[2])
			if not cornerWarned[method] then
				cornerWarned[method] = true
				warn("[LobbyScreen.HudPolished] HudCorner:" .. method .. " failed: " .. tostring(result[2]))
			end
			return nil
		end
		return result[2]
	end

	-- ------------------------------------------------------------------ (2026-11-12) the Missions Panel (HudMissions);
	-- (2026-11-18, build/newlobby) the new lobby's Quest Progress (HudQuests) when the template has Screen.Quests
	local missions: any = nil
	local panelName: string? = if screen:FindFirstChild("Quests") ~= nil then "Quests" elseif screen:FindFirstChild("Missions") ~= nil then "Missions" else nil
	local panelModule = if panelName == "Quests" then "HudQuests" else "HudMissions"
	do
		local module: any = opts.MissionsModule
		if module == nil and opts.Missions ~= false and panelName ~= nil then
			local found = script.Parent:FindFirstChild(panelModule)
			if found ~= nil and found:IsA("ModuleScript") then
				local ok, loaded = pcall(require, found)
				if ok then
					module = loaded
				else
					S.MissionsError = "require: " .. tostring(loaded)
				end
			end
		end
		if type(module) == "table" and type(module.new) == "function" then
			local ok, made = pcall(module.new, screen, { Actions = actions, Clock = clock, Gui = gui, Data = opts.MissionsData, Settings = opts.MissionsSettings })
			if ok and made ~= nil then
				missions = made
			elseif not ok then
				S.MissionsError = "new: " .. tostring(made)
			end
		end
	end
	local missionsWarned: { [string]: boolean } = {}
	local function missionsCall(method: string, ...: any): any
		local m = missions
		if m == nil then
			return nil
		end
		local fn = m[method]
		if type(fn) ~= "function" then
			return nil
		end
		local result = table.pack(pcall(fn, m, ...))
		if not result[1] then
			S.MissionsError = method .. ": " .. tostring(result[2])
			if not missionsWarned[method] then
				missionsWarned[method] = true
				warn("[LobbyScreen.HudPolished] " .. panelModule .. ":" .. method .. " failed: " .. tostring(result[2]))
			end
			return nil
		end
		return result[2]
	end

	-- ------------------------------------------------------------------ the screen's transitions (they own transparencies)
	local transitions: any = nil
	do
		local controllers = script.Parent.Parent.Parent.Parent
		local screens = if controllers ~= nil then controllers:FindFirstChild("UiScreens") else nil
		local module = if screens ~= nil then screens:FindFirstChild("Transitions") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, loaded = pcall(require, module)
			if ok and type(loaded) == "table" and type((loaded :: any).IsRunning) == "function" then
				transitions = loaded
			end
		end
	end
	local function transitionRunning(): boolean
		if transitions == nil then
			return false
		end
		local ok, running = pcall(transitions.IsRunning, gui)
		return ok and running == true
	end

	-- ------------------------------------------------------------------ the light (M4)
	-- a tab's tint for the white splat: the template's Light attribute Ink<Tab>, else HudPolished.LightTints
	local function inkOf(name: string): Color3
		local holder = if light.Part ~= nil then light.Part.Inst else nil
		local custom = if holder ~= nil then holder:GetAttribute("Ink" .. name) else nil
		return if typeof(custom) == "Color3" then custom else HudPolished.LightTints[name]
	end
	local function lightOffset(name: string): number
		local target, home = tabBy[name], tabBy[light.Home]
		if target == nil or home == nil then
			return 0
		end
		return target.X - home.X
	end
	local function lightTo(name: string, t: number, jump: boolean?)
		if S.Lit == name and not jump then
			return
		end
		-- (2026-11-03, LitRest "None") a hidden splat pops in at the tab instead of gliding from where it dried away
		if Motion.valAt(S.LightOn, t) < 0.05 then
			jump = true
		end
		if reduced() then
			Motion.valSet(S.LightOn, 1)
		else
			Motion.valTo(S.LightOn, 1, HudPolished.LightPop, t, "outBack")
		end
		local glide = switch("Glide") ~= false and not jump and not reduced()
		light.From = Motion.glideX(light.From, light.To, light.At, light.Dur, t)
		light.To = lightOffset(name)
		light.At = t
		light.Dur = if glide then Motion.Light.Glide else 0
		S.Lit = name
		for _, tab in tabs do
			local on = tab.Name == name
			if reduced() then
				Motion.valSet(tab.Lit, if on then 1 else 0)
			else
				Motion.valTo(tab.Lit, if on then 1 else 0, Motion.Light.Change, t, "outCubic")
			end
		end
	end
	local function lightRest(t: number)
		local name = restTab()
		S.Lit = name
		if name ~= nil then
			light.From = lightOffset(name)
		else
			light.From = Motion.glideX(light.From, light.To, light.At, light.Dur, t) -- (None) stays put, hidden
		end
		light.To = light.From
		light.At = -1e9
		light.Dur = 0
		Motion.valSet(S.LightOn, if name ~= nil then 1 else 0)
		for _, tab in tabs do
			Motion.valSet(tab.Lit, if tab.Name == name or switch("LitRest") == "All" then 1 else 0)
		end
	end
	-- (2026-11-03, LitRest "None") off the bar: the lit tab dims and the splat dries away where it is
	local function lightOff(t: number)
		if S.Lit == nil then
			return
		end
		S.Lit = nil
		for _, tab in tabs do
			if reduced() then
				Motion.valSet(tab.Lit, 0)
			else
				Motion.valTo(tab.Lit, 0, Motion.Light.Change, t, "outCubic")
			end
		end
		if reduced() then
			Motion.valSet(S.LightOn, 0)
		else
			Motion.valTo(S.LightOn, 0, HudPolished.LightPop, t, "inCubic")
		end
	end
	lightRest(clock())

	-- ------------------------------------------------------------------ buttons
	local function isTouch(): boolean
		local info = S.Info :: LayoutInfo?
		return info ~= nil and info.Touch
	end
	local pressDown: { [Instance]: () -> () } = {}
	local function hoverOf(handle: any, hover: Hover)
		table.insert(connections, handle.StateChanged:Connect(function(visual: string)
			local hot = visual == "Hot" or visual == "Pressed"
			if hot == hover.Hot then
				return
			end
			hover.Hot = hot
			if hot then
				hover.Since = clock()
				hover.LeftAt = -1e9
			else
				hover.LeftAt = clock()
			end
		end))
	end
	local function bind(button: GuiButton?, hover: Hover?, sound: string?, callback: () -> ()): any
		if button == nil then
			return nil
		end
		local handle = UiFx.Button(button, { HoverScale = 1, PressScale = 1, SelectionRing = false, MinTouchSize = 0, Sound = sound :: any })
		if hover ~= nil then
			hoverOf(handle, hover)
		end
		table.insert(connections, handle.Activated:Connect(callback))
		-- (M16) on touch the press starts on touch-down
		table.insert(connections, button.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				local down = pressDown[button]
				if down ~= nil then
					down()
				end
			end
		end))
		return handle
	end
	local function pressTime(old: number): number
		local t = clock()
		return if t - old < PRESS_KEEP then old else t
	end

	-- (D6) a button whose feature isn't built yet: shakes + "Soon!" (gui SoonStyle "Notice": today's notice line)
	local function soon(button: GuiObject?, what: string, side: string?)
		if button == nil then
			return
		end
		if switch("SoonStyle") == "Notice" and actions.Soon ~= nil then
			actions.Soon(button, what)
			return
		end
		SoonBubble.show(button, (if side ~= nil then { Side = side } else nil) :: any)
	end

	local badges: { [string]: any } = {}
	for _, name in Motion.Tabs do
		badges[name] = { Count = 0, From = 0, ChangedAt = -1e9, Alert = false, Raw = 0 }
	end
	local function setBadge(name: string, count: number)
		local badge = badges[name]
		if badge == nil then
			return
		end
		count = math.max(0, math.floor(count + 0.5))
		local raw = count
		local alert = count == 0 and gui:GetAttribute("BadgeAlert" .. name) == true
		if alert then
			count = 1
		end
		if badge.Count == count and badge.Alert == alert then
			return
		end
		badges[name] = { Count = count, From = badge.Count, ChangedAt = clock(), Alert = alert, Raw = raw }
		local tab = tabBy[name]
		if tab ~= nil and count > 0 and tab.CountInst ~= nil then
			Common.setLabel(tab.CountInst, if alert then "!" elseif count > 9 then "9+" else tostring(count))
		end
	end
	local function loadoutSeen()
		S.OwnedBaseline = table.clone(S.OwnedNow)
		setBadge("Loadout", 0)
	end

	-- (M5) the press: 0.93 -> 1.06 -> 1, an ink ring (64 px) + 6 drops in the tab's ink; the tab lights (M16: jumps)
	local function pressTab(tab: any)
		local t = clock()
		tab.PressAt = pressTime(tab.PressAt)
		S.OffAt = t
		lightTo(tab.Name, t, isTouch())
		local point = Vector2.new(tab.X, tab.Y - lightLift())
		local ink = HudPolished.Inks[tab.Name]
		ring(hotbarSec, point, 64, ink, t + 0.02, 1, 8)
		spray(hotbarSec, point, 58, ink, t + 0.02, 6, 31 + tab.Index, { Ts = 1, Size = { 7, 13 } })
	end
	local function openScreen(screenId: string, tab: any)
		local has = actions.Has
		if has ~= nil then
			local ok, exists = pcall(has, screenId)
			if ok and exists == false then
				soon(tab.Button, HudPolished.SoonText[tab.Name] or tab.Name)
				return
			end
		end
		actions.Open(screenId)
	end
	for _, tab in tabs do
		pressDown[tab.Button or tab] = function()
			tab.PressAt = clock()
		end
	end
	bind(tabBy.Loadout.Button, tabBy.Loadout.Hover, nil, function()
		pressTab(tabBy.Loadout)
		loadoutSeen()
		actions.Open("Loadouts")
	end)
	bind(tabBy.Inventory.Button, tabBy.Inventory.Hover, nil, function()
		pressTab(tabBy.Inventory)
		actions.Open("Inventory")
	end)
	bind(tabBy.Shop.Button, tabBy.Shop.Hover, nil, function()
		pressTab(tabBy.Shop)
		actions.Open("Shop")
	end)
	bind(tabBy.Gamemodes.Button, tabBy.Gamemodes.Hover, nil, function()
		local tab = tabBy.Gamemodes
		pressTab(tab)
		if S.VoteShown and actions.Vote ~= nil then
			actions.Vote() -- during a map vote the tab still opens the vote
		else
			openScreen("Gamemodes", tab)
		end
	end)
	bind(tabBy.Pass.Button, tabBy.Pass.Hover, nil, function()
		local tab = tabBy.Pass
		pressTab(tab)
		openScreen("Pass", tab) -- this week's quests until a Season Pass is designed
	end)
	for _, name in rowOrder do
		local row = rows[name]
		if row.Add ~= nil then
			pressDown[row.Add] = function()
				row.PressAt = clock()
			end
		end
		bind(row.Add, row.Hover, nil, function()
			row.PressAt = pressTime(row.PressAt)
			-- (2026-11-04, Shop build D11) the Shop opens at CURRENCY PACKS; without the Final Shop: today's Soon!
			if HudPolished.openShopAtPacks(name) then
				return
			end
			-- (M9) shake + Soon!; the gems bubble sits to the right (the coins row is above it)
			soon(row.Add, HudPolished.SoonText[name], if name == "Gems" then "Right" else nil)
		end)
	end
	if inviteButton ~= nil then
		pressDown[inviteButton] = function()
			S.InvitePressAt = clock()
		end
	end
	bind(inviteButton, inviteHover, nil, function()
		S.InvitePressAt = pressTime(S.InvitePressAt)
		-- (2026-11-08, PartyUI build) the party screen; (M8) shake + Soon! while there is none (HudPolished.openParty)
		if not HudPolished.openParty() then
			soon(inviteButton, HudPolished.SoonText.Party)
		end
	end)

	-- SPAWN
	local function setTitle(text: string, stamp: boolean?)
		if S.TitleText ~= text then
			S.TitleText = text
			if stamp ~= false then
				S.TitleAt = clock()
			end
		end
	end
	local function spawnPress()
		local t = clock()
		S.SpawnPressAt = pressTime(S.SpawnPressAt)
		S.KeyPressAt = t
		local point = if S.PlayBody ~= nil then S.PlayBody.Centre else Vector2.new(956.55, 869.7) -- (2026-11-06) PLAY: its centre
		ring(spawnSec, point, 128, HudPolished.Inks.Spawn, t + 0.03, 1, 12)
		spray(spawnSec, point, 118, HudPolished.Inks.Spawn, t + 0.03, 10, 77, { Ts = 1, Size = { 9, 17 } })
	end
	local function deployNow()
		S.Queued = false
		spawnPress()
		actions.Deploy()
	end
	local spawnHover: Hover = { Hot = false, Since = -1e9, LeftAt = -1e9 }
	if spawnButton ~= nil then
		pressDown[spawnButton] = function()
			S.SpawnPressAt = clock()
		end
		local handle = UiFx.Button(spawnButton, { HoverScale = 1, PressScale = 1, SelectionRing = false, MinTouchSize = 0, Sound = UiFx.Sounds.Confirm })
		hoverOf(handle, spawnHover)
		table.insert(connections, spawnButton.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				S.SpawnPressAt = clock()
			end
		end))
		table.insert(connections, handle.Activated:Connect(function()
			if S.SpawnState == "Spawning" or S.Queued then
				return
			end
			-- the SPAWN test (2026-10-20, as HudNew): gui SpawnAction = "Matchmaking" opens the Gamemodes screen, also
			-- between rounds; LobbyController:Spawn({ Direct = true }) and "Deploy" (the rollback) keep the Equip frame + deploy
			local okAction, action = pcall(function(): any
				return if actions.SpawnAction ~= nil then actions.SpawnAction() else nil
			end)
			if okAction and action == "Matchmaking" then
				-- (2026-11-08, PartyUI round 2, D7 / M18) a party member who isn't the leader: PLAY's own pop + the bubble, Gamemodes stays shut
				if HudPolished.leaderStarts() then
					S.SpawnPressAt = pressTime(S.SpawnPressAt)
					S.KeyPressAt = clock()
					HudPolished.showLeaderBubble(S, spawnButton, clock())
					return
				end
				local okHas, has = pcall(function(): any
					return if actions.Has ~= nil then actions.Has("Gamemodes") else true
				end)
				if not okHas or has ~= false then
					spawnPress()
					actions.Open("Gamemodes")
					return
				end
			end
			if S.SpawnEnabled and S.SpawnState == "Ready" then
				deployNow()
			elseif S.SpawnState == "Loading" or S.SpawnState == "Waiting" or (S.SpawnState == "Ready" and not S.SpawnEnabled) then
				-- (the user's 10-12 call: a player can always join) between rounds the press waits for the next one
				S.Queued = true
				spawnPress()
				setTitle(S.Stem .. "...")
			end
		end))
	end

	local notice = Common.notice(screen, NOTICE_POSITION, NOTICE_SIZE)

	-- ------------------------------------------------------------------ gamepad (PLAN §3; the select look = the hover look)
	local function relink()
		local row: { GuiObject } = {}
		for _, tab in tabs do
			if tab.Button ~= nil then
				table.insert(row, tab.Button)
			end
		end
		UiFx.LinkSelection(row, "Horizontal", false)
		local pad = cornerCall("GetPad")
		local gear: GuiObject? = if type(pad) == "table" then pad.Gear else nil
		local coinsAdd: GuiObject? = rows.Coins.Add
		local gemsAdd: GuiObject? = rows.Gems.Add
		local middle = if S.VoteShown then tabBy.Gamemodes.Button else tabBy.Shop.Button
		for _, button in row do
			(button :: any).NextSelectionUp = spawnButton
		end
		if spawnButton ~= nil then
			local spawn = spawnButton :: any
			spawn.NextSelectionDown = middle
			spawn.NextSelectionUp = gear
			spawn.NextSelectionRight = inviteButton
			spawn.NextSelectionLeft = coinsAdd
		end
		if inviteButton ~= nil then
			local invite = inviteButton :: any
			invite.NextSelectionLeft = spawnButton
			invite.NextSelectionDown = tabBy.Pass.Button
			-- Up: the top bar's gear (MatchmakingController links the Matching Bar's ✖ here while a search can cancel)
			local up = invite.NextSelectionUp
			if up == nil or up == gear or (up :: Instance).Parent == nil then
				invite.NextSelectionUp = gear
			end
		end
		if coinsAdd ~= nil then
			(coinsAdd :: any).NextSelectionDown = gemsAdd;
			(coinsAdd :: any).NextSelectionRight = spawnButton
		end
		if gemsAdd ~= nil then
			(gemsAdd :: any).NextSelectionUp = coinsAdd;
			(gemsAdd :: any).NextSelectionRight = row[1]
		end
		if row[1] ~= nil then
			(row[1] :: any).NextSelectionLeft = gemsAdd
		end
		if gear ~= nil then
			(gear :: any).NextSelectionDown = spawnButton
		end
		if type(pad) == "table" and type(pad.Buttons) == "table" then
			for _, button in pad.Buttons do
				if typeof(button) == "Instance" and button:IsA("GuiObject") and button ~= gear then
					(button :: any).NextSelectionDown = spawnButton
				end
			end
		end
	end

	-- ------------------------------------------------------------------ layout (PLAN §8)
	local hits: { [Instance]: TextButton } = {}
	local targets: { [string]: Vector2 } = {}
	local buttonsBySection: { { Sec: Section?, Button: GuiButton?, Name: string } } = {}
	for _, tab in tabs do
		table.insert(buttonsBySection, { Sec = hotbarSec, Button = tab.Button, Name = tab.Name .. "Btn" })
	end
	table.insert(buttonsBySection, { Sec = spawnSec, Button = spawnButton, Name = "SpawnBtn" })
	table.insert(buttonsBySection, { Sec = partySec, Button = inviteButton, Name = "InviteBtn" })
	table.insert(buttonsBySection, { Sec = currencySec, Button = rows.Coins.Add, Name = "CoinsAdd" })
	table.insert(buttonsBySection, { Sec = currencySec, Button = rows.Gems.Add, Name = "GemsAdd" })
	local function touchHit(button: GuiButton, scaleX: number, scaleY: number)
		local hit = hits[button]
		if hit == nil then
			local made = Instance.new("TextButton")
			made.Name = "TouchHit"
			made.Text = ""
			made.BackgroundTransparency = 1
			made.BorderSizePixel = 0
			made.AutoButtonColor = false
			made.Selectable = false
			made.AnchorPoint = Vector2.new(0.5, 0.5)
			made.Position = UDim2.fromScale(0.5, 0.5)
			made.ZIndex = 50
			mark(made)
			made.Parent = button
			table.insert(connections, made.Activated:Connect(function()
				UiFx.Activate(button)
			end))
			table.insert(connections, made.InputBegan:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
					local down = pressDown[button]
					if down ~= nil then
						down()
					end
				end
			end))
			hits[button] = made
			table.insert(runtime, made)
			hit = made
		end
		(hit :: TextButton).Size = UDim2.fromScale(scaleX, scaleY)
	end
	-- the FinalSettings UI SCALE setting (0.8 - 1.2): the gui attribute UiScale (specs, previews), else the live
	-- SettingsController's value (read only while the game runs: requiring it pulls in the networking)
	local settingsModule: any = nil
	local function uiScale(): number
		local value = gui:GetAttribute("UiScale")
		if type(value) ~= "number" and RunService:IsRunning() then
			if settingsModule == nil then
				settingsModule = false
				local controllers = script.Parent.Parent.Parent.Parent
				local found = if controllers ~= nil then controllers:FindFirstChild("SettingsController") else nil
				if found ~= nil and found:IsA("ModuleScript") then
					local ok, loaded = pcall(require, found)
					if ok and type(loaded) == "table" then
						settingsModule = loaded
					end
				end
			end
			if settingsModule then
				local ok, current = pcall(function(): any
					return settingsModule:GetValue("UiScale")
				end)
				if ok then
					value = current
				end
			end
		end
		return if type(value) == "number" and value == value and value > 0 then math.clamp(value, 0.5, 2) else 1
	end
	-- a bigger UI grows every section from its own screen edge (they keep their edges), but never so much that the
	-- coins meet the bottom row: k is capped there (12 px apart)
	local function settingScale(view: Vector2): number
		local k = uiScale()
		S.UiScaleWanted = k
		if k <= 1 or currencySec == nil or hotbarSec == nil then
			return k
		end
		local probe = HudPolished.layoutInfo(gui, view, 1)
		if not probe.Measured then
			return k
		end
		local fc = HudPolished.factor(probe, gui, "Currency")
		local fb = HudPolished.factor(probe, gui, "Bottom") * HudPolished.size(probe, gui, "Hotbar")
		local right = currencySec.Part.Centre.X + currencySec.Part.DSize.X / 2 -- design px from the left edge
		local left = DW / 2 - (hotbarSec.Part.Centre.X - hotbarSec.Part.DSize.X / 2) -- design px left of the centre
		local room = probe.ViewSize.X / 2 - probe.Insets.L - 12
		local most = room / math.max(probe.Unit * (right * fc + left * fb), 1e-6)
		return math.min(k, math.max(1, most))
	end
	local function refit()
		local view = S.View or screen.AbsoluteSize
		local info = HudPolished.layoutInfo(gui, view, settingScale(view))
		local old = S.Info :: LayoutInfo?
		S.Info = info
		S.SeenSize = screen.AbsoluteSize
		for _, sec in sections do
			sec.F = HudPolished.factor(info, gui, sec.Group)
			sec.Home = if info.Measured then HudPolished.home(info, sec.Anchor, sec.Part.Centre, sec.F) else nil
			table.clear(sec.Part.Last)
		end
		-- (2026-11-03) the bottom row's own sizes: the bar from the bottom centre (never into the coins: 12 px apart),
		-- SPAWN standing on it (its body's bottom stays where the bar's layout puts it), the party beside SPAWN
		local sizes = { Hotbar = 1, Spawn = 1, Party = 1 }
		for _, name in HudPolished.SizeSwitches do
			sizes[name] = HudPolished.size(info, gui, name)
		end
		if info.Measured and hotbarSec ~= nil and currencySec ~= nil and sizes.Hotbar > 1 then
			local half = (DW / 2 - (hotbarSec.Part.Centre.X - hotbarSec.Part.DSize.X / 2)) * info.Unit * hotbarSec.F
			local coins = info.Insets.L + (currencySec.Part.Centre.X + currencySec.Part.DSize.X / 2) * info.Unit * currencySec.F
			local room = info.ViewSize.X / 2 - coins - 12
			sizes.Hotbar = math.clamp(room / math.max(half, 1e-6), 1, sizes.Hotbar)
		end
		S.Sizes = sizes
		local fBar = HudPolished.factor(info, gui, "Bottom") * sizes.Hotbar
		if hotbarSec ~= nil then
			hotbarSec.F = fBar
			hotbarSec.Home = if info.Measured then HudPolished.home(info, hotbarSec.Anchor, hotbarSec.Part.Centre, fBar) else nil
		end
		if spawnSec ~= nil then
			spawnSec.F *= sizes.Spawn
			local pivot = HudPolished.home(info, "Bottom", S.SpawnPivot, fBar)
			spawnSec.Home = if info.Measured then pivot + (spawnSec.Part.Centre - S.SpawnPivot) * info.Unit * spawnSec.F else nil
			if partySec ~= nil then
				partySec.F *= sizes.Party
				local p = partySec.Part
				local hook = Vector2.new(p.Centre.X - p.DSize.X / 2, p.Centre.Y) -- the party's left edge on its centre line
				local hookPx = pivot + (hook - S.SpawnPivot) * info.Unit * spawnSec.F
				partySec.Home = if info.Measured then hookPx + (p.Centre - hook) * info.Unit * partySec.F else nil
			end
		end
		-- (2026-11-05, build/v2/CHANGES.md) gui BottomDrop: design px the bottom row (bar + SPAWN + party, together) and the
		-- coins sit lower, scaled like each section; capped so the bar's strip and the coins stay 2 px above the bottom edge
		-- (inside TV's safe area: home() anchors to it)
		local drop = math.clamp(number(gui, "BottomDrop", 0), 0, 80)
		S.Drop = { Bar = 0, Currency = 0 }
		if drop > 0 and info.Measured then
			local function lower(list: { Section? }, contentBottom: number, f: number): number
				local d = math.min(drop, math.max(0, DH - contentBottom - 2))
				for _, sec in list do
					if sec ~= nil and sec.Home ~= nil then
						sec.Home = (sec.Home :: Vector2) + Vector2.new(0, d * info.Unit * f)
					end
				end
				return d
			end
			local barBottom = if platePart ~= nil then platePart.Centre.Y + platePart.DSize.Y / 2 else DH
			S.Drop.Bar = lower({ hotbarSec, spawnSec, partySec }, barBottom, fBar)
			if currencySec ~= nil then
				S.Drop.Currency = lower({ currencySec }, currencySec.Part.Centre.Y + currencySec.Part.DSize.Y / 2, currencySec.F)
			end
		end
		-- (§8) on touch screens the coins row moves up until the coins + and gems + touch areas clear each other
		local shift = 0
		local coinsAdd, gemsAdd = rows.Coins.AddPart :: Part?, rows.Gems.AddPart :: Part?
		if info.Touch and currencySec ~= nil and coinsAdd ~= nil and gemsAdd ~= nil then
			local px = info.Unit * currencySec.F
			local gap = math.abs(gemsAdd.Centre.Y - coinsAdd.Centre.Y)
			shift = math.max(0, math.ceil(HudPolished.TouchTarget / math.max(px, 1e-3)) - gap)
		end
		S.CoinShift = shift
		-- every touch target >= 44 pt: invisible hit frames on the small ones
		table.clear(targets)
		for _, entry in buttonsBySection do
			local button = entry.Button
			local p = if button ~= nil then parts[button] else nil
			if button ~= nil and p ~= nil and entry.Sec ~= nil then
				local size = p.DSize * info.Unit * (entry.Sec :: Section).F
				local need = HudPolished.TouchTarget
				local sx = if size.X > 0 then math.max(1, need / size.X) else 1
				local sy = if size.Y > 0 then math.max(1, need / size.Y) else 1
				if info.Touch and (sx > 1 or sy > 1) then
					touchHit(button, sx, sy)
					targets[entry.Name] = Vector2.new(size.X * sx, size.Y * sy)
				else
					local hit = hits[button]
					if hit ~= nil then
						hit.Size = UDim2.fromScale(1, 1)
					end
					targets[entry.Name] = size
				end
			end
		end
		-- the scrim follows the bottom row's factor and reaches the bottom edge
		if scrimPart ~= nil and info.Measured then
			local f = HudPolished.factor(info, gui, "Bottom") * math.max(sizes.Hotbar, sizes.Spawn, sizes.Party)
			local h = scrimPart.DSize.Y * info.Unit * f + info.Insets.B
			local view2 = info.ViewSize
			scrimPart.Inst.Size = UDim2.new(scrimPart.Size.X.Scale, scrimPart.Size.X.Offset, h / view2.Y, 0)
			scrimPart.Inst.Position = UDim2.new(scrimPart.Position.X.Scale, scrimPart.Position.X.Offset, 1 - h / 2 / view2.Y, 0)
		end
		local changed = old == nil or old.Device ~= info.Device or old.ViewSize ~= info.ViewSize or old.Factor ~= info.Factor or old.Safe ~= info.Safe
		if changed then
			cornerCall("Layout", info)
			relink()
		end
		if missions ~= nil then
			local coinsTop: number? = nil
			if currencySec ~= nil and currencySec.Home ~= nil then
				local k = info.Unit * currencySec.F
				coinsTop = (currencySec.Home :: Vector2).Y - (currencySec.Part.DSize.Y / 2 + (S.CoinShift or 0)) * k
			end
			missionsCall("Layout", info, { CoinsTop = coinsTop, Play = spawnButton, CoinsAdd = rows.Coins.Add })
		end
	end

	-- a section's place: (dx, dy) design px of motion, s = its motion scale
	local function placeSection(sec: Section?, dx: number, dy: number, s: number)
		if sec == nil then
			return
		end
		local p = sec.Part
		local info = S.Info :: LayoutInfo?
		local f = sec.F
		s = math.max(s, HIDDEN)
		local key = string.format("%.2f|%.2f|%.4f", dx, dy, s)
		if p.Last.Key == key then
			return
		end
		p.Last.Key = key
		if info ~= nil and sec.Home ~= nil then
			local view = info.ViewSize
			local k = info.Unit * f
			local c = (sec.Home :: Vector2) + Vector2.new(dx, dy) * k
			p.Inst.Position = UDim2.fromScale(c.X / view.X, c.Y / view.Y)
			if p.Scale ~= nil then
				p.Inst.Size = UDim2.fromScale(p.DSize.X * info.Unit / view.X, p.DSize.Y * info.Unit / view.Y);
				(p.Scale :: UIScale).Scale = f * s
			else
				p.Inst.Size = UDim2.fromScale(p.DSize.X * k * s / view.X, p.DSize.Y * k * s / view.Y)
			end
		else
			p.Inst.Position = p.Position + UDim2.fromScale(dx * f / DW, dy * f / DH)
			if p.Scale ~= nil then
				(p.Scale :: UIScale).Scale = f * s
			else
				local b = p.Size
				p.Inst.Size = UDim2.new(b.X.Scale * f * s, b.X.Offset * f * s, b.Y.Scale * f * s, b.Y.Offset * f * s)
			end
		end
	end
	-- the offset that keeps `pivot` still while a section scales by (sx, sy) about its centre
	local function pivotMove(sec: Section?, sx: number, sy: number): (number, number)
		if sec == nil or sec.Pivot == nil then
			return 0, 0
		end
		local d = sec.Part.Centre - (sec.Pivot :: Vector2)
		return d.X * (sx - 1), d.Y * (sy - 1)
	end

	-- ------------------------------------------------------------------ step
	local function step(t: number)
		local dt = if S.LastStep > -1e8 then math.clamp(t - S.LastStep, 0, 0.1) else 0
		S.LastStep = t
		HudPolished.stepLeaderBubble(S, t) -- (2026-11-08, PartyUI round 2, D7 / M18)
		-- Edit fires no AbsoluteSize signals: refit when the screen's size changed
		if S.View == nil and screen.AbsoluteSize ~= S.SeenSize then
			refit()
		end
		-- the UI Scale setting: re-read every 0.5 s (a change refits). HudPolished applies it from each section's own
		-- edge (HudCorner through LayoutInfo.Factor), so UiScaler's centre-pivot SettingsUiScale stays off this
		-- screen's sections (it lets go of a part whose UIScale is removed; gui UiScaleSelf asks it to skip the screen)
		if t - (S.ScaleCheckAt or -1e9) >= 0.5 then
			S.ScaleCheckAt = t
			if uiScale() ~= S.UiScaleWanted then
				refit()
			end
		end
		local info0 = S.Info :: LayoutInfo?
		if (info0 ~= nil and info0.UiScale ~= 1) or t - (S.ForeignAt or -1e9) >= 0.5 then
			S.ForeignAt = t
			for _, child in screen:GetChildren() do
				local foreign = child:FindFirstChild("SettingsUiScale")
				if foreign ~= nil and foreign:IsA("UIScale") then
					foreign:Destroy()
					S.ForeignRemoved = (S.ForeignRemoved or 0) + 1
				end
			end
		end
		-- transparencies wait while the screen's own transition runs, then are written again
		local fading = transitionRunning()
		if fading ~= S.Fading then
			S.Fading = fading
			if not fading then
				table.clear(alphaCache)
			end
		end
		S.AlphaOk = not fading
		local calm = not reduced()
		local cue = S.Cue
		local ot = if cue.Kind == "Open" and calm then t - cue.At else -1 -- the full opening's age (-1: none)
		local qt = if cue.Kind == "Quick" and calm then t - cue.At else 1e9
		local et: number? = if cue.Kind == "Exit" then t - cue.At else nil
		local O, X, P = Motion.Open, Motion.Exit, Motion.Presets

		-- ---------------- focus step-back (M14): the Equip frame is open over the lobby
		do
			local want = false
			if switch("FocusStepBack") ~= false and et == nil and actions.Focus ~= nil then
				local ok, open = pcall(actions.Focus)
				want = ok and open == true
			end
			if want ~= S.FocusWanted then
				S.FocusWanted = want
				if calm then
					Motion.valTo(S.Focus, if want then 1 else 0, if want then Motion.Focus.In else Motion.Focus.Out, t, "outCubic")
				else
					Motion.valSet(S.Focus, if want then 1 else 0)
				end
				cornerCall("SetFocus", want, t)
				missionsCall("SetFocus", want, t)
			end
		end
		local f = Motion.valAt(S.Focus, t)

		-- ---------------- the light follows the hot tab; off the bar it goes back to its rest tab after 0.5 s (D1), or
		-- dries away (LitRest "None")
		do
			local hot: any = nil
			for _, tab in tabs do
				if tab.Hover.Hot and (hot == nil or tab.Hover.Since > hot.Hover.Since) then
					hot = tab
				end
			end
			if hot ~= nil then
				S.OffAt = nil
				lightTo(hot.Name, t, isTouch())
			elseif S.OffAt == nil then
				S.OffAt = t
			elseif t - S.OffAt >= Motion.Light.Back then
				local rest = switch("LitRest")
				if rest == "All" then
					-- (D1 option) all five lit at rest; the light stays where it was
					for _, tab in tabs do
						if calm then
							Motion.valTo(tab.Lit, 1, Motion.Light.Change, t, "outCubic")
						else
							Motion.valSet(tab.Lit, 1)
						end
					end
				elseif rest == "None" then
					lightOff(t)
				elseif rest ~= "Last" then
					lightTo(restTab() or "Loadout", t, false)
				end
			end
		end

		-- ---------------- the bar
		do
			local q = Motion.quick(qt - Motion.Quick.Hotbar)
			local rise = if ot >= 0 then O.BarRise * (1 - Motion.outBack(Motion.u01(ot, O.BarTime), 1.3)) else 0
			local fall = if et ~= nil then X.BarDrop * Motion.inCubic(Motion.u01(et - X.BarDelay, X.BarTime)) else 0
			local px, py = pivotMove(hotbarSec, q, q)
			placeSection(hotbarSec, px, py + rise + fall + Motion.Focus.Sink * f, q)
			-- the lit splat: glide, taffy stretch, settle; it lands (Dot x3) in the opening
			local lx = Motion.glideX(light.From, light.To, light.At, light.Dur, t)
			local sx, sy = Motion.glideStretch(light.From, light.To, light.At, light.Dur, t)
			local wx, wy = Motion.glideSettle(light.At, light.Dur, t)
			if not calm then
				sx, sy, wx, wy = 1, 1, 1, 1
			end
			local ls = 1
			if ot >= 0 then
				local age = ot - O.Light
				ls = if age <= 0 then HIDDEN else (Motion.land(age, P.Dot, 3))
			end
			ls = math.max(ls * Motion.valAt(S.LightOn, t), HIDDEN) -- (2026-11-03) shown / popping / dried away
			light.X, light.SX, light.SY = lx, ls * sx * wx, ls * sy * wy
			local lp = light.Part :: Part?
			if lp ~= nil then
				setSize(lp, light.SX, light.SY)
				local d = lp.Centre - light.Pivot
				setMove(lp, lx + d.X * (light.SX - 1), d.Y * (light.SY - 1))
			end
			-- its ink: the two tabs either side share it (D2), or always blue
			local xs: { number } = {}
			for i, tab in tabs do
				xs[i] = lightOffset(tab.Name)
			end
			local weights = Motion.weights(lx, xs)
			light.Weights = weights
			local color: Color3
			if switch("LightInk") == "Blue" then
				color = inkOf("Loadout")
			else
				local r, g, b = 0, 0, 0
				for i, tab in tabs do
					local w = weights[i]
					if w > 0 then
						local tint = inkOf(tab.Name)
						r += tint.R * w
						g += tint.G * w
						b += tint.B * w
					end
				end
				color = Color3.new(r, g, b)
			end
			light.Color = color
			for _, image in { light.Holder, light.Shadow, light.Glow } do
				if image ~= nil and image:IsA("ImageLabel") and image.ImageColor3 ~= color then
					image.ImageColor3 = color
				end
			end
			-- the glow fades in after the land (opening)
			local glow = light.Glow
			if glow ~= nil and glow:IsA("ImageLabel") then
				local base = light.Base[glow] or 0
				local ga = if ot >= 0 then Motion.u01(ot - O.Light - 0.05, O.GlowFade) else 1
				setAlpha(glow, "ImageTransparency", 1 - (1 - base) * ga)
			end
		end

		-- ---------------- tabs and badges
		do
			local visible: { string } = {}
			local nudged = S.NudgeAt :: { [string]: number }
			for _, tab in tabs do
				local lit = Motion.valAt(tab.Lit, t)
				local ls, lr = 1, 0
				local land0 = cue.At + O.TabLand[tab.Name]
				if ot >= 0 then
					local age = t - land0
					if age <= 0 then
						ls = HIDDEN
					else
						ls, lr = Motion.land(age, P.Splat, 4, O.TabSign[tab.Name])
					end
				end
				local drop = if et ~= nil then X.TabDrop * Motion.inCubic(Motion.u01(et - X.TabDelay[tab.Name], X.TabTime)) else 0
				local press = if calm then Motion.press(t - tab.PressAt) else 1
				setMove(tab.Part, 0, drop)
				setScale(tab.Icon, ls * press)
				setRotation(tab.Icon, lr)
				setMove(tab.Icon, 0, tab.RestDy - lightLift() * lit)
				if tab.Icon ~= nil then
					setAlpha(tab.Icon.Inst, "ImageTransparency", 1 - (restOpacity() + (1 - restOpacity()) * lit))
				end
				if tab.Shadow ~= nil then
					setScale(tab.Shadow, ls * press)
					setRotation(tab.Shadow, lr)
					setMove(tab.Shadow, 0, tab.RestDy - lightLift() * lit)
					setAlpha(tab.Shadow.Inst, "ImageTransparency", 1 - (1 - tab.ShadowLit) * lit)
				end
				-- the label fades in 0.25 s after its icon lands
				local label = tab.TitleInst
				if label ~= nil then
					local startAt = land0 + O.LabelAfter
					local shown = ot < 0 or t >= startAt
					setVisible(label, shown)
					local fade = if ot >= 0 then Motion.u01(t - startAt, O.LabelFade) else 1
					if label:IsA("TextLabel") then
						setAlpha(label, "TextTransparency", 1 - (1 - tab.TitleBase) * fade)
					end
					setColor(label, mixColor(restLabel(), HudPolished.LabelLit, lit))
				end
				-- the badge: the vote's seconds on Gamemodes while a vote runs, else its count (M10)
				local badge = badges[tab.Name]
				local shownCount = badge.Count
				local bs = 1
				if tab.Name == "Gamemodes" and S.VoteShown then
					shownCount = 1
					setScale(tab.Count, if calm then (Motion.land(t - S.VoteSecondAt, P.Stamp, 2)) else 1)
					bs = if calm then (Motion.land(t - S.VoteAt, P.Dot, 3)) else 1
				else
					if badge.ChangedAt > -1e8 and calm then
						local age = t - badge.ChangedAt
						if badge.Count == 0 then
							local ds, da = Motion.dry(age, 2)
							bs *= ds * da
							shownCount = if da > 0.01 then badge.From else 0
						elseif badge.From == 0 then
							bs *= (Motion.land(age, P.Dot, 3))
							setScale(tab.Count, 1)
						else
							bs *= Motion.punch(age, 1.32, 2)
							setScale(tab.Count, (Motion.land(age, P.Stamp, 2)))
						end
					else
						setScale(tab.Count, 1)
					end
					if ot >= 0 then
						local age = t - (cue.At + O.Badges + O.BadgeStep * (tab.Index - 1))
						bs *= if age <= 0 then HIDDEN else (Motion.land(age, P.Dot, 3))
					end
				end
				local ny, nr = 0, 0
				local at = nudged[tab.Name]
				if calm and at ~= nil then
					ny, nr = Motion.nudge(t - at)
				end
				if tab.Badge ~= nil then
					local show = shownCount > 0 and switch("Badges") ~= false -- (2026-11-05) gui Badges = false: never shown
					setVisible(tab.Badge.Inst, show)
					if show and badge.Count > 0 and not (tab.Name == "Gamemodes" and S.VoteShown) then
						table.insert(visible, tab.Name)
					end
				end
				setScale(tab.Badge, bs)
				setMove(tab.Badge, 0, ny)
				setRotation(tab.Badge, nr)
				if switch("BadgeDim") == true then
					local a = 1 - (Motion.Light.Dim + (1 - Motion.Light.Dim) * lit)
					setAlpha(tab.Dot, "BackgroundTransparency", a)
					if tab.CountInst ~= nil then
						setAlpha(tab.CountInst, "TextTransparency", a)
					end
				end
			end
			-- one badge nudge at a time, every 6 s
			if calm and #visible > 0 and t >= S.NextNudge and et == nil then
				S.NudgeIndex = S.NudgeIndex % #visible + 1
				nudged[visible[S.NudgeIndex]] = t
				S.NextNudge = t + HudPolished.NudgeEvery
			end
		end

		-- ---------------- SPAWN
		do
			local Sp = Motion.Spawn
			local h = if calm then hoverValue(spawnHover, t, Sp.HoverIn, Sp.HoverOut) else 0
			local s, r = 1, 0
			if ot >= 0 then
				local age = ot - O.Spawn
				if age <= 0 then
					s = HIDDEN
				else
					local ls, lr = Motion.land(age, P.Splat, 4, 1)
					s, r = ls, lr
				end
			end
			if et ~= nil then
				local ds, da = Motion.dry(et - X.SpawnDelay, X.DryTs)
				s *= ds * da
			end
			s *= 1 + Sp.HoverScale * h
			if calm and f > 0.5 then
				s *= 1 + Motion.Focus.Pulse * (0.5 - 0.5 * math.cos(2 * math.pi * t / Motion.Focus.PulsePeriod))
			end
			s *= Motion.quick(qt - Motion.Quick.Spawn)
			local px, py = pivotMove(spawnSec, s, s)
			placeSection(spawnSec, px, py - Sp.HoverLift * h, s)
			if spawnSec ~= nil then
				setRotation(spawnSec.Part, r)
			end
			-- the jelly: the press squash, the breath (only while it is at rest and pressable)
			local ready = (S.SpawnState == "Ready" or S.SpawnState == "Loading" or S.SpawnState == "Waiting") and et == nil
			local settled = not (ot >= 0 and ot < O.Spawn + Motion.landEnd(P.Splat, 4))
			local qx, qy = 1, 1
			if calm then
				qx, qy = Motion.squash(t - S.SpawnPressAt)
			end
			local b = if calm and S.Queued and et == nil then Motion.breath(t, true) elseif calm and ready and settled then Motion.breath(t, false) else 0
			local jx, jy = qx * (1 + b), qy * (1 - b)
			if blobPart ~= nil then
				setSize(blobPart, jx, jy)
				local d = blobPart.Centre - S.SpawnPivot
				setMove(blobPart, d.X * (jx - 1), d.Y * (jy - 1))
			end
			-- (2026-11-06, build/play) the PLAY button: the press pop and a small breath (about its centre); hover lifts the
			-- fill and turns the border lime, a queued search pulses the border
			if S.PlayBody ~= nil then
				local Pl = Motion.Play
				local wave = 0
				if calm and S.Queued and et == nil then
					wave = 0.5 - 0.5 * math.cos(2 * math.pi * t / Pl.QueuedPeriod)
				elseif calm and ready and settled then
					wave = 0.5 - 0.5 * math.cos(2 * math.pi * t / Pl.BreathPeriod)
				end
				local k = (if calm then Motion.press(t - S.SpawnPressAt) else 1) * (1 + (if S.Queued then Pl.QueuedBreath else Pl.Breath) * wave)
				S.PlayScale = k
				setSize(S.PlayBody, k, k)
				-- (2026-11-06, later) the user: Figma's colours in every state; gui PlayTint = true brings back the lime border
				-- and the lifted fill on hover / a queued search
				local tint = switch("PlayTint") == true
				local lime = if tint then math.max(h, if calm and S.Queued and et == nil then wave else 0) else 0
				S.PlayLime = lime
				local border = S.PlayBorder
				if border ~= nil and border:IsA("ImageLabel") then
					local c = mixColor(S.PlayBorderBase, Pl.Border, lime)
					if border.ImageColor3 ~= c then
						border.ImageColor3 = c
					end
				end
				local fill = S.PlayFill
				if fill ~= nil and fill:IsA("GuiObject") then
					local c = mixColor(S.PlayFillBase, Pl.Fill, if tint then h else 0)
					if fill.BackgroundColor3 ~= c then
						fill.BackgroundColor3 = c
					end
				end
			end
			-- bubbles bob; the two drops drip while hovered (the cycle under way finishes, M6)
			if spawnHover.Hot and S.DripFrom == nil and calm then
				S.DripFrom = t
				S.DripStop = 1e9
			elseif not spawnHover.Hot and S.DripFrom ~= nil and S.DripStop >= 1e9 then
				S.DripStop = math.floor((t - S.DripFrom) / Sp.DripCycle) + 1
			end
			local dripping = false
			for k, p in bubbles do
				if k <= 4 then
					setMove(p, 0, if calm then Motion.bob(k, t, h) else 0)
				else
					local stretch, fall = 1, nil
					local from = S.DripFrom
					if from ~= nil and calm and et == nil then
						local c = t - from - (k - 5) * Sp.DripCycle / 2
						if c > 0 and math.floor(c / Sp.DripCycle) < S.DripStop then
							stretch, fall = Motion.drip(c)
							dripping = true
						elseif c <= 0 then
							dripping = true
						end
					end
					setSize(p, 1 / math.sqrt(stretch), stretch)
					setMove(p, 0, 0.4 * (stretch - 1) * p.DSize.Y)
					local drop = falling[k]
					if drop ~= nil and blobPart ~= nil then
						local show = false
						if fall ~= nil then
							local top = p.Centre.Y - p.DSize.Y / 2 + p.DSize.Y * 0.9 + Motion.dripFall(fall)
							if top < Sp.BarTop then
								show = true
								local bl = blobPart.Centre - blobPart.DSize / 2
								drop.Position = UDim2.fromScale((p.Centre.X - bl.X) / blobPart.DSize.X, (top + p.DSize.Y / 2 - bl.Y) / blobPart.DSize.Y)
							end
						end
						if drop.Visible ~= show then
							drop.Visible = show
						end
					end
				end
			end
			if not dripping and not spawnHover.Hot then
				S.DripFrom = nil
			end
			-- the shine: every 2 s (queued 0.9 s); off while SPAWNING (unless queued) and in the exit
			local per = if S.Queued then Sp.QueuedShinePeriod else Sp.ShinePeriod
			local pass = if S.Queued then Sp.QueuedShinePass else Sp.ShinePass
			local st = t - S.ShineFrom
			local spawning = S.SpawnState == "Spawning" and not S.Queued
			local u: number? = nil
			if calm and st >= 0 and not spawning and et == nil then
				u = (st % per) / pass
			end
			stepBand(spawnShine, u)
			-- the title: SPAWNING with its dots cycling (x0.72 to fit), a stamp on every change and in the opening
			local text = S.TitleText
			if S.SpawnState == "Spawning" or S.Queued then
				text = S.Stem .. string.rep(".", if calm then 1 + math.floor(math.max(0, t - S.TitleAt) * 3) % 3 else 3)
			end
			if Common.labelText(titleInst) ~= text then
				Common.setLabel(titleInst, text)
			end
			local fit = if string.sub(text, 1, #S.Stem) == S.Stem then Sp.SpawningFit else 1
			local titleAt = if ot >= 0 then math.max(S.TitleAt, cue.At + O.SpawnTitle) else S.TitleAt
			local stamp = if calm then Motion.pop(t - titleAt, 0.3, 1.35, 0.95) else 1
			local hidden = ot >= 0 and t < cue.At + O.SpawnTitle
			setScale(titlePart, if hidden then HIDDEN else stamp * fit * (S.PlayScale or 1)) -- (2026-11-06) PLAY: pops with the body
		end

		-- ---------------- the party: your square and the + (M8)
		do
			placeSection(partySec, 0, 0, 1)
			local q = Motion.quick(qt - Motion.Quick.Party)
			local away = if f > 0 then math.max(HIDDEN, (1 - Motion.Focus.Shrink * f) * (1 - f)) else 1
			local gone = 1
			if et ~= nil then
				local ds, da = Motion.dry(et - X.PartyDelay, X.DryTs)
				gone = ds * da
			end
			local meLand = 1
			if ot >= 0 then
				local age = ot - O.Me
				meLand = if age <= 0 then HIDDEN else (Motion.land(age, P.Dot, 3))
			end
			setScale(mePart, meLand * q * away * gone)
			local inviteLand = 1
			if ot >= 0 then
				local age = ot - O.Invite
				inviteLand = if age <= 0 then HIDDEN else (Motion.land(age, P.Dot, 3))
			end
			local h = if calm then hoverValue(inviteHover, t, 0.16, 0.14) else 0
			local press = if calm then Motion.press(t - S.InvitePressAt) else 1
			local s = inviteLand * (1 + 0.08 * h) * press * q * away * gone
			setSize(invitePart, s, s)
			-- (M8) 35 % brighter while hovered (the native dark square)
			local base = S.InviteColor :: Color3?
			if base ~= nil and inviteButton ~= nil then
				local k = 1 + 0.35 * h
				local color = Color3.new(math.min(1, base.R * k), math.min(1, base.G * k), math.min(1, base.B * k))
				if inviteButton.BackgroundColor3 ~= color then
					inviteButton.BackgroundColor3 = color
				end
			end
		end

		-- ---------------- coins and gems (M9)
		do
			local slideOut = if et ~= nil then -X.CurrencySlide * Motion.inCubic(Motion.u01(et - X.CurrencyDelay, X.CurrencyTime)) else 0
			placeSection(currencySec, slideOut - Motion.Focus.Slide * f, 0, 1)
			local q = Motion.quick(qt - Motion.Quick.Currency)
			local away = if f > 0 then math.max(HIDDEN, 1 - f) else 1
			for _, name in rowOrder do
				local row = rows[name]
				local slideIn, shown = 0, 1
				if ot >= 0 then
					local age = ot - O[name]
					shown = if age <= 0 then HIDDEN else 1
					slideIn = -O.RowSlide * (1 - Motion.outCubic(Motion.u01(age, O.RowTime)))
				end
				setScale(row.Part, shown * q * away)
				setMove(row.Part, slideIn, if name == "Coins" then -S.CoinShift else 0)
				-- the number counts up / down on this clock (0.6 s outCubic)
				local count = row.Count
				if count ~= nil then
					local u = Motion.u01(t - count.At, O.CountTime)
					local value = if u >= 1 then count.To else math.floor(count.From + (count.To - count.From) * Motion.outCubic(u) + 0.5)
					local text = ShopModel.formatCoins(value)
					if Common.labelText(row.CounterInst) ~= text then
						Common.setLabel(row.CounterInst, text)
					end
					if u >= 1 and t >= count.At then
						row.Count = nil
					end
				end
				setScale(row.Counter, if calm then Motion.punch(t - row.EventAt, 1.1, 2) else 1)
				if name == "Coins" then
					setSize(row.Icon, if calm then Motion.coinFlip(t - row.EventAt) else 1, 1)
				else
					setScale(row.Icon, if calm then Motion.punch(t - row.EventAt, 1.22, 2) else 1)
				end
				-- the + tile: hover x1.1, press; a shine every 8 s
				local h = if calm then hoverValue(row.Hover, t, 0.16, 0.14) else 0
				local press = if calm then Motion.press(t - row.PressAt) else 1
				local addScale = (1 + 0.1 * h) * press
				setSize(row.AddPart, addScale, addScale)
				local shineU: number? = nil
				if calm and et == nil then
					local first = S.ShineFrom + (if name == "Gems" then HudPolished.AddShineEvery / 2 else 0)
					local age = t - first
					if age >= 0 then
						shineU = (age % HudPolished.AddShineEvery) / 0.6
					end
				end
				stepBand(row.Shine, shineU)
			end
			-- "+N" floaters
			for index = #floaters, 1, -1 do
				local item = floaters[index]
				local age = t - item.At
				if age >= 1.3 or item.Label.Parent == nil then
					item.Label:Destroy()
					table.remove(floaters, index)
					continue
				end
				local dy, alpha = Motion.plusFloat(age)
				local p = item.Row.Part :: Part?
				if p ~= nil then
					local base = item.Label:GetAttribute("BaseY")
					if type(base) ~= "number" then
						base = item.Label.Position.Y.Scale
						item.Label:SetAttribute("BaseY", base)
					end
					item.Label.Position = UDim2.fromScale(item.Label.Position.X.Scale, (base :: number) + dy / p.DSize.Y)
				end
				item.Label.TextTransparency = 1 - alpha
				local stroke = item.Label:FindFirstChildOfClass("UIStroke")
				if stroke ~= nil then
					stroke.Transparency = 1 - alpha
				end
			end
			-- the gem's twinkle
			if twinkle ~= nil then
				local a, rot, sc = 0, 0, 1
				if calm then
					a, rot, sc = Motion.twinkle(t - rows.Gems.EventAt)
				end
				setVisible(twinkle, a > 0.01)
				if a > 0.01 then
					setScale(twinklePart, sc)
					twinkle.Rotation = rot
					for _, ray in twinkle:GetChildren() do
						if ray:IsA("Frame") then
							ray.BackgroundTransparency = 1 - a
						end
					end
				end
			end
		end

		-- ---------------- the scrim halves while focused
		if scrimGradient ~= nil and scrimBase ~= nil then
			local strength = Motion.lerp(1, Motion.Focus.Scrim, f)
			if math.abs(strength - (S.ScrimLast or -1)) > 1e-3 then
				S.ScrimLast = strength
				local points = {}
				for _, point in (scrimBase :: NumberSequence).Keypoints do
					table.insert(points, NumberSequenceKeypoint.new(point.Time, 1 - (1 - point.Value) * strength, point.Envelope))
				end
				scrimGradient.Transparency = NumberSequence.new(points)
			end
		end

		stepFx(t)
		cornerCall("Step", t, dt)
		missionsCall("Step", t, dt, S.AlphaOk ~= false)
	end

	local function running(): boolean
		return gui.Enabled and gui.Parent ~= nil and gui:IsDescendantOf(game)
	end
	if RunService:IsRunning() then
		table.insert(connections, RunService.RenderStepped:Connect(function()
			if running() then
				step(clock())
			end
		end))
	end
	table.insert(connections, screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		task.defer(function()
			if S.View == nil and screen.Parent ~= nil then
				refit()
			end
		end)
	end))
	table.insert(connections, gui:GetAttributeChangedSignal("ForceDevice"):Connect(function()
		refit()
	end))
	table.insert(connections, gui:GetAttributeChangedSignal("UiScale"):Connect(function()
		refit()
	end))
	for _, name in HudPolished.SizeSwitches do
		table.insert(connections, gui:GetAttributeChangedSignal(name .. "Size"):Connect(function()
			refit()
		end))
	end
	table.insert(connections, gui:GetAttributeChangedSignal("BottomDrop"):Connect(function()
		refit()
	end))
	gui:SetAttribute("UiScaleSelf", true) -- (the clone) this screen's binder applies the UI Scale setting itself
	refit()
	relink()
	if type(settingsModule) == "table" and settingsModule.Changed ~= nil then
		pcall(function()
			table.insert(connections, settingsModule.Changed:Connect(function(key: string)
				if key == "UiScale" then
					task.defer(refit)
				end
			end))
		end)
	end

	-- ------------------------------------------------------------------ binder
	local self: any = {}
	self.Gui = gui
	self.Spawn = spawnButton
	self.Vote = tabBy.Gamemodes.Button
	self.CanQueue = true -- (InputRouting) F / gamepad X are taken between rounds: the press waits for the next one
	self.Design = HudPolished.Design

	function self.SetSpawn(_self: any, state: string, enabled: boolean, prompt: string)
		S.SpawnState = state
		S.SpawnEnabled = enabled
		S.SpawnPrompt = prompt
		local key = keyOfPrompt(prompt)
		if keyLabel ~= nil and key ~= nil and keyLabel.Text ~= key then
			keyLabel.Text = key
		end
		if keycap ~= nil then
			local show = switch("SpawnKeycap") == true and key ~= nil and state ~= "Spawning" and not S.Queued
			if keycap.Visible ~= show then
				keycap.Visible = show
			end
		end
		if state == "Spawning" then
			S.Queued = false
			setTitle(S.Stem .. "...")
		elseif S.Queued then
			if enabled and state == "Ready" then
				task.defer(function()
					if S.Queued then
						deployNow()
					end
				end)
			end
			setTitle(S.Stem .. "...")
		else
			setTitle(S.Word)
		end
		if spawnButton ~= nil then
			spawnButton:SetAttribute("SpawnState", state)
			spawnButton:SetAttribute("SpawnQueued", S.Queued)
		end
	end

	function self.SetVote(_self: any, shown: boolean, text: string?)
		local tab = tabBy.Gamemodes
		if shown ~= S.VoteShown then
			S.VoteShown = shown
			Common.setLabel(tab.TitleInst, if shown then HudPolished.VoteTitle else voteRestTitle)
			if shown then
				S.VoteAt = clock()
			else
				S.VoteAt = -1e9
				local count = badges.Gamemodes.Count
				if tab.CountInst ~= nil and count > 0 then
					Common.setLabel(tab.CountInst, if count > 9 then "9+" else tostring(count))
				end
				if GuiService.SelectedObject == tab.Button and spawnButton ~= nil then
					UiFx.Select(spawnButton)
				end
			end
			relink()
		end
		S.VoteText = text
		if shown and text ~= nil then
			local seconds = string.match(text, "%d+") or text
			if seconds ~= S.VoteSeconds then
				S.VoteSeconds = seconds
				S.VoteSecondAt = clock()
				Common.setLabel(tab.CountInst, seconds)
			end
		end
	end

	-- the counters: a change while the lobby shows counts up / down (0.6 s); a gain flips the coin (gold ring + drops,
	-- "+N") or punches the gem (a twinkle, "+N") (M9)
	function self.SetCurrency(_self: any, coins: number, gems: number?)
		local values: { [string]: number } = { Coins = coins, Gems = gems or 0 }
		for _, name in rowOrder do
			local row = rows[name]
			if row.CounterInst == nil then
				continue
			end
			local value = math.floor(math.max(0, values[name] or 0) + 0.5)
			local from = row.Shown
			if from == value then
				continue
			end
			row.Shown = value
			row.Count = nil
			if from == nil or not gui.Enabled or reduced() then
				Common.setLabel(row.CounterInst, ShopModel.formatCoins(value))
				continue
			end
			local t = clock()
			if value > from then
				row.EventAt = t
				floatGain(row, value - from)
				if name == "Coins" then
					-- (2026-11-18, build/newlobby) at the coin icon's own centre (the new counters sit 42 px higher)
					local point = (if rows.Coins.Icon ~= nil then (rows.Coins.Icon :: any).Centre else Vector2.new(55, 928)) - Vector2.new(0, S.CoinShift)
					ring(currencySec, point, 46, HudPolished.Inks.Coins, t + 0.02, 1.3, 8)
					spray(currencySec, point, 40, HudPolished.Inks.Coins, t + 0.02, 7, 5, { Ts = 1.3, Size = { 7, 13 } })
				else
					ring(currencySec, if rows.Gems.Icon ~= nil then (rows.Gems.Icon :: any).Centre else Vector2.new(56, 1004), 46, HudPolished.Inks.Gems, t + 0.02, 1.3, 8)
				end
			end
			row.Count = { From = from, To = value, At = t }
		end
	end

	function self.SetHints(_self: any, settingsKey: string)
		S.SettingsKey = settingsKey -- no settings gear in this design (the top bar's gear is Settings; K still works)
	end

	function self.Notice(_self: any, text: string?, kind: string?)
		notice:Show(text, kind)
	end

	-- badges: Shop = new bundles (LobbyController), Inventory = crates + new consumables, Loadout = items gained since
	-- Loadout was last opened (SetOwned); real counts only (D12)
	function self.SetBadge(_self: any, name: string, count: number)
		setBadge(name, count)
	end

	function self.SetAlert(_self: any, name: string, on: boolean)
		if (gui:GetAttribute("BadgeAlert" .. name) == true) == on then
			return
		end
		gui:SetAttribute("BadgeAlert" .. name, on)
		local badge = badges[name]
		if badge ~= nil then
			setBadge(name, if type(badge.Raw) == "number" then badge.Raw elseif badge.Alert then 0 else badge.Count)
		end
	end

	function self.SetOwned(_self: any, owned: { [string]: { [string]: boolean } }?)
		local flat: { [string]: boolean } = {}
		for itemId, skins in owned or {} do
			if type(skins) == "table" then
				for skinId in skins do
					flat[itemId .. "/" .. tostring(skinId)] = true
				end
			end
		end
		S.OwnedNow = flat
		if S.OwnedBaseline == nil then
			S.OwnedBaseline = table.clone(flat)
		end
		local fresh = 0
		for key in flat do
			if not S.OwnedBaseline[key] then
				fresh += 1
			end
		end
		setBadge("Loadout", fresh)
	end

	-- the players list is HudCorner's (live roster); a list given here is handed to it (specs, previews)
	function self.SetRoster(_self: any, entries: { any })
		S.Roster = entries
		cornerCall("SetRoster", entries)
	end

	function self.PlayIntro(_self: any)
		local t = clock()
		S.Queued = false
		if S.FullNext then
			S.FullNext = false
			S.Cue = { Kind = "Open", At = t }
			lightRest(t)
			S.ShineFrom = t + Motion.Open.Shine
			S.NextNudge = t + 4
			if not reduced() then
				local O = Motion.Open
				for _, tab in tabs do
					local hit = t + O.TabLand[tab.Name] + O.RingAfter
					local point = Vector2.new(tab.X, tab.Y)
					local ink = HudPolished.Inks[tab.Name]
					ring(hotbarSec, point, 56, ink, hit, 1.4, 8)
					spray(hotbarSec, point, 52, ink, hit, 5, 11 + tab.Index - 1, { Ts = 1.4, Size = { 7, 14 } })
				end
				local hit = t + O.Spawn + O.RingAfter
				local point = if S.PlayBody ~= nil then S.PlayBody.Centre else Vector2.new(956.55, 869.7) -- (2026-11-06) PLAY: its centre
				ring(spawnSec, point, 118, HudPolished.Inks.Spawn, hit, 1.8, 12)
				spray(spawnSec, point, 108, HudPolished.Inks.Spawn, hit, 8, 5, { Ts = 1.8, Size = { 10, 18 } })
				-- (M1) the numbers count up from 0 as their rows slide in
				for _, name in rowOrder do
					local row = rows[name]
					local value = row.Shown
					if value ~= nil and value > 0 then
						Common.setLabel(row.CounterInst, ShopModel.formatCoins(0))
						row.Count = { From = 0, To = value, At = t + O[name] + O.CountAfter }
					end
				end
			end
			cornerCall("PlayIntro", t)
			missionsCall("PlayIntro", t)
		else
			S.Cue = { Kind = "Quick", At = t }
			S.NextNudge = math.max(S.NextNudge, t + 2)
			cornerCall("QuickPop", t)
			missionsCall("QuickPop", t)
		end
		step(t)
	end

	function self.PlayExit(_self: any)
		local t = clock()
		S.FullNext = true
		S.Cue = { Kind = "Exit", At = t }
		cornerCall("PlayExit", t)
		missionsCall("PlayExit", t)
		step(t)
	end

	-- back in the idle lobby after a deploy that was taken back: everything comes home
	function self.EnsureRest(_self: any)
		if S.Cue.Kind == "Exit" and (reduced() or clock() - S.Cue.At > Motion.exitEnd()) then
			self:PlayIntro()
		end
	end

	function self.GetDefault(_self: any): GuiObject?
		if S.VoteShown and tabBy.Gamemodes.Button ~= nil then
			return tabBy.Gamemodes.Button
		end
		return spawnButton
	end

	function self.Step(_self: any, t: number)
		step(t)
	end

	-- lays the HUD out again (AbsoluteSize signals don't fire in Edit); `view` px pins a size (specs, previews)
	function self.Refit(_self: any, view: Vector2?)
		S.View = view
		refit()
	end

	function self.GetLayout(_self: any): LayoutInfo
		return S.Info :: LayoutInfo
	end

	-- (2026-11-12) the Missions Panel's binder (specs, previews)
	function self.GetMissions(_self: any): any
		return missions
	end

	function self.GetCorner(_self: any): any
		return corner
	end

	function self.Inspect(_self: any): { [string]: any }
		local info = S.Info :: LayoutInfo
		local badgeInfo: { [string]: number } = {}
		for name, badge in badges do
			badgeInfo[name] = badge.Count
		end
		local money: { [string]: string? } = {}
		for name, row in rows do
			money[name] = Common.labelText(row.CounterInst)
		end
		local lit: { [string]: number } = {}
		for _, tab in tabs do
			lit[tab.Name] = Motion.valAt(tab.Lit, S.LastStep)
		end
		local rects: { [string]: any } = {}
		for name, sec in sections do
			local f = sec.F
			rects[name] = {
				Centre = sec.Home,
				Size = sec.Part.DSize * info.Unit * f,
				Factor = f,
				Anchor = sec.Anchor,
			}
		end
		local key = if S.SpawnPrompt ~= nil then keyOfPrompt(S.SpawnPrompt) else nil
		local cornerInfo = cornerCall("Inspect")
		local slots: { [string]: number } = {}
		for _, tab in tabs do
			slots[tab.Name] = lightOffset(tab.Name)
		end
		local live = 0
		for _, fx in fxLive do
			if fx.Frame ~= nil and fx.Frame.Visible then
				live += 1
			end
		end
		return {
			Layout = HudPolished.Design,
			Design = HudPolished.Design,
			Device = info.Device,
			Info = info,
			UiScale = { Applied = info.UiScale, Wanted = S.UiScaleWanted, ForeignRemoved = S.ForeignRemoved or 0 },
			Sizes = if S.Sizes ~= nil then table.clone(S.Sizes) else nil, -- (2026-11-03) as applied (the bar may be capped)
			Sections = rects,
			Targets = table.clone(targets),
			CoinShift = S.CoinShift,
			Drop = S.Drop, -- (2026-11-05) gui BottomDrop as applied (design px): { Bar, Currency }
			Light = { Tab = S.Lit, On = Motion.valAt(S.LightOn, S.LastStep), X = light.X, Weights = light.Weights, Color = light.Color, Stretch = Vector2.new(light.SX, light.SY), Home = light.Home, Targets = slots },
			Lit = lit,
			Prompt = if key ~= nil and S.SpawnState ~= "Spawning" and not S.Queued then "Press " .. key else nil,
			Keycap = keycap ~= nil and keycap.Visible,
			SpawnState = S.SpawnState,
			SpawnEnabled = S.SpawnEnabled,
			SpawnQueued = S.Queued,
			SpawnTitle = Common.labelText(titleInst),
			SpawnPivot = S.SpawnPivot,
			Play = if S.PlayBody ~= nil then { Scale = S.PlayScale, Lime = S.PlayLime, Border = if S.PlayBorder ~= nil then S.PlayBorder.ImageColor3 else nil, Fill = if S.PlayFill ~= nil then S.PlayFill.BackgroundColor3 else nil, Shine = spawnShine ~= nil and spawnShine.Visible } else nil, -- (2026-11-06)
			SpawnShine = spawnShine ~= nil and (spawnShine :: GuiObject).Visible,
			Badges = badgeInfo,
			Currency = money,
			Cue = S.Cue.Kind,
			CueAge = S.LastStep - S.Cue.At,
			Focus = { Value = Motion.valAt(S.Focus, S.LastStep), Wanted = S.FocusWanted },
			Vote = { Shown = S.VoteShown, Text = S.VoteText, Title = Common.labelText(tabBy.Gamemodes.TitleInst) },
			Party = {
				Headshot = if headshot ~= nil and headshot:IsA("ImageLabel") then headshot.Image else nil,
				Invite = inviteButton ~= nil,
			},
			Notice = notice.Label.Text,
			SettingsKey = S.SettingsKey,
			Roster = #S.Roster,
			Fx = { Live = live, Queued = #fxLive },
			Corner = cornerInfo,
			HasCorner = corner ~= nil,
			HasMissions = missions ~= nil, -- (2026-11-12) the Missions Panel
			Panel = if missions ~= nil then panelName else nil, -- (2026-11-18) "Quests" (HudQuests) | "Missions" (HudMissions)
			MissionsError = S.MissionsError,
			Missions = missionsCall("Inspect"),
			CornerError = S.CornerError,
			Soon = SoonBubble.Inspect().Live,
			LeaderBubble = S.LeaderBubble ~= nil, -- (2026-11-08, PartyUI round 2, D7)
			Fading = S.Fading,
			LastStep = S.LastStep,
		}
	end

	function self.Destroy(_self: any)
		HudPolished.clearLeaderBubble(S) -- (2026-11-08, PartyUI round 2, D7)
		cornerCall("Destroy")
		corner = nil
		missionsCall("Destroy")
		missions = nil
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		for _, item in floaters do
			item.Label:Destroy()
		end
		table.clear(floaters)
		for _, button in { rows.Coins.Add, rows.Gems.Add, inviteButton } :: { GuiObject? } do
			if button ~= nil then
				SoonBubble.clear(button)
			end
		end
		for _, tab in tabs do
			if tab.Button ~= nil then
				SoonBubble.clear(tab.Button)
			end
		end
		for _, frame in fxFrames do
			frame:Destroy()
		end
		table.clear(fxFrames)
		table.clear(fxLive)
		table.clear(ringPool)
		table.clear(dropPool)
		for _, inst in runtime do
			inst:Destroy()
		end
		table.clear(runtime)
		table.clear(hits)
		if layer.Parent ~= nil and #layer:GetChildren() == 0 then
			layer:Destroy()
		end
		notice:Destroy()
	end

	return self
end

return HudPolished
