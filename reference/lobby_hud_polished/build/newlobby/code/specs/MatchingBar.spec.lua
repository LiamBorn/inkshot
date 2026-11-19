--!strict
--[[
	Lobby/MatchingBar (2026-11-02, LobbyHUDNewPolished build, session lhp-matchbar; plan
	reference/lobby_hud_polished/PLAN.md "The Matching Bar", §6 M11, §8, §10 D25-D27; contract build/CONTRACT.md §3.3;
	record build/matchbar/CHANGES.md): the user's Matching Bar (Figma 1528:1946) as the matchmaking screen.
	  * The template: StarterGui.UI.MatchmakingScreen when its Version is "MatchingBar" (after the swap), else
	    Drafts.MatchmakingScreen_V2: settings, switches, parts, anchors, texts sized by the binder, no character art.
	  * Banner.bind's dispatch: Screen.Bar -> the child MatchingBar; Screen.Banner -> the old binder (the rollback).
	  * The MatchingBar binder on a detached clone, moved only by Step: B1 (land and its order), B2 (dots, clock), B3
	    (hover), B4 (cancel), B7 + D25 (the lime ✓), B8, B10 / D27 (the mode fit), B11 (dock), D26 (switches, avatar),
	    the gear link and the clean-up.
	  * The pure parts: the layout (PC, phone x1.25 from the top centre, TV x1.12 in the safe area, the top bar
	    clearance, the dock 62 px up at x0.8, FinalSettings' UI SCALE 0.8 / 1.2), the device rule, the words, colours.
	  * MatchmakingController on the V2 template with a fake environment: Join -> Matching -> Match found! (✓) ->
	    Teleporting...; the ✖ -> Cancelled -> gone; the gamepad link (party + Up -> ✖ -> Down +).
	Detached, non-Archivable clones in ServerStorage (Studio may lay them out at the viewport size: text sizes are
	checked in screen px = design px x height / 1080); nothing stays.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Controller = require(Controllers.MatchmakingController) :: any
local Banner = require(Controllers.MatchmakingController.Banner) :: any
local Bar = require(Controllers.MatchmakingController.Banner.MatchingBar) :: any

local FOLDER = "MatchingBarSpec"
local SCALER_BYTES, SCALER_SUM = 4123, 4277262801
local GREY = Color3.fromRGB(140, 143, 156)
local LIME = Color3.fromRGB(178, 240, 44)
local RED = Color3.fromRGB(255, 80, 64)
local CARD_GREY = Color3.fromRGB(95, 95, 95)
local P = "Screen.Bar.Pose."

-- the Matching Bar template: the live screen once swapped, else the draft
local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("MatchmakingScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "MatchingBar" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("MatchmakingScreen_V2") else nil
	if draft ~= nil and draft:IsA("ScreenGui") and draft:GetAttribute("Version") == "MatchingBar" then
		return draft
	end
	return nil
end

-- the old banner (the rollback): the live screen before the swap, parked in Drafts after it
local function oldTemplate(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("MatchmakingScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "MatchmakingBanner" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local parked = if drafts ~= nil then drafts:FindFirstChild("MatchmakingScreen_Banner") else nil
	if parked ~= nil and parked:IsA("ScreenGui") and parked:GetAttribute("Version") == "MatchmakingBanner" then
		return parked
	end
	return nil
end

local function find(root: Instance, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

local function sum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

local function same(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 0.01 and math.abs(a.G - b.G) < 0.01 and math.abs(a.B - b.B) < 0.01
end

local function holder(): Folder
	local folder = ServerStorage:FindFirstChild(FOLDER)
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = FOLDER
		folder.Archivable = false
		folder.Parent = ServerStorage
	end
	return folder :: Folder
end

local function clone(source: ScreenGui?): ScreenGui
	local gui = ((source or template()) :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Parent = holder()
	return gui
end

-- screen px per design px of a clone (1 when it isn't laid out)
local function unit(gui: ScreenGui): number
	return if gui.AbsoluteSize.Y > 1 then gui.AbsoluteSize.Y / 1080 else 1
end

-- Roblox draws text at most 100 px tall: a bigger label is drawn at 100 px under its own UIScale (x big)
local function bigOf(design: number, u: number): number
	local px = design * u
	return if px > 100 then px / 100 else 1
end

local function hasPose(inst: Instance): boolean
	local scale = inst:FindFirstChild("Pose")
	return scale ~= nil and scale:IsA("UIScale")
end

local function step(b: any, seconds: number)
	for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
		b:Step(1 / 60)
	end
end

local function landed(gui: ScreenGui, actions: any?): any
	local b = Bar.bind(gui, actions or {})
	b:Land("1V1", "MATCHMAKING...", GREY, 45)
	step(b, 1.2)
	return b
end

------------------------------------------------------------------------------------------------
-- the controller rig (fake clock / network / screens)
------------------------------------------------------------------------------------------------

type Rig = { Gui: ScreenGui, Fired: { string }, Calls: { string }, State: { [string]: any } }

local function rig(): Rig
	local gui = clone()
	local fired: { string } = {}
	local calls: { string } = {}
	local state = { Clock = 100, Server = 5000, Invite = nil :: GuiObject? }
	Controller:Stop()
	Controller:UseEnv({
		Clock = function(): number
			return state.Clock
		end,
		ServerNow = function(): number
			return state.Server
		end,
		Fire = function(name: string, payload: any)
			table.insert(fired, name .. " " .. tostring(payload.QueueId))
		end,
		Studio = function(): boolean
			return true
		end,
		Role = function(): string
			return "Lobby"
		end,
		Show = function(): boolean
			table.insert(calls, "Show")
			return true
		end,
		Hide = function(): boolean
			table.insert(calls, "Hide")
			return true
		end,
		Menus = function(): boolean
			return false
		end,
		Teleport = function(): any
			return nil
		end,
		Wipe = function(): any
			return nil
		end,
		Sound = function(_cue: string) end,
		Invite = function(): GuiObject?
			return state.Invite
		end,
		Under = function(): boolean
			return false
		end,
	})
	Controller:Bind(gui)
	return { Gui = gui, Fired = fired, Calls = calls, State = state }
end

local function run(r: Rig, seconds: number)
	for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
		r.State.Clock += 1 / 60
		r.State.Server += 1 / 60
		Controller:Step(1 / 60)
	end
end

local function view(): any
	return Controller:Inspect().Banner or {}
end

return function(t: TestKit.Context)
	t.afterEach(function()
		Controller:Stop()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	----------------------------------------------------------------------------------------------
	t.describe("pure parts", function()
		t.it("speaks the frame's words: 1V1 -> 1v1, MATCHMAKING... -> Matching..., capitals in sentence case", function()
			t.expect(Bar.modeText("1V1")).toBe("1v1")
			t.expect(Bar.modeText("4V4")).toBe("4v4")
			t.expect(Bar.modeText("TDM")).toBe("TDM")
			t.expect(Bar.modeText("SOLO")).toBe("SOLO")
			t.expect(Bar.statusText("MATCHMAKING...")).toBe("Matching...")
			t.expect(Bar.statusText("MATCH FOUND!")).toBe("Match found!")
			t.expect(Bar.statusText("TELEPORTING...")).toBe("Teleporting...")
			t.expect(Bar.statusText("CANCELLED")).toBe("Cancelled")
			t.expect(Bar.statusText("SEARCHING AGAIN...")).toBe("Searching again...")
			t.expect(Bar.statusText("LEAVE THE ROUND")).toBe("Leave the round")
			t.expect(Bar.statusText("COULDN'T START")).toBe("Couldn't start")
			t.expect(Bar.statusText("Already fine")).toBe("Already fine")
		end)

		t.it("maps the model's colours: grey -> white, red -> #FF4F6D, lime stays", function()
			t.expect(same(Bar.statusColor(GREY), Color3.new(1, 1, 1))).toBe(true)
			t.expect(same(Bar.statusColor(RED), Color3.fromRGB(255, 79, 109))).toBe(true)
			t.expect(same(Bar.statusColor(LIME), LIME)).toBe(true)
		end)

		t.it("D27: a mode wider than 100 px of ink shrinks to fit; 1v1 / 2v2 keep the full size", function()
			local ref = { Text = "1v1", Ink = 76.8 }
			t.expect(Bar.fitSize("1v1", 69.3, 100, ref)).toBeCloseTo(69.3, 1e-6)
			t.expect(Bar.fitSize("2v2", 69.3, 100, ref)).toBeCloseTo(69.3, 1e-6)
			local tdm = Bar.fitSize("TDM", 69.3, 100, ref)
			t.expect(tdm < 69.3 and tdm > 50).toBe(true)
			-- the fitted advance is 100 px of ink in FredokaOne terms
			local limit = 100 * Bar.advance("1v1") * 69.3 / 76.8
			t.expect(Bar.advance("TDM") * tdm).toBeCloseTo(limit, 1e-3)
			t.expect(Bar.fitSize("SOLO", 69.3, 100, ref) < tdm).toBe(true)
			t.expect(Bar.fitSize("TDM", 69.3, 200, ref)).toBeCloseTo(69.3, 1e-6) -- ModeFit 200: room enough
		end)

		t.it("lays the bar out from the top centre: PC as drawn, under Roblox's top bar on short screens", function()
			local pc = Bar.layout(Vector2.new(1920, 1080), 0, 58, 0, "PC") :: any
			t.expect(pc.Top).toBeCloseTo(77, 1e-6)
			t.expect(pc.Scale).toBe(1)
			t.expect(pc.CentreX).toBeCloseTo(-8, 1e-6) -- the group's centre x 952
			t.expect(pc.Width).toBeCloseTo(582, 1e-6)
			t.expect(pc.CentreY).toBeCloseTo(77 + 167 / 2, 1e-6)
			local small = Bar.layout(Vector2.new(1366, 768), 0, 58, 0, "PC") :: any
			t.expect(small.Top).toBeCloseTo(64, 1e-6) -- 6 px under the 58 px bar (77 x 0.711 = 54.8 would be under it)
			local wide = Bar.layout(Vector2.new(2560, 1080), 0, 58, 0, "PC") :: any
			t.expect(wide.Top).toBeCloseTo(77, 1e-6)
			t.expect(wide.Width).toBeCloseTo(582, 1e-6) -- 21:9: the same size, the centre stays put
			t.expect(Bar.layout(Vector2.zero, 0, 58, 0, "PC")).toBeNil()
		end)

		t.it("§8: phone x1.25 from the top centre (the ✖ over 44 pt), TV x1.12 inside the 90 % safe area", function()
			local phone = Bar.layout(Vector2.new(844, 390), 0, 0, 0, "Phone") :: any
			local k = 390 / 1080 * 1.25
			t.expect(phone.Scale).toBeCloseTo(1.25, 1e-6)
			t.expect(phone.Top).toBeCloseTo(77 * k, 1e-6)
			t.expect(150 * k > 44).toBe(true) -- the ✖ in pt
			t.expect(phone.Width * phone.Scale).toBeCloseTo(582 * k, 1e-6)
			local phoneBar = Bar.layout(Vector2.new(844, 390), 0, 36, 0, "Phone") :: any
			t.expect(phoneBar.Top).toBeCloseTo(42, 1e-6) -- never under Roblox's top bar
			local custom = Bar.layout(Vector2.new(844, 390), 0, 0, 0, "Phone", { PhoneScale = 1.5 }) :: any
			t.expect(custom.Scale).toBeCloseTo(1.5, 1e-6)
			local tv = Bar.layout(Vector2.new(1920, 1080), 0, 0, 0, "TV") :: any
			t.expect(tv.Scale).toBeCloseTo(1.12, 1e-6)
			t.expect(tv.Top).toBeCloseTo(54 + 77 * 1.12, 1e-6)
			t.expect(tv.CentreX).toBeCloseTo(-8 * 1.12, 1e-6)
			local tablet = Bar.layout(Vector2.new(1024, 768), 0, 0, 0, "Tablet") :: any
			t.expect(tablet.Scale).toBe(1)
			t.expect(tablet.Width).toBeCloseTo(582 * 768 / 1080, 1e-6) -- one rule: scale = height / 1080
		end)

		t.it("B11: docked x0.8 from its top, 62 px up (and Back eases it out on a Back Out curve)", function()
			local docked = Bar.layout(Vector2.new(1920, 1080), 0, 58, 1, "PC") :: any
			t.expect(docked.Scale).toBeCloseTo(0.8, 1e-6)
			t.expect(docked.Top).toBeCloseTo(15, 1e-6)
			t.expect(docked.CentreY).toBeCloseTo(15 + 167 * 0.8 / 2, 1e-6)
			local phone = Bar.layout(Vector2.new(844, 390), 0, 0, 1, "Phone") :: any
			t.expect(phone.Scale).toBeCloseTo(1, 1e-6) -- 1.25 x 0.8
		end)

		t.it("FinalSettings' UI SCALE (0.8 / 1.2) is one more factor from the top centre: dock and phone x1.25 intact", function()
			local big = Bar.layout(Vector2.new(1920, 1080), 0, 0, 0, "PC", { UiScale = 1.2 }) :: any
			t.expect(big.Scale).toBe(1) -- Fit: the setting is drawn by UiScaler's own UIScale
			t.expect(big.Drawn).toBeCloseTo(1.2, 1e-6)
			t.expect(big.Top).toBeCloseTo(77 * 1.2, 1e-6)
			t.expect(big.CentreY).toBeCloseTo(77 * 1.2 + 167 * 1.2 / 2, 1e-6)
			t.expect(big.CentreX).toBeCloseTo(-8 * 1.2, 1e-6)
			local small = Bar.layout(Vector2.new(1920, 1080), 0, 58, 0, "PC", { UiScale = 0.8 }) :: any
			t.expect(small.Top).toBeCloseTo(64, 1e-6) -- 77 x 0.8 = 61.6 would be under Roblox's top bar
			t.expect(small.Drawn).toBeCloseTo(0.8, 1e-6)
			local phone = Bar.layout(Vector2.new(844, 390), 0, 0, 0, "Phone", { UiScale = 1.2 }) :: any
			t.expect(phone.Scale).toBeCloseTo(1.25, 1e-6)
			t.expect(phone.Drawn).toBeCloseTo(1.5, 1e-6)
			t.expect(phone.Width * phone.Drawn < 844).toBe(true) -- fully on screen
			local docked = Bar.layout(Vector2.new(844, 390), 0, 0, 1, "Phone", { UiScale = 1.2 }) :: any
			t.expect(docked.Scale).toBeCloseTo(1, 1e-6) -- 1.25 x 0.8
			t.expect(docked.Drawn).toBeCloseTo(1.2, 1e-6)
			t.expect(docked.Top).toBeCloseTo((77 - 62) * 390 / 1080 * 1.25 * 1.2, 1e-6)
			local tv = Bar.layout(Vector2.new(1920, 1080), 0, 0, 0, "TV", { UiScale = 1.2 }) :: any
			t.expect(tv.Top + 167 * tv.Drawn < 1080 * 0.95).toBe(true) -- inside the safe area
			local own = Bar.layout(Vector2.new(1920, 1080), 0, 0, 0, "PC", { UiScale = 1.2, SelfScale = true }) :: any
			t.expect(own.Scale).toBeCloseTo(1.2, 1e-6) -- the binder draws it: Fit carries the setting
			t.expect(own.Top).toBeCloseTo(big.Top, 1e-6)
			t.expect(own.CentreY).toBeCloseTo(big.CentreY, 1e-6)
		end)

		t.it("the device rule: ForceDevice names it; Touch is a phone under PhoneHeight, else a tablet", function()
			local gui = Instance.new("ScreenGui")
			gui:SetAttribute("ForceDevice", "TV")
			t.expect(Bar.device(gui, 1080)).toBe("TV")
			gui:SetAttribute("ForceDevice", "Touch")
			t.expect(Bar.device(gui, 390)).toBe("Phone")
			t.expect(Bar.device(gui, 768)).toBe("Tablet")
			gui:SetAttribute("PhoneHeight", 800)
			t.expect(Bar.device(gui, 768)).toBe("Phone")
			gui:SetAttribute("ForceDevice", "PC")
			t.expect(Bar.device(gui, 390)).toBe("PC")
			gui:Destroy()
		end)
	end)

	if template() == nil then
		t.skip("Matching Bar template (neither UI.MatchmakingScreen nor Drafts.MatchmakingScreen_V2 is the Matching Bar)", function() end)
		return
	end

	----------------------------------------------------------------------------------------------
	t.describe("the template (Figma 1528:1946)", function()
		t.it("has the screen settings, the marks, the switches and the standard Scaler", function()
			local gui = template() :: ScreenGui
			t.expect(gui:GetAttribute("Version")).toBe("MatchingBar")
			t.expect(gui:GetAttribute("Figma")).toBe("1528:1946 Matching Bar")
			t.expect(gui:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(1080)
			t.expect(gui:GetAttribute("FoundButton")).toBe("Check")
			t.expect(gui:GetAttribute("Character")).toBe("Avatar")
			t.expect(gui:GetAttribute("CardArt")).toBe("Shape")
			t.expect(gui:GetAttribute("ModeFit")).toBe(100)
			t.expect(gui:GetAttribute("PhoneScale")).toBe(1.25)
			t.expect(gui:GetAttribute("TvScale")).toBe(1.12)
			t.expect(gui:GetAttribute("TvSafe")).toBe(0.9)
			t.expect(gui:GetAttribute("UiScaleSelf")).toBe(true) -- the binder draws FinalSettings' UI SCALE itself
			t.expect(gui:GetAttribute("Enabled") ~= false).toBe(true)
			t.expect(gui:GetAttribute("Dock") ~= false).toBe(true)
			t.expect(gui.Enabled).toBe(false)
			t.expect(gui.DisplayOrder).toBe(54)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.DeviceSafeInsets)
			t.expect(gui.ZIndexBehavior).toBe(Enum.ZIndexBehavior.Sibling)
			t.expect(gui.ResetOnSpawn).toBe(false)
			local scaler = gui:FindFirstChild("Scaler")
			t.expect(scaler ~= nil and scaler:IsA("LocalScript")).toBe(true)
			t.expect(#(scaler :: any).Source).toBe(SCALER_BYTES)
			t.expect(sum((scaler :: any).Source)).toBe(SCALER_SUM)
		end)

		t.it("has every part, the ✖ as a non-clipping ImageButton, binder-sized texts, all anchored 0.5, nothing Active", function()
			local gui = template() :: ScreenGui
			local section = find(gui, "Screen.Bar")
			for _, path in Bar.Paths do
				t.expect(find(section, path)).never.toBeNil()
			end
			t.expect(find(gui, P .. "CancelBtn.Hi")).never.toBeNil()
			local cancel = find(gui, P .. "CancelBtn")
			t.expect(cancel:IsA("ImageButton")).toBe(true)
			t.expect(cancel.ClipsDescendants).toBe(false) -- UiFx's 44 px touch hit area is its child
			for _, path in { "Card.Mode", "Panel.Status", "Panel.Clock" } do
				local label = find(gui, P .. path) :: TextLabel
				t.expect(label:IsA("TextLabel")).toBe(true)
				-- (2026-11-18, the new lobby's all-Luckiest Guy round) TextFont "Luckiest" = Luckiest Guy; the rollback restores FredokaOne
				local face = if gui:GetAttribute("TextFont") == "Luckiest" then Enum.Font.LuckiestGuy else Enum.Font.FredokaOne
				t.expect(label.FontFace.Family).toBe(Font.fromEnum(face).Family)
				t.expect(label.TextScaled).toBe(false) -- sized by the binder
				t.expect(label:GetAttribute("FitLine")).toBeNil() -- the Scaler leaves them alone
				t.expect(hasPose(label)).toBe(true)
			end
			t.expect(find(gui, P .. "Card.Mode").TextXAlignment).toBe(Enum.TextXAlignment.Left) -- D27: 1v1's left edge
			local stroke = find(gui, P .. "Card.Mode.UIStroke") :: UIStroke
			t.expect(same(stroke.Color, Color3.new(1, 1, 1))).toBe(true)
			t.expect(stroke.Thickness).toBe(10)
			t.expect(stroke:GetAttribute("BaseThickness")).toBeNil()
			t.expect(find(gui, "Screen.Bar.Fit"):IsA("UIScale")).toBe(true)
			t.expect(find(gui, "Screen.Bar.Pose.Pose"):IsA("UIScale")).toBe(true)
			local off, active = 0, 0
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") then
					if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
						off += 1
					end
					if d.Active and not d:IsA("GuiButton") then
						active += 1
					end
				end
			end
			t.expect(off).toBe(0)
			t.expect(active).toBe(0) -- (10-18 rule: no Active frame over the 3D view)
		end)

		t.it("D26: no character or card picture ships (the avatar is set at runtime; the card is its grey shape)", function()
			local gui = template() :: ScreenGui
			t.expect(find(gui, P .. "Character").Image).toBe("")
			t.expect(same(find(gui, P .. "Card.Shape").ImageColor3, CARD_GREY)).toBe(true)
			local kids = {}
			for _, child in find(gui, P .. "Card"):GetChildren() do
				table.insert(kids, child.Name)
			end
			table.sort(kids)
			t.expect(kids).toEqual({ "Mode", "Shape" })
		end)

		t.it("places the bar at Figma (661, 77): 582 x 167, top centre, aspect-locked", function()
			local section = find(template() :: ScreenGui, "Screen.Bar") :: Frame
			t.expect(section.Position.X.Scale).toBeCloseTo(952 / 1920, 1e-3)
			t.expect(section.Position.Y.Scale).toBeCloseTo(160.5 / 1080, 1e-3)
			t.expect(section.Size.X.Scale).toBeCloseTo(582 / 1920, 1e-3)
			local aspect = section:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint
			t.expect(aspect.AspectRatio).toBeCloseTo(582 / 167, 1e-3)
		end)
	end)

	----------------------------------------------------------------------------------------------
	t.describe("Banner.bind's dispatch", function()
		t.it("the Matching Bar template binds MatchingBar; an empty gui or a bar without its parts binds nothing", function()
			local gui = clone()
			local b = Banner.bind(gui, {})
			t.expect(b).never.toBeNil()
			t.expect(b:Inspect().Design).toBe("MatchingBar")
			b:Destroy()
			t.expect(Banner.bind(Instance.new("ScreenGui"), {})).toBeNil()
			local broken = clone();
			(find(broken, P .. "CancelBtn.Check") :: Instance):Destroy()
			t.expect(Banner.bind(broken, {})).toBeNil()
		end)

		t.it("the old banner (the rollback) still binds its own binder", function()
			local old = oldTemplate()
			if old == nil then
				return -- no old banner in this place
			end
			local b = Banner.bind(clone(old), {})
			t.expect(b).never.toBeNil()
			t.expect(b:Inspect().Design).toBe("MatchmakingBanner")
			b:Destroy()
		end)
	end)

	----------------------------------------------------------------------------------------------
	t.describe("MatchingBar binder", function()
		t.it("B1: lands as an ink splat (x0.2 -> 1.12 -> 1, -6° -> 0), then card, character, mode, status, clock, ✖", function()
			local gui = clone()
			local b = Bar.bind(gui, {})
			t.expect(b:IsGone()).toBe(true)
			t.expect(find(gui, P .. "CancelBtn").Visible).toBe(false)
			b:Land("2V2", "MATCHMAKING...", GREY, 0)
			local pose = find(gui, "Screen.Bar.Pose.Pose") :: UIScale
			t.expect(pose.Scale).toBeCloseTo(0.2, 1e-3)
			t.expect(find(gui, "Screen.Bar.Pose").Rotation).toBeCloseTo(-6, 1e-3)
			step(b, 0.15)
			t.expect(find(gui, P .. "Card.Shape").ImageTransparency).toBe(1) -- the card slides in at +0.18
			step(b, 0.21)
			t.expect(pose.Scale).toBeCloseTo(1.12, 0.01)
			t.expect(find(gui, P .. "Card.Shape").ImageTransparency < 0.5).toBe(true)
			t.expect(find(gui, P .. "CancelBtn").Visible).toBe(false) -- the ✖ pops last (+0.48)
			step(b, 0.2)
			t.expect(find(gui, P .. "CancelBtn").Visible).toBe(true)
			t.expect(find(gui, P .. "CancelBtn.X").Rotation < -10).toBe(true) -- its X spins in from -90°
			step(b, 0.6)
			t.expect(pose.Scale).toBeCloseTo(1, 1e-3)
			t.expect(find(gui, "Screen.Bar.Pose").Rotation).toBeCloseTo(0, 1e-3)
			t.expect(find(gui, P .. "CancelBtn.X").Rotation).toBeCloseTo(0, 0.01)
			t.expect(find(gui, P .. "Card.Mode").Text).toBe("2v2")
			t.expect(find(gui, P .. "Panel.Clock").Text).toBe("0:00")
			t.expect(find(gui, P .. "Panel.Status").TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect(same(find(gui, P .. "Panel.Status").TextColor3, Color3.new(1, 1, 1))).toBe(true)
			t.expect(find(gui, P .. "Pill").ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect(find(gui, P .. "PillLime").ImageTransparency).toBe(1)
			b:Destroy()
		end)

		t.it("sizes the texts itself: screen px = design px x height / 1080, the outline 10 design px (FredokaOne and Luckiest Guy)", function()
			-- FredokaOne px = Figma x 1.155; Luckiest Guy (2026-11-18, the new lobby: TextFont "Luckiest") measures as Figma: 60 / 30 / 40
			for _, lg in { true, false } do
				local gui = clone()
				gui:SetAttribute("TextFont", if lg then "Luckiest" else nil)
				local b = landed(gui)
				local u = unit(gui)
				local modePx, statusPx, clockPx = if lg then 60 else 69.3, if lg then 30 else 34.65, if lg then 40 else 46.2
				t.expect(math.abs(find(gui, P .. "Card.Mode").TextSize - modePx * u) <= 1).toBe(true)
				t.expect(math.abs(find(gui, P .. "Panel.Status").TextSize - statusPx * u) <= 1).toBe(true)
				t.expect(math.abs(find(gui, P .. "Panel.Clock").TextSize - clockPx * u) <= 1).toBe(true)
				t.expect(find(gui, P .. "Card.Mode.UIStroke").Thickness).toBeCloseTo(math.max(1, 10 * u / bigOf(modePx, u)), 0.01)
				-- the "1v1" look: an opaque fill, black 52 % over the card's grey
				t.expect(find(gui, P .. "Card.Mode").TextTransparency).toBeCloseTo(0, 1e-3)
				t.expect(same(find(gui, P .. "Card.Mode").TextColor3, CARD_GREY:Lerp(Color3.new(), 0.52))).toBe(true)
				b:Destroy()
			end
		end)

		t.it("B2: the searching line's dots cycle 3x a second, the clock punches each new second; Teleporting... stays still", function()
			local gui = clone()
			local b = landed(gui)
			local status = find(gui, P .. "Panel.Status") :: TextLabel
			local seen: { [string]: boolean } = {}
			for _ = 1, 24 do
				step(b, 1 / 24)
				seen[status.Text] = true
			end
			t.expect(seen["Matching."] and seen["Matching.."] and seen["Matching..."] or false).toBe(true)
			local clockScale = find(gui, P .. "Panel.Clock.Pose") :: UIScale
			local big = bigOf(46.2, unit(gui))
			b:SetTimer(46, false)
			step(b, 0.06)
			t.expect(clockScale.Scale / big > 1.04).toBe(true)
			step(b, 0.5)
			t.expect(find(gui, P .. "Panel.Clock").Text).toBe("0:46")
			b:SetTimer(47, true) -- frozen: no punch
			step(b, 0.06)
			t.expect(clockScale.Scale).toBeCloseTo(big, 1e-3)
			b:SetStatus("TELEPORTING...", LIME)
			local texts: { [string]: boolean } = {}
			for _ = 1, 24 do
				step(b, 1 / 24)
				texts[status.Text] = true
			end
			t.expect(texts["Teleporting..."]).toBe(true)
			t.expect(texts["Teleporting."] == nil and texts["Teleporting.."] == nil).toBe(true)
			b:Destroy()
		end)

		t.it("B3: hover / select: x1.06, the face 12 % brighter, the X turns 90°; back on leave", function()
			local gui = clone()
			local b = landed(gui)
			local base = find(template() :: ScreenGui, P .. "CancelBtn").Size
			b:Hover(true)
			step(b, 0.3)
			t.expect(find(gui, P .. "CancelBtn").Size.X.Scale / base.X.Scale).toBeCloseTo(1.06, 0.005)
			t.expect(find(gui, P .. "CancelBtn.Hi").BackgroundTransparency).toBeCloseTo(0.88, 0.01)
			t.expect(find(gui, P .. "CancelBtn.X").Rotation).toBeCloseTo(90, 0.5)
			b:Hover(false)
			step(b, 0.6)
			t.expect(find(gui, P .. "CancelBtn").Size.X.Scale / base.X.Scale).toBeCloseTo(1, 0.002)
			t.expect(find(gui, P .. "CancelBtn.Hi").BackgroundTransparency).toBeCloseTo(1, 1e-3)
			b:Destroy()
		end)

		t.it("B4: a press calls Cancel; the cancel dips, shakes ±9 px, says Cancelled and dries at +0.85", function()
			local gui = clone()
			local cancels = 0
			local b = landed(gui, {
				Cancel = function()
					cancels += 1
				end,
			})
			local restX = find(gui, "Screen.Bar.Pose").Position.X.Scale
			t.expect(b:Press("CancelBtn")).toBe(true)
			t.expect(cancels).toBe(1)
			b:SetStatus("CANCELLED", RED)
			b:Cancel()
			step(b, 0.1)
			t.expect(math.abs(find(gui, "Screen.Bar.Pose").Position.X.Scale - restX) > 1e-4).toBe(true)
			t.expect(find(gui, P .. "Panel.Status").Text).toBe("Cancelled")
			t.expect(same(find(gui, P .. "Panel.Status").TextColor3, Color3.fromRGB(255, 79, 109))).toBe(true)
			t.expect(b:Press("CancelBtn")).toBe(false) -- nothing more to cancel
			t.expect(b:IsGone()).toBe(false)
			step(b, 0.85 + Bar.dryTime())
			t.expect(b:IsGone()).toBe(true)
			t.expect(cancels).toBe(1)
			b:Destroy()
		end)

		t.it("B7 + D25: Match found! flashes the pill lime, punches, and the ✖ becomes a lime ✓ that does nothing", function()
			local gui = clone()
			local cancels = 0
			local b = landed(gui, {
				Cancel = function()
					cancels += 1
				end,
			})
			b:SetStatus("MATCH FOUND!", LIME)
			b:Found()
			b:SetTimer(45, true)
			step(b, 0.1)
			t.expect(find(gui, P .. "PillLime").ImageTransparency < 0.7).toBe(true)
			step(b, 0.3)
			local s = b:Inspect()
			t.expect(s.StatusText).toBe("Match found!")
			t.expect(same(s.StatusColor, LIME)).toBe(true)
			t.expect(s.Won).toBe(true)
			t.expect(s.Check).toBe(true)
			t.expect(find(gui, P .. "CancelBtn.X").ImageTransparency).toBe(1)
			t.expect(find(gui, P .. "CancelBtn.BaseLime").ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect(same(find(gui, P .. "CancelBtn.Check").ImageColor3, Color3.fromRGB(2, 56, 70))).toBe(true)
			t.expect(find(gui, P .. "CancelBtn").Visible).toBe(true) -- it closes the pill's right end
			t.expect(b:Press("CancelBtn")).toBe(false)
			b:Hover(true)
			step(b, 0.2)
			t.expect(b:Inspect().Hover).toBeCloseTo(0, 1e-3) -- no hover look on the ✓
			b:HideCancel() -- TELEPORTING... (the controller): the ✓ stays
			b:SetStatus("TELEPORTING...", LIME)
			step(b, 0.6)
			t.expect(b:Inspect().Check).toBe(true)
			t.expect(find(gui, P .. "PillLime").ImageTransparency).toBe(1) -- the flash is over (0.8 s)
			t.expect(find(gui, P .. "Panel.Status").Text).toBe("Teleporting...")
			t.expect(cancels).toBe(0)
			b:Destroy()
		end)

		t.it("D25 FoundButton = \"Dry\": the ✖ dries away on Match found! (the old look); ShowCancel brings the ✖ back", function()
			local gui = clone()
			gui:SetAttribute("FoundButton", "Dry")
			local b = landed(gui)
			b:Found()
			step(b, 0.6)
			t.expect(b:Inspect().CancelShown).toBe(false)
			t.expect(b:Inspect().Check).toBe(false)
			b:Destroy()
			local gui2 = clone()
			local b2 = landed(gui2)
			b2:Found()
			step(b2, 0.5)
			b2:ShowCancel() -- a failed teleport: searching again
			b2:SetStatus("SEARCHING AGAIN...", GREY)
			step(b2, 0.6)
			t.expect(b2:Inspect().Cancel).toBe(true)
			t.expect(b2:Inspect().Check).toBe(false)
			t.expect(find(gui2, P .. "CancelBtn.X").ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect(find(gui2, P .. "CancelBtn.BaseLime").ImageTransparency).toBe(1)
			b2:Destroy()
		end)

		t.it("B10 / D27: a switch flips the mode; TDM shrinks to fit 100 px from 1v1's left edge; 2v2 keeps the size", function()
			local gui = clone()
			local b = landed(gui)
			local mode = find(gui, P .. "Card.Mode") :: TextLabel
			local modeScale = find(gui, P .. "Card.Mode.Pose") :: UIScale
			local function leftEdge(): number -- the drawn box's left edge (the UIScale is the big-text factor at rest)
				return mode.Position.X.Scale - mode.Size.X.Scale * modeScale.Scale / 2
			end
			local full = mode.TextSize
			local left = leftEdge()
			b:SetMode("TDM")
			step(b, 0.05)
			t.expect(mode.Text).toBe("1v1") -- the old one squashes first
			step(b, 0.5)
			t.expect(mode.Text).toBe("TDM")
			t.expect(mode.TextSize < full).toBe(true)
			t.expect(leftEdge()).toBeCloseTo(left, 1e-4)
			b:SetMode("2V2")
			step(b, 0.5)
			t.expect(mode.Text).toBe("2v2")
			t.expect(mode.TextSize).toBe(full)
			b:Destroy()
		end)

		t.it("B11: docks x0.8 while a menu is open and comes back; gui Dock = false never docks", function()
			local gui = clone()
			local b = landed(gui)
			local fit = find(gui, "Screen.Bar.Fit") :: UIScale
			b:SetDock(true)
			step(b, 0.5)
			t.expect(fit.Scale).toBeCloseTo(0.8, 0.01)
			b:SetDock(false)
			step(b, 0.5)
			t.expect(fit.Scale).toBeCloseTo(1, 0.01)
			gui:SetAttribute("Dock", false)
			b:SetDock(true)
			step(b, 0.5)
			t.expect(fit.Scale).toBeCloseTo(1, 0.01)
			b:Destroy()
		end)

		t.it("D26: the avatar as the character; Character / CardArt = \"None\" hide them (the mode's fill follows)", function()
			local gui = clone()
			gui:SetAttribute("AvatarUserId", 1)
			local b = landed(gui)
			local character = find(gui, P .. "Character") :: ImageLabel
			t.expect(character.Image).toBe("rbxthumb://type=AvatarBust&id=1&w=420&h=420")
			t.expect(character.Visible).toBe(true)
			t.expect(character.ImageTransparency).toBeCloseTo(0, 1e-3)
			gui:SetAttribute("CardArt", "None")
			gui:SetAttribute("Character", "None")
			b:Refit()
			step(b, 0.1)
			t.expect(character.Visible).toBe(false)
			t.expect(find(gui, P .. "Card.Shape").Visible).toBe(false)
			t.expect(same(find(gui, P .. "Card.Mode").TextColor3, Color3.new(1, 1, 1):Lerp(Color3.new(), 0.52))).toBe(true)
			b:Destroy()
		end)

		t.it("UI SCALE drawn by the binder (UiScaleSelf, gui UiScale 1.2): the bar keeps its top centre; UiScaler leaves it", function()
			local gui = clone()
			gui:SetAttribute("UiScale", 1.2)
			local b = landed(gui)
			t.expect(gui:GetAttribute("UiScaleSelf")).toBe(true)
			local s = b:Inspect()
			t.expect(s.UiScale).toBeCloseTo(1.2, 1e-6)
			t.expect((find(gui, "Screen.Bar.Fit") :: UIScale).Scale).toBeCloseTo(1.2, 1e-3)
			local section = find(gui, "Screen.Bar") :: Frame
			if gui.AbsoluteSize.Y > 1 then
				t.expect(s.Top).toBeCloseTo(77 * unit(gui) * 1.2, 0.5)
				t.expect(math.abs(section.AbsolutePosition.Y - section.Parent.AbsolutePosition.Y - s.Top) <= 1.5).toBe(true)
				t.expect(section.AbsoluteSize.X).toBeCloseTo(582 * unit(gui) * 1.2, 1.5)
			end
			b:SetDock(true)
			step(b, 0.6)
			t.expect((find(gui, "Screen.Bar.Fit") :: UIScale).Scale).toBeCloseTo(0.96, 0.01) -- x0.8 of 1.2
			b:SetDock(false)
			step(b, 0.6)
			gui:SetAttribute("UiScale", 0.8)
			b:Refit()
			step(b, 0.1)
			t.expect(b:Inspect().UiScale).toBeCloseTo(0.8, 1e-6)
			t.expect((find(gui, "Screen.Bar.Fit") :: UIScale).Scale).toBeCloseTo(0.8, 1e-3)
			local module = Controllers:FindFirstChild("DisplaySettingsController")
			local scalerModule = if module ~= nil then module:FindFirstChild("UiScaler") else nil
			if scalerModule ~= nil then
				local UiScaler = require(scalerModule) :: any
				if UiScaler.SelfAttribute == "UiScaleSelf" then
					local attachment = UiScaler.attach(gui, 1.2)
					task.wait()
					t.expect(section:FindFirstChild("SettingsUiScale")).toBeNil() -- it scales itself: left alone
					attachment:Destroy()
				end
			end
			b:Destroy()
		end)

		t.it("UiScaleSelf = false: UiScaler draws it from the centre and the binder reads it back (top kept, ink once)", function()
			local module = Controllers:FindFirstChild("DisplaySettingsController")
			local scalerModule = if module ~= nil then module:FindFirstChild("UiScaler") else nil
			if scalerModule == nil then
				return -- no UI SCALE setting in this place
			end
			local UiScaler = require(scalerModule) :: any
			local gui = clone()
			if gui.AbsoluteSize.Y <= 1 then
				return -- not laid out here: the pure layout case covers it
			end
			gui:SetAttribute("UiScaleSelf", false)
			local b = landed(gui)
			local section = find(gui, "Screen.Bar") :: Frame
			local restTop = b:Inspect().Top
			local attachment = UiScaler.attach(gui, 1.2)
			task.wait()
			step(b, 0.1)
			task.wait()
			step(b, 0.1)
			local s = b:Inspect()
			t.expect(s.UiScale).toBeCloseTo(1.2, 1e-3)
			t.expect((find(gui, "Screen.Bar.Fit") :: UIScale).Scale).toBeCloseTo(1, 1e-3)
			t.expect(s.Top).toBeCloseTo(restTop * 1.2, 0.5)
			t.expect(math.abs(section.AbsolutePosition.Y - section.Parent.AbsolutePosition.Y - s.Top) <= 1.5).toBe(true)
			t.expect(section.AbsoluteSize.X).toBeCloseTo(582 * unit(gui) * 1.2, 1.5)
			b:Found()
			step(b, 0.2)
			local ink = find(gui, "BarInkFx.Ink")
			t.expect(ink).never.toBeNil()
			for _, d in ink:GetDescendants() do
				t.expect(d.Name == "SettingsUiScale").toBe(false)
			end
			attachment:Destroy()
			task.wait()
			step(b, 0.1)
			t.expect(b:Inspect().UiScale).toBeCloseTo(1, 1e-3)
			b:Destroy()
		end)

		t.it("gamepad: the ✖'s Up is the lobby top bar's gear while it can cancel, restored afterwards; clean-up", function()
			local gui = clone()
			local playerGui = Instance.new("Folder")
			playerGui.Name = "FakePlayerGui"
			playerGui.Parent = holder()
			gui.Parent = playerGui
			local lobby = Instance.new("ScreenGui")
			lobby.Name = "LobbyScreen"
			lobby.Enabled = true
			local screen = Instance.new("Frame")
			screen.Name = "Screen"
			screen.Parent = lobby
			local topBar = Instance.new("Frame")
			topBar.Name = "TopBar"
			topBar.Parent = screen
			local gear = Instance.new("ImageButton")
			gear.Name = "SettingsBtn"
			gear.Parent = topBar
			lobby.Parent = playerGui
			local b = landed(gui)
			local cancel = find(gui, P .. "CancelBtn") :: ImageButton
			t.expect(cancel.NextSelectionUp).toBe(gear)
			t.expect(b:Inspect().GearLinked).toBe(true)
			b:Found()
			step(b, 0.1)
			t.expect(cancel.NextSelectionUp).toBeNil()
			b:Destroy()
			task.wait()
			t.expect(gui:FindFirstChild("BarInkFx")).toBeNil()
		end)
	end)

	----------------------------------------------------------------------------------------------
	t.describe("MatchmakingController on the Matching Bar", function()
		t.it("Join -> 1v1 · Matching · the clock -> Match found! (✓) -> Teleporting... (✓ stays)", function()
			local r = rig()
			t.expect(Controller:Join("Duels1v1")).toBe(true)
			t.expect(r.Fired).toEqual({ "RequestJoinQueue Duels1v1" })
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server })
			run(r, 1.2)
			t.expect(table.find(r.Calls, "Show") ~= nil).toBe(true)
			t.expect(view().Design).toBe("MatchingBar")
			t.expect(view().ModeText).toBe("1v1")
			t.expect(string.sub(view().StatusText, 1, 8)).toBe("Matching")
			t.expect(view().Timer).toBe("0:01")
			t.expect(view().Cancel).toBe(true)
			Controller:HandleStatus({ State = "Found", QueueId = "Duels1v1" })
			Controller:HandleMatchFound({ MatchId = "M", ModeId = "Duel", MapId = "X", Teleporting = true, QueueId = "Duels1v1", TeamSize = 1 })
			run(r, 0.5)
			t.expect(view().StatusText).toBe("Match found!")
			t.expect(view().Check).toBe(true)
			t.expect(view().Cancel).toBe(false)
			run(r, 1)
			t.expect(string.sub(view().StatusText, 1, 11)).toBe("Teleporting")
			t.expect(view().Check).toBe(true)
			t.expect(view().CancelShown).toBe(true)
		end)

		t.it("the ✖ leaves the queue: Cancelled, then the bar dries and the screen hides", function()
			local r = rig()
			Controller:Join("Duels2v2")
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels2v2", SearchStartedAt = r.State.Server })
			run(r, 1.2)
			t.expect(Controller:GetBinder():Press("CancelBtn")).toBe(true)
			t.expect(r.Fired[2]).toBe("RequestLeaveQueue nil")
			run(r, 0.1)
			t.expect(view().StatusText).toBe("Cancelled")
			Controller:HandleStatus({ State = "Idle", QueueId = "Duels2v2", Reason = "Left" })
			run(r, 1.4)
			t.expect(Controller:GetState().State).toBe("Idle")
			t.expect(table.find(r.Calls, "Hide") ~= nil).toBe(true)
		end)

		t.it("gamepad (D18): Up from the party + is the ✖ while the search can be cancelled, Down goes back", function()
			local r = rig()
			local invite = Instance.new("TextButton")
			local above = Instance.new("TextButton")
			invite.NextSelectionUp = above
			r.State.Invite = invite
			Controller:Join("Duels1v1")
			Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = r.State.Server })
			run(r, 1.2)
			local cancel = Controller:GetBinder():GetCancel()
			t.expect(cancel).toBe(find(r.Gui, P .. "CancelBtn"))
			t.expect(invite.NextSelectionUp).toBe(cancel)
			t.expect(cancel.NextSelectionDown).toBe(invite)
			Controller:HandleMatchFound({ MatchId = "M", ModeId = "Duel", MapId = "X", Teleporting = true, QueueId = "Duels1v1" })
			run(r, 0.1)
			t.expect(invite.NextSelectionUp).toBe(above) -- Match found!: nothing to cancel
			invite:Destroy()
			above:Destroy()
		end)
	end)
end
