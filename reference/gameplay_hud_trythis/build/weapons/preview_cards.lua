--[[
	preview_cards.lua (2026-10-19, WeaponSlots; plan reference/gameplay_hud_trythis/PLAN.md §7b W1-W9): an Edit-mode
	preview of the Figma WeaponSlots card row (Splatoon UI › InkShot › Trythis › WeaponSlots 1098:2766).

	An unsaved, non-archivable copy of the cards template (Drafts.GameplayHUDScreen_TrythisCards, else UI.GameplayHUDScreen
	once it is the cards one: Version TrythisCardsV1; cloned only, never enabled or edited) in StarterGui at DisplayOrder
	1000, scripts stripped like ScreenCloner does, scaled the way the game scales it (Client.UI.UiScale.Attach: strokes,
	shadows, FitLine labels, Shadow text copies; the import skill preview's Scaler maths if UiScale can't load), every
	picture preloaded (hidden faces too), bound by the real MatchHud.Screens.GameplayHUDNew (+ Trythis + Cards) with a fake
	10 v 10 store and a HudMotion. You are combatant 1: InkAK / InkSniper / InkRPG (Common / Epic / Legendary cards), skins
	InkAK_Koi / none / InkRPG_HazardTape, ActiveSlot 1, Alive, HP 200.
	Nothing runs between calls: the preview has its own clock, stepped in 1/60 s steps only while a call runs (no lasting
	RenderStepped connection, so it costs a playtest nothing), and every call ends frozen on one instant for a
	screen_capture. Nothing is saved: the copy is Archivable = false and `stop` destroys it. ViewportFrames (the 3D guns)
	don't draw in Edit captures.

	Use (execute_luau, Edit mode; Studio must be drawing: the 3D viewport visible, RenderStepped ticking):
	  1. paste this file into execute_luau: the first time it checks Studio draws, builds the preview, plays the
	     match-start landing (W1) to its end and freezes; pasting it again keeps the preview and takes this file's code
	  2. then: return _G.CardsPreview.Run({ "<command>", args..., hold = <s>? })   (or a list of commands:
	     { { "weapon", 1, "InkShotgun" }, { "skin", 1, "" }, hold = 0.15 })
	  hold = s steps the clock exactly s seconds after the command and freezes there. Each call then waits for a drawn
	  frame and re-steps the same instant (Dt = 0) so parts that need a layout pass (the name's glow fit) catch up.

	Commands:
	  intro / reland               W1 (HudMotion:Intro now) / W7 (HudMotion:Reland now)
	  select i                     W2: slot key i (the fake InputController.SlotPressed, which Cards checks) then
	                               ActiveSlot = i, as the server answers
	  reload [secs]                W4: Reloading + ReloadEndsAt = now + secs (default 1.6); cleared at the end like the
	                               server does
	  weapon i id / skin i id      W5: slot i's gun / skin changes ("" = none): the flip
	  refuse i                     W6 now: GameplayHUDNew:SlotRefused(i)
	  press i                      W6 the real way: the fake SlotPressed(i) (refused when slot i is empty or alive = off)
	  alive on|off / hp n          the entry's Alive / HP
	  gamepad on|off / touch on|off   W9 (frame.Device Gamepad / Touch, else KeyboardMouse)
	  sheen i u                    W8: advance to the next instant slot i's rarity sheen is at fraction u (0..1)
	  hold s                       step s seconds
	  live s                       real time for s seconds (at most 10), one step per drawn frame, then frozen
	  inspect                      the drawn row measured on screen, in design px (GunSlots' 553 x 134 box; + 1338 / 882
	                               for the 1920 x 1080 frame): cards, gaps, right edge, bottoms, badges, titles, name, glow
	  probe                        { "probe", run = { cmd... }?, from = 0, to = 1.6, every = 0.05 }: apply `run`, then
	                               sample the row's poses (from the parts' properties) every `every` s; returns JSON
	  show / hide                  the copy's Enabled (hide it between captures: several sessions share this Studio)
	  stop                         destroy the preview (binder, scaler, copy), clear _G
	Close by hand: game.StarterGui:FindFirstChild("WeaponCardsPreview_tmp"):Destroy(); _G.CardsPreview = nil
]]
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")

local NAME = "WeaponCardsPreview_tmp"
local W, H = 553, 134 -- GunSlots in design px (GameplayHUDNew.Cards W / H)
local ORIGIN = Vector2.new(1338, 882) -- GunSlots' top-left in the 1920 x 1080 frame
local SLOT_WEAPON = { "WeaponPrimary", "WeaponSecondary", "WeaponUtility" }
local SLOT_SKIN = { "SkinPrimary", "SkinSecondary", "SkinUtility" }
local LOADOUT = { Weapons = { "InkAK", "InkSniper", "InkRPG" }, Skins = { "InkAK_Koi", "", "InkRPG_HazardTape" } }
local STEP = 1 / 60

local function round(x: number?, places: number?): number?
	if type(x) ~= "number" or x ~= x then
		return nil
	end
	if x == math.huge or x == -math.huge then
		return if x > 0 then 1e9 else -1e9
	end
	local k = 10 ^ (places or 2)
	return math.floor(x * k + 0.5) / k
end
local function enc(v: any): string
	local ok, s = pcall(function()
		return HttpService:JSONEncode(v)
	end)
	return if ok then s else tostring(v)
end
local function on(v: any): boolean
	return v == true or v == "on" or v == 1 or v == "true"
end
-- waits for one drawn frame (at most `timeout` s): true when RenderStepped fired
local function waitFrame(timeout: number?): boolean
	local fired = false
	local connection = RunService.RenderStepped:Connect(function()
		fired = true
	end)
	local started = os.clock()
	repeat
		task.wait()
	until fired or os.clock() - started > (timeout or 0.5)
	connection:Disconnect()
	return fired
end

-- Studio draws: the camera has a real viewport and RenderStepped ticks
local function drawing(): (boolean, string)
	local camera = Workspace.CurrentCamera
	local size = if camera ~= nil then camera.ViewportSize else Vector2.zero
	if size.X <= 2 or size.Y <= 2 then
		return false, string.format("camera ViewportSize %d x %d", math.floor(size.X), math.floor(size.Y))
	end
	local frames = 0
	for _ = 1, 3 do
		if waitFrame(1.5) then -- a throttled Studio (background, ~3 fps) still draws
			frames += 1
		end
	end
	if frames < 3 then
		return false, string.format("viewport %d x %d but %d of 3 RenderStepped frames came", math.floor(size.X), math.floor(size.Y), frames)
	end
	return true, string.format("viewport %d x %d", math.floor(size.X), math.floor(size.Y))
end

-- the cards template: the draft while it exists, else the live screen once it is the cards one
local function cardsTemplate(): (ScreenGui?, string)
	local function isCards(gui: Instance?): boolean
		local screen = if gui ~= nil then gui:FindFirstChild("Screen") else nil
		local slots = if screen ~= nil then screen:FindFirstChild("GunSlots") else nil
		return slots ~= nil and slots:GetAttribute("SlotStyle") == "Cards"
	end
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_TrythisCards") else nil
	if draft ~= nil and draft:IsA("ScreenGui") and isCards(draft) then
		return draft, "UI.Drafts.GameplayHUDScreen_TrythisCards"
	end
	-- (lead, 2026-10-19) after the swap: the live screen when it is the cards one (Version TrythisCardsV1); it is only
	-- ever cloned, never enabled or edited
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and (live:GetAttribute("Version") == "TrythisCardsV1" or isCards(live)) then
		return live, "UI.GameplayHUDScreen (Version " .. tostring(live:GetAttribute("Version")) .. ")"
	end
	return nil, ""
end

-- the import skill preview's Scaler maths (used only when Client.UI.UiScale can't load)
local function skillScale(gui: ScreenGui): number
	local s = gui.AbsoluteSize
	local f = math.min(s.X / 1920, s.Y / 1080)
	for _, d in gui:GetDescendants() do
		if d:IsA("UIStroke") and type(d:GetAttribute("BaseThickness")) == "number" then
			local base = d:GetAttribute("BaseThickness") :: number
			d.Thickness = math.max(base * f, if base > 0 then 0.75 else 0)
		elseif d.ClassName == "UIShadow" then
			local shadow = d :: any
			local o = d:GetAttribute("BaseOffset")
			if typeof(o) == "Vector2" then
				shadow.Offset = UDim2.fromOffset(math.round(o.X * f), math.round(o.Y * f))
			end
			local b = d:GetAttribute("BaseBlur")
			if type(b) == "number" then
				shadow.BlurRadius = UDim.new(0, math.round(b * f))
			end
			local sp = d:GetAttribute("BaseSpread")
			if type(sp) == "number" then
				shadow.Spread = UDim2.fromOffset(math.round(sp * f), math.round(sp * f))
			end
		end
	end
	return f
end

-- a signal like InputController's (Connect / Fire), fired synchronously so a command lands before the next step
local function newSignal(): any
	local handlers: { [any]: (...any) -> () } = {}
	local signal = {}
	function signal.Connect(_: any, fn: (...any) -> ())
		local key = {}
		handlers[key] = fn
		local connection = { Connected = true }
		function connection.Disconnect(c: any)
			handlers[key] = nil
			c.Connected = false
		end
		return connection
	end
	function signal.Fire(_: any, ...: any)
		for _, fn in handlers do
			local ok, err = pcall(fn, ...)
			if not ok then
				warn("[preview_cards] SlotPressed handler: " .. tostring(err))
			end
		end
	end
	return signal
end

------------------------------------------------------------------------------------------------
-- Setup (first paste only)
------------------------------------------------------------------------------------------------

local P = _G.CardsPreview
local setupNote = ""
if P == nil then
	local ok, why = drawing()
	if not ok then
		return "NOT STARTED: Studio isn't drawing (" .. why .. "). Ask the user to bring Studio to the front with the 3D viewport visible, then run this again."
	end
	local template, templateName = cardsTemplate()
	if template == nil then
		return "NOT STARTED: no cards template (neither UI.Drafts.GameplayHUDScreen_TrythisCards nor UI.GameplayHUDScreen is the cards one)"
	end
	local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
	local MatchHudFolder = Controllers.UIController.MatchHud
	if MatchHudFolder.Screens.GameplayHUDNew:FindFirstChild("Cards") == nil then
		return "NOT STARTED: MatchHud.Screens.GameplayHUDNew has no Cards child yet (wait for the lead's push)"
	end
	local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
	local loader = FreshRequire.new()
	local HudNew = loader:Require(MatchHudFolder.Screens.GameplayHUDNew)
	local Store = loader:Require(MatchHudFolder.Store)
	local HudMotion = loader:Require(MatchHudFolder.HudMotion)
	local Keys = loader:Require(ReplicatedStorage.Shared.Types.Keys)
	local ATTR = Keys.CombatantAttributes

	-- the store: 10 v 10, you = 1 on Pink
	local store = Store.new()
	store:SetTeam(1, "Pink", Color3.fromRGB(255, 5, 223))
	store:SetTeam(2, "Lime", Color3.fromRGB(162, 240, 12))
	local avatars = { 1, 156, 261, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19 }
	for id = 1, 20 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id <= 10 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, (id * 7) % 13)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.Alive, true)
		pcall(function()
			store:ApplyAttribute(id, ATTR.UserId, avatars[id])
		end)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for i = 1, 3 do
		store:ApplyAttribute(1, ATTR[SLOT_WEAPON[i]], LOADOUT.Weapons[i])
		store:ApplyAttribute(1, ATTR[SLOT_SKIN[i]], LOADOUT.Skins[i])
	end
	store:ApplyAttribute(1, ATTR.ActiveSlot, 1)
	store:ApplyAttribute(1, ATTR.SpecialId, "TidalSlam")
	store:ApplyAttribute(1, ATTR.Reloading, false)
	local s0 = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = s0 + 137.5, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 43 }, { Id = 2, Score = 38 } }, Combatants = {} })

	-- the copy: script-free (ScreenCloner.StripScripts), unsaved, on top
	local old = StarterGui:FindFirstChild(NAME)
	if old ~= nil then
		old:Destroy()
	end
	local gui = template:Clone()
	for _, d in gui:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	gui.Name = NAME
	gui.Archivable = false
	gui.DisplayOrder = 1000
	gui.ResetOnSpawn = false
	gui.Enabled = true
	gui:SetAttribute("PreviewOf", templateName)
	gui.Parent = StarterGui
	waitFrame()
	-- scaled like the game (UiScale.Attach), else the skill preview's maths
	local attachment: any = nil
	local okScale, UiScale = pcall(function()
		return loader:Require(StarterPlayer.StarterPlayerScripts.Client.UI.UiScale)
	end)
	local scaleNote
	if okScale and type(UiScale) == "table" and type(UiScale.Attach) == "function" then
		attachment = UiScale.Attach(gui)
		scaleNote = string.format("UiScale.Attach f=%.4f", attachment:GetFactor())
	else
		scaleNote = string.format("skill Scaler maths f=%.4f (UiScale: %s)", skillScale(gui), tostring(UiScale))
	end
	-- every picture, hidden ones too (a hidden image doesn't load in an Edit capture)
	local images = {}
	for _, d in gui:GetDescendants() do
		if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
			table.insert(images, d)
		end
	end
	pcall(function()
		ContentProvider:PreloadAsync(images)
	end)

	-- the binder
	local motion = HudMotion.new()
	local input = { SlotPressed = newSignal() }
	local calls: { string } = {}
	local actions = setmetatable({}, {
		__index = function(_, name)
			return function(...)
				local parts = {}
				for index = 1, select("#", ...) do
					table.insert(parts, tostring((select(index, ...))))
				end
				table.insert(calls, tostring(name) .. "(" .. table.concat(parts, ",") .. ")")
			end
		end,
	})
	local okNew, hud = pcall(HudNew.new, { Gui = gui, Store = store, Actions = actions, Motion = motion, Input = input })
	if not okNew or hud == nil then
		gui:Destroy()
		if attachment ~= nil then
			attachment:Destroy()
		end
		return "NOT STARTED: GameplayHUDNew.new " .. (if okNew then "returned nil on the copy" else "failed: " .. tostring(hud))
	end
	if (hud :: any)._gunCards == nil then
		pcall(function()
			hud:Destroy()
		end)
		gui:Destroy()
		if attachment ~= nil then
			attachment:Destroy()
		end
		return "NOT STARTED: GameplayHUDNew bound no card row (hud._gunCards is nil)"
	end
	P = {
		Gui = gui,
		Slots = (gui :: any).Screen.GunSlots,
		Hud = hud,
		Store = store,
		Motion = motion,
		Input = input,
		Attachment = attachment,
		ATTR = ATTR,
		Calls = calls,
		T = 0,
		S0 = s0,
		Device = "KeyboardMouse",
		Timers = {},
		Errors = {},
		Template = templateName,
		Fresh = true,
	}
	_G.CardsPreview = P
	setupNote = string.format("built from %s, %s, %d images preloaded; ", templateName, scaleNote, #images)
end

local ATTR = P.ATTR

------------------------------------------------------------------------------------------------
-- The clock
------------------------------------------------------------------------------------------------

-- one step of the preview clock (timers first, as the server's attribute lands before the frame)
local function stepOnce(dt: number)
	P.T += dt
	for index = #P.Timers, 1, -1 do
		local timer = P.Timers[index]
		if P.T >= timer.At - 1e-6 then
			table.remove(P.Timers, index)
			timer.Run()
		end
	end
	local ok, err = pcall(function()
		P.Hud:Step({ Dt = dt, Now = P.T, ServerNow = P.S0 + P.T, Device = P.Device }, { Visible = true, MapOpen = false, BoardOpen = false, LobbyTone = "Idle" })
	end)
	if not ok and #P.Errors < 5 then
		table.insert(P.Errors, string.format("t=%.3f %s", P.T, tostring(err)))
	end
end
-- exactly `seconds` of clock in 1/60 steps (one Dt = 0 step when seconds is 0)
local function advance(seconds: number)
	if seconds <= 1e-9 then
		stepOnce(0)
		return
	end
	local target = P.T + seconds
	while P.T < target - 1e-9 do
		stepOnce(math.min(STEP, target - P.T))
	end
end
-- a drawn frame, the same instant again (layout-dependent parts catch up), another drawn frame
local function settle(): boolean
	local drawn = waitFrame()
	stepOnce(0)
	waitFrame()
	return drawn
end

------------------------------------------------------------------------------------------------
-- Measuring
------------------------------------------------------------------------------------------------

local function grad(part: Instance?): UIGradient?
	return if part ~= nil then part:FindFirstChildOfClass("UIGradient") else nil
end
-- where a left-to-right reveal (Cards.reveal) ends: the first keypoint at full transparency
local function revealOf(g: UIGradient?): number?
	if g == nil then
		return nil
	end
	local keys = g.Transparency.Keypoints
	local allClear = true
	for _, k in keys do
		if k.Value > 0.001 then
			allClear = false
		end
	end
	if allClear then
		return 1
	end
	for _, k in keys do
		if k.Value >= 0.999 then
			return k.Time
		end
	end
	return 1
end
local function scaleOf(part: Instance?, name: string?): number
	local s = if part ~= nil then part:FindFirstChild(name or "CardPose") else nil
	return if s ~= nil and s:IsA("UIScale") then s.Scale else 1
end
local function visibleState(name: Instance?): Instance?
	if name == nil then
		return nil
	end
	for _, tier in { "Legendary", "Epic", "Rare", "Uncommon", "Common" } do
		local state = name:FindFirstChild(tier)
		if state ~= nil and state:IsA("GuiObject") and state.Visible then
			return state
		end
	end
	return nil
end
local function textLabelOf(state: Instance?): TextLabel?
	if state == nil then
		return nil
	end
	local node = state:FindFirstChild("Text")
	if node ~= nil and node:IsA("TextLabel") then
		return node
	end
	if node ~= nil then
		local inner = node:FindFirstChild("Text")
		if inner ~= nil and inner:IsA("TextLabel") then
			return inner
		end
		local any = node:FindFirstChildWhichIsA("TextLabel")
		if any ~= nil then
			return any
		end
	end
	return state:FindFirstChildWhichIsA("TextLabel", true)
end

-- the row's poses from the parts' properties (design px of GunSlots; valid between draws)
local function sample(t0: number): { [string]: any }
	local gs = P.Slots
	local out: { [string]: any } = { t = round(P.T - t0, 3) }
	for i = 1, 3 do
		local b = gs:FindFirstChild("Slot" .. i) :: any
		if b == nil then
			continue
		end
		local s = scaleOf(b)
		local w, h = b.Size.X.Scale * W, b.Size.Y.Scale * H
		local cx, cy = b.Position.X.Scale * W, b.Position.Y.Scale * H
		local square = b:FindFirstChild("Square")
		local face = square and square:FindFirstChild("Face")
		local held = b:FindFirstChild("Held")
		local badge = b:FindFirstChild("Badge")
		local render = b:FindFirstChild("Render")
		local key = badge and badge:FindFirstChild("Key")
		local sqSheen = face and face:FindFirstChild("Sheen")
		local heldSheen = held and held:FindFirstChild("Sheen")
		local band = held and held:FindFirstChild("BandFill")
		out["S" .. i] = {
			vis = b.Visible,
			s = round(s, 3),
			left = round(cx - s * w / 2, 2),
			right = round(cx + s * w / 2, 2),
			bottom = round(cy + s * h / 2, 2),
			w = round(s * w, 2),
			layout = round(h, 2), -- the spring's size (100 .. 125)
			flipX = round(if h > 0 then w / h else 1, 3),
			sqVis = square and square.Visible,
			heldVis = held and held.Visible,
			faceT = face and round(face.BackgroundTransparency, 3),
			frameT = held and held:FindFirstChild("Frame") and round(held.Frame.ImageTransparency, 3),
			heldScale = held and round(scaleOf(held), 3),
			badgeS = badge and round(scaleOf(badge), 3),
			badgeH = badge and round(badge.Size.Y.Scale * h, 2),
			badgeY = badge and round(badge.Position.Y.Scale * h, 2),
			key = key and key:IsA("TextLabel") and key.Text,
			gunY = render and round(render.Position.Y.Scale * h, 2),
			gunRot = render and round(render.Rotation, 2),
			sqFlash = face and face:FindFirstChild("Flash") and round(face.Flash.BackgroundTransparency, 3),
			heldFlash = held and held:FindFirstChild("Flash") and round(held.Flash.ImageTransparency, 3),
			sqSheen = if sqSheen ~= nil and sqSheen.Visible and grad(sqSheen) ~= nil then round((grad(sqSheen) :: UIGradient).Offset.X, 3) else nil,
			heldSheen = if heldSheen ~= nil and heldSheen.Visible and grad(heldSheen) ~= nil then round((grad(heldSheen) :: UIGradient).Offset.X, 3) else nil,
			bandT = band and round(band.ImageTransparency, 3),
			bandP = if band ~= nil and band.ImageTransparency < 1 then round(revealOf(grad(band)), 3) else nil,
			gloss = badge and badge:FindFirstChild("Gloss") and badge.Gloss.ImageColor3:ToHex(),
		}
	end
	local name = gs:FindFirstChild("WeaponName") :: any
	if name ~= nil then
		local state = visibleState(name)
		local label = textLabelOf(state)
		local bar = state and state:FindFirstChild("Bar")
		out.name = {
			vis = name.Visible,
			tier = state and state.Name,
			text = label and label.Text,
			textT = label and round(label.TextTransparency, 3),
			stamp = round(scaleOf(name), 3),
			cx = round(name.Position.X.Scale * W, 2),
			cy = round(name.Position.Y.Scale * H, 2),
			sweep = bar and round(revealOf(bar:FindFirstChild("HudSweep") :: any), 3),
			barT = bar and bar:IsA("ImageLabel") and round(bar.ImageTransparency, 3),
		}
	end
	out.gs = { x = round(gs.Position.X.Scale * 1920, 1), y = round(gs.Position.Y.Scale * 1080, 1) }
	return out
end

-- the drawn row, measured from AbsolutePosition / AbsoluteSize (needs a frame drawn since the last change)
local function inspect(): { [string]: any }
	local gs = P.Slots
	local camera = Workspace.CurrentCamera
	local vp = camera.ViewportSize
	local gsPos, gsSize = gs.AbsolutePosition, gs.AbsoluteSize
	local k = gsSize.X / W -- screen px per design px in the row
	local function box(g: any): { [string]: number? }?
		if g == nil then
			return nil
		end
		local p, s = g.AbsolutePosition, g.AbsoluteSize
		return {
			x = round((p.X - gsPos.X) / k, 1),
			y = round((p.Y - gsPos.Y) / k, 1),
			w = round(s.X / k, 1),
			h = round(s.Y / k, 1),
			r = round((p.X + s.X - gsPos.X) / k, 1),
			b = round((p.Y + s.Y - gsPos.Y) / k, 1),
		}
	end
	local guiPos, guiSize = P.Gui.AbsolutePosition, P.Gui.AbsoluteSize
	local out: { [string]: any } = {
		t = round(P.T, 3),
		viewport = { round(vp.X, 0), round(vp.Y, 0) },
		gui = { round(guiPos.X, 1), round(guiPos.Y, 1), round(guiSize.X, 0), round(guiSize.Y, 0) },
		f = round(math.min(guiSize.X / 1920, guiSize.Y / 1080), 4),
		k = round(k, 4),
		-- GunSlots in the 1920 x 1080 frame (left / top from the screen's scale, size from k)
		gunSlots = {
			x = round((gsPos.X - guiPos.X) / guiSize.X * 1920, 1),
			y = round((gsPos.Y - guiPos.Y) / guiSize.Y * 1080, 1),
			w = round(gsSize.X / k, 1),
			h = round(gsSize.Y / k, 1),
			px = { round(gsPos.X, 2), round(gsPos.Y, 2), round(gsSize.X, 2), round(gsSize.Y, 2) },
		},
	}
	local cards = {}
	for i = 1, 3 do
		local b = gs:FindFirstChild("Slot" .. i) :: any
		if b == nil then
			continue
		end
		local badge = b:FindFirstChild("Badge")
		local title = b:FindFirstChild("Title")
		local titleText = title and title:FindFirstChild("Text")
		local held = b:FindFirstChild("Held")
		local square = b:FindFirstChild("Square")
		local face = square and square:FindFirstChild("Face")
		local render = b:FindFirstChild("Render")
		local entry: { [string]: any } = {
			card = box(b),
			face = if face ~= nil and square.Visible then box(face) else nil,
			heldFrame = if held ~= nil and held.Visible and held:FindFirstChild("Frame") then box(held.Frame) else nil,
			heldPanel = if held ~= nil and held.Visible and held:FindFirstChild("Fill") then box(held.Fill) else nil,
			badge = if badge ~= nil and badge.Visible then box(badge) else nil,
			key = badge and badge:FindFirstChild("Key") and badge.Key.Text,
			title = box(title),
			titleText = titleText and titleText.Text,
			titleBounds = if titleText ~= nil then { round(titleText.TextBounds.X / k, 1), round(titleText.TextBounds.Y / k, 1) } else nil,
			titleSize = titleText and titleText.TextSize,
			titleScaled = titleText and titleText.TextScaled,
			render = box(render),
			renderRot = render and round(render.Rotation, 1),
			gun = render ~= nil and render:FindFirstChildWhichIsA("ViewportFrame") ~= nil,
		}
		if badge ~= nil and badge.Visible then
			local bp, bs = badge.AbsolutePosition, badge.AbsoluteSize
			local cp, cs = b.AbsolutePosition, b.AbsoluteSize
			-- the badge's centre from the card's top-right corner (design px; + = right / down)
			entry.badgeFromCorner = { round((bp.X + bs.X / 2 - (cp.X + cs.X)) / k, 1), round((bp.Y + bs.Y / 2 - cp.Y) / k, 1) }
		end
		cards[i] = entry
	end
	out.cards = cards
	if cards[1] and cards[2] and cards[3] then
		out.gaps = { round(cards[2].card.x - cards[1].card.r, 1), round(cards[3].card.x - cards[2].card.r, 1) }
		out.rightEdge = cards[3].card.r
		out.rightEdge1920 = round(ORIGIN.X + cards[3].card.r, 1)
		out.bottoms = { cards[1].card.b, cards[2].card.b, cards[3].card.b }
	end
	local name = gs:FindFirstChild("WeaponName") :: any
	if name ~= nil then
		local state = visibleState(name) :: any
		local label = textLabelOf(state)
		local bar = state and state:FindFirstChild("Bar")
		local n: { [string]: any } = { vis = name.Visible, tier = state and state.Name, frame = box(name), state = box(state) }
		if label ~= nil then
			local lp, ls = label.AbsolutePosition, label.AbsoluteSize
			local bounds = label.TextBounds
			local left
			if label.TextXAlignment == Enum.TextXAlignment.Right then
				left = lp.X + ls.X - bounds.X
			elseif label.TextXAlignment == Enum.TextXAlignment.Left then
				left = lp.X
			else
				left = lp.X + (ls.X - bounds.X) / 2
			end
			local top = lp.Y + (ls.Y - bounds.Y) / 2
			n.text = label.Text
			n.align = label.TextXAlignment.Name
			n.textSize = label.TextSize
			n.textBox = { x = round((left - gsPos.X) / k, 1), w = round(bounds.X / k, 1), r = round((left + bounds.X - gsPos.X) / k, 1), y = round((top - gsPos.Y) / k, 1), h = round(bounds.Y / k, 1), b = round((top + bounds.Y - gsPos.Y) / k, 1) }
			local slot1 = gs:FindFirstChild("Slot1")
			if slot1 ~= nil then
				n.gapToSlot1 = round((slot1.AbsolutePosition.X - (left + bounds.X)) / k, 1)
			end
			if bar ~= nil then
				local bp, bs = bar.AbsolutePosition, bar.AbsoluteSize
				n.bar = box(bar)
				n.barPadLeft = round((left - bp.X) / k, 1)
				n.barPadRight = round((bp.X + bs.X - (left + bounds.X)) / k, 1)
			end
		end
		out.name = n
	end
	return out
end

------------------------------------------------------------------------------------------------
-- Commands
------------------------------------------------------------------------------------------------

local function status(prefix: string): string
	local i = P.Hud:Inspect()
	local s = i.Slots or {}
	return string.format(
		"%st=%.3f device=%s held=%s weapons=%s skins=%s tiers=%s titles=%s badges=%s sizes=%s name=%s (%s) reloading=%s beat=%s calls=%d enabled=%s%s",
		prefix,
		P.T,
		P.Device,
		tostring(s.Held),
		enc(s.Weapons),
		enc(s.Skins),
		enc(s.Tiers),
		enc(s.Titles),
		enc(s.Badges),
		enc(s.Sizes),
		tostring(s.Name),
		tostring(s.Tier),
		tostring(s.Reloading),
		tostring(round(s.Beat, 3)),
		#P.Calls,
		tostring(P.Gui.Enabled),
		if #P.Errors > 0 then " ERRORS: " .. table.concat(P.Errors, " | ") else ""
	)
end

local function apply(cmd: { any }, results: { string })
	local kind = cmd[1]
	local store = P.Store
	if kind == "intro" then
		P.Motion:Intro(P.T)
	elseif kind == "reland" then
		P.Motion:Reland(P.T)
	elseif kind == "select" then
		local i = tonumber(cmd[2]) or 1
		P.Input.SlotPressed:Fire(i)
		store:ApplyAttribute(1, ATTR.ActiveSlot, i)
	elseif kind == "reload" then
		local secs = tonumber(cmd[2]) or 1.6
		store:ApplyAttribute(1, ATTR.Reloading, true)
		store:ApplyAttribute(1, ATTR.ReloadEndsAt, P.S0 + P.T + secs)
		P.Timers = {
			{
				At = P.T + secs,
				Run = function()
					store:ApplyAttribute(1, ATTR.Reloading, false)
					store:ApplyAttribute(1, ATTR.ReloadEndsAt, nil)
				end,
			},
		}
	elseif kind == "weapon" or kind == "skin" then
		local i = tonumber(cmd[2]) or 1
		local names = if kind == "weapon" then SLOT_WEAPON else SLOT_SKIN
		store:ApplyAttribute(1, ATTR[names[i]], tostring(cmd[3] or ""))
	elseif kind == "refuse" then
		P.Hud:SlotRefused(tonumber(cmd[2]) or 1, P.T)
	elseif kind == "press" then
		P.Input.SlotPressed:Fire(tonumber(cmd[2]) or 1)
	elseif kind == "alive" then
		store:ApplyAttribute(1, ATTR.Alive, on(cmd[2]))
	elseif kind == "hp" then
		store:ApplyAttribute(1, ATTR.HP, tonumber(cmd[2]) or 200)
	elseif kind == "gamepad" then
		P.Device = if on(cmd[2]) then "Gamepad" else "KeyboardMouse"
	elseif kind == "touch" then
		P.Device = if on(cmd[2]) then "Touch" else "KeyboardMouse"
	elseif kind == "sheen" then
		-- Cards W8: slot i sweeps while ((now + 0.9 i) % 3) / 0.6 is in 0..1
		local i = tonumber(cmd[2]) or 3
		local u = math.clamp(tonumber(cmd[3]) or 0.5, 0, 0.999)
		local phase = (P.T + 0.9 * i) % 3
		advance((0.6 * u - phase) % 3)
	elseif kind == "hold" then
		advance(tonumber(cmd[2]) or 0)
	elseif kind == "live" then
		local secs = math.clamp(tonumber(cmd[2]) or 2, 0, 10)
		local started = os.clock()
		local last = started
		while os.clock() - started < secs do
			waitFrame(0.2)
			local now = os.clock()
			stepOnce(math.clamp(now - last, 0, 0.1))
			last = now
		end
	elseif kind == "show" then
		P.Gui.Enabled = true
	elseif kind == "hide" then
		P.Gui.Enabled = false
	elseif kind == "inspect" then
		table.insert(results, "INSPECT " .. enc(inspect()))
	elseif kind == "probe" then
		local t0 = P.T
		if type(cmd.run) == "table" then
			local sub = cmd.run :: { any }
			if type(sub[1]) == "table" then
				for _, c in ipairs(sub) do
					apply(c, results)
				end
			else
				apply(sub, results)
			end
		end
		local from, to, every = tonumber(cmd.from) or 0, tonumber(cmd.to) or 1.6, math.max(tonumber(cmd.every) or 0.05, STEP)
		local samples = {}
		local count = math.floor((to - from) / every + 1e-6)
		for index = 0, count do
			advance(t0 + from + index * every - P.T)
			table.insert(samples, sample(t0))
		end
		table.insert(results, "PROBE " .. enc(samples))
	elseif kind == "stop" then
		pcall(function()
			P.Hud:Destroy()
		end)
		pcall(function()
			if P.Attachment ~= nil then
				P.Attachment:Destroy()
			end
		end)
		pcall(function()
			P.Gui:Destroy()
		end)
		_G.CardsPreview = nil
		_G.CardsPreviewCmd = nil
		P.Stopped = true
		table.insert(results, "STOPPED: preview destroyed; StarterGui." .. NAME .. " exists = " .. tostring(StarterGui:FindFirstChild(NAME) ~= nil))
	else
		table.insert(results, "unknown command " .. tostring(kind))
	end
end

-- one call: the command(s), the hold, then a drawn frame and the same instant again; returns the status (+ results)
local function run(cmd: any, prefix: string?): string
	if P.Stopped then
		return "the preview is stopped"
	end
	local results: { string } = {}
	if type(cmd) == "table" then
		if type(cmd[1]) == "table" then
			for _, c in ipairs(cmd) do
				apply(c, results)
				if P.Stopped then
					break
				end
			end
		else
			apply(cmd, results)
		end
		if not P.Stopped then
			-- the change lands at the command's own instant (a Dt = 0 step), so `hold` is the exact age after it
			stepOnce(0)
			local hold = tonumber(cmd.hold) or 0
			if hold > 0 then
				advance(hold)
			end
		end
	end
	if P.Stopped then
		return table.concat(results, "\n")
	end
	local drawn = settle()
	table.insert(results, 1, status((prefix or "") .. (if drawn then "" else "(no frame drawn: Studio not rendering?) ")))
	return table.concat(results, "\n")
end
P.Run = run

-- the first paste: the match-start landing (W1) plays out, then the row stays still
if P.Fresh then
	P.Fresh = nil
	P.Motion:Intro(P.T)
	advance(2.5)
end
local cmd = _G.CardsPreviewCmd
_G.CardsPreviewCmd = nil
return run(cmd, setupNote)
