--!strict
--[[
	Hud/FinalXPFeed (2026-10-27 polish, xpfeed piece; reference/final_gameplay_hud/PLAN.md §16 "XP Feed" XP1-XP9 with
	D31-D37; build/polish/CONTRACT.md; record build/polish/xpfeed/CHANGES.md) — GameplayHUDNew.Final.XPFeed on copies of
	the template's Screen.XPFeed + Screen.CoinFeed (the live StarterGui.UI.GameplayHUDScreen once it carries an XPFeed,
	else the lead's StarterGui.UI.Drafts.GameplayHUDScreen_FinalV2, else a minimal tree built from the CONTRACT), Final.Coins
	in the XP style, and GameplayHUDNew binding the whole template (Final wiring the two):
	  * binding only on Style = "XP" with an XPFeed (D31, D42); a broken template binds nothing
	  * words and icons per kind (D34, D35); the clones (Line_<n>, HudNewRuntime, the shade renamed), the template untouched
	  * XP3 the stagger order, XP1 XP_CLEAR, XP5 newest at the bottom on the spring, XP1 the count-up in gold, the punch,
	    the wipe, the glint, XP4 the icons' own motion
	  * XP7 MaxLines, XP6 leaving oldest first (a new line keeps the others up)
	  * XP2 the blot in your team's ink + droplets (GooFx off: none)
	  * XP9 Touch (2 lines, TouchDY) and the big map
	  * XP8 CoinOrigin on the newest line's number; Coins in the XP style (no orange line, the coins from the origin and
	    timed like the lines, the pill as before), and since 2026-10-28 (old HUD cleanup stage 3: the orange line is
	    gone) the same without Style = "XP"; Final's wiring on the template with no warning and nothing left behind
	  * the screen's own fades (the authored looks read at rest), the shade laid out like its words, Reset / Destroy
	Detached, non-archivable trees (the drawn check mounts its own in CoreGui): the place is only read.
]]

local CoreGui = game:GetService("CoreGui")
local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local FinalFolder = MatchHudFolder.Screens.GameplayHUDNew.Final
local Store = require(MatchHudFolder.Store) :: any
local Coins = require(FinalFolder.Coins) :: any
local HudNew = require(MatchHudFolder.Screens.GameplayHUDNew) :: any
local HudMotion = require(MatchHudFolder.HudMotion) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner) :: any
local XPFeed: any = nil
do
	local module = FinalFolder:FindFirstChild("XPFeed")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, value = pcall(require, module)
		if ok and type(value) == "table" and type(value.new) == "function" then
			XPFeed = value
		end
	end
end

local ATTR = Keys.CombatantAttributes
local PINK = Color3.fromHex("#fd3ae4")
local LIME = Color3.fromHex("#a2f00c")
local SPLAT = { Kind = "Splat", Label = "Eliminated", Amount = 5 }
local HEADSHOT = { Kind = "Headshot", Label = "Headshot", Amount = 3 }
local DOMINATING = { Kind = "Dominating", Label = "Dominating!", Amount = 5 }
local ASSIST = { Kind = "Assist", Label = "Assisting", Amount = 3 }
local T0 = 100
local CLEAR = 0.1
local STAGGER = 0.18
local IDLE = { IsRunning = function(_gui: Instance): boolean
	return false
end }

------------------------------------------------------------------------------------------------
-- Benches
------------------------------------------------------------------------------------------------

-- the template that carries Screen.XPFeed: the live one after the swap, else the lead's draft; nil while neither
local function templateGui(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	local liveScreen = if live ~= nil then live:FindFirstChild("Screen") else nil
	if live ~= nil and live:IsA("ScreenGui") and liveScreen ~= nil and liveScreen:FindFirstChild("XPFeed") ~= nil then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_FinalV2") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft
	end
	return nil
end

-- the CONTRACT's XPFeed + CoinFeed (Style = "XP"), for a place that has no template yet
local function contractTree(screen: Instance)
	local function frame(name: string, parent: Instance, class: string, cx: number, cy: number, w: number, h: number): GuiObject
		local f = Instance.new(class :: any) :: GuiObject
		f.Name = name
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(cx, cy)
		f.Size = UDim2.fromScale(w, h)
		f.BackgroundTransparency = 1
		f.Parent = parent
		return f
	end
	local xp = frame("XPFeed", screen, "Frame", 945.65 / 1920, 792.04 / 1080, 257.3 / 1920, 70.1 / 1080)
	for name, value in {
		DesignX = 945.65,
		DesignBottom = 809.8,
		LineStep = 35.5,
		MaxLines = 4,
		Life = 3,
		Clear = 0.1,
		Stagger = 0.18,
		TouchMaxLines = 2,
		TouchDY = -98.8,
		IconGap = 10,
		Icon_Kill = "rbxassetid://78052185367506",
		Icon_Headshot = "rbxassetid://80477072316444",
		Icon_Dominating = "rbxassetid://86754218727371",
		Icon_Assist = "rbxassetid://80339633883974",
	} :: { [string]: any } do
		xp:SetAttribute(name, value)
	end
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 257.3 / 70.1
	ratio.Parent = xp
	local templates = frame("Templates", xp, "Frame", 0.5, 0.5, 1, 1)
	templates.Visible = false
	local line = frame("Line", templates, "Frame", 0.5, 0.7535, 1, 0.493)
	local blot = frame("Blot", line, "ImageLabel", 0.068, 0.5, 0.171, 1.2731) :: ImageLabel
	blot.Image = "rbxassetid://124841341279463"
	blot.ZIndex = 1
	local rim = frame("BlotRim", line, "ImageLabel", 0.068, 0.5, 0.171, 1.2731) :: ImageLabel
	rim.Image = "rbxassetid://86353517125578"
	rim.ZIndex = 2
	local icon = frame("Icon", line, "ImageLabel", 0.068, 0.5347, 0.1438, 1.0417) :: ImageLabel
	icon.Image = "rbxassetid://78052185367506"
	icon.ScaleType = Enum.ScaleType.Fit
	icon.ZIndex = 3
	local words = frame("Words", line, "Frame", 0.5857, 0.5391, 0.8286, 0.7263)
	words.ZIndex = 4
	for _, entry in { { "Shadow", 0.5717, 1, Color3.new(0, 0, 0), 0.58, 0.58 }, { "Text", 0.5, 2, Color3.new(1, 1, 1), 0, 0.72 } } do
		local label = frame(entry[1] :: string, words, "TextLabel", 0.5, entry[2] :: number, 1, 1) :: TextLabel
		label.ZIndex = entry[3] :: number
		label.TextColor3 = entry[4] :: Color3
		label.TextTransparency = entry[5] :: number
		label.FontFace = Font.fromName("FredokaOne")
		label.TextScaled = true
		label.RichText = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Text = "[+75 Coins] Kill"
		local stroke = Instance.new("UIStroke")
		stroke.Transparency = entry[6] :: number
		stroke:SetAttribute("BaseThickness", 1)
		stroke.Parent = label
	end
	local feed = frame("CoinFeed", screen, "Frame", 963.24 / 1920, 753.2 / 1080, 230.4 / 1920, 176.64 / 1080)
	feed:SetAttribute("Style", "XP")
end

type Bench = { Gui: ScreenGui, Screen: Frame, From: string }

-- a detached ScreenGui with a 1920 x 1080 Screen holding copies of the template's XPFeed + CoinFeed (+ the pill and the
-- flying coins' holder when `coins`)
local function bench(coins: boolean?): Bench
	local gui = Instance.new("ScreenGui")
	gui.Name = "FinalXPFeedSpec"
	gui.Archivable = false
	local screen = Instance.new("Frame")
	screen.Name = "Screen"
	screen.AnchorPoint = Vector2.new(0.5, 0.5)
	screen.Position = UDim2.fromScale(0.5, 0.5)
	screen.Size = UDim2.fromScale(1, 1)
	screen.BackgroundTransparency = 1
	screen:SetAttribute("DW", 1920)
	screen:SetAttribute("DH", 1080)
	screen.Parent = gui
	local source = templateGui()
	local root = if source ~= nil then source:FindFirstChild("Screen") else nil
	if root ~= nil then
		for _, name in { "XPFeed", "CoinFeed", "Currency", "FlyingCoins" } do
			local part = root:FindFirstChild(name)
			if part ~= nil and (coins or name == "XPFeed" or name == "CoinFeed") then
				part:Clone().Parent = screen
			end
		end
		return { Gui = gui, Screen = screen, From = (source :: ScreenGui):GetFullName() }
	end
	contractTree(screen)
	return { Gui = gui, Screen = screen, From = "CONTRACT" }
end

-- 4 players: the viewer is 1 (pink, team 1); even ids lime (team 2)
local function world(): any
	local store = Store.new()
	store:SetTeam(1, "Pink", PINK)
	store:SetTeam(2, "Lime", LIME)
	for id, name in { "Liam", "VEXA", "OKKO", "FROND" } do
		store:ApplyAttribute(id, ATTR.DisplayName, name)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store.Match.MatchId = "match-1"
	store.Profile = { Level = 3, Currency = 1000 }
	return store
end

local function bind(b: Bench, transitions: any?, store: any?): any
	return XPFeed.new({ Screen = b.Screen, Store = store or world(), Gui = b.Gui, Transitions = transitions or IDLE })
end

local function frameAt(now: number, device: string?): { [string]: any }
	return { Dt = 1 / 60, Now = now, ServerNow = now, Device = device or "KeyboardMouse" }
end

-- steps from `from` to `to` at 60 fps (the last frame lands on `to`); `each(now)` after every frame
local function run(binder: any, from: number, to: number, info: any?, device: string?, each: ((now: number) -> ())?)
	local now = from
	while now < to - 1e-9 do
		now = math.min(now + 1 / 60, to)
		binder:Step(frameAt(now, device), info or { Visible = true, MapOpen = false })
		if each ~= nil then
			each(now)
		end
	end
end

local function setup(): (any, Bench)
	local b = bench()
	local xp = bind(b)
	xp:Step(frameAt(T0), { MapOpen = false })
	return xp, b
end

local function lineGui(b: Bench, n: number): GuiObject?
	local feed = b.Screen:FindFirstChild("XPFeed")
	local found = if feed ~= nil then feed:FindFirstChild("Line_" .. n) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function part(line: Instance?, name: string): any
	return if line ~= nil then line:FindFirstChild(name, true) else nil
end

-- Colours read back from instances are 32-bit floats: compare within a hair
local function same(a: Color3?, b: Color3): boolean
	return a ~= nil and math.abs(a.R - b.R) < 2e-3 and math.abs(a.G - b.G) < 2e-3 and math.abs(a.B - b.B) < 2e-3
end

local function runtimeLeft(root: Instance): number
	local left = 0
	for _, d in root:GetDescendants() do
		for name, value in d:GetAttributes() do
			if value == true and string.sub(name, -7) == "Runtime" then
				left += 1
				break
			end
		end
	end
	return left
end

-- a stand-in UiScreens.Transitions whose fade runs while `state.Running`
local function transitionsOf(state: { Running: boolean }): any
	return {
		IsRunning = function(_gui: Instance): boolean
			return state.Running
		end,
	}
end

-- a screen fade's first frame under `root` (UiScreens.Transitions): every transparency under 1 recorded and driven to 1;
-- the returned settle() writes the recorded values back, as the fade does when it ends
local function screenFade(root: Instance): () -> ()
	local entries: { { any } } = {}
	local function take(item: Instance, property: string)
		local p: any = item
		if p[property] < 1 then
			table.insert(entries, { item, property, p[property] })
			p[property] = 1
		end
	end
	for _, item in root:GetDescendants() do
		if item:IsA("GuiObject") then
			take(item, "BackgroundTransparency")
			if item:IsA("TextLabel") then
				take(item, "TextTransparency")
			elseif item:IsA("ImageLabel") then
				take(item, "ImageTransparency")
			end
		elseif item:IsA("UIStroke") then
			take(item, "Transparency")
		end
	end
	return function()
		for _, entry in entries do
			local p: any = entry[1]
			p[entry[2]] = entry[3]
		end
	end
end

------------------------------------------------------------------------------------------------
-- GameplayHUDNew on a copy of the template (Final + its children), as FinalHud's rig
------------------------------------------------------------------------------------------------

local function hudWorld(): any
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
	for id = 1, 8 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id <= 4 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, 0)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.Alive, true)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for name, value in {
		[ATTR.WeaponPrimary] = "InkShotgun",
		[ATTR.WeaponSecondary] = "InkPistol",
		[ATTR.WeaponUtility] = "InkGrenade",
		[ATTR.ActiveSlot] = 1,
	} :: { [string]: any } do
		store:ApplyAttribute(1, name, value)
	end
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now + 75, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 0 }, { Id = 2, Score = 0 } }, Combatants = {} })
	store.Profile = { Level = 3, Currency = 500 }
	return store
end

type Rig = { Host: Folder, Gui: ScreenGui, Store: any, Hud: any, T: number, S0: number }

local function rig(source: ScreenGui): Rig?
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	if gui == nil then
		host:Destroy()
		return nil
	end
	local actions = setmetatable({}, {
		__index = function(_, _name: string)
			return function() end
		end,
	})
	local store = hudWorld()
	local motion = HudMotion.new()
	motion:Intro(0)
	local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions :: any, Motion = motion })
	return { Host = host, Gui = gui, Store = store, Hud = hud, T = 0, S0 = Workspace:GetServerTimeNow() }
end
local function stepT(r: Rig, n: number, info: { [string]: any }?)
	local i = info or {}
	for _ = 1, n do
		r.T += 1 / 60
		r.Hud:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.S0 + r.T, Device = i.Device or "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = i.MapOpen == true, BoardOpen = false })
	end
end
local function childOf(r: Rig, name: string): any
	local fin = r.Hud._final
	if fin == nil then
		return nil
	end
	for _, c in fin._children do
		if c.Name == name then
			return c.Binder
		end
	end
	return nil
end

-- the warnings the HUD's binders print while `body` runs (LogService delivers them a resumption late)
local PREFIXES = { "[GameplayHUDNew", "[GameplayScreen", "[Final", "[Announce", "[Roster", "[Coins", "[Goo", "[StripFeed", "[Trythis" }
local function warningsDuring(body: () -> ()): { string }
	local seen: { string } = {}
	local connection = LogService.MessageOut:Connect(function(message: string, kind: Enum.MessageType)
		if kind == Enum.MessageType.MessageWarning or kind == Enum.MessageType.MessageError then
			for _, prefix in PREFIXES do
				if string.find(message, prefix, 1, true) ~= nil then
					table.insert(seen, message)
					break
				end
			end
		end
	end)
	local ok, err = pcall(body)
	task.wait()
	task.wait()
	connection:Disconnect()
	if not ok then
		error(err, 0)
	end
	return seen
end

------------------------------------------------------------------------------------------------
-- Cases
------------------------------------------------------------------------------------------------

return function(t: TestKit.Context)
	local itXP: (string, () -> ()) -> () = if XPFeed ~= nil
		then t.it
		else function(name: string, _body: () -> ())
			t.skip(name .. " [skipped: GameplayHUDNew.Final.XPFeed is not in the place]", function() end)
		end
	-- the whole-template case needs the real template (the CONTRACT tree carries only the feed)
	local itRig: (string, () -> ()) -> () = if XPFeed ~= nil and templateGui() ~= nil
		then t.it
		else function(name: string, _body: () -> ())
			t.skip(name .. " [skipped: no template with Screen.XPFeed yet]", function() end)
		end

	t.describe("Final.XPFeed (pure)", function()
		itXP("words a line \"[+N Coins] Kind\" around its number (D34): Kill / Headshot / Dominating / Assist", function()
			local pre, num, post, word = XPFeed.wordsFor("Splat", 5)
			t.expect(pre .. num .. post).toBe("[+5 Coins] Kill")
			t.expect(num).toBe("5")
			t.expect(word).toBe("Kill")
			t.expect(table.concat({ XPFeed.wordsFor("Headshot", 3) }, "|")).toBe("[+|3| Coins] Headshot|Headshot")
			t.expect(select(3, XPFeed.wordsFor("Dominating", 5))).toBe(" Coins] Dominating")
			t.expect(select(3, XPFeed.wordsFor("Assist", 3))).toBe(" Coins] Assist")
			t.expect(select(3, XPFeed.wordsFor("Bounty", 7, "Bounty!"))).toBe(" Coins] Bounty") -- another kind: its label
			t.expect(select(2, XPFeed.wordsFor("Splat", 4.6))).toBe("5")
			-- the measure: FredokaOne, whole sizes, kerning in; "" is nothing
			t.expect(XPFeed.textWidth("", 22)).toBe(0)
			t.expect(XPFeed.textWidth("[+5 Coins] Kill", 22)).toBeGreaterThan(100)
			t.expect(XPFeed.textWidth("[+5 Coins] Kill", 22)).toBeLessThan(130)
			t.expect(XPFeed.textWidth("[+5 Coins] Kill", 21.6)).toBe(XPFeed.textWidth("[+5 Coins] Kill", 22))
			t.expect(XPFeed.Defaults.MaxLines).toBe(4)
			t.expect(XPFeed.Defaults.TouchMaxLines).toBe(2)
		end)

		itXP("XP10 (2026-10-28): the kill streak's pose: it splats in wide and flat, settles, then dries thin and is gone by 0.62 s", function()
			local _sx, _sy, a, _core = XPFeed.streakPose(-0.1)
			t.expect(a).toBe(0) -- not before its line shows
			local sx, sy, a1, core = XPFeed.streakPose(0.1)
			t.expect(a1).toBe(1)
			t.expect(sx).toBeGreaterThan(1) -- the outBack overshoot
			t.expect(sy).toBeLessThan(1)
			t.expect(core).toBe(1)
			sx, sy, a1, core = XPFeed.streakPose(0.27)
			t.expect(sx).toBeCloseTo(1, 1e-3)
			t.expect(sy).toBeCloseTo(1, 1e-3)
			t.expect(core).toBe(1)
			sx, sy, a1, core = XPFeed.streakPose(0.5)
			t.expect(core).toBe(0) -- the core dries first (0.18 s from 0.3 s)
			t.expect(a1).toBeGreaterThan(0)
			t.expect(sy).toBeLessThan(1)
			sx, sy, a1, core = XPFeed.streakPose(0.62)
			t.expect(a1).toBe(0)
		end)
	end)

	t.describe("Final.XPFeed (binding)", function()
		itXP("binds only on a Style = \"XP\" coin feed with an XPFeed (D31, D42), reading the CONTRACT's attributes", function()
			local b = bench()
			local xp = bind(b)
			t.expect(xp ~= nil).toBe(true)
			local view = xp:Inspect()
			t.expect(view.Design).toBe("XP")
			t.expect(view.Built).toBe("Template")
			t.expect(view.Count).toBe(0)
			t.expect(view.X).toBeCloseTo(945.65, 1e-3)
			t.expect(view.Bottom).toBeCloseTo(809.8, 1e-3)
			t.expect(view.LineStep).toBeCloseTo(35.5, 1e-3)
			t.expect(view.MaxLines).toBe(4)
			t.expect(view.Box.W).toBeCloseTo(257.3, 0.05)
			t.expect(view.Box.H).toBeCloseTo(70.1, 0.05)
			xp:Destroy()
			local feed = b.Screen:FindFirstChild("CoinFeed") :: Frame
			for _, style in { "Goo", "none" } do
				feed:SetAttribute("Style", if style == "none" then nil else style)
				t.expect(XPFeed.new({ Screen = b.Screen, Store = world(), Gui = b.Gui })).toBeNil()
			end
			feed:SetAttribute("Style", "XP")
			local xpFrame = b.Screen:FindFirstChild("XPFeed") :: Frame
			xpFrame.Parent = nil
			t.expect(XPFeed.new({ Screen = b.Screen, Store = world(), Gui = b.Gui })).toBeNil()
			xpFrame.Parent = b.Screen
			-- a broken template (no Templates.Line) binds nothing
			local templates = xpFrame:FindFirstChild("Templates") :: Frame
			local line = templates:FindFirstChild("Line") :: Frame
			line.Parent = nil
			t.expect(XPFeed.new({ Screen = b.Screen, Store = world(), Gui = b.Gui })).toBeNil() -- (it warns once)
			task.wait() -- LogService delivers that warning a resumption late: here, not in a later case that listens
			task.wait()
			line.Parent = templates
			t.expect(XPFeed.new({ Screen = b.Screen, Store = world(), Gui = b.Gui }) ~= nil).toBe(true)
			b.Gui:Destroy()
		end)
	end)

	t.describe("Final.XPFeed (lines XP1-XP7)", function()
		itXP("words and icons per kind (D34, D35); each line a clone Line_<n> (HudNewRuntime), the template untouched", function()
			local xp, b = setup()
			xp:OnReward({ SPLAT, HEADSHOT, DOMINATING }, T0)
			run(xp, T0, T0 + 1)
			xp:OnReward({ ASSIST }, T0 + 1)
			run(xp, T0 + 1, T0 + 2)
			local lines = xp:Inspect().Lines
			t.expect(#lines).toBe(4)
			local feed = b.Screen:FindFirstChild("XPFeed") :: Frame
			local expected = {
				{ "Assist", "[+3 Coins] Assist", "Icon_Assist" },
				{ "Dominating", "[+5 Coins] Dominating", "Icon_Dominating" },
				{ "Headshot", "[+3 Coins] Headshot", "Icon_Headshot" },
				{ "Splat", "[+5 Coins] Kill", "Icon_Kill" },
			}
			for i, want in expected do
				local line = lines[i]
				t.expect(line.Kind).toBe(want[1])
				t.expect(line.Words).toBe(want[2])
				t.expect(line.Text).toBe(want[2])
				t.expect(line.Icon).toBe(feed:GetAttribute(want[3]))
				local gui = feed:FindFirstChild(line.Name) :: GuiObject
				t.expect(gui ~= nil).toBe(true)
				t.expect(string.match(line.Name, "^Line_%d+$") ~= nil).toBe(true)
				t.expect(gui:GetAttribute("HudNewRuntime")).toBe(true)
				t.expect(gui.Archivable).toBe(false)
				t.expect(gui.Visible).toBe(true)
				-- at rest the words carry no tags; the shade shows the same words; no "Shadow" for UiScale to mirror into
				local text = part(gui, "Text") :: TextLabel
				t.expect(text.Text).toBe(want[2])
				t.expect((part(gui, "Shade") :: TextLabel).Text).toBe(want[2])
				t.expect(part(gui, "Shadow")).toBeNil()
				t.expect((part(gui, "Icon") :: ImageLabel).Image).toBe(feed:GetAttribute(want[3]))
			end
			-- the template line is as authored (no clip, glint or shade in it)
			local template = (feed :: any).Templates.Line
			t.expect(template:FindFirstChild("Clip")).toBeNil()
			t.expect(template.Words:FindFirstChild("Shadow") ~= nil).toBe(true)
			t.expect(template.Words:FindFirstChild("Glint")).toBeNil()
			t.expect((feed :: any).Templates.Visible).toBe(false)
			for _, sample in { "Line1", "Line2" } do
				local s = feed:FindFirstChild(sample)
				if s ~= nil then
					t.expect((s :: GuiObject).Visible).toBe(false) -- the drawn samples never show
				end
			end
			xp:Destroy()
			b.Gui:Destroy()
		end)

		itXP("XP3: one splat's lines arrive 0.18 s apart in order (Splat, Headshot, Dominating); XP1: each shows 0.1 s after", function()
			local xp, b = setup()
			xp:OnReward({ SPLAT, HEADSHOT, DOMINATING }, T0)
			local view = xp:Inspect()
			t.expect(view.Count).toBe(1)
			t.expect(view.Pending).toBe(2)
			t.expect(view.Lines[1].Kind).toBe("Splat")
			t.expect(view.Lines[1].Push).toBeCloseTo(T0, 1e-9)
			t.expect(view.Lines[1].At).toBeCloseTo(T0 + CLEAR, 1e-9)
			run(xp, T0, T0 + 0.05)
			t.expect(xp:Inspect().Lines[1].Shown).toBe(false) -- XP_CLEAR: not yet
			t.expect((lineGui(b, 1) :: GuiObject).Visible).toBe(false)
			run(xp, T0 + 0.05, T0 + CLEAR + 1 / 60)
			t.expect(xp:Inspect().Lines[1].Shown).toBe(true)
			run(xp, T0 + CLEAR + 1 / 60, T0 + STAGGER - 0.01)
			t.expect(xp:Inspect().Count).toBe(1)
			run(xp, T0 + STAGGER - 0.01, T0 + STAGGER + 0.01)
			view = xp:Inspect()
			t.expect(view.Count).toBe(2)
			t.expect(view.Lines[1].Kind).toBe("Headshot")
			t.expect(view.Lines[1].Push).toBeCloseTo(T0 + STAGGER, 1e-9) -- at its own time, not the frame's
			t.expect(view.Lines[1].Shown).toBe(false)
			run(xp, T0 + STAGGER + 0.01, T0 + 2 * STAGGER + 0.01)
			view = xp:Inspect()
			t.expect(view.Count).toBe(3)
			t.expect(view.Pending).toBe(0)
			t.expect(view.Lines[1].Kind).toBe("Dominating")
			t.expect(view.Lines[2].Kind).toBe("Headshot")
			t.expect(view.Lines[3].Kind).toBe("Splat")
			t.expect(view.Lines[1].Push).toBeCloseTo(T0 + 2 * STAGGER, 1e-9)
			-- a quick second splat lands the first one's waiting lines first, in order
			xp:Reset()
			xp:OnReward({ SPLAT, HEADSHOT, DOMINATING }, T0 + 2)
			xp:OnReward({ SPLAT }, T0 + 2.05)
			view = xp:Inspect()
			t.expect(view.Count).toBe(4)
			t.expect(view.Lines[1].Kind).toBe("Splat")
			t.expect(view.Lines[2].Kind).toBe("Dominating")
			t.expect(view.Lines[3].Kind).toBe("Headshot")
			xp:Destroy()
			b.Gui:Destroy()
		end)

		itXP("XP5: newest at the bottom slot, older lines step up 35.5 px on the spring (k 900, c 48) without overlapping", function()
			local xp, b = setup()
			xp:OnReward({ SPLAT, HEADSHOT, DOMINATING }, T0)
			run(xp, T0, T0 + 1.2)
			local lines = xp:Inspect().Lines
			for i, line in lines do
				t.expect(line.Y).toBeCloseTo(809.8 - (i - 1) * 35.5, 0.05)
				t.expect(line.Left + line.Width / 2).toBeCloseTo(945.65, 1e-6) -- centred on the ability row
			end
			-- a new line: the one above steps up on the spring; when the new one shows (0.1 s) it has moved most of the way
			local rise, top = 0, math.huge
			xp:OnReward({ ASSIST }, T0 + 1.2)
			run(xp, T0 + 1.2, T0 + 1.2 + CLEAR, nil, nil, function()
				local y = xp:Inspect().Lines[2].Y
				top = math.min(top, y)
			end)
			rise = 809.8 - xp:Inspect().Lines[2].Y
			t.expect(rise).toBeGreaterThan(28)
			t.expect(rise).toBeLessThan(35.5)
			run(xp, T0 + 1.2 + CLEAR, T0 + 1.6, nil, nil, function()
				top = math.min(top, xp:Inspect().Lines[2].Y)
			end)
			t.expect(xp:Inspect().Lines[2].Y).toBeCloseTo(774.3, 0.6)
			t.expect(774.3 - top).toBeLessThan(1) -- a quick spring: at most a hair past its slot
			t.expect(xp:Inspect().Lines[1].Y).toBeCloseTo(809.8, 1e-6) -- the newest never moves
			t.expect(xp:Inspect().Lines[4].Y).toBeCloseTo(809.8 - 3 * 35.5, 0.6)
			xp:Destroy()
			b.Gui:Destroy()
		end)

		itXP("XP11: the whole feed drawn Grow (1.25) times bigger about the newest line's bottom edge; Grow 1 = as drawn", function()
			local function newest(grow: number?): (any, Bench, any)
				local b = bench()
				if grow ~= nil then
					((b.Screen :: any).XPFeed :: Instance):SetAttribute("Grow", grow)
				end
				local xp = bind(b)
				xp:Step(frameAt(T0), { MapOpen = false })
				xp:OnReward({ SPLAT, HEADSHOT }, T0)
				run(xp, T0, T0 + 1.2)
				return xp, b, xp:Inspect()
			end
			local bigXp, bigB, big = newest(nil) -- the template's own (live) value
			local plainXp, plainB, plain = newest(1)
			t.expect(big.Grow).toBeCloseTo(1.25, 1e-6)
			t.expect(plain.Grow).toBeCloseTo(1, 1e-6)
			-- the design box stays the template's; the parts are posed in one 1.25 x smaller, so they draw 1.25 x bigger
			t.expect(big.Box.W).toBeCloseTo(257.3, 0.05)
			t.expect(big.Box.H).toBeCloseTo(70.1, 0.05)
			t.expect(big.DrawBox.W).toBeCloseTo(257.3 / 1.25, 0.05)
			t.expect(big.DrawBox.H).toBeCloseTo(70.1 / 1.25, 0.05)
			t.expect(plain.DrawBox.H).toBeCloseTo(70.1, 0.05)
			t.expect(big.Scale).toBeCloseTo(plain.Scale * 1.25, 1e-6)
			t.expect(big.TextPx).toBe(math.round(21.5 * big.Scale))
			t.expect(big.TextPx).toBeGreaterThan(plain.TextPx)
			-- each line in the Screen's design px: height, centre line, bottom edge, width
			local function drawn(view: any, b: Bench, i: number): (number, number, number, number)
				local gui = lineGui(b, view.Lines[i].Id) :: GuiObject
				local box = view.Box
				local h = gui.Size.Y.Scale * box.H
				local cy = box.Y + gui.Position.Y.Scale * box.H
				return h, cy, box.X + gui.Position.X.Scale * box.W, gui.Size.X.Scale * box.W
			end
			local bh, bcy, bcx, bw = drawn(big, bigB, 1)
			local ph, pcy, pcx, pw = drawn(plain, plainB, 1)
			t.expect(bh).toBeCloseTo(ph * 1.25, 1e-3)
			t.expect(bcy + bh / 2).toBeCloseTo(pcy + ph / 2, 1e-3) -- the newest line's bottom edge never moves
			t.expect(pcy + ph / 2).toBeCloseTo(809.8 + 34.56 / 2, 0.05)
			t.expect(bcx).toBeCloseTo(945.65, 1e-3) -- still centred on the ability row
			t.expect(pcx).toBeCloseTo(945.65, 1e-3)
			t.expect(bw / pw).toBeGreaterThan(1.15) -- the words at a whole text size: about 1.25 x as wide
			t.expect(bw / pw).toBeLessThan(1.35)
			-- the line above sits 35.5 x 1.25 px higher
			local _, bcy2 = drawn(big, bigB, 2)
			local _, pcy2 = drawn(plain, plainB, 2)
			t.expect(bcy - bcy2).toBeCloseTo(35.5 * 1.25, 0.05)
			t.expect(pcy - pcy2).toBeCloseTo(35.5, 0.05)
			for _, pair in { { bigXp, bigB }, { plainXp, plainB } } do
				pair[1]:Destroy()
				pair[2].Gui:Destroy()
			end
		end)

		itXP("XP1 / D36: the number counts up from 0 in gold, turns white with a x1.18 punch; the words wipe in; one glint", function()
			local xp, b = setup()
			xp:OnReward({ SPLAT }, T0)
			local show = T0 + CLEAR
			local text = part(lineGui(b, 1), "Text") :: TextLabel
			local clip = part(lineGui(b, 1), "Clip") :: Frame
			run(xp, T0, show + 0.05)
			local line = xp:Inspect().Lines[1]
			t.expect(line.Number).toBe(0)
			t.expect(line.Counting).toBe(true)
			t.expect(string.find(text.Text, '<font color="#FFDE36">0</font>', 1, true) ~= nil).toBe(true)
			t.expect(line.Wipe).toBeCloseTo(0, 1e-6)
			t.expect(line.Slide).toBeCloseTo(-14, 1e-4)
			run(xp, show + 0.05, show + 0.13)
			line = xp:Inspect().Lines[1]
			t.expect(line.Wipe > 0 and line.Wipe < 1).toBe(true)
			t.expect(line.Slide > -14 and line.Slide < 0).toBe(true)
			t.expect(clip.ClipsDescendants).toBe(true)
			run(xp, show + 0.13, show + 0.24)
			line = xp:Inspect().Lines[1]
			t.expect(line.Number).toBe(4) -- round(5 x outCubic(0.5))
			t.expect(line.Counting).toBe(true)
			t.expect(clip.ClipsDescendants).toBe(false) -- wiped in
			run(xp, show + 0.24, show + 0.39)
			line = xp:Inspect().Lines[1]
			t.expect(line.Number).toBe(5)
			t.expect(line.Counting).toBe(false)
			t.expect(string.find(text.Text, "color=", 1, true)).toBeNil()
			run(xp, show + 0.39, show + 0.38 + 0.066)
			line = xp:Inspect().Lines[1]
			t.expect(line.Punch).toBeCloseTo(1.18, 0.01)
			t.expect(line.NumberSize ~= nil and line.NumberSize > line.TextSize).toBe(true)
			t.expect(string.find(text.Text, '<font size="' .. tostring(line.NumberSize) .. '">5</font>', 1, true) ~= nil).toBe(true)
			run(xp, show + 0.38 + 0.066, show + 0.75)
			line = xp:Inspect().Lines[1]
			t.expect(line.NumberSize).toBeNil()
			t.expect(text.Text).toBe("[+5 Coins] Kill")
			t.expect(line.Glint).toBeCloseTo(0.5, 0.05)
			t.expect((part(lineGui(b, 1), "Glint") :: TextLabel).Visible).toBe(true)
			run(xp, show + 0.75, show + 1)
			t.expect((part(lineGui(b, 1), "Glint") :: TextLabel).Visible).toBe(false)
			xp:Destroy()
			b.Gui:Destroy()
		end)

		itXP("XP4: the skull stamps; the target spins in + its dot pulses gold; the crown drops + flashes; the badge pops", function()
			local xp, b = setup()
			local now = T0
			local function to(at: number)
				run(xp, now, at)
				now = at
			end
			xp:OnReward({ SPLAT }, T0)
			local show = T0 + CLEAR
			to(show + 0.01)
			local kill = xp:Inspect().Lines[1]
			t.expect(kill.IconScale).toBeGreaterThan(1.25) -- x1.6 -> 0.96 -> 1
			t.expect(kill.Gold).toBe(0)
			t.expect(kill.Pulse).toBeNil()
			to(show + 0.08)
			t.expect(xp:Inspect().Lines[1].IconScale).toBeCloseTo(0.96, 0.01)
			to(show + 0.4)
			t.expect(xp:Inspect().Lines[1].IconScale).toBeCloseTo(1, 1e-3)
			t.expect(xp:Inspect().Lines[1].IconRotation).toBeCloseTo(0, 1e-3)
			-- headshot: spins in from a quarter turn, the whole icon gold, its dot pulsing x1.45
			xp:Reset()
			xp:OnReward({ HEADSHOT }, T0 + 1)
			show = T0 + 1 + CLEAR
			to(show + 0.05)
			local head = xp:Inspect().Lines[1]
			t.expect(head.IconRotation).toBeLessThan(-20)
			t.expect(head.Gold).toBeCloseTo(1, 1e-6)
			local headGui = lineGui(b, head.Id)
			local icon = part(headGui, "Icon") :: ImageLabel
			t.expect(icon.ImageColor3.B).toBeLessThan(0.5) -- gold
			to(show + 0.12 + 0.075)
			head = xp:Inspect().Lines[1]
			local pulse = part(headGui, "Pulse") :: ImageLabel?
			t.expect(pulse ~= nil).toBe(true)
			if pulse ~= nil then
				t.expect(head.Pulse).toBeCloseTo(1.45, 0.02)
				t.expect(pulse.Visible).toBe(true)
				t.expect(pulse.ImageRectSize.X > 0 and pulse:FindFirstChildOfClass("UICorner") ~= nil).toBe(true)
			end
			to(show + 0.6)
			head = xp:Inspect().Lines[1]
			t.expect(head.IconRotation).toBeCloseTo(0, 0.01)
			t.expect(head.Gold).toBe(0)
			if pulse ~= nil then
				t.expect(pulse.Visible).toBe(false)
			end
			t.expect(same(icon.ImageColor3, Color3.new(1, 1, 1))).toBe(true)
			-- dominating: the crown drops in from 10 px above and flashes gold
			xp:OnReward({ DOMINATING }, now)
			show = now + CLEAR
			to(show + 0.02)
			local dom = xp:Inspect().Lines[1]
			t.expect(dom.Kind).toBe("Dominating")
			t.expect(dom.IconDrop).toBeLessThan(-5) -- -10 x (1 - outBack(0.077, 2)) = -6.5
			t.expect(dom.Gold).toBeCloseTo(1, 1e-6)
			to(show + 0.6)
			t.expect(xp:Inspect().Lines[1].IconDrop).toBeCloseTo(0, 1e-3)
			-- assist: the badge pops (x1.3), no gold
			xp:OnReward({ ASSIST }, now)
			show = now + CLEAR
			to(show + 0.1 + 0.132)
			local assist = xp:Inspect().Lines[1]
			t.expect(assist.Kind).toBe("Assist")
			t.expect(assist.Gold).toBe(0)
			t.expect(assist.Pulse).toBeCloseTo(1.3, 0.02)
			to(show + 0.6)
			t.expect(xp:Inspect().Lines[1].Pulse).toBe(1)
			xp:Destroy()
			b.Gui:Destroy()
		end)

		itXP("XP7: a 5th line pushes the oldest out with a quick fade; never more than 4 staying", function()
			local xp, b = setup()
			for i = 0, 4 do
				xp:OnReward({ ASSIST }, T0 + i * 0.3)
				run(xp, T0 + i * 0.3, T0 + (i + 1) * 0.3)
			end
			local view = xp:Inspect()
			local staying = 0
			for _, line in view.Lines do
				if not line.Leaving then
					staying += 1
				end
			end
			t.expect(staying).toBeLessThanOrEqual(4)
			t.expect(lineGui(b, 1)).toBeNil() -- pushed out at 1.2 s, gone 0.2 s later
			t.expect(lineGui(b, 2) ~= nil).toBe(true)
			-- the push-out itself: a quick fade
			xp:Reset()
			for i = 0, 3 do
				xp:OnReward({ ASSIST }, T0 + 2 + i * 0.3)
				run(xp, T0 + 2 + i * 0.3, T0 + 2 + (i + 1) * 0.3)
			end
			local oldest = xp:Inspect().Lines[4]
			xp:OnReward({ ASSIST }, T0 + 3.2)
			run(xp, T0 + 3.2, T0 + 3.2 + 0.075)
			local fading = xp:Inspect().Lines[5]
			t.expect(fading.Id).toBe(oldest.Id)
			t.expect(fading.Leaving).toBe(true)
			t.expect(fading.Alpha > 0 and fading.Alpha < 0.5).toBe(true)
			run(xp, T0 + 3.275, T0 + 3.2 + 0.25)
			t.expect(xp:Inspect().Count).toBe(4)
			xp:Destroy()
			b.Gui:Destroy()
		end)

		itXP("XP6: 3 s after the newest line shows they leave oldest first, 0.08 s apart (fade, rise 10, shrink); a new line keeps them", function()
			local xp, b = setup()
			xp:OnReward({ SPLAT, HEADSHOT, DOMINATING }, T0)
			local lastShow = T0 + 2 * STAGGER + CLEAR
			run(xp, T0, lastShow + 3 - 0.01)
			for _, line in xp:Inspect().Lines do
				t.expect(line.Leaving).toBe(false)
			end
			run(xp, lastShow + 3 - 0.01, lastShow + 3 + 0.02)
			local lines = xp:Inspect().Lines
			t.expect(lines[3].Leaving).toBe(true) -- the oldest (the splat)
			t.expect(lines[2].Leaving).toBe(false)
			t.expect(lines[1].Leaving).toBe(false)
			run(xp, lastShow + 3.02, lastShow + 3 + 0.08 + 0.02)
			lines = xp:Inspect().Lines
			t.expect(lines[2].Leaving).toBe(true)
			t.expect(lines[1].Leaving).toBe(false)
			run(xp, lastShow + 3.1, lastShow + 3 + 0.16 + 0.02)
			t.expect(xp:Inspect().Lines[1].Leaving).toBe(true)
			-- the oldest most of the way out (0.17 s of its 0.25 s): faded, risen toward 10 px, shrunk toward 6 %
			lines = xp:Inspect().Lines
			local oldest = lines[3]
			t.expect(oldest.Alpha).toBeLessThan(0.1)
			t.expect(oldest.Y).toBeLessThan(809.8 - 2 * 35.5 - 8)
			t.expect(oldest.Y).toBeGreaterThan(809.8 - 2 * 35.5 - 10.01)
			local oldGui = lineGui(b, oldest.Id) :: GuiObject
			t.expect(oldGui.Size.Y.Scale).toBeLessThan(34.56 / xp:Inspect().DrawBox.H * 0.95) -- (XP11) posed in the draw box
			run(xp, lastShow + 3.18, lastShow + 3 + 0.16 + 0.35)
			t.expect(xp:Inspect().Count).toBe(0)
			-- a new line before they leave keeps them all up for another 3 s
			xp:OnReward({ SPLAT }, T0 + 10)
			run(xp, T0 + 10, T0 + 12.9)
			xp:OnReward({ ASSIST }, T0 + 12.9)
			run(xp, T0 + 12.9, T0 + 13.5)
			for _, line in xp:Inspect().Lines do
				t.expect(line.Leaving).toBe(false)
			end
			run(xp, T0 + 13.5, T0 + 12.9 + CLEAR + 3 + 0.05)
			t.expect(xp:Inspect().Lines[2].Leaving).toBe(true)
			xp:Destroy()
			b.Gui:Destroy()
		end)
	end)

	t.describe("Final.XPFeed (ink, phones, map)", function()
		itXP("XP2: the blot splats on in your team's ink and dries by 0.6 s, 4 droplets fly; GooFx = false: none", function()
			-- (2026-10-28) a Kill line's streak throws droplets of its own (XP10's case counts those): off here
			local b = bench()
			local xpFrame = b.Screen:FindFirstChild("XPFeed")
			if xpFrame ~= nil then
				xpFrame:SetAttribute("KillStreak", false)
			end
			local xp = bind(b)
			xp:Step(frameAt(T0), { MapOpen = false })
			xp:OnReward({ SPLAT }, T0)
			local show = T0 + CLEAR
			run(xp, T0, show + 0.05)
			local gui = lineGui(b, 1)
			local blot = part(gui, "Blot") :: ImageLabel
			local rim = part(gui, "BlotRim") :: ImageLabel
			t.expect(same(blot.ImageColor3, PINK)).toBe(true) -- the viewer's team (1) ink
			t.expect(xp:Inspect().Lines[1].Ink).toBe(PINK:ToHex())
			t.expect(blot.Visible).toBe(true)
			t.expect(rim.Visible).toBe(true)
			t.expect(blot.ImageTransparency).toBeLessThan(0.5)
			local feed = b.Screen:FindFirstChild("XPFeed") :: Frame
			local drops = 0
			for _, d in feed:GetChildren() do
				if d.Name == "GooFx" and d:IsA("Frame") and d.Visible and same(d.BackgroundColor3, PINK) then
					drops += 1
				end
			end
			t.expect(drops).toBe(4)
			run(xp, show + 0.05, show + 0.62)
			t.expect(blot.Visible).toBe(false) -- dried away
			t.expect(rim.Visible).toBe(false)
			-- a headshot also sparkles (two white strokes)
			xp:OnReward({ HEADSHOT }, T0 + 1)
			run(xp, show + 0.62, T0 + 1 + CLEAR + 0.1)
			local white = 0
			for _, d in feed:GetChildren() do
				if d.Name == "GooFx" and d:IsA("Frame") and d.Visible and same(d.BackgroundColor3, Color3.new(1, 1, 1)) then
					white += 1
				end
			end
			t.expect(white).toBe(2)
			-- GooFx off: the flat look
			b.Screen:SetAttribute("GooFx", false)
			xp:OnReward({ SPLAT }, T0 + 2)
			run(xp, T0 + 1 + CLEAR + 0.1, T0 + 2 + CLEAR + 0.05)
			local newest = xp:Inspect().Lines[1]
			t.expect(newest.Blot).toBe(0)
			t.expect((part(lineGui(b, newest.Id), "Blot") :: ImageLabel).Visible).toBe(false)
			t.expect(xp:Inspect().GooFx).toBe(false)
			xp:Destroy()
			b.Gui:Destroy()
			-- a free-for-all (no team): your own paint
			local b2 = bench()
			local store = world()
			store:ApplyAttribute(1, ATTR.TeamId, 0)
			local ffa = bind(b2, nil, store)
			ffa:OnReward({ SPLAT }, T0)
			t.expect(ffa:Inspect().Lines[1].Ink).toBe(store:InkColor(1):ToHex())
			ffa:Destroy()
			b2.Gui:Destroy()
		end)

		itXP("XP10 (2026-10-28): a Kill line splats a goo streak in your ink behind it, throws droplets off both ends, dries by 0.62 s; no other line has one; KillStreak = false: none", function()
			local b = bench()
			local templates = b.Screen:FindFirstChild("XPFeed") and (b.Screen :: any).XPFeed:FindFirstChild("Templates")
			local template = if templates ~= nil then templates:FindFirstChild("Line") else nil
			if template == nil or template:FindFirstChild("Streak") == nil then
				-- the CONTRACT tree (no template yet) has no streak parts: nothing to draw
				local plain = bind(b)
				t.expect(plain:Inspect().KillStreak).toBe(false)
				plain:Destroy()
				b.Gui:Destroy()
				return
			end
			local xp = bind(b)
			xp:Step(frameAt(T0), { MapOpen = false })
			t.expect(xp:Inspect().KillStreak).toBe(true)
			xp:OnReward({ SPLAT, HEADSHOT }, T0)
			local show = T0 + CLEAR
			run(xp, T0, show + 0.1)
			local function lineOf(kind: string): any
				for _, l in xp:Inspect().Lines do
					if l.Kind == kind then
						return l
					end
				end
				return nil
			end
			local kill = lineOf("Splat")
			local streak = part(lineGui(b, kill.Id), "Streak") :: ImageLabel
			local core = part(lineGui(b, kill.Id), "StreakCore") :: ImageLabel
			t.expect(streak ~= nil and core ~= nil).toBe(true)
			t.expect(streak.Visible).toBe(true)
			t.expect(core.Visible).toBe(true)
			t.expect(same(streak.ImageColor3, PINK)).toBe(true) -- the viewer's team ink
			t.expect(kill.Streak).toBeGreaterThan(0.9)
			t.expect(kill.StreakWide).toBeGreaterThan(1) -- splatting in wide
			-- droplets: the blot's 4 and the streak's, 3 off each end
			local feed = b.Screen:FindFirstChild("XPFeed") :: Frame
			local drops = 0
			for _, d in feed:GetChildren() do
				if d.Name == "GooFx" and d:IsA("Frame") and d.Visible and same(d.BackgroundColor3, PINK) then
					drops += 1
				end
			end
			t.expect(drops).toBeGreaterThan(7)
			-- the headshot line (0.18 s later) has no streak
			run(xp, show + 0.1, show + 0.3)
			local head = lineOf("Headshot")
			t.expect(head.Streak).toBeNil()
			t.expect(part(lineGui(b, head.Id), "Streak")).toBeNil()
			-- dried away by 0.62 s
			run(xp, show + 0.3, show + 0.7)
			t.expect(lineOf("Splat").Streak).toBe(0)
			t.expect(streak.Visible).toBe(false)
			t.expect(core.Visible).toBe(false)
			xp:Destroy()
			b.Gui:Destroy()
			-- the switch: KillStreak = false, no streak
			local b2 = bench()
			local b2Feed = (b2.Screen :: any).XPFeed :: Instance
			b2Feed:SetAttribute("KillStreak", false)
			local off = bind(b2)
			off:OnReward({ SPLAT }, T0)
			run(off, T0, T0 + CLEAR + 0.1)
			t.expect(off:Inspect().KillStreak).toBe(false)
			t.expect(off:Inspect().Lines[1].Streak).toBeNil()
			t.expect(part(lineGui(b2, off:Inspect().Lines[1].Id), "Streak")).toBeNil()
			off:Destroy()
			b2.Gui:Destroy()
		end)

		itXP("XP9: on phones the newest 2 lines, the feed 98.8 px higher (PhoneLayout off: as on PC); hidden under the big map", function()
			local xp, b = setup()
			xp:OnReward({ SPLAT, HEADSHOT, DOMINATING }, T0)
			run(xp, T0, T0 + 1, nil, "Touch")
			local view = xp:Inspect()
			t.expect(view.Phone).toBe(true)
			t.expect(view.MaxLines).toBe(2)
			-- (2026-10-27, lead; device check P3) TouchDY is design px of a 1080-high Screen turned into the feed's own scale
			-- (view.Scale): -98.8 where the feed scales with the height (16:9 and wider), more on narrower screens
			local screenH = b.Screen.AbsoluteSize.Y
			local wantDY = if screenH > 1 and view.Scale > 0 then -98.8 * (screenH / 1080) / view.Scale else -98.8
			t.expect(view.DY).toBeCloseTo(wantDY, 1e-6)
			t.expect(view.Count).toBe(2) -- the splat line was pushed out when the 3rd came
			t.expect(view.Lines[1].Kind).toBe("Dominating")
			t.expect(view.Lines[1].Y).toBeCloseTo(809.8 + wantDY, 0.05)
			t.expect(view.Lines[2].Y).toBeCloseTo(809.8 + wantDY - 35.5, 0.05)
			-- back on PC: the same lines at the PC spot
			run(xp, T0 + 1, T0 + 1.1)
			view = xp:Inspect()
			t.expect(view.Phone).toBe(false)
			t.expect(view.MaxLines).toBe(4)
			t.expect(view.Lines[1].Y).toBeCloseTo(809.8, 0.05)
			-- PhoneLayout = false: Touch keeps the PC layout
			b.Screen:SetAttribute("PhoneLayout", false)
			run(xp, T0 + 1.1, T0 + 1.2, nil, "Touch")
			t.expect(xp:Inspect().Phone).toBe(false)
			b.Screen:SetAttribute("PhoneLayout", nil)
			-- the big map hides the feed; closing it brings it back
			local feed = b.Screen:FindFirstChild("XPFeed") :: Frame
			run(xp, T0 + 1.2, T0 + 1.3, { MapOpen = true })
			t.expect(feed.Visible).toBe(false)
			t.expect(xp:Inspect().MapOpen).toBe(true)
			run(xp, T0 + 1.3, T0 + 1.4)
			t.expect(feed.Visible).toBe(true)
			xp:Destroy()
			b.Gui:Destroy()
		end)
	end)

	t.describe("Final.XPFeed (coins XP8)", function()
		itXP("CoinOrigin points at the newest line's number (of a kind, or the line it was given until it's gone)", function()
			local xp, b = setup()
			t.expect(xp:CoinOrigin()).toBeNil()
			t.expect((xp:CoinOriginDesign())).toBeNil()
			xp:OnReward({ SPLAT, HEADSHOT }, T0)
			run(xp, T0, T0 + 1)
			local view = xp:Inspect()
			local head = view.Lines[1]
			local origin, key = xp:CoinOriginDesign("Headshot")
			t.expect(key).toBe(head.Id)
			t.expect(origin ~= nil).toBe(true)
			local _, killKey = xp:CoinOriginDesign("Splat")
			t.expect(killKey).toBe(view.Lines[2].Id)
			t.expect(select(2, xp:CoinOriginDesign())).toBe(head.Id) -- no kind: the newest
			-- on screen: inside the drawn number of the headshot line's words
			local abs = xp:CoinOrigin("Headshot")
			local text = part(lineGui(b, head.Id), "Text") :: TextLabel
			if abs ~= nil and text.AbsoluteSize.X > 0 then
				local px = view.TextPx
				local pre = XPFeed.textWidth("[+", px)
				local num = XPFeed.textWidth("3", px)
				t.expect(abs.X).toBeCloseTo(text.AbsolutePosition.X + pre + num / 2, 1.5)
				t.expect(abs.Y > text.AbsolutePosition.Y - 2 and abs.Y < text.AbsolutePosition.Y + text.AbsoluteSize.Y).toBe(true)
				-- the design point is that spot in the Screen's 1920 x 1080 scale (the flying coins' space)
				local screen = b.Screen
				t.expect((origin :: Vector2).X).toBeCloseTo((abs.X - screen.AbsolutePosition.X) / screen.AbsoluteSize.X * 1920, 1e-3)
				t.expect((origin :: Vector2).Y).toBeCloseTo((abs.Y - screen.AbsolutePosition.Y) / screen.AbsoluteSize.Y * 1080, 1e-3)
			end
			-- the design math: the digits' middle 4 px above the line's centre (as laid out at 16:9)
			t.expect(head.NumberX).toBeCloseTo(head.Left + 44 + XPFeed.textWidth("[+", view.TextPx) / view.Scale + XPFeed.textWidth("3", view.TextPx) / view.Scale / 2, 1e-6)
			-- the line it was given follows it up a row; once gone, nothing
			xp:OnReward({ DOMINATING }, T0 + 1)
			run(xp, T0 + 1, T0 + 1.6)
			local moved = xp:CoinOriginDesign(nil, key)
			t.expect(moved ~= nil and (moved :: Vector2).Y < (origin :: Vector2).Y - 10).toBe(true)
			xp:Reset()
			t.expect((xp:CoinOriginDesign(nil, key))).toBeNil()
			xp:Destroy()
			b.Gui:Destroy()
		end)

		itXP("Final.Coins in the XP style: no orange line; the pill and flying coins as today, leaving the origin, timed like the lines", function()
			local b = bench(true)
			local store = world()
			local coins = Coins.new({ Screen = b.Screen, Store = store, Gui = b.Gui, Now = T0, Transitions = IDLE }) :: any
			coins:Step(frameAt(T0), { Visible = true, MapOpen = false })
			local view = coins:Inspect()
			t.expect(view.Style).toBe("XP")
			t.expect(view.Built.CoinFeed).toBe("Template")
			t.expect(view.CoinOrigin).toBe(false)
			local asked: { { any } } = {}
			coins:SetCoinOrigin(function(kind: string?, key: any?): (Vector2?, any?)
				table.insert(asked, { kind, key })
				if key == nil then
					return Vector2.new(900, 800), if kind == "Splat" then 7 else 8
				end
				if key == 7 then
					return Vector2.new(910, 760), 7
				end
				return nil, nil -- that line is gone: the coins keep the spot they had
			end)
			t.expect(coins:Inspect().CoinOrigin).toBe(true)
			coins:OnReward({ SPLAT, HEADSHOT }, T0, nil)
			local flying = coins._flying
			t.expect(#flying).toBe(3) -- coinCount(5)
			t.expect(flying[1].X).toBe(900)
			t.expect(flying[1].Y).toBe(800)
			t.expect(flying[1].Key).toBe(7)
			t.expect(flying[1].At).toBeCloseTo(T0 + CLEAR + Coins.XPFlyAfter, 1e-9) -- once the line has shown and counted
			local feed = b.Screen:FindFirstChild("CoinFeed") :: Frame
			run(coins, T0, T0 + 0.3)
			view = coins:Inspect()
			t.expect(view.Main).toBeNil()
			t.expect(view.Bonuses).toBeNil() -- (2026-10-28, old HUD cleanup stage 3) no coin line: no rows in Inspect either
			t.expect(feed.Visible).toBe(false)
			-- the template's orange parts stay hidden where it has them (2026-10-28: Coins builds none; the CONTRACT tree
			-- has none)
			local unit = feed:FindFirstChild("Unit")
			t.expect(unit == nil or not (unit :: GuiObject).Visible).toBe(true)
			-- the headshot's coins: the XP stagger (0.18 s), not the orange line's 0.35
			local headAt = nil
			for _, f in coins._flying do
				if f.Kind == "Headshot" and headAt == nil then
					headAt = f.At
				end
			end
			t.expect(headAt).toBeCloseTo(T0 + STAGGER + CLEAR + Coins.XPFlyAfter, 1e-9)
			-- as they leave, the origin is asked again with the line's key (it may have stepped up)
			run(coins, T0 + 0.3, T0 + CLEAR + Coins.XPFlyAfter + 0.02)
			t.expect(coins._flying[1].X).toBe(910)
			t.expect(coins._flying[1].Y).toBe(760)
			t.expect(coins._flying[1].Started).toBe(true)
			-- the pill comes in and counts the coins as today
			run(coins, T0 + 0.44, T0 + 2)
			view = coins:Inspect()
			t.expect(view.Pill.Shown).toBe(true)
			t.expect(view.Earned).toBe(8)
			t.expect(view.Balance).toBe(1008)
			t.expect(feed.Visible).toBe(false)
			coins:Destroy()
			b.Gui:Destroy()
			-- no origin set: the coins leave the coin feed's centre
			local b2 = bench(true)
			local plain = Coins.new({ Screen = b2.Screen, Store = world(), Gui = b2.Gui, Now = T0, Transitions = IDLE }) :: any
			plain:OnReward({ SPLAT }, T0, nil)
			local box = plain._feedBox
			t.expect(plain._flying[1].X).toBeCloseTo(box.X + box.W / 2, 1e-6)
			t.expect(plain._flying[1].Y).toBeCloseTo(box.Y + box.H / 2, 1e-6)
			plain:Destroy()
			b2.Gui:Destroy()
		end)

		itXP("(2026-10-28) Final.Coins without Style = \"XP\" (absent or \"Goo\", the old rollback) is the XP style too: no orange line, the coins from the origin, timed like the lines", function()
			for _, style in { "none", "Goo" } do
				local b = bench(true)
				local feed = b.Screen:FindFirstChild("CoinFeed") :: Frame
				feed:SetAttribute("Style", if style == "none" then nil else style)
				local coins = Coins.new({ Screen = b.Screen, Store = world(), Gui = b.Gui, Now = T0, Transitions = IDLE }) :: any
				coins:SetCoinOrigin(function(): (Vector2?, any?)
					return Vector2.new(1, 1), 1
				end)
				coins:OnReward({ SPLAT, HEADSHOT }, T0, nil)
				t.expect(coins._flying[1].At).toBeCloseTo(T0 + CLEAR + Coins.XPFlyAfter, 1e-9)
				t.expect(coins._flying[1].X).toBe(1) -- the origin (the orange line's main coin before 2026-10-28)
				run(coins, T0, T0 + 1.4)
				local view = coins:Inspect()
				t.expect(view.Style).toBe("XP")
				t.expect(view.Main).toBeNil()
				t.expect(view.Earned).toBe(8)
				t.expect(feed.Visible).toBe(false)
				coins:Destroy()
				b.Gui:Destroy()
			end
			-- and an XP Feed never binds on it (so such a template shows no coin line at all since 2026-10-28)
			local b = bench()
			local feed = b.Screen:FindFirstChild("CoinFeed") :: Frame
			feed:SetAttribute("Style", nil)
			t.expect(XPFeed.new({ Screen = b.Screen, Store = world(), Gui = b.Gui })).toBeNil()
			b.Gui:Destroy()
		end)

		itRig("Final on the template (GameplayHUDNew): XPFeed bound, Coins in the XP style wired to it, no warning, nothing left", function()
			local r = rig(templateGui() :: ScreenGui)
			if r == nil or r.Hud == nil then
				t.fail("no binder for the template")
				return
			end
			local warnings = warningsDuring(function()
				stepT(r, 60)
				local i = r.Hud:Inspect()
				t.expect(i.Design).toBe("Final")
				local children = if i.Final ~= nil then i.Final.Children else {}
				t.expect(type(children.XPFeed) == "table" and children.XPFeed.Design).toBe("XP")
				t.expect(type(children.Coins) == "table" and children.Coins.Style).toBe("XP")
				t.expect(type(children.Coins) == "table" and children.Coins.CoinOrigin).toBe(true)
				local xp = childOf(r, "XPFeed")
				local coins = childOf(r, "Coins")
				t.expect(xp ~= nil and coins ~= nil).toBe(true)
				-- a headshot splat
				r.Store:ApplyAttribute(1, ATTR.Kills, 1)
				r.Store:ApplyAttribute(5, ATTR.Alive, false)
				r.Hud:OnEvent("CombatantEliminated", { VictimId = 5, KillerId = 1, VictimName = "P5", KillerName = "P1", WeaponId = "InkShotgun", Headshot = true, Position = Vector3.zero }, r.T)
				r.Hud:OnReward({ SPLAT, HEADSHOT }, r.T)
				local start = r.T
				stepT(r, 15)
				local view = xp:Inspect()
				t.expect(view.Count).toBe(2)
				t.expect(view.Lines[1].Kind).toBe("Headshot")
				t.expect(coins:Inspect().Main).toBeNil()
				-- each line's coins wait for that line (its key) and leave from its number as they go
				local keys = {}
				for _, f in coins._flying do
					keys[f.Kind] = f.Key
				end
				t.expect(keys.Splat).toBe(view.Lines[2].Id)
				t.expect(keys.Headshot).toBe(view.Lines[1].Id)
				while r.T < start + STAGGER + CLEAR + Coins.XPFlyAfter + 0.05 do
					stepT(r, 1)
				end
				for _, f in coins._flying do
					if f.Started and f.Kind == "Splat" then
						local spot = xp:CoinOriginDesign(nil, f.Key)
						if spot ~= nil then
							t.expect(math.abs(f.Y - spot.Y) < 40).toBe(true) -- left from the splat line (one row up by now)
						end
					end
				end
				-- touch and the big map
				stepT(r, 30, { Device = "Touch" })
				t.expect(xp:Inspect().Phone).toBe(true)
				stepT(r, 10, { MapOpen = true })
				local feed = (r.Gui :: any).Screen.XPFeed :: Frame
				t.expect(feed.Visible).toBe(false)
				stepT(r, 240)
				t.expect(feed.Visible).toBe(true)
				t.expect(xp:Inspect().Count).toBe(0)
			end)
			t.expect(table.concat(warnings, " | ")).toBe("")
			r.Hud:Destroy()
			task.wait()
			t.expect(runtimeLeft(r.Gui)).toBe(0)
			local leftovers = 0
			for _, d in ((r.Gui :: any).Screen.XPFeed :: Instance):GetDescendants() do
				if d.Name == "GooFx" or string.match(d.Name, "^Line_%d+$") ~= nil then
					leftovers += 1
				end
			end
			t.expect(leftovers).toBe(0)
			r.Host:Destroy()
		end)
	end)

	t.describe("Final.XPFeed (fades, shades, lifecycle)", function()
		itXP("bound during the screen's fade: no writes then, the authored looks read once it rests (the fade trap)", function()
			local b = bench()
			local state = { Running = true }
			local settle = screenFade(b.Screen)
			local xp = bind(b, transitionsOf(state))
			t.expect(xp:Inspect().Looked).toBe(false)
			t.expect(xp:Inspect().Fading).toBe(true)
			xp:OnReward({ SPLAT }, T0)
			run(xp, T0, T0 + 0.6)
			local gui = lineGui(b, 1)
			local text = part(gui, "Text") :: TextLabel
			t.expect(text.TextTransparency).toBeCloseTo(1, 1e-3) -- copied mid-fade, left to the fade
			state.Running = false
			settle()
			run(xp, T0 + 0.6, T0 + 1)
			t.expect(xp:Inspect().Looked).toBe(true)
			t.expect(text.TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect((text:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency).toBeCloseTo(0.72, 0.01)
			local shade = part(gui, "Shade") :: TextLabel
			t.expect(shade.TextTransparency).toBeCloseTo(0.58, 0.01)
			t.expect((shade:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency).toBeCloseTo(0.58, 0.01)
			t.expect((part(gui, "Icon") :: ImageLabel).ImageTransparency).toBeCloseTo(0, 1e-3)
			xp:Destroy()
			b.Gui:Destroy()
		end)

		itXP("the shade (and the glint) lay the words out exactly like them: RichText, whole size, box (the same TextBounds)", function()
			local b = bench()
			local drawn = pcall(function()
				b.Gui.Parent = CoreGui
			end)
			local xp = bind(b)
			xp:OnReward({ SPLAT }, T0)
			-- the words without their colour: the shade's markup (a colour-only <font> leaves no tag at all)
			local function uncoloured(text: string): string
				local stripped = string.gsub(text, ' color="#%x+"', "")
				return (string.gsub(stripped, "<font>(.-)</font>", "%1"))
			end
			local now, measured = T0, 0
			for _, at in { 0.15, 0.3, 0.45, 0.7, 1.2 } do -- counting in gold, punching, at rest
				run(xp, now, T0 + CLEAR + at)
				now = T0 + CLEAR + at
				task.wait()
				local gui = lineGui(b, 1)
				local text = part(gui, "Text") :: TextLabel
				local shade = part(gui, "Shade") :: TextLabel
				local glint = part(gui, "Glint") :: TextLabel
				for _, label in { shade, glint } do
					t.expect(label.RichText).toBe(text.RichText)
					t.expect(label.TextScaled).toBe(false)
					t.expect(label.TextSize).toBe(text.TextSize)
					t.expect(label.FontFace == text.FontFace).toBe(true)
					t.expect(label.Size).toEqual(text.Size)
					t.expect(label.TextXAlignment).toBe(text.TextXAlignment)
					t.expect(label.Text).toBe(uncoloured(text.Text))
				end
				t.expect(text.TextScaled).toBe(false)
				t.expect(math.floor(text.TextSize) == text.TextSize).toBe(true) -- a whole size (Roblox draws whole sizes)
				if drawn and text.TextBounds.X > 0 then
					t.expect(shade.TextBounds.X).toBeCloseTo(text.TextBounds.X, 0.01)
					t.expect(shade.TextBounds.Y).toBeCloseTo(text.TextBounds.Y, 0.01)
					measured += 1
				end
			end
			if drawn then
				t.expect(measured).toBeGreaterThan(0)
			end
			xp:Destroy()
			b.Gui:Destroy()
		end)

		itXP("Reset clears the lines; Destroy leaves nothing it made (no runtime parts, no goo droplets) and the feed as authored", function()
			local xp, b = setup()
			xp:OnReward({ SPLAT, HEADSHOT, DOMINATING }, T0)
			run(xp, T0, T0 + 0.5)
			xp:Reset()
			t.expect(xp:Inspect().Count).toBe(0)
			t.expect(xp:Inspect().Pending).toBe(0)
			local feed = b.Screen:FindFirstChild("XPFeed") :: Frame
			t.expect(runtimeLeft(feed)).toBe(0)
			run(xp, T0 + 0.5, T0 + 1, { MapOpen = true })
			xp:OnReward({ ASSIST }, T0 + 1)
			run(xp, T0 + 1, T0 + 1.3, { MapOpen = true })
			t.expect(feed.Visible).toBe(false)
			xp:Destroy()
			task.wait()
			t.expect(runtimeLeft(b.Screen)).toBe(0)
			local goo = 0
			for _, d in feed:GetDescendants() do
				if d.Name == "GooFx" then
					goo += 1
				end
			end
			t.expect(goo).toBe(0)
			t.expect(feed.Visible).toBe(true)
			b.Gui:Destroy()
		end)
	end)
end
