--!strict
--[[
	LobbyScreen.Hud (2026-10-12) — the binder of the LobyHUD lobby screen (Figma "Splatoon UI" › Gameplay HUD › LobyHUD,
	708:146; imported as Drafts.LobbyHUDScreen, live as LobbyScreen since 2026-10-12). LobbyScreen.new hands a screen
	with Screen.Hotbar to it; Group 367 / 315 screens keep the older binder. Same Binder interface as LobbyScreen.

	The look and motion are reference/lobby_hud_motion/PLAN.md (every recommendation, plus two of your calls:
	SPAWN's drops drip while it's hovered, and SPAWN is never "unavailable"):
	  Screen.SpawnBtn      SPAWN. Title SPAWN, SPAWNING... once pressed. A key cap (F / X, none on touch) on its
	                       top-right. Between rounds (results, the vote, the next map loading) a press is QUEUED: the
	                       title says SPAWNING... and it deploys as soon as the next round lets it. At rest it breathes,
	                       its bubbles float and a shine passes every 2 s; hovered / selected, the two drops under it
	                       drip the whole time (Motion.Drip).
	  Screen.Hotbar        LoadoutBtn -> Loadouts, ShopBtn -> Shop, InventoryBtn -> Inventory (2026-10-13, the Inventory
	                       build: InventoryController; its badge = unopened crates + new consumables), PassBtn -> "coming soon",
	                       GamemodesBtn -> "coming soon", or the map vote while one runs (title Vote, its badge counts
	                       the seconds). Hovered / selected: the button lifts and grows, its jelly wobbles, its bubbles
	                       drift out, its title turns yellow, one shine crosses it. Badges count real things
	                       (SetBadge / SetOwned: Shop = new bundles, Loadout = items gained since Loadout was last
	                       opened) and hide at 0.
	  Screen.Currency      Gems (0: the game has none yet) / Coins counters; + buttons -> "coming soon". Coins
	                       count up (0.6 s); gaining coins spins the coin, punches the bar and drops gold.
	  Screen.Players       everyone in the server, most wins first (Player attribute Wins), you in yellow; rows
	                       slide when the order changes. Phones (screen under 500 px tall): x1.45, top 3 + you.
	  Screen.Scrim         a soft dark fade under the bottom row (template part).
	  Screen.LobbySettingsBtn  the settings gear, left of the Players list (template part); key hint K under it.
	Opening (PlayIntro): the full ink-splat opening when you arrive and after a match (Motion.Opening, ~2.2 s);
	back from a menu, a quick pop. PlayExit (SPAWN pressed): the HUD dries away. Reduced motion: no motion at all
	(the yellow selected title and the key hint stay).
	Runtime: one RenderStepped loop while the screen is enabled (Step(now) for specs), sizes / positions / UIScales
	written only when they change; droplets on an InkSplat Spray layer; bursts and shines made on first use.
	options.Players = false: no Players-service watcher (specs feed SetRoster).
	Owner: the Lobby HUD build (2026-10-12), reference/lobby_hud_live.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Common = require(script.Parent.Parent.Parent.Common)
local ShopModel = require(script.Parent.Parent.Parent.ShopModel)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local Motion = require(script.Motion)

local Hud = {}

Hud.Motion = Motion
Hud.SpawnTitle = "SPAWN"
Hud.SpawningTitle = "SPAWNING..."
Hud.VoteTitle = "Vote"
Hud.SoonButtons = table.freeze({ Gamemodes = "Game modes", Pass = "Pass" } :: { [string]: string }) -- (2026-10-13) Inventory is live
Hud.SoonCurrency = table.freeze({ Gems = "Gems", Coins = "Buying coins" } :: { [string]: string })
Hud.Yellow = Color3.fromRGB(255, 226, 64)
Hud.Inks = table.freeze({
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
Hud.MaxRows = 6
Hud.PhoneRows = 4
Hud.PhoneHeight = 500 -- px: a shorter screen is a phone (bigger list, fewer rows)
Hud.PhoneScale = 1.45
Hud.NudgeEvery = 6 -- s between badge nudges (one badge at a time)
Hud.AddShineEvery = 8 -- s between + button shines (the coin one 4 s after the gem one)
-- (as the Group 367 binder) SPAWN's shine: a 0.8 s pass every 2 s while SPAWN can be pressed
Hud.SpawnShine = table.freeze({ Period = 2, Sweep = 0.8, Easing = Enum.EasingStyle.Linear, Width = 0.2, Strength = 1, Rotation = 20 })
Hud.Attribute = "LobbyRuntime"

local DW, DH = 1920, 1080
local WINS = (Keys.PlayerAttributes :: any).Wins or "Wins" -- DataService mirrors each profile's Stats.Wins
local COUNT_TIME = 0.6
local SCALE_NAME = "LobbyMotion"
local WHITE = Color3.new(1, 1, 1)
local NOTICE_POSITION = UDim2.fromScale(0.5, 712 / DH) -- above SPAWN
local NOTICE_SIZE = UDim2.fromScale(0.5, 0.04)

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

function Hud.new(gui: ScreenGui, actions: any, closeArt: GuiButton?, options: { Players: boolean? }?): any
	local opts = options or {}
	local screen = gui:WaitForChild("Screen", 5) :: GuiObject
	local function find(path: string): any
		return Common.find(gui, "Screen." .. path)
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
				made:SetAttribute(Hud.Attribute, true)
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

	-- hotbar
	local hotbar = find("Hotbar")
	local hotbarPart = track(hotbar, true)
	local platePart = track(find("Hotbar.Plate"), true)
	type Btn = {
		Name: string,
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
		Soon: boolean,
		Burst: ImageLabel?,
		BurstAt: number,
		Shine: ImageLabel?,
		ShineAt: number,
	}
	local buttons: { [string]: Btn } = {}
	local order: { Btn } = {}
	for _, name in Motion.Buttons do
		local path = "Hotbar.Categories." .. name .. "Btn"
		local inst = find(path)
		local b: Btn = {
			Name = name,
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
			Soon = Hud.SoonButtons[name] ~= nil,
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

	-- currency
	type Row = { Name: string, Part: Part?, Icon: Part?, Counter: Part?, CounterInst: Instance?, Add: GuiButton?, AddPart: Part?, AddIcon: Part?, Outline: UIStroke?, Hover: Hover, PressAt: number }
	local currencyPart = track(find("Currency"), true)
	local rows: { [string]: Row } = {}
	for _, name in { "Gems", "Coins" } do
		local add = find("Currency." .. name .. ".AddBtn")
		local outline = find("Currency." .. name .. ".Bar.Outline")
		rows[name] = {
			Name = name,
			Part = track(find("Currency." .. name), true),
			Icon = track(find("Currency." .. name .. ".Icon"), true),
			Counter = track(find("Currency." .. name .. ".Counter"), true),
			CounterInst = find("Currency." .. name .. ".Counter"),
			Add = if add ~= nil and add:IsA("GuiButton") then add else nil,
			AddPart = track(add, false),
			AddIcon = track(find("Currency." .. name .. ".AddBtn.Icon"), false),
			Outline = if outline ~= nil then outline:FindFirstChildOfClass("UIStroke") else nil,
			Hover = { Hot = false, Since = -1e9, LeftAt = -1e9 },
			PressAt = -1e9,
		}
	end

	-- players
	local playersFrame = find("Players")
	local playersPart = track(playersFrame, true)
	local headingPart = track(find("Players.Heading"), true)
	local trophyPart = track(find("Players.Heading.Trophy"), true)
	type RowSlot = {
		Inst: GuiObject,
		Part: Part,
		Name: Instance?,
		Score: Instance?,
		Stroke: UIStroke?,
		Key: string?,
		Slot: number,
		SlotFrom: number,
		SlotAt: number,
		JoinAt: number,
		LeaveAt: number,
		ScoreAt: number,
		Wins: number,
		You: boolean,
	}
	local rowSlots: { RowSlot } = {}
	local slotY: { UDim2 } = {}
	for k = 1, Hud.MaxRows do
		local inst = find("Players.Row" .. k)
		if inst == nil then
			break
		end
		local part = track(inst, true) :: Part
		slotY[k] = inst.Position
		local plate = inst:FindFirstChild("Plate")
		local stroke: UIStroke? = nil
		if plate ~= nil then
			local made = Instance.new("UIStroke")
			made.Name = "YouRing"
			made.Color = WHITE
			made.Thickness = 2
			made.Transparency = 0.15
			made.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			made.Enabled = false
			made:SetAttribute("BaseThickness", 2)
			made:SetAttribute(Hud.Attribute, true)
			made.Parent = plate
			stroke = made
		end
		inst.Visible = false
		table.insert(rowSlots, {
			Inst = inst,
			Part = part,
			Name = inst:FindFirstChild("PlayerName"),
			Score = inst:FindFirstChild("Score"),
			Stroke = stroke,
			Key = nil,
			Slot = k - 1,
			SlotFrom = k - 1,
			SlotAt = -1e9,
			JoinAt = -1e9,
			LeaveAt = -1e9,
			ScoreAt = -1e9,
			Wins = 0,
			You = false,
		})
	end

	-- the settings gear (template part since 2026-10-12; a clone of the close art otherwise, as before)
	local settings: GuiButton? = find("LobbySettingsBtn")
	if settings == nil and closeArt ~= nil then
		local made = closeArt:Clone()
		local icon = made:FindFirstChild("Icon")
		if icon ~= nil and icon:IsA("GuiObject") then
			icon.Visible = false
		end
		made.Name = "LobbySettingsBtn"
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = UDim2.fromScale(1428 / DW, 110 / DH)
		made:SetAttribute(Hud.Attribute, true)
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
		badges[name] = { Count = 0, From = 0, ChangedAt = -1e9, Alert = false, Raw = 0 } :: any -- (2026-10-13) as setBadge keeps it
	end
	local nudgeAt: { [string]: number } = {}
	local nextNudge = 0
	local nudgeIndex = 0
	local ownedBaseline: { [string]: boolean }? = nil
	local ownedNow: { [string]: boolean } = {}
	local coinEventAt = -1e9
	local phone = false
	local maxRows = Hud.MaxRows
	local roster: { RosterEntry } = {}
	local rosterDirty = true
	local scheduled: { { At: number, Run: () -> () } } = {}
	local dripPool: { ImageLabel } = {}
	local dripLive: { ImageLabel } = {}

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
		spray:Launch(now(), centre, radius * factor(), color, o)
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
			made:SetAttribute(Hud.Attribute, true)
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
		overlay:SetAttribute(Hud.Attribute, true)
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
	local dropArt: { [number]: ImageLabel } = {}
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
				copy:SetAttribute(Hud.Attribute, true)
				copy:SetAttribute("Bubble", k)
				copy.Visible = false
				table.insert(dripPool, copy)
			end
			dropArt[k] = source.Inst :: any
		end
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
				splash(b.Badge and b.Badge.Inst, 14, Hud.Inks.Badge, 3, { Size = { 5, 9 }, Distance = { 0.3, 0.9 } })
			end)
		end
	end

	local function loadoutSeen()
		ownedBaseline = table.clone(ownedNow)
		setBadge("Loadout", 0)
	end

	local function pressButton(b: Btn)
		b.PressAt = now()
		if not reduced() then
			b.Burst = burstOn(b.Button, b.Blob, Vector2.new(1.55, 1.85), Hud.Inks[b.Name], 2)
			later(0.1, function()
				splash(b.Blob and b.Blob.Inst, 55, Hud.Inks[b.Name], 5, { Size = { 8, 15 } })
			end)
		end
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
		actions.Open("Inventory") -- (2026-10-13, Inventory build; reference/inventory)
	end)
	for _, name in { "Pass" } do
		local b = buttons[name]
		bind(b.Button, b.Hover, nil, function()
			pressButton(b)
			if b.Button ~= nil then
				actions.Soon(b.Button, Hud.SoonButtons[name])
			end
		end)
	end
	bind(buttons.Gamemodes.Button, buttons.Gamemodes.Hover, nil, function()
		local b = buttons.Gamemodes
		pressButton(b)
		if voteShown then
			local vote = actions.Vote
			if vote ~= nil then
				vote()
			end
		elseif b.Button ~= nil then
			actions.Soon(b.Button, Hud.SoonButtons.Gamemodes)
		end
	end)
	for _, row in rows do
		bind(row.Add, row.Hover, nil, function()
			row.PressAt = now()
			later(0.05, function()
				splash(row.Add, 26, Hud.Inks[row.Name], 4, { Size = { 6, 11 } })
			end)
			if row.Add ~= nil then
				actions.Soon(row.Add, Hud.SoonCurrency[row.Name])
			end
		end)
	end

	local function setTitle(text: string)
		if Common.labelText(spawnTitle) ~= text then
			Common.setLabel(spawnTitle, text)
			titleChangedAt = now()
		end
	end
	local spawnShine: any = nil
	local function setShine(on: boolean)
		on = on and not reduced()
		if on and spawnShine == nil then
			local mask = if spawnBody ~= nil then spawnBody:GetAttribute("ShineMask") else nil
			if spawnBody ~= nil and spawnBody:IsA("ImageLabel") and type(mask) == "string" and mask ~= "" then
				local o = table.clone(Hud.SpawnShine) :: any
				o.Mask = mask
				spawnShine = UiFx.Shine(spawnBody, o)
			end
		elseif not on and spawnShine ~= nil then
			spawnShine:Destroy()
			spawnShine = nil
		end
	end

	local function deployNow()
		queued = false
		spawnPressAt = now()
		keyPressAt = now()
		if not reduced() then
			burstOn(spawnButton, spawnBlobPart, Vector2.new(1.15, 2.6), Hud.Inks.Spawn, 1)
			later(0.12, function()
				splash(spawnBlob, 160, Hud.Inks.Spawn, 10, { Size = { 14, 26 }, Squash = 0.55, Distance = { 0.2, 0.6 } })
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
			if spawnEnabled and spawnState == "Ready" then
				deployNow()
			elseif spawnState == "Loading" or spawnState == "Waiting" or (spawnState == "Ready" and not spawnEnabled) then
				-- (your call, 2026-10-12: a player can always join) between rounds the press waits for the next one
				queued = true
				spawnPressAt = now()
				keyPressAt = now()
				setTitle(Hud.SpawningTitle)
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
	-- clear of Roblox's top bar on every screen: the gear and the Players list are the top elements
	local fit = Common.fitScreenTopbar(gui, { "Screen.LobbySettingsBtn", "Screen.Players" })
	if fit ~= nil then
		table.insert(connections, fit)
	end

	-- add-button shines (a white band over each + button's gloss, 8 s apart, the coin one 4 s later)
	local addShines: { any } = {}
	local function startAddShines()
		if reduced() or #addShines > 0 then
			return
		end
		for index, name in { "Gems", "Coins" } do
			local gloss = find("Currency." .. name .. ".AddBtn.Shine")
			if gloss ~= nil and gloss:IsA("ImageLabel") then
				task.delay(2 + (index - 1) * Hud.AddShineEvery / 2, function()
					if gloss.Parent ~= nil and #addShines < 2 then
						table.insert(addShines, UiFx.Shine(gloss, { Period = Hud.AddShineEvery, Sweep = 0.6, Width = 0.2, Strength = 0.85, Rotation = 20 }))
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
		for _, name in { "Gems", "Coins" } do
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
		if spawnButton ~= nil then
			(spawnButton :: any).NextSelectionDown = middle;
			(spawnButton :: any).NextSelectionUp = settings;
			(spawnButton :: any).NextSelectionLeft = adds[1]
		end
		if row[1] ~= nil then
			(row[1] :: any).NextSelectionLeft = adds[#adds]
		end
		for _, add in adds do
			(add :: any).NextSelectionRight = row[1] or spawnButton
		end
		if settings ~= nil then
			(settings :: any).NextSelectionDown = spawnButton
		end
	end
	relink()

	-- ------------------------------------------------------------------ players
	local function setRoster(entries: { RosterEntry })
		roster = entries
		rosterDirty = true
	end
	local joinOrder: { [Player]: number } = {}
	local joinCount = 0
	local function readPlayers()
		local list: { RosterEntry } = {}
		local me = Players.LocalPlayer
		for _, player in Players:GetPlayers() do
			if joinOrder[player] == nil then
				joinCount += 1
				joinOrder[player] = joinCount
			end
			local wins = player:GetAttribute(WINS)
			table.insert(list, {
				Key = tostring(player.UserId),
				Name = if player.DisplayName ~= "" then player.DisplayName else player.Name,
				Wins = if type(wins) == "number" then wins else 0,
				You = player == me,
				Order = joinOrder[player],
			})
		end
		setRoster(list)
	end
	local watched: { [Player]: RBXScriptConnection } = {}
	local function watch(player: Player)
		if watched[player] == nil then
			watched[player] = player:GetAttributeChangedSignal(WINS):Connect(readPlayers)
		end
	end
	if opts.Players ~= false then
		for _, player in Players:GetPlayers() do
			watch(player)
		end
		table.insert(connections, Players.PlayerAdded:Connect(function(player: Player)
			watch(player)
			readPlayers()
		end))
		table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
			local c = watched[player]
			if c ~= nil then
				c:Disconnect()
				watched[player] = nil
			end
			joinOrder[player] = nil
			task.defer(readPlayers)
		end))
		readPlayers()
	end

	local function displayedSlot(r: RowSlot, t: number): number
		if r.SlotAt < -1e8 then
			return r.Slot
		end
		return Motion.slot(r.SlotFrom, r.Slot, t - r.SlotAt)
	end

	local function placeRoster(t: number)
		rosterDirty = false
		local sorted = table.clone(roster)
		table.sort(sorted, function(a: RosterEntry, b: RosterEntry): boolean
			if a.Wins ~= b.Wins then
				return a.Wins > b.Wins
			end
			return a.Order < b.Order
		end)
		local shown: { RosterEntry } = {}
		for i = 1, math.min(#sorted, maxRows) do
			shown[i] = sorted[i]
		end
		-- you always have a row: the last one when you're further down
		local youIn = false
		for _, e in shown do
			if e.You then
				youIn = true
			end
		end
		if not youIn then
			for _, e in sorted do
				if e.You and #shown > 0 then
					shown[#shown] = e
				end
			end
		end
		local wanted: { [string]: { Entry: RosterEntry, Slot: number } } = {}
		for i, e in shown do
			wanted[e.Key] = { Entry = e, Slot = i - 1 }
		end
		-- rows whose player went away (or out of the shown rows) dry out
		for _, r in rowSlots do
			if r.Key ~= nil and wanted[r.Key] == nil and r.LeaveAt < -1e8 then
				r.LeaveAt = t
			end
		end
		for key, w in wanted do
			local row: RowSlot? = nil
			for _, r in rowSlots do
				if r.Key == key and r.LeaveAt < -1e8 then
					row = r
				end
			end
			if row == nil then
				for _, r in rowSlots do
					if r.Key == nil then
						row = r
						break
					end
				end
				if row == nil then
					continue
				end
				local fresh = row :: RowSlot
				fresh.Key = key
				fresh.Slot = w.Slot
				fresh.SlotFrom = w.Slot
				fresh.SlotAt = -1e9
				fresh.JoinAt = if cue.Kind == "Open" and t - cue.At < Motion.openingEnd() then -1e9 else t
				fresh.LeaveAt = -1e9
				fresh.ScoreAt = -1e9
				fresh.Wins = w.Entry.Wins
				fresh.Inst.Visible = true
			else
				local r = row :: RowSlot
				if r.Slot ~= w.Slot then
					r.SlotFrom = displayedSlot(r, t)
					r.Slot = w.Slot
					r.SlotAt = t
				end
				if r.Wins ~= w.Entry.Wins then
					r.Wins = w.Entry.Wins
					r.ScoreAt = t
				end
			end
			local r = row :: RowSlot
			r.You = w.Entry.You
			Common.setLabel(r.Name, w.Entry.Name)
			Common.setLabel(r.Score, tostring(w.Entry.Wins))
			setColor(r.Name, if r.You then Hud.Yellow else WHITE)
			setColor(r.Score, if r.You then Hud.Yellow else WHITE)
			if r.Stroke ~= nil then
				r.Stroke.Enabled = r.You
			end
		end
	end

	-- phones: a bigger list with fewer rows, its top edge kept where it was (under Roblox's top bar)
	local playersOffset = 0
	local function layoutPhone()
		local size = gui.AbsoluteSize
		local isPhone = size.Y > 0 and size.Y < Hud.PhoneHeight
		if isPhone ~= phone then
			phone = isPhone
			maxRows = if phone then Hud.PhoneRows else Hud.MaxRows
			rosterDirty = true
		end
		if playersFrame ~= nil and playersPart ~= nil then
			local scale = if phone then Hud.PhoneScale else 1
			-- the list's centre moves down by the part of its growth above it (its top stays)
			local height = playersFrame.AbsoluteSize.Y / math.max((playersPart.Scale :: UIScale).Scale, 0.001)
			playersOffset = if phone then math.ceil((scale - 1) * height / 2) else 0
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

	local lastStep = -1e9
	local function step(t: number)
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

		-- ---------------- SPAWN
		do
			local s, dx, dy = sectionScale("Spawn", t)
			local h = math.min(Motion.hover(spawnHover.Hot, spawnHover.Since, spawnHover.LeftAt or t, t), 1.15)
			if not calm then
				h = 0
			end
			local press = if calm then Motion.press(t - spawnPressAt) else 1
			local btnScale = s * (1 + 0.06 * h) * press
			setSize(spawnPart, btnScale, btnScale)
			setOffset(spawnPart, dx * k, dy * k)
			local land = opening("Spawn.Blob", t)
			setScale(spawnBlobPart, land.Scale)
			setRotation(spawnBlobPart, land.Rotation)
			local ready = (spawnState == "Ready" or spawnState == "Loading" or spawnState == "Waiting") and not queued and exitAge == nil
			local settled = cue.Kind ~= "Open" or t - cue.At > (Motion.Opening["Spawn.Blob"].Delay + InkSplat.landEnd(InkSplat.Presets.Splat))
			local idle = if calm and ready and settled then 1 else 0
			local breathe = idle * Motion.breathe(t)
			local wob = if calm and spawnHover.Hot then Motion.wobble(t - spawnHover.Since, 0.06, 2.6, 6) else 0
			setSize(spawnBlobPart, (1 + breathe) * (1 + wob), (1 - breathe) * (1 - wob))
			for index, p in spawnBubbles do
				local pose = opening("Spawn.Bubble" .. index, t)
				setScale(p, pose.Scale)
				local under = index == 5 or index == 6
				local bobW = idle * (if under then 1 - math.clamp(h, 0, 1) else 1)
				local bx, by = Motion.bob(index, t)
				local ox, oy = bx * bobW, by * bobW
				local hangPx = 0
				if under then
					local sx, sy = nil, nil
					if calm and ready then
						sx, sy = Motion.dripPose(index, if spawnHover.Since > -1e8 then spawnHover.Since else nil, spawnHover.LeftAt, t)
					end
					local fx, fy = sx or 1, sy or 1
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
			setColor(spawnTitle, mixColor(WHITE, Hud.Yellow, math.clamp(if calm then h else (if spawnHover.Hot then 1 else 0), 0, 1)))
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
			setScale(hotbarPart, if exitAge ~= nil then 1 else s)
			setOffset(hotbarPart, dx * k, dy * k)
			local plate = opening("Plate", t)
			setScale(platePart, plate.Scale * (if exitAge ~= nil then s else 1))
			setOffset(platePart, 0, openingSlide("Plate", t) * k)
			local visible: { string } = {}
			for index, b in order do
				local h = math.min(Motion.hover(b.Hover.Hot, b.Hover.Since, b.Hover.LeftAt or t, t), 1.15)
				local hc = math.clamp(h, 0, 1)
				local press = if calm then Motion.press(t - b.PressAt) else 1
				local exitS = 1
				if exitAge ~= nil then
					exitS = Motion.exit("Hotbar", exitAge - 0.04 * (2 - math.abs(index - 3)), reduced()) -- edges first
				end
				local grow = if calm then 1 + 0.1 * h else 1
				local bs = grow * press * exitS
				setSize(b.Part, bs, bs)
				setOffset(b.Part, 0, if calm then -8 * math.min(h, 1.1) * k else 0)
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
				setColor(b.TitleInst, mixColor(WHITE, Hud.Yellow, if calm then hc else (if b.Hover.Hot then 1 else 0)))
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
							badgeScale *= Motion.punch(age, 1.22)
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
				nextNudge = t + Hud.NudgeEvery
			end
		end

		-- ---------------- currency
		do
			local s, dx, dy = sectionScale("Currency", t)
			setScale(currencyPart, s)
			setOffset(currencyPart, dx * k, dy * k)
			for _, name in { "Gems", "Coins" } do
				local row = rows[name]
				local land = opening(name, t)
				local punch = if calm and name == "Coins" and coinEventAt > -1e8 then Motion.punch(t - coinEventAt - 0.1, 1.06) else 1
				setScale(row.Part, land.Scale * punch)
				setOffset(row.Part, openingSlide(name, t) * k, 0)
				setScale(row.Icon, opening(name .. ".Icon", t).Scale)
				local spin = 1
				if calm and name == "Coins" and coinEventAt > -1e8 then
					local u = math.clamp((t - coinEventAt) / 0.7, 0, 1)
					if u > 0 and u < 1 then
						spin = math.max(0.08, math.abs(math.cos(math.pi * 3 * Motion.outCubic(u))))
					end
				end
				setSize(row.Icon, spin, 1)
				setScale(row.Counter, opening(name .. ".Counter", t).Scale)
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
				if row.Outline ~= nil and name == "Coins" then
					local u = if coinEventAt > -1e8 then math.clamp((t - coinEventAt) / 0.6, 0, 1) else 1
					local base = row.Outline:GetAttribute("RestColor")
					if typeof(base) ~= "Color3" then
						row.Outline:SetAttribute("RestColor", row.Outline.Color)
						base = row.Outline.Color
					end
					local want = mixColor(Color3.fromRGB(255, 246, 196), base :: Color3, u)
					if row.Outline.Color ~= want then
						row.Outline.Color = want
					end
				end
			end
		end

		-- ---------------- players
		do
			if rosterDirty then
				placeRoster(t)
			end
			local s, dx, dy = sectionScale("Players", t)
			setScale(playersPart, s * (if phone then Hud.PhoneScale else 1))
			local heading = opening("Heading", t)
			setScale(headingPart, heading.Scale)
			setScale(trophyPart, opening("Trophy", t).Scale)
			-- the list itself moves down on phones (its top stays under the top bar): through the rows / heading
			local listDY = playersOffset / math.max(if phone then Hud.PhoneScale else 1, 0.001)
			setOffset(headingPart, openingSlide("Heading", t) * k + dx * k, dy * k + listDY)
			for _, r in rowSlots do
				if r.Key == nil then
					continue
				end
				local slot = displayedSlot(r, t)
				local base = slotY[1]
				local step1 = if #slotY > 1 then slotY[2].Y.Scale - slotY[1].Y.Scale else 0
				local rx = 0
				local rs = 1
				if calm then
					local openedAt = if cue.Kind == "Open" then cue.At else -1e9
					if cue.Kind == "Open" then
						local rowStep = Motion.Opening["Row" .. (math.floor(r.Slot) + 1)]
						local t0 = cue.At + (if rowStep ~= nil then rowStep.Delay else 0.72)
						rx = if t < t0 then 420 else Motion.spring(t - t0, 420)
					end
					if r.JoinAt > openedAt then -- joined after the opening started: springs in on its own
						rx = if t < r.JoinAt then 420 else Motion.spring(t - r.JoinAt, 420)
					end
					if r.SlotAt > -1e8 and r.Slot < r.SlotFrom and t - r.SlotAt < 0.35 then
						local u = Motion.outCubic(math.clamp((t - r.SlotAt) / 0.35, 0, 1))
						rx -= 22 * math.sin(math.pi * u)
						rs *= 1 + 0.04 * math.sin(math.pi * u)
					end
					if r.ScoreAt > -1e8 then
						rs *= Motion.punch(t - r.ScoreAt, 1.04)
					end
				end
				if r.LeaveAt > -1e8 then
					local age = t - r.LeaveAt
					if age >= InkSplat.dryEnd() or not calm then
						r.Key = nil
						r.LeaveAt = -1e9
						r.Inst.Visible = false
						rosterDirty = true -- a player waiting for a row gets this one
						if r.Stroke ~= nil then
							r.Stroke.Enabled = false
						end
						continue
					end
					rs *= Motion.dry(age)
				end
				if not near(r.Part.Last.Slot, slot) then
					r.Part.Last.Slot = slot
					r.Part.Position = UDim2.new(base.X.Scale, base.X.Offset, base.Y.Scale + step1 * slot, base.Y.Offset)
					r.Part.Last.DX = nil :: any
				end
				setOffset(r.Part, rx * k + dx * k, dy * k + listDY)
				setScale(r.Part, rs)
				local scoreInst = r.Score
				if scoreInst ~= nil then
					local sp = track(scoreInst, true)
					setScale(sp, if calm and r.ScoreAt > -1e8 then Motion.stamp(t - r.ScoreAt) else 1)
				end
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
	table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		task.defer(layoutPhone)
	end))
	layoutPhone()

	-- ------------------------------------------------------------------ binder
	local self: any = {}
	self.Gui = gui
	self.Spawn = spawnButton
	self.Vote = buttons.Gamemodes.Button
	self.CanQueue = true -- (InputRouting) F / gamepad X are taken between rounds: the press waits for the next one

	function self.SetSpawn(_self: any, state: string, enabled: boolean, prompt: string)
		spawnState = state
		spawnEnabled = enabled
		local key = keyOfPrompt(prompt)
		if keyLabel ~= nil and key ~= nil and keyLabel.Text ~= key then
			keyLabel.Text = key
		end
		if keycap ~= nil then
			local show = key ~= nil and state ~= "Spawning" and not queued
			if keycap.Visible ~= show then
				keycap.Visible = show
			end
		end
		if state == "Spawning" then
			queued = false
			setTitle(Hud.SpawningTitle)
		elseif queued then
			if enabled and state == "Ready" then
				task.defer(function()
					if queued then
						deployNow()
					end
				end)
			end
			setTitle(Hud.SpawningTitle)
		else
			setTitle(Hud.SpawnTitle)
		end
		setShine(state ~= "Spawning" and not queued)
		if spawnButton ~= nil then
			spawnButton:SetAttribute("SpawnState", state)
			spawnButton:SetAttribute("SpawnQueued", queued)
		end
	end

	function self.SetVote(_self: any, shown: boolean, text: string?)
		local b = buttons.Gamemodes
		if shown ~= voteShown then
			voteShown = shown
			Common.setLabel(b.TitleInst, if shown then Hud.VoteTitle else gamemodesRestTitle)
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

	-- the currency counters (as the Group 367 binder: a change while the lobby shows counts up / down)
	local shownValues: { [string]: number } = {}
	local counting: { [string]: { Value: NumberValue, Tween: Tween?, Connection: RBXScriptConnection } } = {}
	function self.SetCurrency(_self: any, coins: number, gems: number?)
		local values: { [string]: number } = { Coins = coins, Gems = gems or 0 }
		for name, row in rows do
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
			local count = counting[name]
			if count ~= nil and count.Tween ~= nil then
				(count.Tween :: Tween):Cancel()
				count.Tween = nil
			end
			if from == nil or not gui.Enabled or reduced() then
				Common.setLabel(counter, ShopModel.formatCoins(value))
				continue
			end
			if name == "Coins" and value > from then
				coinEventAt = now()
				later(0.1, function()
					splash(row.Icon and row.Icon.Inst, 34, Hud.Inks.Coins, 5, { Size = { 7, 13 }, Distance = { 0.4, 1.1 } })
				end)
			end
			if count == nil then
				local number = Instance.new("NumberValue")
				local connection = number.Changed:Connect(function(current: number)
					Common.setLabel(counter, ShopModel.formatCoins(current))
				end)
				count = { Value = number, Tween = nil, Connection = connection }
				counting[name] = count
			end
			local live = count :: { Value: NumberValue, Tween: Tween?, Connection: RBXScriptConnection }
			live.Value.Value = from
			local tween = TweenService:Create(live.Value, TweenInfo.new(COUNT_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = value })
			live.Tween = tween
			tween.Completed:Connect(function(state: Enum.PlaybackState)
				if state == Enum.PlaybackState.Completed then
					Common.setLabel(counter, ShopModel.formatCoins(value))
				end
			end)
			tween:Play()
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

	-- badges: Shop = new bundles (LobbyController), Loadout = items gained since Loadout was last opened (SetOwned)
	function self.SetBadge(_self: any, name: string, count: number)
		setBadge(name, count)
	end

	-- (2026-10-13, Weapons screen) a red "!" on a button (Loadout = Weapons: an affordable gun, a new skin or passive)
	-- while its badge counts nothing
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

	function self.SetRoster(_self: any, entries: { RosterEntry })
		setRoster(entries)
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
					later(b0 + hit, function()
						splash(b.Blob and b.Blob.Inst, 52, Hud.Inks[b.Name], 4, { Size = { 8, 16 }, Distance = { 0.2, 0.6 } })
					end)
					if badges[b.Name].Count > 0 then
						later(b0 + 0.62 + InkSplat.Presets.Dot.Hit * InkSplat.TimeScale, function()
							splash(b.Badge and b.Badge.Inst, 14, Hud.Inks.Badge, 3, { Size = { 5, 9 }, Distance = { 0.3, 0.9 } })
						end)
					end
				end
				local s0 = Motion.Opening["Spawn.Blob"].Delay
				later(s0, function()
					burstOn(spawnButton, spawnBlobPart, Vector2.new(1.15, 2.6), Hud.Inks.Spawn, 3)
				end)
				later(s0 + hit, function()
					splash(spawnBlob, 150, Hud.Inks.Spawn, 8, { Size = { 12, 22 }, Squash = 0.5, Distance = { 0.15, 0.45 } })
				end)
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
		setShine(false)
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
		local rowInfo: { any } = {}
		for _, r in rowSlots do
			if r.Key ~= nil then
				table.insert(rowInfo, { Slot = r.Slot, Name = Common.labelText(r.Name), Wins = r.Wins, You = r.You })
			end
		end
		table.sort(rowInfo, function(a: any, b: any): boolean
			return a.Slot < b.Slot
		end)
		local money: { [string]: string? } = {}
		for name, row in rows do
			money[name] = Common.labelText(row.CounterInst)
		end
		return {
			Layout = "LobyHUD",
			Prompt = if keyLabel ~= nil and keycap ~= nil and keycap.Visible then "Press " .. keyLabel.Text else nil,
			SpawnState = spawnState,
			SpawnEnabled = spawnEnabled,
			SpawnQueued = queued,
			SpawnTitle = Common.labelText(spawnTitle),
			SpawnShine = spawnShine ~= nil,
			Badges = badgeInfo,
			Rows = rowInfo,
			Phone = phone,
			Currency = money,
			Settings = settings ~= nil,
			Notice = notice.Label.Text,
			Cue = cue.Kind,
			Vote = { Shown = voteShown, Text = voteText, Title = Common.labelText(buttons.Gamemodes.TitleInst) },
			LastStep = lastStep,
		}
	end

	function self.Destroy(_self: any)
		setShine(false)
		for _, shine in addShines do
			shine:Destroy()
		end
		table.clear(addShines)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		for _, c in watched do
			c:Disconnect()
		end
		table.clear(watched)
		for _, count in counting do
			if count.Tween ~= nil then
				(count.Tween :: Tween):Cancel()
			end
			count.Connection:Disconnect()
			count.Value:Destroy()
		end
		table.clear(counting)
		spray:Destroy()
		for _, d in dripPool do
			d:Destroy()
		end
		for _, d in dripLive do
			d:Destroy()
		end
		notice:Destroy()
	end

	return self
end

return Hud
