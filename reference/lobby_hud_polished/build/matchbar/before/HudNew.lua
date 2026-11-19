--!strict
--[[
	LobbyScreen.HudNew (2026-10-19, LobbyHUDNew build; reference/lobby_hud_new/PLAN.md, build/CHANGES.md) — the binder
	of the LobbyHUDNew lobby screen (Figma "Splatoon UI" › InkShot › LobbyHUDNew, 1049:606; imported as
	Drafts.LobbyScreen_LobbyHUDNewImport, runtime template from build/template_v2.lua). LobbyScreen.new hands it a screen
	whose gui attribute Version is "LobbyHUDNew"; the LobyHUD design (Screen.Hotbar, no Version) keeps LobbyScreen.Hud,
	unchanged, so rollback is a template swap. Same Binder interface as Hud (and LobbyScreen); the user's choices
	(all ★, 2026-10-19):
	  Screen.SpawnBtn      SPAWN. As LobyHUD (the Equip frame first, the deploy wipe, a press queued between rounds)
	                       with the new look: x1.06 + lift 4 on hover, its drops drip (the cycle finishes after the
	                       hover, M6), a squash + lime ring on the press (M8), "SPAWNING" with its dots cycling, a
	                       harder breath and a faster shine while queued. No key cap (D10; gui SpawnKeycap = true
	                       shows the hidden one), F / pad X still work.
	  Screen.Hotbar        Loadout (title "Loadout", D5; gui LoadoutTitle), Inventory, Shop open their screens;
	                       Gamemodes opens the Gamemodes screen (D1; the map vote while one runs); Pass opens this
	                       week's quests (D2). A screen that isn't there answers "Soon!". The goo trail (M5, D8; gui
	                       GooTrail) lies under the hovered button and stretches like taffy between buttons.
	  Screen.Currency      Coins (top) / Gems (0: the game has none yet, D13); the + sits right after the number;
	                       + -> "Soon!" (D6; gui SoonStyle = "Notice" gives today's notice line back).
	  Screen.Party         Me = your headshot; InviteBtn -> "Soon!" (Party is not built yet).
	  Screen.Version       "v12544 (BETA) • United States • 31ms": your country, the ping every 1 s (M14); white 55 %
	                       (D9; gui VersionStyle = "Frame" gives the frame's black 38 %).
	  Screen.LobbySettingsBtn  the settings gear at the top-right corner (D3) with its K hint. No Players list (D4).
	  Screen.Scrim         the soft dark fade under the bottom row (template part).
	Focus step-back (M13, D7; gui FocusStepBack): while the Equip frame is open over the lobby (actions.Focus) the bar
	sinks, the coins slide away, the party and version shrink away, the scrim halves and SPAWN pulses; all of it comes
	back in 0.25 s when the frame closes without a deploy.
	Phones (D11): under PhoneHeight (500) px tall the bottom group (party, SPAWN, bar, version) grows x PhoneScale (1.2)
	from the bottom centre and the coins from their bottom-left corner.
	Opening (PlayIntro): the full opening on arrival and after a match (Motion.Opening, PLAN M1); back from a menu a
	quick pop (M2). PlayExit (deploy): the buttons drop edges first, the bar follows, SPAWN dries last (M9).
	Runtime: one RenderStepped loop while the screen is enabled (Step(now) for specs); sizes / positions / UIScales
	written only when they change; droplets on an InkSplat Spray layer; runtime parts are marked LobbyRuntime.
	Extra actions it uses when LobbyController gives them: actions.Has(screenId) -> boolean (the screen exists),
	actions.Focus() -> boolean (the Equip frame is open over the lobby).
	Owner: LobbyHUDNew build (lead), 2026-10-19.
]]

local GuiService = game:GetService("GuiService")
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Common = require(script.Parent.Parent.Parent.Common)
local ShopModel = require(script.Parent.Parent.Parent.ShopModel)
local LoadoutModel = require(script.Parent.Parent.Parent.LoadoutModel)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local SoonBubble = require(script.Parent.Parent.Parent.Parent.Parent.UI.SoonBubble)
local Motion = require(script.Motion)

local HudNew = {}

HudNew.Motion = Motion
HudNew.Design = "LobbyHUDNew"
HudNew.SpawnTitle = "SPAWN"
HudNew.SpawningTitle = "SPAWNING..."
HudNew.SpawningStem = "SPAWNING"
HudNew.VoteTitle = "Vote"
HudNew.LoadoutTitle = "Loadout" -- (D5) the frame's title (today's runtime title was "Weapons")
HudNew.SoonText = table.freeze({
	Gamemodes = "Game modes",
	Pass = "Pass",
	Gems = "Gems",
	Coins = "Buying coins",
	Party = "Party",
} :: { [string]: string })
HudNew.Yellow = Color3.fromRGB(255, 226, 64)
HudNew.Inks = table.freeze({
	Spawn = Color3.fromRGB(128, 218, 19),
	Loadout = Color3.fromRGB(45, 146, 245),
	Inventory = Color3.fromRGB(248, 73, 85),
	Shop = Color3.fromRGB(253, 218, 97),
	Gamemodes = Color3.fromRGB(253, 173, 100),
	Pass = Color3.fromRGB(207, 127, 253),
	Coins = Color3.fromRGB(247, 187, 16),
	Gems = Color3.fromRGB(17, 184, 249),
	Badge = Color3.fromRGB(255, 51, 51),
} :: { [string]: Color3 })
HudNew.FloatColors = table.freeze({ Coins = Color3.fromRGB(255, 226, 64), Gems = Color3.fromRGB(127, 240, 255) } :: { [string]: Color3 })
HudNew.PhoneHeight = 500 -- px: a shorter screen is a phone (gui attribute PhoneHeight overrides)
HudNew.PhoneScale = 1.2 -- (D11) gui attribute PhoneScale overrides
HudNew.NudgeEvery = 6 -- s between badge nudges (one badge at a time)
HudNew.AddShineEvery = 8 -- s between + button shines (the gem one 4 s after the coin one)
HudNew.SpawnShine = table.freeze({ Period = 2, Sweep = 0.8, Easing = Enum.EasingStyle.Linear, Width = 0.2, Strength = 1, Rotation = 20 })
HudNew.QueuedShine = table.freeze({ Period = 0.9, Sweep = 0.55, Easing = Enum.EasingStyle.Linear, Width = 0.2, Strength = 1, Rotation = 20 })
HudNew.Attribute = "LobbyRuntime"
HudNew.Headshot = "rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"
HudNew.Versions = table.freeze({
	White = { Color = Color3.new(1, 1, 1), Transparency = 0.45 }, -- (D9 ★)
	Frame = { Color = Color3.new(0, 0, 0), Transparency = 0.62 }, -- the frame's black 38 %
} :: { [string]: { Color: Color3, Transparency: number } })
HudNew.AddGap = 11 -- design px between the number and its +
HudNew.AddMinLeft = 62 -- design px from the number's left edge: the + never comes closer than this

local DW, DH = 1920, 1080
local COUNT_TIME = 0.6
local SCALE_NAME = "LobbyMotion"
local WHITE = Color3.new(1, 1, 1)
local NOTICE_POSITION = UDim2.fromScale(0.5, 628 / DH) -- (A4) above the party row (y 712 is the party now)
local NOTICE_SIZE = UDim2.fromScale(0.5, 0.04)
local BAR_W, BAR_H = 868, 127 -- the hotbar's design px (the goo trail's units)
local GOO_Y = 0.622 -- the puddle's centre, in the hotbar's height (design y 985)

export type RosterEntry = { Key: string, Name: string, Wins: number, You: boolean, Order: number }

type Part = {
	Inst: GuiObject,
	Size: UDim2,
	Position: UDim2,
	Rotation: number,
	Scale: UIScale?,
	Last: { [string]: number },
}

type Hover = { Hot: boolean, Since: number, LeftAt: number? }

local function near(a: number?, b: number): boolean
	return a ~= nil and math.abs(a - b) < 1e-4
end

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function mixColor(a: Color3, b: Color3, u: number): Color3
	return a:Lerp(b, math.clamp(u, 0, 1))
end

local function keyOfPrompt(prompt: string): string?
	local key = string.match(prompt, "^Press%s+(.+)$")
	return key
end

function HudNew.new(gui: ScreenGui, actions: any, closeArt: GuiButton?, _options: { Players: boolean? }?): any
	local screen = gui:WaitForChild("Screen", 5) :: GuiObject
	local function find(path: string): any
		return Common.find(gui, "Screen." .. path)
	end
	local function switch(name: string, default: any): any
		local value = gui:GetAttribute(name)
		if value == nil then
			return default
		end
		return value
	end
	local reduced = UiFx.IsReducedMotion
	local connections: { any } = {}
	local parts: { [Instance]: Part } = {}

	-- ------------------------------------------------------------------ parts
	local function track(inst: Instance?, withScale: boolean?): Part?
		if inst == nil or not inst:IsA("GuiObject") then
			return nil
		end
		local existing = parts[inst]
		if existing ~= nil then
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
				made:SetAttribute(HudNew.Attribute, true)
				made.Parent = inst
				scale = made
			end
		end
		local p: Part = { Inst = inst, Size = inst.Size, Position = inst.Position, Rotation = inst.Rotation, Scale = scale, Last = {} }
		parts[inst] = p
		return p
	end
	local function setScale(p: Part?, s: number)
		if p == nil or p.Scale == nil or near(p.Last.Scale, s) then
			return
		end
		p.Last.Scale = s;
		(p.Scale :: UIScale).Scale = s
	end
	local function setSize(p: Part?, sx: number, sy: number)
		if p == nil or (near(p.Last.SX, sx) and near(p.Last.SY, sy)) then
			return
		end
		p.Last.SX = sx
		p.Last.SY = sy
		local b = p.Size
		p.Inst.Size = UDim2.new(b.X.Scale * sx, b.X.Offset * sx, b.Y.Scale * sy, b.Y.Offset * sy)
	end
	local function setOffset(p: Part?, dx: number, dy: number)
		if p == nil then
			return
		end
		dx = math.floor(dx * 10 + 0.5) / 10
		dy = math.floor(dy * 10 + 0.5) / 10
		if near(p.Last.DX, dx) and near(p.Last.DY, dy) then
			return
		end
		p.Last.DX = dx
		p.Last.DY = dy
		p.Inst.Position = p.Position + UDim2.fromOffset(dx, dy)
	end
	local function setColor(target: Instance?, color: Color3)
		if target == nil then
			return
		end
		local inner = if target:IsA("TextLabel") then target else target:FindFirstChild("Text")
		if inner ~= nil and inner:IsA("TextLabel") and inner.TextColor3 ~= color then
			inner.TextColor3 = color
		end
	end
	local function setRotation(p: Part?, r: number)
		if p == nil or near(p.Last.R, r) then
			return
		end
		p.Last.R = r
		p.Inst.Rotation = p.Rotation + r
	end
	local function scaleOf(p: Part?): number
		if p == nil or p.Scale == nil then
			return 1
		end
		return math.max((p.Scale :: UIScale).Scale, 0.001)
	end

	-- SPAWN
	local spawnButton: GuiButton? = find("SpawnBtn")
	local spawnBlob = find("SpawnBtn.Blob")
	local spawnTitle = find("SpawnBtn.Title")
	local spawnBody = find("SpawnBtn.Blob.Body")
	local spawnSwirls = find("SpawnBtn.Blob.Swirls")
	local keycap = find("SpawnBtn.Keycap")
	local keyLabel: TextLabel? = if keycap ~= nil then keycap:FindFirstChild("Key") :: any else nil
	local spawnPart = track(spawnButton, false) -- a UiFx button: it already has a UIScale, so its Size is driven
	local spawnBlobPart = track(spawnBlob, true)
	local spawnTitlePart = track(spawnTitle, true)
	local spawnSwirlsPart = track(spawnSwirls, false)
	local keycapPart = track(keycap, true)
	local spawnBubbles: { Part } = {}
	for k = 1, 6 do
		local p = track(find("SpawnBtn.Blob.Bubble" .. k), true)
		if p ~= nil then
			spawnBubbles[k] = p
		end
	end
	if keycap ~= nil then
		keycap.Visible = false -- (D10) shown by SetSpawn only when gui SpawnKeycap is true
	end

	-- hotbar
	local hotbar = find("Hotbar")
	local hotbarPart = track(hotbar, true)
	local plate = find("Hotbar.Plate")
	local platePart = track(plate, true)
	type Btn = {
		Name: string,
		Index: number,
		Button: GuiButton?,
		Part: Part?,
		Blob: Part?,
		Bubbles: { Part },
		Body: ImageLabel?,
		Icon: Part?,
		Title: Part?,
		TitleInst: Instance?,
		Badge: Part?,
		Count: Part?,
		CountInst: Instance?,
		Hover: Hover,
		PressAt: number,
		Burst: ImageLabel?,
		BurstAt: number,
		Shine: ImageLabel?,
		ShineAt: number,
	}
	local buttons: { [string]: Btn } = {}
	local order: { Btn } = {}
	for index, name in Motion.Buttons do
		local path = "Hotbar.Categories." .. name .. "Btn"
		local inst = find(path)
		local b: Btn = {
			Name = name,
			Index = index,
			Button = if inst ~= nil and inst:IsA("GuiButton") then inst else nil,
			Part = track(inst, false),
			Blob = track(find(path .. ".Blob"), true),
			Bubbles = {},
			Body = find(path .. ".Blob.Body"),
			Icon = track(find(path .. ".Icon"), true),
			Title = track(find(path .. ".Title"), true),
			TitleInst = find(path .. ".Title"),
			Badge = track(find(path .. ".Badge"), true),
			Count = track(find(path .. ".Badge.Count"), true),
			CountInst = find(path .. ".Badge.Count"),
			Hover = { Hot = false, Since = -1e9, LeftAt = -1e9 },
			PressAt = -1e9,
			Burst = nil,
			BurstAt = -1e9,
			Shine = nil,
			ShineAt = -1e9,
		}
		for k = 1, 4 do
			local p = track(find(path .. ".Blob.Bubble" .. k), true)
			if p ~= nil then
				b.Bubbles[k] = p
			end
		end
		buttons[name] = b
		table.insert(order, b)
	end
	-- (D5) the Loadout button's title; (D12) the frame's placeholder "2"s never show: badges count real things only
	do
		local title = switch("LoadoutTitle", HudNew.LoadoutTitle)
		if type(title) == "string" and title ~= "" and buttons.Loadout.TitleInst ~= nil then
			Common.setLabel(buttons.Loadout.TitleInst, title)
		end
		for _, b in order do
			if b.Badge ~= nil then
				b.Badge.Inst.Visible = false
			end
		end
	end

	-- the goo trail (M5): a runtime puddle between the bar and the buttons
	local goo: Frame? = nil
	local gooPuddle: ImageLabel? = nil
	local gooGloss: ImageLabel? = nil
	if hotbar ~= nil then
		local frame = Instance.new("Frame")
		frame.Name = "GooTrail"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.Active = false
		frame.Visible = false
		frame.ZIndex = 2 -- the plate is 1, the buttons (Categories) 3
		frame.Position = UDim2.fromScale(0.5, GOO_Y)
		frame.Size = UDim2.fromScale(Motion.Goo.Width / BAR_W, Motion.Goo.Height / BAR_H)
		frame.Archivable = false
		frame:SetAttribute(HudNew.Attribute, true)
		local function picture(name: string, image: string?, z: number): ImageLabel
			local label = Instance.new("ImageLabel")
			label.Name = name
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = UDim2.fromScale(0.5, 0.5)
			label.Size = UDim2.fromScale(1.14, 1.24) -- the art's soft edge reaches past the puddle's box
			label.BackgroundTransparency = 1
			label.BorderSizePixel = 0
			label.Image = image or ""
			label.ImageTransparency = 1
			label.ZIndex = z
			label.Archivable = false
			label:SetAttribute(HudNew.Attribute, true)
			label.Parent = frame
			return label
		end
		local art = gui:GetAttribute("GooPuddle")
		local glossArt = gui:GetAttribute("GooGloss")
		gooPuddle = picture("Puddle", if type(art) == "string" then art else nil, 2)
		gooGloss = picture("Gloss", if type(glossArt) == "string" then glossArt else nil, 3)
		frame.Parent = hotbar
		goo = frame
		local categories = hotbar:FindFirstChild("Categories")
		if categories ~= nil and categories:IsA("GuiObject") and categories.ZIndex <= 2 then
			categories.ZIndex = 3
		end
	end

	-- currency (Coins on top in this design)
	type Row = {
		Name: string,
		Inst: GuiObject?,
		Part: Part?,
		Icon: Part?,
		Counter: Part?,
		CounterInst: Instance?,
		TextLabel: TextLabel?,
		Add: GuiButton?,
		AddPart: Part?,
		AddIcon: Part?,
		Hover: Hover,
		PressAt: number,
		EventAt: number,
		Ratio: number,
	}
	local currency = find("Currency")
	local currencyPart = track(currency, true)
	local rows: { [string]: Row } = {}
	local rowOrder = { "Coins", "Gems" }
	for _, name in rowOrder do
		local add = find("Currency." .. name .. ".AddBtn")
		local counter = find("Currency." .. name .. ".Counter")
		local label: TextLabel? = nil
		if counter ~= nil then
			local inner = if counter:IsA("TextLabel") then counter else counter:FindFirstChild("Text")
			if inner ~= nil and inner:IsA("TextLabel") then
				label = inner
			end
		end
		rows[name] = {
			Name = name,
			Inst = find("Currency." .. name),
			Part = track(find("Currency." .. name), true),
			Icon = track(find("Currency." .. name .. ".Icon"), true),
			Counter = track(counter, true),
			CounterInst = counter,
			TextLabel = label,
			Add = if add ~= nil and add:IsA("GuiButton") then add else nil,
			AddPart = track(add, false),
			AddIcon = track(find("Currency." .. name .. ".AddBtn.Icon"), false),
			Hover = { Hot = false, Since = -1e9, LeftAt = -1e9 },
			PressAt = -1e9,
			EventAt = -1e9,
			Ratio = -1,
		}
	end

	-- party (Party is not built yet: your slot shows your headshot, + says Soon)
	local party = find("Party")
	local partyPart = track(party, true)
	local mePart = track(find("Party.Me"), true)
	local headshot = find("Party.Me.Headshot")
	local inviteButton: GuiButton? = find("Party.InviteBtn")
	local invitePart = track(inviteButton, false)
	local inviteHover: Hover = { Hot = false, Since = -1e9, LeftAt = -1e9 }
	local invitePressAt = -1e9
	do
		local player = Players.LocalPlayer
		if headshot ~= nil and headshot:IsA("ImageLabel") and player ~= nil and player.UserId > 0 then
			headshot.Image = string.format(HudNew.Headshot, player.UserId)
		end
	end

	-- the version line (M14)
	local versionLabel = find("Version")
	local versionPart = track(versionLabel, true)
	local country: string? = nil
	local ping: number? = nil
	local pingAt = -1e9
	local versionStyle = "White"
	local function versionText(): string
		local ok, text = pcall(LoadoutModel.version, game.PlaceVersion, country, ping)
		return if ok and type(text) == "string" then text else ""
	end
	if versionLabel ~= nil and versionLabel:IsA("TextLabel") then
		local style = switch("VersionStyle", "White")
		versionStyle = if HudNew.Versions[style] ~= nil then style else "White"
		local look = HudNew.Versions[versionStyle]
		versionLabel.TextColor3 = look.Color
		versionLabel.TextTransparency = look.Transparency -- at bind, before any fade records it
		versionLabel.Text = versionText()
		local player = Players.LocalPlayer
		if RunService:IsRunning() and player ~= nil then
			task.spawn(function()
				local ok, code = pcall(function()
					return LocalizationService:GetCountryRegionForPlayerAsync(player)
				end)
				if ok and type(code) == "string" and code ~= "" then
					country = code
				end
			end)
		end
	end

	-- the scrim (template art): it halves while the Equip frame is open (M13)
	local scrim = find("Scrim")
	local scrimGradient: UIGradient? = if scrim ~= nil then scrim:FindFirstChildOfClass("UIGradient") else nil
	local scrimBase: NumberSequence? = if scrimGradient ~= nil then scrimGradient.Transparency else nil
	local scrimLast = -1

	-- the settings gear (template part: the top-right corner, D3)
	local settings: GuiButton? = find("LobbySettingsBtn")
	if settings == nil and closeArt ~= nil then
		local made = closeArt:Clone()
		local icon = made:FindFirstChild("Icon")
		if icon ~= nil and icon:IsA("GuiObject") then
			icon.Visible = false
		end
		made.Name = "LobbySettingsBtn"
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = UDim2.fromScale(1836 / DW, 110 / DH)
		made:SetAttribute(HudNew.Attribute, true)
		Common.label(made, { Name = "Gear", Text = "⚙", Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromScale(0.62, 0.62), ZIndex = 8, Stroke = 0 })
		made.Parent = screen
		settings = made
	end
	local gearPart = track(settings, false)
	local settingsHint: TextLabel? = nil

	-- ------------------------------------------------------------------ state
	local now = os.clock
	local cue = { Kind = "None", At = -1e9 }
	local fullNext = true -- the full opening when you arrive and after a match; a quick pop back from a menu
	local spawnState = "Ready"
	local spawnEnabled = true
	local spawnPrompt: string? = nil
	local queued = false
	local titleChangedAt = -1e9
	local spawnHover: Hover = { Hot = false, Since = -1e9, LeftAt = -1e9 }
	local spawnPressAt = -1e9
	local keyPressAt = -1e9
	local voteShown = false
	local voteText: string? = nil
	local voteAt = -1e9
	local voteSecondAt = -1e9
	local voteSeconds = ""
	local gamemodesRestTitle = if buttons.Gamemodes.TitleInst ~= nil then (Common.labelText(buttons.Gamemodes.TitleInst) or "Gamemodes") else "Gamemodes"
	local badges: { [string]: { Count: number, From: number, ChangedAt: number } } = {}
	for _, name in Motion.Buttons do
		badges[name] = { Count = 0, From = 0, ChangedAt = -1e9, Alert = false, Raw = 0 } :: any
	end
	local nudgeAt: { [string]: number } = {}
	local nextNudge = 0
	local nudgeIndex = 0
	local ownedBaseline: { [string]: boolean }? = nil
	local ownedNow: { [string]: boolean } = {}
	local phone = false
	local phoneScale = 1
	local phoneShift: { [string]: Vector2 } = {}
	local scheduled: { { At: number, Run: () -> () } } = {}
	local dripPool: { ImageLabel } = {}
	local dripLive: { ImageLabel } = {}
	local roster: { RosterEntry } = {}
	-- goo trail (M5)
	local gooLead, gooLeadV, gooTail, gooTailV = 0, 0, 0, 0
	local gooOn = 0
	local gooColor = HudNew.Inks.Loadout
	local gooTarget: number? = nil
	-- focus step-back (M13)
	local focus = 0
	local focusWanted = false
	local lastStep = -1e9
	local spawnShineMode: string? = nil
	-- (M11) the counters count up / down over COUNT_TIME, moved by Step (no tweens: deterministic, and specs see it)
	local counting: { [string]: { From: number, To: number, At: number } } = {}

	-- droplets
	-- (on the ScreenGui, not Screen: Common.fitTopbar reads Screen's children, and a full-size layer would push it down)
	local layer = InkSplat.layer(gui, "LobbyInkFx", 60)
	local spray = InkSplat.Spray.new(layer)
	local function factor(): number
		local size = screen.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return 1
		end
		return math.min(size.X / DW, size.Y / DH)
	end
	local function centreOf(inst: Instance?): Vector2?
		if inst == nil or not inst:IsA("GuiObject") then
			return nil
		end
		return inst.AbsolutePosition + inst.AbsoluteSize / 2 - layer.AbsolutePosition
	end
	local function splash(inst: Instance?, radius: number, color: Color3, count: number, extra: InkSplat.SprayOptions?)
		if reduced() then
			return
		end
		local centre = centreOf(inst)
		if centre == nil then
			return
		end
		local o: any = { Count = count }
		if extra ~= nil then
			for k, v in extra :: any do
				o[k] = v
			end
		end
		spray:Launch(now(), centre, radius * factor() * phoneScale, color, o)
	end
	local function later(delay: number, run: () -> ())
		table.insert(scheduled, { At = now() + delay, Run = run })
	end

	-- ink bursting behind a jelly (made on first use, so screen fades never record it)
	local function burstOn(host: GuiObject?, blob: Part?, size: Vector2, color: Color3, art: number): ImageLabel?
		if host == nil or blob == nil or reduced() then
			return nil
		end
		local burst = host:FindFirstChild("InkBurst")
		if burst == nil then
			local made = Instance.new("ImageLabel")
			made.Name = "InkBurst"
			made.BackgroundTransparency = 1
			made.BorderSizePixel = 0
			made.AnchorPoint = Vector2.new(0.5, 0.5)
			made.Image = InkSplat.Art.Splats[art] or InkSplat.Art.Splats[1]
			made.ImageTransparency = 1
			made.ZIndex = 0
			made.Archivable = false
			made:SetAttribute(HudNew.Attribute, true)
			local blobInst = blob.Inst
			made.Position = blobInst.Position
			made.Size = UDim2.new(blobInst.Size.X.Scale * size.X, 0, blobInst.Size.Y.Scale * size.Y, 0)
			made.Parent = host
			burst = made
		end
		local image = burst :: ImageLabel
		image.ImageColor3 = color
		image:SetAttribute("BurstAt", now())
		return image
	end
	local function stepBurst(image: ImageLabel?, t: number)
		if image == nil then
			return
		end
		local at = image:GetAttribute("BurstAt")
		if type(at) ~= "number" then
			return
		end
		local pose = InkSplat.burst(t - at)
		local s = pose.Scale
		if image:GetAttribute("BaseSize") == nil then
			image:SetAttribute("BaseSize", image.Size)
		end
		local base = image:GetAttribute("BaseSize") :: UDim2
		image.Size = UDim2.new(base.X.Scale * s, 0, base.Y.Scale * s, 0)
		image.ImageTransparency = 1 - pose.Alpha
		if pose.Alpha <= 0 and t - at > InkSplat.burstEnd() then
			image:SetAttribute("BurstAt", nil)
			image.ImageTransparency = 1
		end
	end

	-- a one-shot white band across coloured art (its ShineMask), stepped by Step; made on first use
	local function shineOn(body: ImageLabel?): ImageLabel?
		if body == nil or reduced() then
			return nil
		end
		local existing = body:FindFirstChild("HoverShine")
		if existing ~= nil and existing:IsA("ImageLabel") then
			return existing
		end
		local mask = body:GetAttribute("ShineMask")
		if type(mask) ~= "string" or mask == "" then
			return nil
		end
		local overlay = Instance.new("ImageLabel")
		overlay.Name = "HoverShine"
		overlay.BackgroundTransparency = 1
		overlay.BorderSizePixel = 0
		overlay.AnchorPoint = Vector2.new(0.5, 0.5)
		overlay.Position = UDim2.fromScale(0.5, 0.5)
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.Image = mask
		overlay.ZIndex = body.ZIndex
		overlay.Visible = false
		overlay.Archivable = false
		overlay:SetAttribute(HudNew.Attribute, true)
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.32, 1),
			NumberSequenceKeypoint.new(0.5, 0.4),
			NumberSequenceKeypoint.new(0.68, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Rotation = 20
		gradient.Offset = Vector2.new(-1, 0)
		gradient.Parent = overlay
		overlay.Parent = body
		return overlay
	end
	local function stepShine(overlay: ImageLabel?, at: number, t: number)
		if overlay == nil then
			return
		end
		local u = (t - at) / 0.55
		local playing = u >= 0 and u <= 1
		if overlay.Visible ~= playing then
			overlay.Visible = playing
		end
		if playing then
			local gradient = overlay:FindFirstChildOfClass("UIGradient")
			if gradient ~= nil then
				local e = -(math.cos(math.pi * u) - 1) / 2
				gradient.Offset = Vector2.new(lerp(-1, 1, e), 0)
			end
		end
	end

	-- SPAWN's falling droplets: copies of the drop art, made when the screen binds (never mid-fade)
	for _, k in { 5, 6 } do
		local source = spawnBubbles[k]
		if source ~= nil then
			for _ = 1, 2 do
				local copy = source.Inst:Clone() :: ImageLabel
				copy.Name = "FallingDrop"
				copy.Archivable = false
				for _, child in copy:GetChildren() do
					child:Destroy()
				end
				copy:SetAttribute(HudNew.Attribute, true)
				copy:SetAttribute("Bubble", k)
				copy.Visible = false
				table.insert(dripPool, copy)
			end
		end
	end

	-- "+N" floating up from a counter (M11): runtime labels, gone after 1.3 s
	type Floater = { Label: TextLabel, Row: Row, At: number }
	local floaters: { Floater } = {}
	local function floatGain(row: Row, amount: number)
		if reduced() or row.Inst == nil or amount <= 0 then
			return
		end
		local label = Instance.new("TextLabel")
		label.Name = "GainFloat"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.Size = UDim2.fromScale(0.5, 0.5)
		label.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
		label.Text = "+" .. ShopModel.formatCoins(amount)
		label.TextColor3 = HudNew.FloatColors[row.Name] or HudNew.Yellow
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.ZIndex = 20
		label.Archivable = false
		label:SetAttribute(HudNew.Attribute, true)
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(10, 7, 18)
		stroke.Thickness = 2.5 * factor()
		stroke.Parent = label
		label.Parent = row.Inst
		table.insert(floaters, { Label = label, Row = row, At = now() })
	end

	-- ------------------------------------------------------------------ buttons
	local function hoverOf(handle: any, hover: Hover)
		table.insert(connections, handle.StateChanged:Connect(function(visual: string)
			local hot = visual == "Hot" or visual == "Pressed"
			if hot == hover.Hot then
				return
			end
			hover.Hot = hot
			if hot then
				hover.Since = now()
				hover.LeftAt = nil
			else
				hover.LeftAt = now()
			end
		end))
	end
	local function bind(button: GuiButton?, hover: Hover?, sound: string?, callback: () -> ()): any
		if button == nil then
			return nil
		end
		local handle = UiFx.Button(button, { HoverScale = 1, PressScale = 1, SelectionRing = false, Sound = sound :: any })
		if hover ~= nil then
			hoverOf(handle, hover)
		end
		table.insert(connections, handle.Activated:Connect(callback))
		return handle
	end

	-- (D6) a button whose feature isn't built yet: shakes + "Soon!" (gui SoonStyle "Notice": today's notice line)
	local function soon(button: GuiObject?, what: string)
		if button == nil then
			return
		end
		if switch("SoonStyle", "Bubble") == "Notice" and actions.Soon ~= nil then
			actions.Soon(button, what)
			return
		end
		SoonBubble.show(button)
	end

	local function setBadge(name: string, count: number)
		local badge = badges[name]
		if badge == nil then
			return
		end
		count = math.max(0, math.floor(count + 0.5))
		-- (2026-10-13, Weapons screen) an alert ("!") shows while nothing is counted
		local raw = count
		local alert = count == 0 and gui:GetAttribute("BadgeAlert" .. name) == true
		if alert then
			count = 1
		end
		if badge.Count == count and (badge :: any).Alert == alert then
			return
		end
		local b = buttons[name]
		local from = badge.Count
		badges[name] = { Count = count, From = from, ChangedAt = now(), Alert = alert, Raw = raw } :: any
		if b ~= nil and count > 0 and b.CountInst ~= nil then
			Common.setLabel(b.CountInst, if alert then "!" elseif count > 9 then "9+" else tostring(count))
		end
		if b ~= nil and count > from and gui.Enabled and b.Badge ~= nil then
			later(if from == 0 then 0.24 else 0.04, function()
				splash(b.Badge and b.Badge.Inst, 14, HudNew.Inks.Badge, 3, { Size = { 5, 9 }, Distance = { 0.3, 0.9 } })
			end)
		end
	end

	local function loadoutSeen()
		ownedBaseline = table.clone(ownedNow)
		setBadge("Loadout", 0)
	end

	-- (M7) the press: 0.93 -> 1.06 -> 1, an ink ring and 9 drops with gravity in the button's own ink
	local function pressButton(b: Btn)
		b.PressAt = now()
		if not reduced() then
			b.Burst = burstOn(b.Button, b.Blob, Vector2.new(1.55, 1.85), HudNew.Inks[b.Name], 2)
			later(0.1, function()
				splash(b.Blob and b.Blob.Inst, 70, HudNew.Inks[b.Name], 9, { Size = { 8, 15 } })
			end)
		end
	end

	-- a screen of the lobby flow, or "Soon!" when it isn't there (not registered, or rolled back)
	local function openScreen(screenId: string, b: Btn)
		local has = actions.Has
		if has ~= nil then
			local ok, exists = pcall(has, screenId)
			if ok and exists == false then
				soon(b.Button, HudNew.SoonText[b.Name] or b.Name)
				return
			end
		end
		actions.Open(screenId)
	end

	bind(buttons.Loadout.Button, buttons.Loadout.Hover, nil, function()
		pressButton(buttons.Loadout)
		loadoutSeen()
		actions.Open("Loadouts")
	end)
	bind(buttons.Shop.Button, buttons.Shop.Hover, nil, function()
		pressButton(buttons.Shop)
		actions.Open("Shop")
	end)
	bind(buttons.Inventory.Button, buttons.Inventory.Hover, nil, function()
		pressButton(buttons.Inventory)
		actions.Open("Inventory")
	end)
	bind(buttons.Gamemodes.Button, buttons.Gamemodes.Hover, nil, function()
		local b = buttons.Gamemodes
		pressButton(b)
		if voteShown and actions.Vote ~= nil then
			actions.Vote() -- (D1) during a map vote the button still opens the vote
		else
			openScreen("Gamemodes", b) -- (D1) the InkShot Gamemodes screen
		end
	end)
	bind(buttons.Pass.Button, buttons.Pass.Hover, nil, function()
		local b = buttons.Pass
		pressButton(b)
		openScreen("Pass", b) -- (D2) this week's quests until a Season Pass is designed
	end)
	for _, name in rowOrder do
		local row = rows[name]
		bind(row.Add, row.Hover, nil, function()
			row.PressAt = now()
			later(0.05, function()
				splash(row.Add, 26, HudNew.Inks[row.Name], 4, { Size = { 6, 11 } })
			end)
			soon(row.Add, HudNew.SoonText[row.Name])
		end)
	end
	bind(inviteButton, inviteHover, nil, function()
		invitePressAt = now()
		soon(inviteButton, HudNew.SoonText.Party)
	end)

	local function setTitle(text: string, stamp: boolean?)
		if Common.labelText(spawnTitle) ~= text then
			Common.setLabel(spawnTitle, text)
			if stamp ~= false then
				titleChangedAt = now()
			end
		end
	end
	local spawnShine: any = nil
	-- SPAWN's shine: "Rest" (a 0.8 s pass every 2 s), "Queued" (every 0.9 s), nil (off)
	local function setShine(mode: string?)
		if reduced() then
			mode = nil
		end
		if mode == spawnShineMode then
			return
		end
		if spawnShine ~= nil then
			spawnShine:Destroy()
			spawnShine = nil
		end
		spawnShineMode = mode
		if mode == nil then
			return
		end
		local mask = if spawnBody ~= nil then spawnBody:GetAttribute("ShineMask") else nil
		if spawnBody ~= nil and spawnBody:IsA("ImageLabel") and type(mask) == "string" and mask ~= "" then
			local o = table.clone(if mode == "Queued" then HudNew.QueuedShine else HudNew.SpawnShine) :: any
			o.Mask = mask
			spawnShine = UiFx.Shine(spawnBody, o)
		end
	end

	local function deployNow()
		queued = false
		spawnPressAt = now()
		keyPressAt = now()
		if not reduced() then
			burstOn(spawnButton, spawnBlobPart, Vector2.new(1.15, 2.6), HudNew.Inks.Spawn, 1)
			later(0.08, function()
				splash(spawnBlob, 160, HudNew.Inks.Spawn, 10, { Size = { 14, 26 }, Squash = 0.55, Distance = { 0.2, 0.6 } })
			end)
		end
		actions.Deploy()
	end
	if spawnButton ~= nil then
		local handle = UiFx.Button(spawnButton, { HoverScale = 1, PressScale = 1, SelectionRing = false, Sound = UiFx.Sounds.Confirm })
		hoverOf(handle, spawnHover)
		table.insert(connections, handle.Activated:Connect(function()
			if spawnState == "Spawning" or queued then
				return
			end
			-- (2026-10-20, matchmaking build; reference/matchmaking/PLAN.md §6 D1, code_map/BACKEND.md §E4) the SPAWN test:
			-- with the lobby gui's SpawnAction = "Matchmaking" a press (click, tap, F, pad X) opens the Gamemodes screen,
			-- also between rounds (checked before the queued deploy below); LobbyController:Spawn({ Direct = true }) and
			-- SpawnAction = "Deploy" (the rollback) keep today's Equip frame + deploy
			local okAction, action = pcall(function(): any
				return if actions.SpawnAction ~= nil then actions.SpawnAction() else nil
			end)
			if okAction and action == "Matchmaking" then
				local okHas, has = pcall(function(): any
					return if actions.Has ~= nil then actions.Has("Gamemodes") else true
				end)
				if not okHas or has ~= false then
					-- SPAWN's own press (M8: squash, lime ring + drops), then the screen opens with its lime wipe
					spawnPressAt = now()
					keyPressAt = now()
					if not reduced() then
						burstOn(spawnButton, spawnBlobPart, Vector2.new(1.15, 2.6), HudNew.Inks.Spawn, 1)
						later(0.08, function()
							splash(spawnBlob, 160, HudNew.Inks.Spawn, 10, { Size = { 14, 26 }, Squash = 0.55, Distance = { 0.2, 0.6 } })
						end)
					end
					actions.Open("Gamemodes")
					return
				end
			end
			if spawnEnabled and spawnState == "Ready" then
				deployNow()
			elseif spawnState == "Loading" or spawnState == "Waiting" or (spawnState == "Ready" and not spawnEnabled) then
				-- (the user's 10-12 call: a player can always join) between rounds the press waits for the next one
				queued = true
				spawnPressAt = now()
				keyPressAt = now()
				setTitle(HudNew.SpawningTitle)
				setShine("Queued")
			end
		end))
	end

	if settings ~= nil then
		local handle = UiFx.Button(settings)
		table.insert(connections, handle.Activated:Connect(function()
			actions.Settings()
		end))
		settingsHint = Common.label(settings, {
			Name = "LobbySettingsHint",
			Text = "K",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 1.02),
			Size = UDim2.fromScale(0.9, 0.28),
			ZIndex = 8,
			Stroke = 2,
		})
	end

	local notice = Common.notice(screen, NOTICE_POSITION, NOTICE_SIZE)
	-- clear of Roblox's top bar on every screen: the gear is the only top element
	local fit = Common.fitScreenTopbar(gui, { "Screen.LobbySettingsBtn" })
	if fit ~= nil then
		table.insert(connections, fit)
	end

	-- add-button shines (a white band over each + button's gloss, 8 s apart, the gem one 4 s later)
	local addShines: { any } = {}
	local function startAddShines()
		if reduced() or #addShines > 0 then
			return
		end
		for index, name in rowOrder do
			local gloss = find("Currency." .. name .. ".AddBtn.Shine")
			if gloss ~= nil and gloss:IsA("ImageLabel") then
				task.delay(2 + (index - 1) * HudNew.AddShineEvery / 2, function()
					if gloss.Parent ~= nil and #addShines < 2 then
						table.insert(addShines, UiFx.Shine(gloss, { Period = HudNew.AddShineEvery, Sweep = 0.6, Width = 0.2, Strength = 0.85, Rotation = 20 }))
					end
				end)
			end
		end
	end
	startAddShines()

	-- ------------------------------------------------------------------ gamepad
	local function relink()
		local row: { GuiObject } = {}
		for _, b in order do
			if b.Button ~= nil then
				table.insert(row, b.Button)
			end
		end
		UiFx.LinkSelection(row, "Horizontal", false)
		local adds: { GuiObject } = {}
		for _, name in rowOrder do
			local add = rows[name].Add
			if add ~= nil then
				table.insert(adds, add)
			end
		end
		UiFx.LinkSelection(adds, "Vertical", false)
		local middle = if voteShown then buttons.Gamemodes.Button else buttons.Shop.Button
		for _, button in row do
			(button :: any).NextSelectionUp = spawnButton
		end
		local above = inviteButton or settings
		if spawnButton ~= nil then
			(spawnButton :: any).NextSelectionDown = middle;
			(spawnButton :: any).NextSelectionUp = above;
			(spawnButton :: any).NextSelectionLeft = adds[1]
		end
		if inviteButton ~= nil then
			(inviteButton :: any).NextSelectionDown = spawnButton;
			(inviteButton :: any).NextSelectionUp = settings;
			(inviteButton :: any).NextSelectionLeft = adds[1]
		end
		if row[1] ~= nil then
			(row[1] :: any).NextSelectionLeft = adds[#adds]
		end
		for _, add in adds do
			(add :: any).NextSelectionRight = row[1] or spawnButton
		end
		if settings ~= nil then
			(settings :: any).NextSelectionDown = above ~= settings and above or spawnButton
		end
	end
	relink()

	-- ------------------------------------------------------------------ phones (D11)
	-- the bottom group (party, SPAWN, bar, version) grows from the screen's bottom centre, the coins from their own
	-- bottom-left corner: each part's centre moves away from that pivot by (scale - 1)
	local function layoutPhone()
		local size = screen.AbsoluteSize
		local height = switch("PhoneHeight", HudNew.PhoneHeight)
		local isPhone = size.Y > 0 and size.Y < (if type(height) == "number" then height else HudNew.PhoneHeight)
		local wanted = switch("PhoneScale", HudNew.PhoneScale)
		phone = isPhone
		phoneScale = if isPhone and type(wanted) == "number" and wanted > 0 then wanted else 1
		table.clear(phoneShift)
		if phoneScale == 1 or size.X <= 0 then
			return
		end
		local pivot = Vector2.new(size.X / 2, size.Y)
		for name, p in { Hotbar = hotbarPart, Spawn = spawnPart, Party = partyPart, Version = versionPart } :: { [string]: Part? } do
			if p ~= nil then
				local c = Vector2.new(p.Position.X.Scale * size.X + p.Position.X.Offset, p.Position.Y.Scale * size.Y + p.Position.Y.Offset)
				phoneShift[name] = (c - pivot) * (phoneScale - 1)
			end
		end
		if currencyPart ~= nil then
			local abs = currencyPart.Inst.AbsoluteSize / scaleOf(currencyPart)
			phoneShift.Currency = Vector2.new(abs.X / 2, -abs.Y / 2) * (phoneScale - 1)
		end
	end
	local function shiftOf(name: string): Vector2
		return phoneShift[name] or Vector2.zero
	end

	-- ------------------------------------------------------------------ the + follows its number (M11)
	-- (the approved preview: the +'s left edge = max(number's left + its text + 11, number's left + 62), design px)
	local rowDesignW = 255 -- a currency row's design width (the Currency section is 255 px wide at 1920 x 1080)
	if currency ~= nil and currency.Size.X.Scale > 0 then
		rowDesignW = currency.Size.X.Scale * DW
	end
	local function reflow(row: Row)
		local label = row.TextLabel
		local add = row.AddPart
		local counter = row.Counter
		if label == nil or add == nil or counter == nil then
			return
		end
		local width = label.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local ratio = math.clamp(label.TextBounds.X / width, 0, 1)
		if math.abs(ratio - row.Ratio) < 0.002 then
			return
		end
		row.Ratio = ratio
		-- in the row's scale units: the number's box (Counter; its label fills it) and the text inside it
		local box, boxW = counter.Position.X.Scale, counter.Size.X.Scale
		local left = box - boxW / 2
		local textW = ratio * boxW
		local right = if label.TextXAlignment == Enum.TextXAlignment.Left
			then left + textW
			elseif label.TextXAlignment == Enum.TextXAlignment.Right then left + boxW
			else box + textW / 2
		local addLeft = math.max(right + HudNew.AddGap / rowDesignW, left + HudNew.AddMinLeft / rowDesignW)
		local x = addLeft + add.Size.X.Scale / 2
		if math.abs(add.Position.X.Scale - x) > 1e-4 then
			add.Position = UDim2.new(x, add.Position.X.Offset, add.Position.Y.Scale, add.Position.Y.Offset)
			add.Inst.Position = add.Position
		end
	end

	-- ------------------------------------------------------------------ step
	local function sectionScale(section: string, t: number): (number, number, number)
		if cue.Kind == "Quick" then
			return Motion.quick(section, t - cue.At, reduced()), 0, 0
		elseif cue.Kind == "Exit" then
			return Motion.exit(section, t - cue.At, reduced())
		end
		return 1, 0, 0
	end
	local function opening(key: string, t: number): Motion.Pose
		if cue.Kind ~= "Open" then
			return { Scale = 1, Rotation = 0, Shown = true }
		end
		return Motion.openingPose(key, t - cue.At, reduced())
	end
	local function openingSlide(key: string, t: number): number
		if cue.Kind ~= "Open" then
			return 0
		end
		return Motion.openingSlide(key, t - cue.At, reduced())
	end

	local function step(t: number)
		local dt = if lastStep > -1e8 then math.clamp(t - lastStep, 0, 0.1) else 0
		lastStep = t
		local k = factor()
		local calm = not reduced()
		local exitAge = if cue.Kind == "Exit" then t - cue.At else nil

		-- scheduled one-shots (droplets after a landing / press)
		for index = #scheduled, 1, -1 do
			local item = scheduled[index]
			if t >= item.At then
				table.remove(scheduled, index)
				item.Run()
			end
		end

		-- ---------------- focus step-back (M13): the Equip frame is open over the lobby
		do
			local want = false
			if switch("FocusStepBack", true) ~= false and exitAge == nil and actions.Focus ~= nil then
				local ok, open = pcall(actions.Focus)
				want = ok and open == true
			end
			focusWanted = want
			if not calm then
				focus = if want then 1 else 0
			elseif want then
				focus = math.min(1, focus + dt / Motion.Focus.In)
			else
				focus = math.max(0, focus - dt / Motion.Focus.Out)
			end
		end
		local f = Motion.focusEase(focus)

		-- ---------------- SPAWN
		do
			local s, dx, dy = sectionScale("Spawn", t)
			local shift = shiftOf("Spawn")
			local h = math.min(Motion.hover(spawnHover.Hot, spawnHover.Since, spawnHover.LeftAt or t, t), 1.15)
			if not calm then
				h = 0
			end
			local pulse = if calm and f > 0 then 1 + Motion.Focus.Pulse * f * (0.5 - 0.5 * math.cos(2 * math.pi * t / Motion.Focus.PulsePeriod)) else 1
			local btnScale = s * (1 + 0.06 * h) * pulse * phoneScale
			setSize(spawnPart, btnScale, btnScale)
			setOffset(spawnPart, dx * k + shift.X, (dy - 4 * math.min(h, 1.1)) * k + shift.Y)
			local land = opening("Spawn.Blob", t)
			setScale(spawnBlobPart, land.Scale)
			setRotation(spawnBlobPart, land.Rotation)
			local ready = (spawnState == "Ready" or spawnState == "Loading" or spawnState == "Waiting") and not queued and exitAge == nil
			local settled = cue.Kind ~= "Open" or t - cue.At > (Motion.Opening["Spawn.Blob"].Delay + InkSplat.landEnd(InkSplat.Presets.Splat))
			local idle = if calm and ready and settled then 1 else 0
			local breathe = if calm and queued and exitAge == nil then Motion.queuedBreathe(t) else idle * Motion.breathe(t)
			local wob = if calm and spawnHover.Hot then Motion.wobble(t - spawnHover.Since, 0.06, 2.6, 6) else 0
			local sx, sy = 1, 1
			if calm then
				sx, sy = Motion.squash(t - spawnPressAt)
			end
			setSize(spawnBlobPart, (1 + breathe) * (1 + wob) * sx, (1 - breathe) * (1 - wob) * sy)
			for index, p in spawnBubbles do
				local pose = opening("Spawn.Bubble" .. index, t)
				setScale(p, pose.Scale)
				local under = index == 5 or index == 6
				local bobW = idle * (if under then 1 - math.clamp(h, 0, 1) else 1)
				local bx, by = Motion.bob(index, t)
				local ox, oy = bx * bobW, by * bobW
				local hangPx = 0
				if under then
					local dxs, dys = nil, nil
					if calm and ready then
						dxs, dys = Motion.dripPose(index, if spawnHover.Since > -1e8 then spawnHover.Since else nil, spawnHover.LeftAt, t)
					end
					local fx, fy = dxs or 1, dys or 1
					setSize(p, fx, fy)
					-- the top stays tucked under the jelly: the centre moves down by half the growth (screen px)
					if spawnBlob ~= nil then
						hangPx = p.Size.Y.Scale * spawnBlob.AbsoluteSize.Y * (fy - 1) / 2
					end
				elseif spawnBlob ~= nil then
					local c = spawnBlob.AbsolutePosition + spawnBlob.AbsoluteSize / 2
					local m = p.Inst.AbsolutePosition + p.Inst.AbsoluteSize / 2
					local v = m - c
					if v.Magnitude > 0 then
						v = v.Unit
						ox += v.X * 7 * h
						oy += v.Y * 7 * h
					end
				end
				setOffset(p, ox * k, oy * k + hangPx)
			end
			local sw = idle
			setOffset(spawnSwirlsPart, 2.2 * sw * math.sin(2 * math.pi * t / 5.3) * k, 1.2 * sw * math.cos(2 * math.pi * t / 4.1) * k)
			local titlePose = opening("Spawn.Title", t)
			local stamp = if calm and titleChangedAt > -1e8 then Motion.stamp((t - titleChangedAt) * InkSplat.TimeScale) else 1
			setScale(spawnTitlePart, titlePose.Scale * stamp)
			setColor(spawnTitle, mixColor(WHITE, HudNew.Yellow, math.clamp(if calm then h else (if spawnHover.Hot then 1 else 0), 0, 1)))
			-- (M8) "SPAWNING" with its dots cycling while spawning / queued
			if spawnState == "Spawning" or queued then
				local dots = if calm then 1 + math.floor(t * 3) % 3 else 3
				setTitle(HudNew.SpawningStem .. string.rep(".", dots), false)
			end
			local keyPose = opening("Spawn.Keycap", t)
			setScale(keycapPart, keyPose.Scale)
			setOffset(keycapPart, 0, 4 * Motion.keySink(t - keyPressAt) * k)
			stepBurst(spawnButton and spawnButton:FindFirstChild("InkBurst") :: any, t)
			-- falling droplets (behind the hotbar: they belong to SPAWN's layer)
			for _, d in dripLive do
				d.Visible = false
				table.insert(dripPool, d)
			end
			table.clear(dripLive)
			if calm and ready and spawnBlob ~= nil then
				for _, index in { 5, 6 } do
					local source = spawnBubbles[index]
					if source == nil then
						continue
					end
					local falls = Motion.dripFalls(index, if spawnHover.Since > -1e8 then spawnHover.Since else nil, spawnHover.LeftAt, t)
					for _, age in falls do
						local drop = table.remove(dripPool)
						if drop == nil then
							break
						end
						local fallY, alpha = Motion.dripFall(age)
						local base = source.Position
						local size = source.Size
						-- the stretched drop's tip, in the blob's scale units, then the fall
						local tipY = base.Y.Scale + size.Y.Scale * (Motion.Drip.Length - 0.5 - 0.22)
						drop.Position = UDim2.new(base.X.Scale, 0, tipY, fallY * k)
						drop.Size = UDim2.new(size.X.Scale * 0.6, 0, size.Y.Scale * 0.62 * (1 + 0.25 * math.clamp(age / 0.2, 0, 1)), 0)
						drop.ImageTransparency = 1 - alpha
						drop.ZIndex = source.Inst.ZIndex
						drop.Visible = true
						if drop.Parent ~= spawnBlob then
							drop.Parent = spawnBlob
						end
						table.insert(dripLive, drop)
					end
				end
			end
		end

		-- ---------------- hotbar
		do
			local s, dx, dy = sectionScale("Hotbar", t)
			local shift = shiftOf("Hotbar")
			setScale(hotbarPart, (if exitAge ~= nil then 1 else s) * phoneScale)
			setOffset(hotbarPart, dx * k + shift.X, (dy + Motion.Focus.Sink * f) * k + shift.Y)
			local plateLand = opening("Plate", t)
			setScale(platePart, plateLand.Scale)
			local plateDrop = if exitAge ~= nil then Motion.drop(0, exitAge, reduced()) else 0
			setOffset(platePart, 0, (openingSlide("Plate", t) + plateDrop) * k)
			local visible: { string } = {}
			local hot: Btn? = nil
			for _, b in order do
				local h = math.min(Motion.hover(b.Hover.Hot, b.Hover.Since, b.Hover.LeftAt or t, t), 1.15)
				local hc = math.clamp(h, 0, 1)
				if b.Hover.Hot then
					hot = b
				end
				local press = if calm then Motion.press(t - b.PressAt) else 1
				local grow = if calm then 1 + 0.1 * h else 1
				local bs = grow * press
				setSize(b.Part, bs, bs)
				local lift = if calm then -8 * math.min(h, 1.1) else 0
				local drop = if exitAge ~= nil then Motion.drop(b.Index, exitAge, reduced()) else 0
				setOffset(b.Part, 0, (lift + drop) * k)
				local land = opening("Btn" .. b.Name .. ".Blob", t)
				setScale(b.Blob, land.Scale)
				setRotation(b.Blob, land.Rotation)
				local wob = 0
				if calm and b.Hover.Hot then
					wob = Motion.wobble(t - b.Hover.Since, 0.07, 2.6, 6)
				end
				local voteBreath = if calm and voteShown and b.Name == "Gamemodes" then 0.02 * math.clamp((t - voteAt) / 0.6, 0, 1) * math.sin(2 * math.pi * t / 1.6) else 0
				setSize(b.Blob, (1 + wob) * (1 + voteBreath), (1 - wob) * (1 - voteBreath))
				for k2, p in b.Bubbles do
					local pose = opening("Btn" .. b.Name .. ".Bubble" .. k2, t)
					setScale(p, pose.Scale)
					local ox, oy = 0, 0
					if calm and hc > 0.001 and b.Blob ~= nil then
						local c = b.Blob.Inst.AbsolutePosition + b.Blob.Inst.AbsoluteSize / 2
						local m = p.Inst.AbsolutePosition + p.Inst.AbsoluteSize / 2
						local v = m - c
						if v.Magnitude > 0 then
							v = v.Unit
							ox, oy = v.X * 5 * h, v.Y * 5 * h
						end
						oy += 2 * hc * math.sin(2 * math.pi * t / (1.1 + 0.2 * k2) + k2)
					end
					setOffset(p, ox * k, oy * k)
				end
				local icon = opening("Btn" .. b.Name .. ".Icon", t)
				setScale(b.Icon, icon.Scale * (if calm then 1 + 0.04 * hc else 1))
				local iconAge = if cue.Kind == "Open" then (t - cue.At - Motion.Opening["Btn" .. b.Name .. ".Icon"].Delay) / InkSplat.TimeScale * 2.2 else -1
				local hop = if iconAge > 0 and iconAge < 0.35 then -8 * math.sin(math.pi * iconAge / 0.35) else 0
				setOffset(b.Icon, 0, hop * k)
				setRotation(b.Icon, if calm and b.Hover.Hot then Motion.wobble(t - b.Hover.Since, -7, 2, 5) else 0)
				local title = opening("Btn" .. b.Name .. ".Title", t)
				local titleHop = if calm and b.Name == "Gamemodes" and voteAt > -1e8 and t - voteAt < 0.4 then -14 * math.sin(math.pi * (t - voteAt) / 0.4) else 0
				setScale(b.Title, title.Scale)
				setOffset(b.Title, 0, titleHop * k)
				setColor(b.TitleInst, mixColor(WHITE, HudNew.Yellow, if calm then hc else (if b.Hover.Hot then 1 else 0)))
				-- the badge: the vote's seconds on Gamemodes while a vote runs, else its count
				local badgeScale = 1
				local badge = badges[b.Name]
				local shownCount = badge.Count
				if b.Name == "Gamemodes" and voteShown then
					shownCount = 1
					local stampS = if calm then Motion.stamp((t - voteSecondAt) * 2) else 1
					setScale(b.Count, stampS)
					badgeScale = if calm then Motion.dot(t - voteAt) else 1
				else
					local land2 = opening("Btn" .. b.Name .. ".Badge", t)
					badgeScale = land2.Scale
					if badge.ChangedAt > -1e8 and calm then
						local age = t - badge.ChangedAt
						if badge.Count == 0 then
							badgeScale *= Motion.dry(age)
							shownCount = if age < InkSplat.dryEnd() then badge.From else 0
						elseif badge.From == 0 then
							badgeScale *= Motion.dot(age)
						else
							badgeScale *= Motion.punch(age, Motion.BadgePunch)
							setScale(b.Count, Motion.stamp(age))
						end
					else
						setScale(b.Count, 1)
					end
					local nudged = nudgeAt[b.Name]
					if calm and nudged ~= nil then
						badgeScale *= Motion.punch(t - nudged, 1.16)
					end
				end
				if b.Badge ~= nil then
					local show = shownCount > 0
					if b.Badge.Inst.Visible ~= show then
						b.Badge.Inst.Visible = show
					end
					if show and badge.Count > 0 then
						table.insert(visible, b.Name)
					end
				end
				setScale(b.Badge, badgeScale)
				stepBurst(b.Burst, t)
				if calm and b.Hover.Hot and b.ShineAt < b.Hover.Since then
					b.ShineAt = b.Hover.Since
					b.Shine = shineOn(b.Body)
				end
				stepShine(b.Shine, b.ShineAt, t)
			end
			-- one badge nudge at a time
			if calm and #visible > 0 and t >= nextNudge and cue.Kind ~= "Exit" then
				nudgeIndex = nudgeIndex % #visible + 1
				nudgeAt[visible[nudgeIndex]] = t
				nextNudge = t + HudNew.NudgeEvery
			end
			-- the goo trail (M5): the hovered button's ink, stretched between the springs' ends
			if goo ~= nil then
				local enabled = switch("GooTrail", true) ~= false and calm and exitAge == nil and f < 0.5
				local target: number? = nil
				if enabled and hot ~= nil and hot.Part ~= nil then
					target = hot.Part.Position.X.Scale * BAR_W
					gooColor = HudNew.Inks[hot.Name] or gooColor
				end
				if target ~= nil and gooOn < 0.02 then
					gooLead, gooTail, gooLeadV, gooTailV = target, target, 0, 0 -- a fresh puddle starts under the button
				end
				gooTarget = target
				if target ~= nil then
					gooLead, gooLeadV = Motion.spring2(gooLead, gooLeadV, target, Motion.Goo.LeadK, Motion.Goo.LeadC, dt)
					gooTail, gooTailV = Motion.spring2(gooTail, gooTailV, target, Motion.Goo.TailK, Motion.Goo.TailC, dt)
					gooOn = math.min(1, gooOn + dt / Motion.Goo.In)
				else
					gooOn = math.max(0, gooOn - dt / Motion.Goo.Out)
				end
				local show = gooOn > 0.01
				if goo.Visible ~= show then
					goo.Visible = show
				end
				if show then
					local centre, width, height = Motion.gooShape(gooLead, gooTail)
					goo.Position = UDim2.fromScale(centre / BAR_W, GOO_Y)
					goo.Size = UDim2.fromScale(width / BAR_W, height / BAR_H)
					if gooPuddle ~= nil then
						gooPuddle.ImageColor3 = gooColor
						gooPuddle.ImageTransparency = 1 - Motion.Goo.Alpha * gooOn
					end
					if gooGloss ~= nil then
						gooGloss.ImageTransparency = 1 - Motion.Goo.GlossAlpha * gooOn
					end
				end
			end
		end

		-- ---------------- currency
		do
			local s, dx, dy = sectionScale("Currency", t)
			local shift = shiftOf("Currency")
			local away = if f > 0 then math.max(Motion.Hidden, 1 - f) else 1
			setScale(currencyPart, s * away * phoneScale)
			setOffset(currencyPart, (dx - Motion.Focus.Slide * f) * k + shift.X, dy * k + shift.Y)
			for _, name in rowOrder do
				local row = rows[name]
				local count = counting[name]
				if count ~= nil then
					local u = math.clamp((t - count.At) / COUNT_TIME, 0, 1)
					local value = if u >= 1 then count.To else math.floor(count.From + (count.To - count.From) * (1 - (1 - u) * (1 - u)) + 0.5)
					local text = ShopModel.formatCoins(value)
					if Common.labelText(row.CounterInst) ~= text then
						Common.setLabel(row.CounterInst, text)
					end
					if u >= 1 then
						counting[name] = nil
					end
				end
				local land = opening(name, t)
				local punch = if calm and row.EventAt > -1e8 then Motion.punch(t - row.EventAt - 0.1, if name == "Coins" then 1.06 else 1.04) else 1
				setScale(row.Part, land.Scale * punch)
				setOffset(row.Part, openingSlide(name, t) * k, 0)
				local iconScale = opening(name .. ".Icon", t).Scale
				if calm and name == "Gems" and row.EventAt > -1e8 then
					iconScale *= Motion.punch(t - row.EventAt, 1.22)
					local age = t - row.EventAt
					setRotation(row.Icon, if age > 0 and age < 0.6 then 14 * math.sin(age * 20) * (1 - age / 0.6) else 0)
				end
				setScale(row.Icon, iconScale)
				setSize(row.Icon, if calm and name == "Coins" and row.EventAt > -1e8 then Motion.coinFlip(t - row.EventAt) else 1, 1)
				local counterPunch = if calm and row.EventAt > -1e8 then Motion.punch(t - row.EventAt - 0.15, 1.1) else 1
				setScale(row.Counter, opening(name .. ".Counter", t).Scale * counterPunch)
				local h = math.min(Motion.hover(row.Hover.Hot, row.Hover.Since, row.Hover.LeftAt or t, t), 1.15)
				local addLand = opening(name .. ".Add", t).Scale
				local press = if calm then Motion.press(t - row.PressAt) else 1
				local addScale = addLand * (if calm then 1 + 0.12 * h else 1) * press
				setSize(row.AddPart, addScale, addScale)
				local turn = 0
				if calm and row.Hover.Hot then
					local u = math.clamp((t - row.Hover.Since) / 0.3, 0, 1)
					turn = 90 * (1 + 2.7 * (u - 1) ^ 3 + 1.7 * (u - 1) ^ 2)
				end
				setRotation(row.AddIcon, turn)
				reflow(row)
			end
			-- "+N" floaters
			for index = #floaters, 1, -1 do
				local fl = floaters[index]
				local age = t - fl.At
				local rise, alpha = Motion.floatUp(age)
				if age >= 1.3 or fl.Label.Parent == nil then
					fl.Label:Destroy()
					table.remove(floaters, index)
					continue
				end
				local add = fl.Row.AddPart
				local x = if add ~= nil then add.Position.X.Scale + add.Size.X.Scale * 0.5 + 0.02 else 1
				fl.Label.Position = UDim2.new(x + 0.25, 0, 0.5, rise * k)
				fl.Label.TextTransparency = 1 - alpha
				local stroke = fl.Label:FindFirstChildOfClass("UIStroke")
				if stroke ~= nil then
					stroke.Transparency = 1 - alpha
				end
			end
		end

		-- ---------------- party
		do
			local s = 1
			if cue.Kind == "Quick" then
				s = Motion.quick("Party", t - cue.At, reduced())
			elseif cue.Kind == "Exit" then
				s = (Motion.exit("Party", t - cue.At, reduced()))
			end
			local away = if f > 0 then math.max(Motion.Hidden, (1 - Motion.Focus.Shrink * f) * (1 - f)) else 1
			local shift = shiftOf("Party")
			setScale(partyPart, s * away * phoneScale)
			setOffset(partyPart, shift.X, shift.Y)
			setScale(mePart, opening("Party.Me", t).Scale)
			local h = math.min(Motion.hover(inviteHover.Hot, inviteHover.Since, inviteHover.LeftAt or t, t), 1.15)
			local press = if calm then Motion.press(t - invitePressAt) else 1
			local land = opening("Party.Invite", t).Scale
			local grow = if calm then 1 + 0.08 * h else 1
			setSize(invitePart, land * grow * press, land * grow * press)
		end

		-- ---------------- version line
		do
			local s = opening("Version", t).Scale
			if cue.Kind == "Quick" then
				s = Motion.quick("Version", t - cue.At, reduced())
			elseif cue.Kind == "Exit" then
				s = (Motion.exit("Version", t - cue.At, reduced()))
			end
			local away = if f > 0 then math.max(Motion.Hidden, (1 - Motion.Focus.Shrink * f) * (1 - f)) else 1
			local shift = shiftOf("Version")
			setScale(versionPart, s * away * phoneScale)
			setOffset(versionPart, shift.X, shift.Y)
			if t - pingAt >= 1 and versionLabel ~= nil and versionLabel:IsA("TextLabel") then
				pingAt = t
				local player = Players.LocalPlayer
				if player ~= nil and RunService:IsRunning() then
					local ok, value = pcall(function(): number
						return player:GetNetworkPing() * 1000
					end)
					if ok and type(value) == "number" then
						ping = value
					end
				end
				local text = versionText()
				if versionLabel.Text ~= text then
					versionLabel.Text = text
				end
			end
		end

		-- ---------------- scrim (halves while focused)
		if scrimGradient ~= nil and scrimBase ~= nil then
			local strength = lerp(1, Motion.Focus.Scrim, f)
			if math.abs(strength - scrimLast) > 1e-3 then
				scrimLast = strength
				local points = {}
				for _, point in (scrimBase :: NumberSequence).Keypoints do
					table.insert(points, NumberSequenceKeypoint.new(point.Time, 1 - (1 - point.Value) * strength, point.Envelope))
				end
				scrimGradient.Transparency = NumberSequence.new(points)
			end
		end

		-- ---------------- gear
		do
			local s = 1
			if cue.Kind == "Open" then
				s = opening("Gear", t).Scale
			elseif cue.Kind == "Quick" then
				s = Motion.quick("Gear", t - cue.At, reduced())
			elseif cue.Kind == "Exit" then
				s = (Motion.exit("Gear", t - cue.At, reduced()))
			end
			setSize(gearPart, s, s)
		end

		spray:Step(t)
	end

	local function running(): boolean
		return gui.Enabled and gui.Parent ~= nil and gui:IsDescendantOf(game)
	end
	if RunService:IsRunning() then
		table.insert(connections, RunService.RenderStepped:Connect(function()
			if running() then
				step(now())
			end
		end))
	end
	table.insert(connections, screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		task.defer(layoutPhone)
	end))
	layoutPhone()

	-- ------------------------------------------------------------------ binder
	local self: any = {}
	self.Gui = gui
	self.Spawn = spawnButton
	self.Vote = buttons.Gamemodes.Button
	self.CanQueue = true -- (InputRouting) F / gamepad X are taken between rounds: the press waits for the next one
	self.Design = HudNew.Design

	function self.SetSpawn(_self: any, state: string, enabled: boolean, prompt: string)
		spawnState = state
		spawnEnabled = enabled
		spawnPrompt = prompt
		local key = keyOfPrompt(prompt)
		if keyLabel ~= nil and key ~= nil and keyLabel.Text ~= key then
			keyLabel.Text = key
		end
		if keycap ~= nil then
			local show = gui:GetAttribute("SpawnKeycap") == true and key ~= nil and state ~= "Spawning" and not queued
			if keycap.Visible ~= show then
				keycap.Visible = show
			end
		end
		if state == "Spawning" then
			queued = false
			setTitle(HudNew.SpawningTitle)
		elseif queued then
			if enabled and state == "Ready" then
				task.defer(function()
					if queued then
						deployNow()
					end
				end)
			end
			setTitle(HudNew.SpawningTitle)
		else
			setTitle(HudNew.SpawnTitle)
		end
		setShine(if state == "Spawning" then nil elseif queued then "Queued" else "Rest")
		if spawnButton ~= nil then
			spawnButton:SetAttribute("SpawnState", state)
			spawnButton:SetAttribute("SpawnQueued", queued)
		end
	end

	function self.SetVote(_self: any, shown: boolean, text: string?)
		local b = buttons.Gamemodes
		if shown ~= voteShown then
			voteShown = shown
			Common.setLabel(b.TitleInst, if shown then HudNew.VoteTitle else gamemodesRestTitle)
			if shown then
				voteAt = now()
			else
				voteAt = -1e9
				if b.CountInst ~= nil and badges.Gamemodes.Count > 0 then
					Common.setLabel(b.CountInst, tostring(badges.Gamemodes.Count))
				end
				if GuiService.SelectedObject == b.Button and spawnButton ~= nil then
					UiFx.Select(spawnButton)
				end
			end
			relink()
		end
		voteText = text
		if shown and text ~= nil then
			local seconds = string.match(text, "%d+") or text
			if seconds ~= voteSeconds then
				voteSeconds = seconds
				voteSecondAt = now()
				Common.setLabel(b.CountInst, seconds)
			end
		end
	end

	-- the counters: a change while the lobby shows counts up / down (0.6 s); gaining coins flips the coin, throws a
	-- gold ring and floats "+N" (M11)
	local shownValues: { [string]: number } = {}
	local function countTo(name: string, from: number, value: number)
		local row = rows[name]
		local counter = row and row.CounterInst
		if counter == nil then
			return
		end
		counting[name] = { From = from, To = value, At = now() }
		Common.setLabel(counter, ShopModel.formatCoins(from))
	end
	function self.SetCurrency(_self: any, coins: number, gems: number?)
		local values: { [string]: number } = { Coins = coins, Gems = gems or 0 }
		for _, name in rowOrder do
			local row = rows[name]
			local counter = row.CounterInst
			if counter == nil then
				continue
			end
			local value = math.floor(math.max(0, values[name] or 0) + 0.5)
			local from = shownValues[name]
			if from == value then
				continue
			end
			shownValues[name] = value
			counting[name] = nil
			if from == nil or not gui.Enabled or reduced() then
				Common.setLabel(counter, ShopModel.formatCoins(value))
				continue
			end
			if value > from then
				row.EventAt = now()
				floatGain(row, value - from)
				later(0.1, function()
					splash(row.Icon and row.Icon.Inst, 34, HudNew.Inks[name], 7, { Size = { 7, 13 }, Distance = { 0.4, 1.1 } })
				end)
			end
			countTo(name, from, value)
		end
	end

	function self.SetHints(_self: any, settingsKey: string)
		if settingsHint ~= nil then
			settingsHint.Text = settingsKey
			settingsHint.Visible = settingsKey ~= ""
		end
	end

	function self.Notice(_self: any, text: string?, kind: string?)
		notice:Show(text, kind)
	end

	-- badges: Shop = new bundles (LobbyController), Inventory = crates + new consumables, Loadout = items gained since
	-- Loadout was last opened (SetOwned); real counts only (D12)
	function self.SetBadge(_self: any, name: string, count: number)
		setBadge(name, count)
	end

	-- (2026-10-13, Weapons screen) a red "!" on a button (Loadout: an affordable gun, a new skin or passive) while its
	-- badge counts nothing
	function self.SetAlert(_self: any, name: string, on: boolean)
		if (gui:GetAttribute("BadgeAlert" .. name) == true) == on then
			return
		end
		gui:SetAttribute("BadgeAlert" .. name, on)
		local badge = badges[name]
		if badge ~= nil then
			local raw = (badge :: any).Raw
			setBadge(name, if type(raw) == "number" then raw elseif (badge :: any).Alert then 0 else badge.Count)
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
		ownedNow = flat
		if ownedBaseline == nil then
			ownedBaseline = table.clone(flat)
		end
		local fresh = 0
		for key in flat do
			if not (ownedBaseline :: { [string]: boolean })[key] then
				fresh += 1
			end
		end
		setBadge("Loadout", fresh)
	end

	-- (D4) no Players list in this design: kept for the interface (specs), nothing shows it
	function self.SetRoster(_self: any, entries: { RosterEntry })
		roster = entries
	end

	function self.PlayIntro(_self: any)
		local t = now()
		queued = false
		if fullNext then
			fullNext = false
			cue = { Kind = "Open", At = t }
			if not reduced() then
				local hit = InkSplat.Presets.Splat.Hit * InkSplat.TimeScale
				for _, b in order do
					local b0 = Motion.ButtonStart[b.Name]
					later(b0, function()
						b.Burst = burstOn(b.Button, b.Blob, Vector2.new(1.55, 1.85), HudNew.Inks[b.Name], 2)
					end)
					later(b0 + hit, function()
						splash(b.Blob and b.Blob.Inst, 56, HudNew.Inks[b.Name], 6, { Size = { 8, 16 }, Distance = { 0.2, 0.6 } })
					end)
					if badges[b.Name].Count > 0 then
						later(b0 + 0.62 + InkSplat.Presets.Dot.Hit * InkSplat.TimeScale, function()
							splash(b.Badge and b.Badge.Inst, 14, HudNew.Inks.Badge, 3, { Size = { 5, 9 }, Distance = { 0.3, 0.9 } })
						end)
					end
				end
				local s0 = Motion.Opening["Spawn.Blob"].Delay
				later(s0, function()
					burstOn(spawnButton, spawnBlobPart, Vector2.new(1.15, 2.6), HudNew.Inks.Spawn, 3)
				end)
				later(s0 + hit, function()
					splash(spawnBlob, 150, HudNew.Inks.Spawn, 8, { Size = { 12, 22 }, Squash = 0.5, Distance = { 0.15, 0.45 } })
				end)
				-- (M1) the numbers count up as their rows land
				for _, name in rowOrder do
					local value = shownValues[name]
					if value ~= nil and value > 0 then
						Common.setLabel(rows[name].CounterInst, ShopModel.formatCoins(0))
						later(Motion.Opening[name].Delay + Motion.CountFrom, function()
							if shownValues[name] == value then
								countTo(name, 0, value)
							end
						end)
					end
				end
			end
		else
			cue = { Kind = "Quick", At = t }
		end
		nextNudge = t + 4
		step(t)
	end

	function self.PlayExit(_self: any)
		fullNext = true
		cue = { Kind = "Exit", At = now() }
		setShine(nil)
		step(now())
	end

	-- back in the idle lobby after a deploy that was taken back: everything comes home
	function self.EnsureRest(_self: any)
		if cue.Kind == "Exit" and (reduced() or now() - cue.At > Motion.exitEnd()) then
			self:PlayIntro()
		end
	end

	function self.GetDefault(_self: any): GuiObject?
		if voteShown and buttons.Gamemodes.Button ~= nil then
			return buttons.Gamemodes.Button
		end
		return spawnButton
	end

	function self.Step(_self: any, t: number)
		step(t)
	end

	function self.Inspect(_self: any): { [string]: any }
		local badgeInfo: { [string]: number } = {}
		for name, badge in badges do
			badgeInfo[name] = badge.Count
		end
		local money: { [string]: string? } = {}
		local addX: { [string]: number } = {}
		for name, row in rows do
			money[name] = Common.labelText(row.CounterInst)
			if row.AddPart ~= nil then
				addX[name] = row.AddPart.Position.X.Scale
			end
		end
		local key = if spawnPrompt ~= nil then keyOfPrompt(spawnPrompt) else nil
		local soonInfo = SoonBubble.Inspect()
		return {
			Layout = HudNew.Design,
			Design = HudNew.Design,
			-- the prompt the lobby gave SPAWN (the key cap itself stays hidden unless gui SpawnKeycap, D10)
			Prompt = if key ~= nil and spawnState ~= "Spawning" and not queued then "Press " .. key else nil,
			Keycap = keycap ~= nil and keycap.Visible,
			SpawnState = spawnState,
			SpawnEnabled = spawnEnabled,
			SpawnQueued = queued,
			SpawnTitle = Common.labelText(spawnTitle),
			SpawnShine = spawnShine ~= nil,
			SpawnShineMode = spawnShineMode,
			Badges = badgeInfo,
			Rows = {},
			Roster = #roster,
			Phone = phone,
			PhoneScale = phoneScale,
			Currency = money,
			AddX = addX,
			Settings = settings ~= nil,
			Notice = notice.Label.Text,
			Cue = cue.Kind,
			Vote = { Shown = voteShown, Text = voteText, Title = Common.labelText(buttons.Gamemodes.TitleInst) },
			Goo = { On = gooOn, Visible = goo ~= nil and goo.Visible, Lead = gooLead, Tail = gooTail, Target = gooTarget, Color = gooColor },
			Focus = { Value = focus, Wanted = focusWanted },
			Party = {
				Headshot = if headshot ~= nil and headshot:IsA("ImageLabel") then headshot.Image else nil,
				Invite = inviteButton ~= nil,
			},
			Version = if versionLabel ~= nil and versionLabel:IsA("TextLabel") then versionLabel.Text else nil,
			VersionStyle = versionStyle,
			LoadoutTitle = Common.labelText(buttons.Loadout.TitleInst),
			Soon = soonInfo.Live,
			LastStep = lastStep,
		}
	end

	function self.Destroy(_self: any)
		setShine(nil)
		for _, shine in addShines do
			shine:Destroy()
		end
		table.clear(addShines)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		table.clear(counting)
		for _, fl in floaters do
			fl.Label:Destroy()
		end
		table.clear(floaters)
		for _, button in { rows.Coins.Add, rows.Gems.Add, inviteButton } :: { GuiObject? } do
			if button ~= nil then
				SoonBubble.clear(button)
			end
		end
		spray:Destroy()
		for _, d in dripPool do
			d:Destroy()
		end
		for _, d in dripLive do
			d:Destroy()
		end
		if goo ~= nil then
			goo:Destroy()
		end
		notice:Destroy()
	end

	return self
end

return HudNew
