--!strict
-- Lobby/LobbyHudPolished (2026-11-02, LobbyHUDNewPolished build: reference/lobby_hud_polished/PLAN.md, build/CONTRACT.md,
-- build/hud/CHANGES.md): the polished lobby HUD (Figma InkShot LobbyHUDNewPolished 1256:83; live as LobbyScreen with gui
-- Version "LobbyHUDNewPolished", or Drafts.LobbyScreen_Polished before the swap) and its binder LobbyScreen.HudPolished.
-- The template contract (CONTRACT §2), the dispatcher branch, the interface parity with HudNew, then the binder on
-- detached script-free clones (or, until lhp-import's template exists, a minimal stand-in tree with the same paths) on
-- the spec's own clock: routing and Soon!, SPAWN (deploy / queue / the SPAWN test), badges (M10), the lit splat's glide
-- and its ink weights (M4, D1, D2, D15), the layouts at 844 x 390, 667 x 375, 1024 x 768, 1920 x 1080, TV and 21:9
-- (every touch target >= 44 pt, nothing off screen; PLAN §8), the opening / quick pop / exit timings (M1, M2, M15), the
-- focus step-back (M14), the coins (M9), the HudCorner host (CONTRACT §3.2), reduced motion and a clean Destroy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local SoonBubble = require(StarterPlayer.StarterPlayerScripts.Client.UI.SoonBubble)
local Common = require(Lobby.Common)
local LobbyScreen = require(Lobby.Screens.LobbyScreen)
local HudPolished = require(Lobby.Screens.LobbyScreen.HudPolished)
local Motion = require(Lobby.Screens.LobbyScreen.HudPolished.Motion)

local DW, DH = 1920, 1080
local TABS = { "Loadout", "Inventory", "Shop", "Gamemodes", "Pass" }
local SWITCHES: { [string]: any } = {
	CurrencyScale = 0.8,
	LitRest = "None", -- (2026-11-03, the user: tabs light only on hover / a press; "Loadout" = D1)
	DimTabs = false, -- (2026-11-03, the user: "visible at all times"; true = Figma's 27 % + grey)
	LightInk = "Tab",
	BadgeDim = false,
	LabelFont = "Fredoka",
	StatusStyle = "Figma",
	PlayersRows = "Top4You",
	PlayersArrow = "Slide",
	PhoneLayout = "Touch",
	TvSafe = 0.9,
	TvScale = 1.12,
	Glide = true,
	FocusStepBack = true,
	SoonStyle = "Bubble",
	TopBarRest = "Gear",
}

-- the live lobby once swapped, else lhp-import's draft
local function template(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil
	end
	-- (2026-11-06, build/play) once the PLAY button is live, the jelly SPAWN cases below test the parked jelly lobby
	local parked = folder:FindFirstChild("Drafts")
	local jelly = if parked ~= nil then parked:FindFirstChild("LobbyScreen_PolishedJelly") else nil
	if jelly ~= nil and jelly:IsA("ScreenGui") then
		return jelly
	end
	local live = folder:FindFirstChild("LobbyScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == HudPolished.Design then
		return live
	end
	local drafts = folder:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("LobbyScreen_Polished") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

-- (2026-11-06, build/play) the PLAY button lobby: the live one once swapped, else the draft
local function playTemplate(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil
	end
	local live = folder:FindFirstChild("LobbyScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("SpawnDesign") == "Play" then
		return live
	end
	local drafts = folder:FindFirstChild("Drafts")
	-- (2026-11-18, build/newlobby) once the green PLAY is live, the white PLAY lobby is parked as LobbyScreen_PolishedMissions
	local draft = if drafts ~= nil then (drafts:FindFirstChild("LobbyScreen_PolishedPlay") or drafts:FindFirstChild("LobbyScreen_PolishedMissions")) else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

-- ------------------------------------------------------------------ the stand-in tree (CONTRACT §2 paths, PLAN §1 rects)
local function make(class: string, name: string, parent: Instance?, rect: { number }, prect: { number }): any
	local inst = Instance.new(class)
	inst.Name = name
	local x, y, w, h = rect[1], rect[2], rect[3], rect[4]
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale((x + w / 2 - prect[1]) / prect[3], (y + h / 2 - prect[2]) / prect[4])
	inst.Size = UDim2.fromScale(w / prect[3], h / prect[4])
	inst.BackgroundTransparency = 1
	inst.BorderSizePixel = 0
	if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
		inst.Image = "rbxassetid://100490368720940"
	end
	if inst:IsA("TextLabel") then
		inst.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
		inst.TextScaled = true
	end
	inst.Parent = parent
	return inst
end

local function standIn(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "LobbyHudPolishedSpecTree"
	gui.Enabled = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("Version", HudPolished.Design)
	for key, value in SWITCHES do
		gui:SetAttribute(key, value)
	end
	local SC = { 0, 0, DW, DH }
	local screen = make("Frame", "Screen", gui, SC, SC)
	local scrim = make("Frame", "Scrim", screen, { 0, 760, DW, 320 }, SC)
	scrim.BackgroundTransparency = 0
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.32) })
	gradient.Parent = scrim
	local HB = { 583, 898, 756, 182 }
	local hotbar = make("Frame", "Hotbar", screen, HB, SC)
	make("ImageLabel", "Plate", hotbar, { 633, 954, 656, 98 }, HB)
	local LR = { 583, 898, 273, 234 }
	local light = make("Frame", "Light", hotbar, LR, HB)
	make("ImageLabel", "Glow", light, LR, LR)
	make("ImageLabel", "Shadow", light, { 675, 958, 85, 89 }, LR)
	make("ImageLabel", "Holder", light, { 681, 946, 85, 89 }, LR)
	local CR = { 633, 925, 656, 135 }
	local categories = make("Frame", "Categories", hotbar, CR, HB)
	for _, d in {
		{ "Loadout", 662.88, 948.18 - 24.5, 764 },
		{ "Inventory", 792.54, 946, 896.57 },
		{ "Shop", 901.37, 950.62, 996 },
		{ "Gamemodes", 1017.61, 950.62, 1113 },
		{ "Pass", 1137.73, 946.74, 1233 },
	} do
		local cx = d[2] + 116.25 / 2
		local BR = { cx - 62, 944, 124, 98 }
		local button = make("ImageButton", d[1] .. "Btn", categories, BR, CR)
		button.Image = ""
		make("ImageLabel", "Icon", button, { d[2], d[3], 116.25, 78.2 }, BR)
		make("TextLabel", "Title", button, { cx - 55, 1027, 110, 23 }, BR).Text = string.upper(d[1])
		local BD = { d[4], 944, 35, 35 }
		local badge = make("Frame", "Badge", button, BD, BR)
		local dot = make("Frame", "Dot", badge, { d[4] + 3.5, 947.5, 28, 28 }, BD)
		dot.BackgroundTransparency = 0
		make("TextLabel", "Count", badge, { d[4] + 6, 950, 23, 23 }, BD).Text = "2"
	end
	local SB = { 836, 818, 250, 111 }
	local spawn = make("ImageButton", "SpawnBtn", screen, SB, SC)
	spawn.Image = ""
	local BL = { 834, 816, 254, 115 }
	local blob = make("Frame", "Blob", spawn, BL, SB)
	for k, r in {
		{ 834, 816, 24, 29 },
		{ 837.83, 848.41, 9, 11 },
		{ 1065.75, 891.75, 9, 11 },
		{ 1068.12, 845.76, 20, 25 },
		{ 1004.48, 906.34, 20, 25 },
		{ 878.98, 906.34, 20, 25 },
	} do
		make("ImageLabel", "Bubble" .. k, blob, r, BL)
	end
	make("ImageLabel", "Body", blob, { 852.02, 824.33, 210, 91 }, BL):SetAttribute("ShineMask", "rbxassetid://86700261523352")
	for _, name in { "Shade", "Swirls", "Shine" } do
		make("ImageLabel", name, blob, { 855.5, 826, 200, 85 }, BL)
	end
	local TR = { 875.84, 846.29, 160, 50 }
	local title = make("Frame", "Title", spawn, TR, SB)
	make("TextLabel", "Shadow", title, TR, TR).Text = "SPAWN"
	make("TextLabel", "Text", title, TR, TR).Text = "SPAWN"
	local KR = { 941, 905, 30, 30 }
	local keycap = make("Frame", "Keycap", spawn, KR, SB)
	keycap.Visible = false
	make("TextLabel", "Key", keycap, KR, KR).Text = "F"
	local PR = { 1097, 843, 106, 50 }
	local party = make("Frame", "Party", screen, PR, SC)
	local MR = { 1097, 843, 50, 50 }
	make("ImageLabel", "Headshot", make("Frame", "Me", party, MR, PR), { 1101, 847, 42, 42 }, MR)
	local IR = { 1153, 843, 50, 50 }
	local invite = make("ImageButton", "InviteBtn", party, IR, PR)
	invite.Image = ""
	make("ImageLabel", "Plus", invite, { 1165, 855, 26, 26 }, IR)
	local CU = { 19, 898, 270, 143 }
	local currency = make("Frame", "Currency", screen, CU, SC)
	for _, d in {
		{ "Coins", { 25, 898, 264, 60 }, { 56, 902, 233, 52 }, { 25, 898, 60, 60 }, { 88.6, 911.5, 140, 40 }, { 242.18, 906.77, 42, 42 } },
		{ "Gems", { 19, 967, 270, 74 }, { 56, 978, 233, 52 }, { 19, 967, 74, 74 }, { 88.98, 987.5, 140, 40 }, { 239.8, 982.57, 42, 42 } },
	} do
		local RR = d[2]
		local row = make("Frame", d[1], currency, RR, CU)
		make("Frame", "Holder", row, d[3], RR)
		make("ImageLabel", "Icon", row, d[4], RR)
		make("TextLabel", "Counter", row, d[5], RR).Text = "999,999"
		local AR = d[6]
		make("ImageLabel", "Icon", make("ImageButton", "AddBtn", row, AR, RR), { AR[1] + 9, AR[2] + 9, 24, 24 }, AR)
	end
	make("Frame", "Status", screen, { 1467, 26, 419, 26 }, SC)
	make("Frame", "Players", screen, { 1539, 77, 348, 246 }, SC)
	make("Frame", "TopBar", screen, { 1647, 29, 194, 64 }, SC)
	return gui
end

-- (2026-11-03 size pass, build/size/CHANGES.md) the size switches the live template carries (HotbarSize 1.25, ...):
-- cleared on the working copy, so the cases below test the Figma-size layout; "size switches" sets them itself
local SIZE_KEYS = { "HotbarSize", "SpawnSize", "PartySize", "PlayersSize", "TopBarSize" }

-- a detached, script-free copy of the template (or the stand-in), at the Figma size, with LOADOUT lit at rest (D1:
-- the light cases below test it; the template's LitRest "None" has its own case)
local function sample(): ScreenGui
	local real = template()
	local copy: ScreenGui
	if real ~= nil then
		copy = ScreenCloner.CloneScreen(real, nil, 40)
		for _, key in SIZE_KEYS do
			copy:SetAttribute(key, nil)
		end
		copy:SetAttribute("BottomDrop", nil) -- (2026-11-05) the Figma spots and badges; "Badges false and BottomDrop" sets them
		copy:SetAttribute("Badges", nil)
	else
		copy = standIn()
	end
	copy:SetAttribute("LitRest", "Loadout")
	copy:SetAttribute("DimTabs", true) -- the Figma dim look the light cases check (27 %); DimTabs false has its own case
	return copy
end

type Calls = { Open: { string }, Soon: { string }, Deploys: number, Settings: number, Votes: number }
type Env = { Has: boolean, Focus: boolean, SpawnAction: string? }
type Clock = { T: number }

local function actionsFor(calls: Calls, env: Env): any
	return {
		Open = function(screen: string)
			table.insert(calls.Open, screen)
		end,
		Deploy = function()
			calls.Deploys += 1
		end,
		Settings = function()
			calls.Settings += 1
		end,
		Soon = function(_button: GuiObject, what: string)
			table.insert(calls.Soon, what)
		end,
		Vote = function()
			calls.Votes += 1
		end,
		Has = function(_screen: string): boolean
			return env.Has
		end,
		Focus = function(): boolean
			return env.Focus
		end,
		SpawnAction = function(): string
			return env.SpawnAction or "Deploy"
		end,
	}
end

local function bind(attributes: { [string]: any }?, options: { [string]: any }?, gui0: ScreenGui?): (ScreenGui, any, Calls, Env, Clock)
	local gui = gui0 or sample()
	for key, value in attributes or {} do
		gui:SetAttribute(key, value)
	end
	local clock: Clock = { T = 1000 }
	local calls: Calls = { Open = {}, Soon = {}, Deploys = 0, Settings = 0, Votes = 0 }
	local env: Env = { Has = true, Focus = false }
	local o: { [string]: any } = { Clock = function(): number
		return clock.T
	end, Corner = false, Players = false }
	for key, value in options or {} do
		o[key] = value
	end
	local binder = HudPolished.new(gui, actionsFor(calls, env), nil, o)
	return gui, binder, calls, env, clock
end

local function at(gui: Instance, path: string): any
	return Common.find(gui, "Screen." .. path)
end

local function scaleOf(inst: Instance?): number
	local s = if inst ~= nil then inst:FindFirstChild("LobbyMotion") else nil
	return if s ~= nil and s:IsA("UIScale") then s.Scale else 1
end

-- steps the binder on its clock for `seconds` in 1/60 s frames
local function run(binder: any, clock: Clock, seconds: number)
	local frames = math.max(1, math.ceil(seconds * 60 - 1e-6))
	for _ = 1, frames do
		clock.T += seconds / frames
		binder:Step(clock.T)
	end
end

-- moves the clock to `t0 + age` (stepping on the way)
local function runTo(binder: any, clock: Clock, t0: number, age: number)
	local left = t0 + age - clock.T
	if left > 0 then
		run(binder, clock, left)
	end
end

local function done(gui: ScreenGui, binder: any)
	binder:Destroy()
	SoonBubble.clear()
	gui:Destroy()
end

-- a part's design rect from an untouched copy (a bound clone has been laid out: a detached gui measures 800 x 600)
local function designOf(path: string): (Vector2, Vector2)
	local copy = sample()
	local centre, size = HudPolished.designRect(at(copy, path), copy:FindFirstChild("Screen") :: Instance)
	copy:Destroy()
	return centre, size
end

-- a tab's splat tint: the template's Light attribute Ink<Tab>, else the binder's table
local function inkOf(gui: Instance, name: string): Color3
	local light = at(gui, "Hotbar.Light")
	local custom = if light ~= nil then light:GetAttribute("Ink" .. name) else nil
	return if typeof(custom) == "Color3" then custom else HudPolished.LightTints[name]
end
local function sameColor(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 0.005 and math.abs(a.G - b.G) < 0.005 and math.abs(a.B - b.B) < 0.005
end

type Rect = { Min: Vector2, Max: Vector2 }
local function rectOf(entry: any): Rect
	local c: Vector2 = entry.Centre
	local s: Vector2 = entry.Size
	return { Min = c - s / 2, Max = c + s / 2 }
end
local function overlaps(a: Rect, b: Rect): boolean
	return a.Min.X < b.Max.X - 0.5 and b.Min.X < a.Max.X - 0.5 and a.Min.Y < b.Max.Y - 0.5 and b.Min.Y < a.Max.Y - 0.5
end

return function(t: TestKit.Context)
	local savedManual = SoonBubble.Manual
	t.beforeEach(function()
		SoonBubble.Manual = true
		UiFx.ResetConfiguration()
		UiFx.Configure({ PlaySound = function(_cue: string) end, ReducedMotion = false })
	end)
	t.afterEach(function()
		SoonBubble.clear()
		SoonBubble.Manual = savedManual
		UiFx.ResetConfiguration()
	end)

	t.describe("LobbyHUDNewPolished template (CONTRACT §2)", function()
		if template() == nil then
			t.skip("Drafts.LobbyScreen_Polished is not built yet (lhp-import): the binder cases below use a stand-in tree", function() end)
			return
		end
		t.it("anchors every GuiObject at 0.5, 0.5, carries its marks and switches, keeps its Scaler", function()
			local gui = template() :: ScreenGui
			local off: { string } = {}
			local runtime, named = 0, 0
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					table.insert(off, d:GetFullName())
				end
				if d:GetAttribute("LobbyRuntime") ~= nil then
					runtime += 1
				end
				if d.Name == "Name" then
					named += 1
				end
			end
			t.expect(off).toEqual({})
			t.expect(runtime).toBe(0)
			t.expect(named).toBe(0)
			t.expect(gui:GetAttribute("Version")).toBe("LobbyHUDNewPolished")
			t.expect(gui:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(1080)
			t.expect(type(gui:GetAttribute("Figma"))).toBe("string")
			for key, value in SWITCHES do
				t.expect(gui:GetAttribute(key)).toBe(value)
			end
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.DeviceSafeInsets)
			t.expect(gui:FindFirstChild("Scaler")).never.toBeNil()
		end)

		t.it("has every part the binders read, where the frame draws them", function()
			local gui = template() :: ScreenGui
			local paths = {
				"Scrim", "Hotbar", "Hotbar.Plate", "Hotbar.Light", "Hotbar.Light.Glow", "Hotbar.Light.Shadow", "Hotbar.Light.Holder",
				"Hotbar.Categories", "SpawnBtn.Blob", "SpawnBtn.Blob.Body", "SpawnBtn.Blob.Shade", "SpawnBtn.Blob.Swirls",
				"SpawnBtn.Blob.Shine", "SpawnBtn.Title", "SpawnBtn.Keycap.Key", "Party.Me.Headshot", "Party.InviteBtn.Plus",
				"Status", "Players", "TopBar",
			}
			for _, name in TABS do
				for _, part in { "", ".Icon", ".Title", ".Badge", ".Badge.Dot", ".Badge.Count" } do
					table.insert(paths, "Hotbar.Categories." .. name .. "Btn" .. part)
				end
			end
			for k = 1, 6 do
				table.insert(paths, "SpawnBtn.Blob.Bubble" .. k)
			end
			for _, row in { "Coins", "Gems" } do
				for _, part in { "", ".Holder", ".Icon", ".Counter", ".AddBtn", ".AddBtn.Icon" } do
					table.insert(paths, "Currency." .. row .. part)
				end
			end
			local missing: { string } = {}
			for _, path in paths do
				if at(gui, path) == nil then
					table.insert(missing, path)
				end
			end
			t.expect(missing).toEqual({})
			for _, name in TABS do
				t.expect(at(gui, "Hotbar.Categories." .. name .. "Btn"):IsA("GuiButton")).toBe(true)
				t.expect(at(gui, "Hotbar.Categories." .. name .. "Btn.Title"):IsA("TextLabel")).toBe(true)
			end
			t.expect(at(gui, "SpawnBtn"):IsA("GuiButton")).toBe(true)
			t.expect(at(gui, "Party.InviteBtn"):IsA("GuiButton")).toBe(true)
			t.expect(at(gui, "Currency.Coins.AddBtn"):IsA("GuiButton")).toBe(true)
			t.expect(at(gui, "Currency.Gems.Counter"):IsA("TextLabel")).toBe(true)
			t.expect(at(gui, "SpawnBtn.Keycap").Visible).toBe(false)
			t.expect(type(at(gui, "SpawnBtn.Blob.Body"):GetAttribute("ShineMask"))).toBe("string")
			-- the lit splat: white art tinted at runtime with each tab's ink (D2), its highlights never tinted
			t.expect(at(gui, "Hotbar.Light.Holder.Gloss")).never.toBeNil()
			for _, name in TABS do
				t.expect(typeof(at(gui, "Hotbar.Light"):GetAttribute("Ink" .. name))).toBe("Color3")
				local shadow = at(gui, "Hotbar.Categories." .. name .. "Btn.IconShadow")
				t.expect(shadow).never.toBeNil()
				t.expect(type(shadow:GetAttribute("LitTransparency"))).toBe("number")
			end
			-- the sections at the frame's spots (design px, +-30): the bottom row, the coins at frame size
			local screen = gui:FindFirstChild("Screen") :: Instance
			for path, want in {
				Hotbar = { 961, 989, 756, 182 },
				SpawnBtn = { 961, 873.5, 250, 111 },
				Party = { 1150, 868, 106, 50 },
				Currency = { 154, 969.5, 270, 143 },
			} :: { [string]: { number } } do
				local c, s = HudPolished.designRect(at(gui, path), screen)
				t.expect(math.abs(c.X - want[1]) < 30 and math.abs(c.Y - want[2]) < 30).toBe(true)
				t.expect(math.abs(s.X - want[3]) < 60 and math.abs(s.Y - want[4]) < 60).toBe(true)
			end
		end)
	end)

	t.describe("LobbyHUDNewPolished binder", function()
		t.it("LobbyScreen.new hands a LobbyHUDNewPolished screen to HudPolished (once the lead's dispatcher branch exists)", function()
			local source = (Lobby.Screens.LobbyScreen :: any).Source :: string
			if string.find(source, "HudPolished", 1, true) == nil then
				return -- the lead adds the branch at the swap (CONTRACT §3.1)
			end
			local gui = sample()
			local binder = LobbyScreen.new(gui, actionsFor({ Open = {}, Soon = {}, Deploys = 0, Settings = 0, Votes = 0 }, { Has = true, Focus = false }), nil) :: any
			t.expect(binder:Inspect().Design).toBe("LobbyHUDNewPolished")
			done(gui, binder)
		end)

		t.it("has HudNew's whole public interface (LobbyController needs no change), plus Refit", function()
			local gui, binder = bind()
			local names = {
				"SetSpawn", "SetVote", "SetCurrency", "SetHints", "Notice", "SetBadge", "SetAlert", "SetOwned", "SetRoster",
				"PlayIntro", "PlayExit", "EnsureRest", "GetDefault", "Step", "Inspect", "Destroy",
			}
			-- HudNew's own binder when its template is in the place (the live one, or the parked copy after the swap)
			local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local hudNewTemplate: ScreenGui? = nil
			if folder ~= nil then
				local live = folder:FindFirstChild("LobbyScreen")
				local drafts = folder:FindFirstChild("Drafts")
				local parked = if drafts ~= nil then drafts:FindFirstChild("LobbyScreen_LobbyHUDNew") else nil
				if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "LobbyHUDNew" then
					hudNewTemplate = live
				elseif parked ~= nil and parked:IsA("ScreenGui") then
					hudNewTemplate = parked
				end
			end
			local HudNewModule = Lobby.Screens.LobbyScreen:FindFirstChild("HudNew")
			if hudNewTemplate ~= nil and HudNewModule ~= nil then
				local old = ScreenCloner.CloneScreen(hudNewTemplate :: ScreenGui, nil, 40)
				local other = (require :: any)(HudNewModule).new(old, actionsFor({ Open = {}, Soon = {}, Deploys = 0, Settings = 0, Votes = 0 }, { Has = true, Focus = false }), nil)
				names = {}
				for key, value in other do
					if type(value) == "function" then
						table.insert(names, key)
					end
				end
				other:Destroy()
				old:Destroy()
			end
			local missing: { string } = {}
			for _, name in names do
				if type(binder[name]) ~= "function" then
					table.insert(missing, name)
				end
			end
			t.expect(missing).toEqual({})
			t.expect(type(binder.Refit)).toBe("function")
			t.expect(binder.Gui).toBe(gui)
			t.expect(binder.Spawn).toBe(at(gui, "SpawnBtn"))
			t.expect(binder.Vote).toBe(at(gui, "Hotbar.Categories.GamemodesBtn"))
			t.expect(binder.CanQueue).toBe(true)
			t.expect(binder:Inspect().Layout).toBe("LobbyHUDNewPolished")
			t.expect(binder:GetDefault()).toBe(binder.Spawn)
			done(gui, binder)
		end)

		t.it("routes the five tabs; a screen that isn't there says Soon!; a map vote opens the vote", function()
			local gui, binder, calls, env = bind()
			for _, name in TABS do
				UiFx.Activate(at(gui, "Hotbar.Categories." .. name .. "Btn"))
			end
			t.expect(calls.Open).toEqual({ "Loadouts", "Inventory", "Shop", "Gamemodes", "Pass" })
			t.expect(calls.Soon).toEqual({})
			env.Has = false
			UiFx.Activate(at(gui, "Hotbar.Categories.GamemodesBtn"))
			UiFx.Activate(at(gui, "Hotbar.Categories.PassBtn"))
			t.expect(#calls.Open).toBe(5)
			t.expect(SoonBubble.Inspect().Live).toBe(2)
			binder:SetVote(true, "12s")
			t.expect(binder:Inspect().Vote.Title).toBe("VOTE")
			t.expect(binder:GetDefault()).toBe(at(gui, "Hotbar.Categories.GamemodesBtn"))
			UiFx.Activate(at(gui, "Hotbar.Categories.GamemodesBtn"))
			t.expect(calls.Votes).toBe(1)
			binder:SetVote(false, nil)
			t.expect(binder:Inspect().Vote.Title).toBe("GAMEMODES")
			done(gui, binder)
		end)

		t.it("the + square and the coins / gems + say Soon! (shake + bubble); SoonStyle Notice keeps the notice line", function()
			local gui, binder, calls = bind()
			for _, path in { "Currency.Coins.AddBtn", "Currency.Gems.AddBtn", "Party.InviteBtn" } do
				UiFx.Activate(at(gui, path))
			end
			t.expect(SoonBubble.Inspect().Live).toBe(3)
			t.expect(calls.Soon).toEqual({})
			done(gui, binder)
			local gui2, binder2, calls2 = bind({ SoonStyle = "Notice" })
			UiFx.Activate(at(gui2, "Currency.Coins.AddBtn"))
			UiFx.Activate(at(gui2, "Party.InviteBtn"))
			t.expect(calls2.Soon).toEqual({ "Buying coins", "Party" })
			done(gui2, binder2)
		end)

		t.it("SPAWN deploys once, shows SPAWNING with its dots, queues between rounds; the SPAWN test opens Gamemodes", function()
			local gui, binder, calls, env, clock = bind()
			binder:SetSpawn("Ready", true, "Press F")
			t.expect(binder:Inspect().Prompt).toBe("Press F")
			t.expect(binder:Inspect().Keycap).toBe(false)
			UiFx.Activate(binder.Spawn)
			t.expect(calls.Deploys).toBe(1)
			binder:SetSpawn("Spawning", false, "Press F")
			local seen: { [string]: boolean } = {}
			for _ = 1, 10 do
				run(binder, clock, 0.11)
				seen[binder:Inspect().SpawnTitle] = true
			end
			t.expect(seen["SPAWNING."] and seen["SPAWNING.."] and seen["SPAWNING..."]).toBe(true)
			UiFx.Activate(binder.Spawn)
			t.expect(calls.Deploys).toBe(1)
			done(gui, binder)
			-- between rounds the press waits for the next one
			local gui2, binder2, calls2 = bind()
			binder2:SetSpawn("Loading", false, "Press F")
			UiFx.Activate(binder2.Spawn)
			t.expect(calls2.Deploys).toBe(0)
			t.expect(binder2:Inspect().SpawnQueued).toBe(true)
			binder2:SetSpawn("Ready", true, "Press F")
			task.wait()
			task.wait()
			t.expect(calls2.Deploys).toBe(1)
			done(gui2, binder2)
			-- SpawnAction "Matchmaking": SPAWN opens Gamemodes (also between rounds); no Gamemodes screen: deploy
			local gui3, binder3, calls3, env3 = bind()
			env3.SpawnAction = "Matchmaking"
			binder3:SetSpawn("Loading", false, "Press F")
			UiFx.Activate(binder3.Spawn)
			t.expect(calls3.Open).toEqual({ "Gamemodes" })
			t.expect(calls3.Deploys).toBe(0)
			binder3:SetSpawn("Ready", true, "Press F")
			env3.Has = false
			UiFx.Activate(binder3.Spawn)
			t.expect(calls3.Deploys).toBe(1)
			done(gui3, binder3)
			-- gui SpawnKeycap brings the key cap back
			local gui4, binder4 = bind({ SpawnKeycap = true })
			binder4:SetSpawn("Ready", true, "Press X")
			t.expect(at(gui4, "SpawnBtn.Keycap").Visible).toBe(true)
			t.expect(at(gui4, "SpawnBtn.Keycap.Key").Text).toBe("X")
			done(gui4, binder4)
			local _ = env
		end)

		t.it("badges count real things only (D12): hidden at first, 9+, they dry at 0; Loadout = new items until opened", function()
			local gui, binder, _calls, _env, clock = bind()
			for _, name in TABS do
				t.expect(at(gui, "Hotbar.Categories." .. name .. "Btn.Badge").Visible).toBe(false)
			end
			binder:SetBadge("Shop", 2)
			run(binder, clock, 1)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge").Visible).toBe(true)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge.Count").Text).toBe("2")
			binder:SetBadge("Shop", 12)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge.Count").Text).toBe("9+")
			run(binder, clock, 0.1)
			t.expect(scaleOf(at(gui, "Hotbar.Categories.ShopBtn.Badge")) > 1.05).toBe(true) -- the change punches (x1.32)
			binder:SetBadge("Shop", 0)
			run(binder, clock, 0.2)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge").Visible).toBe(true) -- drying
			run(binder, clock, 1)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge").Visible).toBe(false)
			binder:SetOwned({ Rifle = { Default = true } })
			binder:SetOwned({ Rifle = { Default = true, Neon = true } })
			t.expect(binder:Inspect().Badges.Loadout).toBe(1)
			UiFx.Activate(at(gui, "Hotbar.Categories.LoadoutBtn"))
			t.expect(binder:Inspect().Badges.Loadout).toBe(0)
			binder:SetAlert("Loadout", true)
			t.expect(at(gui, "Hotbar.Categories.LoadoutBtn.Badge.Count").Text).toBe("!")
			done(gui, binder)
		end)

		t.it("the lit splat glides to the hovered tab with a taffy stretch and takes its ink (M4, D2, D15), back to LOADOUT 0.5 s off the bar (D1)", function()
			local gui, binder, _calls, _env, clock = bind()
			run(binder, clock, 0.6)
			local i = binder:Inspect()
			t.expect(i.Light.Tab).toBe("Loadout")
			t.expect(i.Light.X).toBeCloseTo(0, 1e-3)
			t.expect(i.Light.Weights[1]).toBeCloseTo(1, 1e-6)
			t.expect(sameColor(i.Light.Color, inkOf(gui, "Loadout"))).toBe(true)
			t.expect(sameColor(at(gui, "Hotbar.Light.Holder").ImageColor3, inkOf(gui, "Loadout"))).toBe(true)
			local shop = UiFx.Get(at(gui, "Hotbar.Categories.ShopBtn")) :: any
			local loadoutX = designOf("Hotbar.Categories.LoadoutBtn.Icon").X
			local shopX = designOf("Hotbar.Categories.ShopBtn.Icon").X
			local target = shopX - loadoutX -- the light slides from LOADOUT's icon to SHOP's (design px)
			t.expect(i.Light.Targets.Shop).toBeCloseTo(target, 0.01)
			shop.StateChanged:Fire("Hot")
			local t0 = clock.T
			local maxX, maxStretch, mixed = -math.huge, 0, false
			for k = 1, 30 do
				runTo(binder, clock, t0, k / 60)
				local light = binder:Inspect().Light
				maxX = math.max(maxX, light.X)
				maxStretch = math.max(maxStretch, light.Stretch.X)
				local w = light.Weights
				local sum, nonzero = 0, 0
				for _, v in w do
					sum += v
					if v > 1e-6 then
						nonzero += 1
					end
				end
				t.expect(sum).toBeCloseTo(1, 1e-6) -- the two tabs either side share the light
				t.expect(nonzero <= 2).toBe(true)
				if nonzero == 2 then
					mixed = true
				end
			end
			t.expect(maxX > target).toBe(true) -- outBack overshoots
			t.expect(maxStretch > 1.2 and maxStretch < 1.31).toBe(true) -- up to x1.3 wide
			t.expect(mixed).toBe(true) -- the inks cross-fade on the way
			runTo(binder, clock, t0, 0.9)
			local i2 = binder:Inspect()
			t.expect(i2.Light.Tab).toBe("Shop")
			t.expect(i2.Light.X).toBeCloseTo(target, 0.05)
			t.expect(i2.Light.Stretch.X).toBeCloseTo(1, 0.01)
			t.expect(sameColor(i2.Light.Color, inkOf(gui, "Shop"))).toBe(true)
			t.expect(sameColor(at(gui, "Hotbar.Light.Glow").ImageColor3, inkOf(gui, "Shop"))).toBe(true)
			local gloss = at(gui, "Hotbar.Light.Holder.Gloss")
			local real = template()
			if gloss ~= nil and real ~= nil then
				t.expect(gloss.ImageColor3).toBe(at(real, "Hotbar.Light.Holder.Gloss").ImageColor3) -- the highlights are never tinted
			end
			local shopShadow = at(gui, "Hotbar.Categories.ShopBtn.IconShadow")
			if shopShadow ~= nil then
				t.expect(shopShadow.ImageTransparency).toBeCloseTo(shopShadow:GetAttribute("LitTransparency") or 0.55, 1e-3)
				t.expect(at(gui, "Hotbar.Categories.LoadoutBtn.IconShadow").ImageTransparency).toBeCloseTo(1, 1e-3)
			end
			t.expect(i2.Lit.Shop).toBeCloseTo(1, 1e-6)
			t.expect(i2.Lit.Loadout).toBeCloseTo(0, 1e-6)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Icon").ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect(at(gui, "Hotbar.Categories.LoadoutBtn.Icon").ImageTransparency).toBeCloseTo(0.73, 1e-3) -- 27 %
			local lifted = at(gui, "Hotbar.Categories.ShopBtn.Icon").Position.Y.Scale
			local base = at(gui, "Hotbar.Categories.InventoryBtn.Icon").Position.Y.Scale
			t.expect(lifted < base).toBe(true) -- the lit icon rises
			-- off the bar: still Shop 0.45 s later, back to LOADOUT after 0.5 s
			shop.StateChanged:Fire("Idle")
			local t1 = clock.T
			runTo(binder, clock, t1, 0.45)
			t.expect(binder:Inspect().Light.Tab).toBe("Shop")
			runTo(binder, clock, t1, 1.2)
			t.expect(binder:Inspect().Light.Tab).toBe("Loadout")
			t.expect(binder:Inspect().Light.X).toBeCloseTo(0, 0.05)
			done(gui, binder)
		end)

		t.it("the light's switches: Glide false jumps, LightInk Blue stays blue, LitRest Last stays; a tab press lights it", function()
			local gui, binder, _c, _e, clock = bind({ Glide = false, LightInk = "Blue", LitRest = "Last" })
			local pass = UiFx.Get(at(gui, "Hotbar.Categories.PassBtn")) :: any
			pass.StateChanged:Fire("Hot")
			run(binder, clock, 1 / 60)
			local i = binder:Inspect()
			t.expect(i.Light.Tab).toBe("Pass")
			t.expect(i.Light.Weights[5]).toBeCloseTo(1, 1e-6) -- already there: no glide
			t.expect(sameColor(i.Light.Color, inkOf(gui, "Loadout"))).toBe(true)
			pass.StateChanged:Fire("Idle")
			run(binder, clock, 1.5)
			t.expect(binder:Inspect().Light.Tab).toBe("Pass")
			done(gui, binder)
			local gui2, binder2, _c2, _e2, clock2 = bind()
			UiFx.Activate(at(gui2, "Hotbar.Categories.InventoryBtn"))
			run(binder2, clock2, 0.1)
			t.expect(binder2:Inspect().Light.Tab).toBe("Inventory")
			t.expect(scaleOf(at(gui2, "Hotbar.Categories.InventoryBtn.Icon")) ~= 1).toBe(true) -- the press
			done(gui2, binder2)
		end)

		t.it("LitRest None (2026-11-03): nothing lit at rest; hover pops the light in at that tab and glides between tabs; 0.5 s off the bar it dries away; a press lights the tab", function()
			local gui, binder, _c, _e, clock = bind({ LitRest = "None" })
			run(binder, clock, 0.1)
			local i = binder:Inspect()
			t.expect(i.Light.Tab).toBeNil()
			t.expect(i.Light.On).toBeCloseTo(0, 1e-6)
			for _, name in TABS do
				t.expect(i.Lit[name]).toBeCloseTo(0, 1e-6)
			end
			-- hover SHOP: the light pops in there (no glide from LOADOUT)
			local shop = UiFx.Get(at(gui, "Hotbar.Categories.ShopBtn")) :: any
			shop.StateChanged:Fire("Hot")
			run(binder, clock, 1 / 60)
			i = binder:Inspect()
			t.expect(i.Light.Tab).toBe("Shop")
			t.expect(i.Light.X).toBeCloseTo(i.Light.Targets.Shop, 0.01)
			run(binder, clock, 0.3)
			i = binder:Inspect()
			t.expect(i.Light.On).toBeCloseTo(1, 1e-3)
			t.expect(i.Lit.Shop).toBeCloseTo(1, 1e-3)
			t.expect(i.Lit.Loadout).toBeCloseTo(0, 1e-3)
			-- on to PASS: it glides
			local pass = UiFx.Get(at(gui, "Hotbar.Categories.PassBtn")) :: any
			shop.StateChanged:Fire("Idle")
			pass.StateChanged:Fire("Hot")
			run(binder, clock, 0.05)
			i = binder:Inspect()
			t.expect(i.Light.Tab).toBe("Pass")
			t.expect(i.Light.X > i.Light.Targets.Shop + 1 and i.Light.X < i.Light.Targets.Pass - 1).toBe(true)
			-- off the bar: still lit for 0.5 s, then the tab dims and the light dries away
			pass.StateChanged:Fire("Idle")
			run(binder, clock, 0.4)
			t.expect(binder:Inspect().Light.Tab).toBe("Pass")
			run(binder, clock, 0.6)
			i = binder:Inspect()
			t.expect(i.Light.Tab).toBeNil()
			t.expect(i.Light.On).toBeCloseTo(0, 1e-6)
			t.expect(i.Lit.Pass).toBeCloseTo(0, 1e-6)
			-- a press lights its tab, which dries away after
			UiFx.Activate(at(gui, "Hotbar.Categories.InventoryBtn"))
			run(binder, clock, 0.25)
			i = binder:Inspect()
			t.expect(i.Light.Tab).toBe("Inventory")
			t.expect(i.Light.On).toBeGreaterThan(0.9)
			run(binder, clock, 1)
			t.expect(binder:Inspect().Light.Tab).toBeNil()
			done(gui, binder)
		end)

		t.it("DimTabs false (2026-11-03): resting tabs stay full strength with light labels; hover still raises and lights its tab", function()
			local gui, binder, _c, _e, clock = bind({ LitRest = "None", DimTabs = false })
			run(binder, clock, 0.1)
			for _, name in TABS do
				local tab = at(gui, "Hotbar.Categories." .. name .. "Btn")
				t.expect(tab.Icon.ImageTransparency).toBeCloseTo(0, 1e-3)
				local label = tab:FindFirstChild("Title")
				local text = if label ~= nil and label:IsA("TextLabel") then label elseif label ~= nil then label:FindFirstChild("Text") else nil
				if text ~= nil and text:IsA("TextLabel") then
					t.expect(sameColor(text.TextColor3, HudPolished.LabelLit)).toBe(true)
				end
			end
			local inv = UiFx.Get(at(gui, "Hotbar.Categories.InventoryBtn")) :: any
			inv.StateChanged:Fire("Hot")
			run(binder, clock, 0.3)
			local i = binder:Inspect()
			t.expect(i.Light.Tab).toBe("Inventory")
			t.expect(i.Light.On).toBeCloseTo(1, 1e-3)
			local lifted = at(gui, "Hotbar.Categories.InventoryBtn.Icon").Position.Y.Scale
			local base = at(gui, "Hotbar.Categories.ShopBtn.Icon").Position.Y.Scale
			t.expect(lifted < base).toBe(true)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Icon").ImageTransparency).toBeCloseTo(0, 1e-3)
			done(gui, binder)
		end)

		t.it("the 11-05 bar (2026-11-05, build/v2): icons rest on one row, a lit tab lifts gui LightLift px (unset = 24.5), the strip is a white picture under its UIGradient", function()
			local real = template()
			if real == nil or real:GetAttribute("BarDesign") == nil then
				return -- the 11-05 bar isn't the live template
			end
			local TAB_H = 97.8 -- design px of a tab cell (Figma 1256:393: 124 x 97.8)
			local function lift(attrs: { [string]: any }): (number, { number })
				local gui, binder, _c, _e, clock = bind(attrs)
				run(binder, clock, 0.1)
				local rest: { number } = {}
				for _, name in TABS do
					table.insert(rest, at(gui, "Hotbar.Categories." .. name .. "Btn.Icon").Position.Y.Scale)
				end
				local loadout = UiFx.Get(at(gui, "Hotbar.Categories.LoadoutBtn")) :: any
				loadout.StateChanged:Fire("Hot")
				run(binder, clock, 0.4)
				t.expect(binder:Inspect().Light.On).toBeCloseTo(1, 1e-3)
				local lit = at(gui, "Hotbar.Categories.LoadoutBtn.Icon").Position.Y.Scale
				done(gui, binder)
				return (rest[1] - lit) * TAB_H, rest
			end
			-- the template's own LightLift (29.3): every icon rests on the same row, LOADOUT rises 29.3 px to where Figma draws it
			local up, rest = lift({ LitRest = "None", DimTabs = false })
			t.expect(real:GetAttribute("LightLift")).toBeCloseTo(29.3, 1e-6)
			for k = 2, #rest do
				t.expect(rest[k]).toBeCloseTo(rest[1], 1e-3)
			end
			t.expect(up).toBeCloseTo(29.3, 0.05)
			-- unset: Motion's 24.5, as before the 11-05 bar
			local up0 = lift({ LitRest = "None", DimTabs = false, LightLift = false })
			t.expect(up0).toBeCloseTo(Motion.Light.Lift, 0.05)
			-- the strip: a white picture coloured by a vertical UIGradient (transparent top -> dark bottom), the even 124 px tabs
			local copy = sample()
			local plate = at(copy, "Hotbar.Plate")
			t.expect(plate:IsA("ImageLabel")).toBe(true)
			local gradient = plate:FindFirstChildOfClass("UIGradient")
			t.expect(gradient ~= nil).toBe(true)
			t.expect((gradient :: UIGradient).Rotation).toBe(90)
			local keys = (gradient :: UIGradient).Transparency.Keypoints
			t.expect(keys[1].Value).toBeCloseTo(1, 1e-3)
			t.expect(keys[#keys].Value).toBeCloseTo(0.03, 1e-3)
			local widths: { number } = {}
			for _, name in TABS do
				table.insert(widths, at(copy, "Hotbar.Categories." .. name .. "Btn").Size.X.Scale)
			end
			for k = 2, #widths do
				t.expect(widths[k]).toBeCloseTo(widths[1], 1e-4)
			end
			copy:Destroy()
		end)

		t.it("Badges false and BottomDrop (2026-11-05): no badge ever shows; the bar, SPAWN and party drop together, the coins too, never past the bottom edge", function()
			-- badges: a count and an alert stay hidden while Badges = false and show again once it is cleared
			local gui, binder, _c, _e, clock = bind({ Badges = false })
			binder:SetBadge("Shop", 3)
			binder:SetAlert("Loadout", true)
			run(binder, clock, 1)
			for _, name in TABS do
				t.expect(at(gui, "Hotbar.Categories." .. name .. "Btn.Badge").Visible).toBe(false)
			end
			gui:SetAttribute("Badges", nil)
			run(binder, clock, 1)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge").Visible).toBe(true)
			done(gui, binder)
			-- the drop: design px at each section's own scale; SPAWN and the party move with the bar
			local function laid(attrs: { [string]: any }): any
				local g, b, _c2, _e2, c = bind(attrs)
				b:Refit(Vector2.new(1920, 1080))
				run(b, c, 0.05)
				local i = b:Inspect()
				done(g, b)
				return i
			end
			local a = laid({ HotbarSize = 1.25, SpawnSize = 1.25, PartySize = 1.25 })
			local d = laid({ HotbarSize = 1.25, SpawnSize = 1.25, PartySize = 1.25, BottomDrop = 18 })
			local u = d.Info.Unit
			local fBar = d.Sections.Hotbar.Factor
			t.expect(d.Drop.Bar).toBeCloseTo(18, 1e-6)
			for _, name in { "Hotbar", "Spawn", "Party" } do
				t.expect(d.Sections[name].Centre.Y - a.Sections[name].Centre.Y).toBeCloseTo(18 * u * fBar, 0.01)
				t.expect(d.Sections[name].Centre.X).toBeCloseTo(a.Sections[name].Centre.X, 0.01)
			end
			t.expect(d.Sections.Currency.Centre.Y - a.Sections.Currency.Centre.Y).toBeCloseTo(d.Drop.Currency * u * d.Sections.Currency.Factor, 0.01)
			t.expect(d.Drop.Currency).toBeCloseTo(18, 1e-6)
			-- capped: a huge drop stops short of the bottom edge
			local big = laid({ BottomDrop = 80 })
			t.expect(big.Drop.Bar < 80 and big.Drop.Bar >= 0).toBe(true)
			t.expect(big.Drop.Currency < 80 and big.Drop.Currency >= 0).toBe(true)
		end)

		t.it("layouts (PLAN §8): PC, 21:9, tablet, two phones, TV: inside the screen, factors, touch targets >= 44 pt", function()
			local cases = {
				{ View = Vector2.new(1920, 1080), Force = nil, Device = "PC", Bottom = 1, Currency = 0.8 },
				{ View = Vector2.new(2520, 1080), Force = nil, Device = "PC", Bottom = 1, Currency = 0.8 },
				{ View = Vector2.new(1024, 768), Force = "Touch", Device = "Tablet", Bottom = 1, Currency = 0.8 },
				{ View = Vector2.new(844, 390), Force = "Touch", Device = "Phone", Bottom = 1.5, Currency = 1.12 },
				{ View = Vector2.new(667, 375), Force = "Touch", Device = "Phone", Bottom = 1.5, Currency = 1.12 },
				{ View = Vector2.new(1920, 1080), Force = "TV", Device = "TV", Bottom = 1.12, Currency = 0.896 },
			}
			for _, case in cases do
				local gui, binder, _c, _e, clock = bind({ ForceDevice = case.Force })
				binder:Refit(case.View)
				run(binder, clock, 0.05)
				local i = binder:Inspect()
				t.expect(i.Device).toBe(case.Device)
				t.expect(i.Info.Unit).toBeCloseTo(case.View.Y / 1080, 1e-6)
				t.expect(i.Sections.Hotbar.Factor).toBeCloseTo(case.Bottom, 1e-6)
				t.expect(i.Sections.Spawn.Factor).toBeCloseTo(case.Bottom, 1e-6)
				t.expect(i.Sections.Currency.Factor).toBeCloseTo(case.Currency, 1e-6)
				-- inside the view (and inside the 90 % title-safe area on TV)
				local inset = if case.Device == "TV" then case.View * 0.05 else Vector2.zero
				for name, entry in i.Sections do
					local r = rectOf(entry)
					local inside = r.Min.X >= inset.X - 0.5 and r.Min.Y >= inset.Y - 0.5 and r.Max.X <= case.View.X - inset.X + 0.5 and r.Max.Y <= case.View.Y - inset.Y + 0.5
					if not inside then
						error(string.format("%s %s: %s is off its screen (%s .. %s)", case.Device, tostring(case.View), name, tostring(r.Min), tostring(r.Max)))
					end
				end
				-- the coins never run into the bottom row
				local cur = rectOf(i.Sections.Currency)
				for _, name in { "Hotbar", "Spawn", "Party" } do
					t.expect(overlaps(cur, rectOf(i.Sections[name]))).toBe(false)
				end
				-- every touch target >= 44 pt (invisible hit frames on the small ones)
				if case.Force == "Touch" then
					for name, size in i.Targets do
						if size.X < 43.5 or size.Y < 43.5 then
							error(string.format("%s %s: %s is %s (under 44 pt)", case.Device, tostring(case.View), name, tostring(size)))
						end
					end
					t.expect(at(gui, "Party.InviteBtn.TouchHit")).never.toBeNil()
					-- the coins + and gems + touch areas clear each other (the coins row moved up)
					t.expect(i.CoinShift > 0).toBe(true)
					local px = i.Info.Unit * i.Sections.Currency.Factor
					local coinsC, gemsC = designOf("Currency.Coins.AddBtn"), designOf("Currency.Gems.AddBtn")
					t.expect((math.abs(gemsC.Y - coinsC.Y) + i.CoinShift) * px >= 43.5).toBe(true)
				else
					t.expect(i.CoinShift).toBe(0)
				end
				-- phone: tabs ~67 x 53 pt, SPAWN ~135 x 60 pt on 844 x 390 (PLAN §8)
				if case.Device == "Phone" and case.View.X == 844 then
					t.expect(i.Targets.ShopBtn.X).toBeCloseTo(67, 1.5)
					t.expect(i.Targets.SpawnBtn.X).toBeCloseTo(135, 2)
				end
				done(gui, binder)
			end
		end)

		t.it("the UI Scale setting (0.8 / 1.2): sections keep their edges, the coins never meet the bar, HudCorner gets it in Factor", function()
			for _, case in {
				{ View = Vector2.new(1920, 1080), K = 0.8, Force = nil },
				{ View = Vector2.new(1920, 1080), K = 1.2, Force = nil },
				{ View = Vector2.new(2520, 1080), K = 1.2, Force = nil },
				{ View = Vector2.new(844, 390), K = 1.2, Force = "Touch" },
				{ View = Vector2.new(667, 375), K = 1.2, Force = "Touch" },
				{ View = Vector2.new(1024, 768), K = 0.8, Force = "Touch" },
				{ View = Vector2.new(1920, 1080), K = 1.2, Force = "TV" },
			} do
				local gui1, binder1, _c1, _e1, clock1 = bind({ ForceDevice = case.Force })
				binder1:Refit(case.View)
				run(binder1, clock1, 0.05)
				local plain = binder1:Inspect()
				done(gui1, binder1)
				local gui, binder, _c, _e, clock = bind({ ForceDevice = case.Force, UiScale = case.K })
				binder:Refit(case.View)
				-- UiScaler's centre-pivot UIScale on a section is taken off (HudPolished applies the setting itself)
				local foreign = Instance.new("UIScale")
				foreign.Name = "SettingsUiScale"
				foreign.Parent = at(gui, "Hotbar")
				run(binder, clock, 0.05)
				t.expect(at(gui, "Hotbar"):FindFirstChild("SettingsUiScale")).toBeNil()
				local i = binder:Inspect()
				local k = i.Info.UiScale
				t.expect(i.UiScale.Wanted).toBeCloseTo(case.K, 1e-6)
				if case.K < 1 or case.View.X >= 1920 then
					t.expect(k).toBeCloseTo(case.K, 1e-6)
				else
					t.expect(k >= 1 and k <= case.K + 1e-6).toBe(true) -- capped where the coins would meet the bar
				end
				t.expect(i.Info.Factor).toBeCloseTo(plain.Info.Factor * k, 1e-6) -- what HudCorner multiplies by
				for _, name in { "Hotbar", "Spawn", "Party", "Currency" } do
					t.expect(i.Sections[name].Factor).toBeCloseTo(plain.Sections[name].Factor * k, 1e-6)
				end
				-- they grow from their own edges: the bottom row's bottom stays, the coins' margins to their corner scale by k
				local bar, bar1 = rectOf(i.Sections.Hotbar), rectOf(plain.Sections.Hotbar)
				local cur, cur1 = rectOf(i.Sections.Currency), rectOf(plain.Sections.Currency)
				local ins = i.Info.Insets
				t.expect(bar.Max.Y).toBeCloseTo(bar1.Max.Y, 0.5)
				t.expect(cur.Min.X - ins.L).toBeCloseTo((cur1.Min.X - ins.L) * k, 0.5)
				t.expect(case.View.Y - ins.B - cur.Max.Y).toBeCloseTo((case.View.Y - ins.B - cur1.Max.Y) * k, 0.5)
				t.expect((bar.Min.X + bar.Max.X) / 2).toBeCloseTo((bar1.Min.X + bar1.Max.X) / 2, 0.5) -- the centre stays
				for name, entry in i.Sections do
					local r = rectOf(entry)
					if r.Min.X < -0.5 or r.Min.Y < -0.5 or r.Max.X > case.View.X + 0.5 or r.Max.Y > case.View.Y + 0.5 then
						error(string.format("UiScale %.1f %s: %s is off its screen", case.K, tostring(case.View), name))
					end
				end
				for _, name in { "Hotbar", "Spawn", "Party" } do
					t.expect(overlaps(cur, rectOf(i.Sections[name]))).toBe(false)
				end
				done(gui, binder)
			end
		end)

		t.it("on a drawn screen the sections land where Refit says (AbsolutePosition), at 844 x 390 and 1920 x 1080", function()
			for _, view in { Vector2.new(844, 390), Vector2.new(1920, 1080) } do
				local gui = sample()
				gui.Name = "_lhp_hud_specDrawn"
				gui.Archivable = false
				gui.Enabled = true
				local screen = gui:FindFirstChild("Screen") :: GuiObject
				screen.Size = UDim2.fromOffset(view.X, view.Y)
				gui.Parent = StarterGui
				local ok, problem = pcall(function()
					task.wait()
					local _, binder, _c, _e, clock = bind({ ForceDevice = if view.Y < 500 then "Touch" else nil }, nil, gui)
					binder:Refit(view)
					run(binder, clock, 0.05)
					task.wait()
					if screen.AbsoluteSize.Y > 0 then
						local i = binder:Inspect()
						for name, path in { Hotbar = "Hotbar", Spawn = "SpawnBtn", Party = "Party", Currency = "Currency" } do
							local inst = at(gui, path) :: GuiObject
							local want = rectOf(i.Sections[name])
							local min = inst.AbsolutePosition - screen.AbsolutePosition
							local max = min + inst.AbsoluteSize
							if (min - want.Min).Magnitude > 2 or (max - want.Max).Magnitude > 2 then
								error(string.format("%s at %s: drawn %s .. %s, Refit %s .. %s", name, tostring(view), tostring(min), tostring(max), tostring(want.Min), tostring(want.Max)))
							end
						end
					end
					binder:Destroy()
				end)
				gui:Destroy()
				if not ok then
					error(problem)
				end
			end
		end)

		t.it("the full opening (M1): the bar rises, tabs splat in from the middle, SPAWN at +0.42, its title at +0.86, ~1.9 s in all", function()
			local gui, binder, _c, _e, clock = bind()
			binder:SetSpawn("Ready", true, "Press F")
			binder:SetCurrency(143879, 15)
			gui.Enabled = true
			run(binder, clock, 0.05) -- at rest (laid out) before the opening
			local restY = (at(gui, "Hotbar") :: GuiObject).Position.Y.Scale
			local t0 = clock.T
			binder:PlayIntro()
			t.expect(binder:Inspect().Cue).toBe("Open")
			runTo(binder, clock, t0, 0.05)
			for _, name in TABS do
				t.expect(scaleOf(at(gui, "Hotbar.Categories." .. name .. "Btn.Icon")) < 0.01).toBe(true)
			end
			t.expect(scaleOf(at(gui, "SpawnBtn.Title")) < 0.01).toBe(true)
			t.expect(scaleOf(at(gui, "Party.Me")) < 0.01).toBe(true)
			t.expect((at(gui, "Hotbar") :: GuiObject).Position.Y.Scale > restY).toBe(true) -- below its rest, rising
			runTo(binder, clock, t0, 0.2)
			t.expect(scaleOf(at(gui, "Hotbar.Categories.ShopBtn.Icon")) > 0.3).toBe(true) -- Shop first
			t.expect(scaleOf(at(gui, "Hotbar.Categories.LoadoutBtn.Icon")) < 0.01).toBe(true) -- the edges last
			runTo(binder, clock, t0, 0.4)
			local spawnRest = HudPolished.designRect(at(gui, "SpawnBtn"), gui:FindFirstChild("Screen") :: Instance)
			local _ = spawnRest
			t.expect((at(gui, "SpawnBtn") :: GuiObject).Size.X.Scale < 0.01).toBe(true) -- SPAWN not yet
			runTo(binder, clock, t0, 0.6)
			t.expect(binder:Inspect().Currency.Coins).toBe("0") -- counts up from 0 ...
			t.expect((at(gui, "SpawnBtn") :: GuiObject).Size.X.Scale > 0.05).toBe(true)
			runTo(binder, clock, t0, 0.8)
			t.expect(scaleOf(at(gui, "SpawnBtn.Title")) < 0.01).toBe(true)
			runTo(binder, clock, t0, 0.95)
			t.expect(scaleOf(at(gui, "SpawnBtn.Title")) > 0.9).toBe(true)
			local finish = Motion.openingEnd()
			t.expect(finish > 1.6 and finish < 2.0).toBe(true)
			runTo(binder, clock, t0, finish + 0.05)
			t.expect(binder:Inspect().Currency.Coins).toBe("143,879") -- ... to the value
			for _, path in { "Hotbar.Categories.LoadoutBtn.Icon", "Hotbar.Categories.PassBtn.Icon", "SpawnBtn.Title", "Party.Me", "Currency.Coins", "Currency.Gems" } do
				t.expect(scaleOf(at(gui, path))).toBeCloseTo(1, 1e-3)
			end
			t.expect((at(gui, "Hotbar") :: GuiObject).Position.Y.Scale).toBeCloseTo(restY, 1e-4)
			done(gui, binder)
		end)

		t.it("back from a menu: the quick pop (M2, x0.15 -> 1 in 0.26 s, staggered); the deploy exit (M15) edges first, SPAWN last", function()
			local gui, binder, _c, _e, clock = bind()
			binder:SetSpawn("Ready", true, "Press F")
			binder:PlayIntro()
			run(binder, clock, 2.5)
			local t0 = clock.T
			binder:PlayIntro() -- not the first: the quick pop
			t.expect(binder:Inspect().Cue).toBe("Quick")
			t.expect(scaleOf(at(gui, "Hotbar"))).toBeCloseTo(0.15, 1e-3)
			runTo(binder, clock, t0, 0.13)
			local mid = scaleOf(at(gui, "Hotbar"))
			t.expect(mid > 0.15 and mid < 1.25).toBe(true)
			t.expect(scaleOf(at(gui, "Currency.Coins")) < scaleOf(at(gui, "Hotbar"))).toBe(true) -- the coins pop 0.07 s later
			runTo(binder, clock, t0, 0.4)
			for _, path in { "Hotbar", "Currency.Coins", "Party.Me" } do
				t.expect(scaleOf(at(gui, path))).toBeCloseTo(1, 1e-3)
			end
			-- the exit
			local spawnSize = (at(gui, "SpawnBtn") :: GuiObject).Size.X.Scale
			local e0 = clock.T
			binder:PlayExit()
			t.expect(binder:Inspect().Cue).toBe("Exit")
			runTo(binder, clock, e0, 0.2)
			local function drop(name: string): number
				return (at(gui, "Hotbar.Categories." .. name .. "Btn") :: GuiObject).Position.Y.Scale
			end
			t.expect(drop("Loadout") > drop("Inventory")).toBe(true)
			t.expect(drop("Pass") > drop("Gamemodes")).toBe(true)
			t.expect(drop("Inventory") > drop("Shop")).toBe(true)
			t.expect((at(gui, "SpawnBtn") :: GuiObject).Size.X.Scale).toBeCloseTo(spawnSize, 1e-4) -- SPAWN still there
			runTo(binder, clock, e0, 0.45)
			t.expect((at(gui, "SpawnBtn") :: GuiObject).Size.X.Scale < spawnSize).toBe(true) -- drying
			local finish = Motion.exitEnd()
			t.expect(finish > 0.5 and finish < 0.7).toBe(true)
			runTo(binder, clock, e0, finish + 0.02)
			t.expect((at(gui, "SpawnBtn") :: GuiObject).Size.X.Scale < 0.01).toBe(true)
			t.expect(scaleOf(at(gui, "Party.Me")) < 0.01).toBe(true)
			binder:EnsureRest() -- a deploy taken back: the full opening plays again
			t.expect(binder:Inspect().Cue).toBe("Open")
			done(gui, binder)
		end)

		t.it("the focus step-back (M14): the bar sinks, the coins and squares go, the scrim halves, SPAWN pulses; back in 0.25 s", function()
			local gui, binder, _c, env, clock = bind()
			binder:Refit(Vector2.new(1920, 1080))
			run(binder, clock, 0.1)
			local restY = (at(gui, "Hotbar") :: GuiObject).Position.Y.Scale
			local scrimPoints = (at(gui, "Scrim") :: Instance):FindFirstChildOfClass("UIGradient").Transparency.Keypoints
			local scrimEnd = scrimPoints[#scrimPoints].Value
			env.Focus = true
			run(binder, clock, Motion.Focus.In + 0.05)
			t.expect(binder:Inspect().Focus.Value).toBeCloseTo(1, 1e-6)
			t.expect(((at(gui, "Hotbar") :: GuiObject).Position.Y.Scale - restY) * 1080).toBeCloseTo(Motion.Focus.Sink, 0.5)
			t.expect(scaleOf(at(gui, "Currency.Coins")) < 0.01).toBe(true)
			t.expect(scaleOf(at(gui, "Party.Me")) < 0.01).toBe(true)
			local points = (at(gui, "Scrim") :: Instance):FindFirstChildOfClass("UIGradient").Transparency.Keypoints
			t.expect(points[#points].Value).toBeCloseTo(1 - (1 - scrimEnd) * Motion.Focus.Scrim, 0.01) -- the scrim halves
			local sizes: { number } = {}
			for _ = 1, 6 do
				run(binder, clock, 0.15)
				table.insert(sizes, (at(gui, "SpawnBtn") :: GuiObject).Size.X.Scale)
			end
			table.sort(sizes)
			t.expect(sizes[#sizes] > sizes[1] * 1.01).toBe(true) -- it pulses x1.035
			env.Focus = false
			run(binder, clock, Motion.Focus.Out + 0.05)
			t.expect(binder:Inspect().Focus.Value).toBeCloseTo(0, 1e-6)
			t.expect((at(gui, "Hotbar") :: GuiObject).Position.Y.Scale).toBeCloseTo(restY, 1e-4)
			t.expect(scaleOf(at(gui, "Currency.Coins"))).toBeCloseTo(1, 1e-3)
			done(gui, binder)
		end)

		t.it("coins count up on the binder's clock with a flip and +N; gems punch and twinkle (M9)", function()
			local gui, binder, _c, _e, clock = bind()
			gui.Enabled = true
			binder:SetCurrency(100, 0)
			t.expect(binder:Inspect().Currency.Coins).toBe("100")
			binder:SetCurrency(350, 0)
			run(binder, clock, 0.25)
			local mid = tonumber((string.gsub(binder:Inspect().Currency.Coins, ",", ""))) :: number
			t.expect(mid > 100 and mid < 350).toBe(true)
			t.expect(at(gui, "Currency.Coins"):FindFirstChild("GainFloat")).never.toBeNil()
			run(binder, clock, 0.5)
			t.expect(binder:Inspect().Currency.Coins).toBe("350")
			run(binder, clock, 1)
			t.expect(at(gui, "Currency.Coins"):FindFirstChild("GainFloat")).toBeNil()
			local g0 = clock.T
			binder:SetCurrency(350, 15)
			runTo(binder, clock, g0, 0.12)
			t.expect(scaleOf(at(gui, "Currency.Gems.Icon")) > 1.05).toBe(true)
			runTo(binder, clock, g0, 0.3)
			t.expect(at(gui, "Currency.Gems.Twinkle").Visible).toBe(true)
			runTo(binder, clock, g0, 1)
			t.expect(at(gui, "Currency.Gems.Twinkle").Visible).toBe(false)
			t.expect(binder:Inspect().Currency.Gems).toBe("15")
			done(gui, binder)
		end)

		t.it("SPAWN at rest (M3, M6): the breath, a shine every 2 s, the drops drip while it is hovered", function()
			local gui, binder, _c, _e, clock = bind()
			binder:SetSpawn("Ready", true, "Press F")
			local t0 = clock.T
			binder:PlayIntro()
			runTo(binder, clock, t0, Motion.Open.Shine + 0.3)
			t.expect(binder:Inspect().SpawnShine).toBe(true)
			runTo(binder, clock, t0, Motion.Open.Shine + 1.2)
			t.expect(binder:Inspect().SpawnShine).toBe(false)
			local widths: { number } = {}
			for _ = 1, 8 do
				run(binder, clock, 0.3)
				table.insert(widths, (at(gui, "SpawnBtn.Blob") :: GuiObject).Size.X.Scale)
			end
			table.sort(widths)
			t.expect(widths[#widths] > widths[1]).toBe(true) -- it breathes
			local spawn = UiFx.Get(binder.Spawn) :: any
			local drop = at(gui, "SpawnBtn.Blob.Bubble5") :: GuiObject
			local height = drop.Size.Y.Scale
			spawn.StateChanged:Fire("Hot")
			local h0 = clock.T
			runTo(binder, clock, h0, 0.5)
			t.expect(drop.Size.Y.Scale > height * 1.3).toBe(true) -- stretching down (x1.6 at 0.62 s)
			runTo(binder, clock, h0, 0.75)
			local falling = 0
			for _, child in (at(gui, "SpawnBtn.Blob") :: Instance):GetChildren() do
				if child.Name == "FallingDrop" and (child :: GuiObject).Visible then
					falling += 1
				end
			end
			t.expect(falling >= 1).toBe(true) -- it let go
			spawn.StateChanged:Fire("Idle")
			runTo(binder, clock, h0, 4)
			t.expect(drop.Size.Y.Scale).toBeCloseTo(height, 1e-4) -- the cycle finished, then rest
			done(gui, binder)
		end)

		t.it("hosts HudCorner: Layout before its first Step, the cues, focus, Inspect, Destroy; a broken corner never stops the HUD", function()
			local log: { string } = {}
			local fake = {
				new = function(screen: Instance, ctx: any): any
					table.insert(log, "new " .. screen.Name .. " " .. tostring(ctx.Actions ~= nil))
					local c = {}
					function c.Layout(_self: any, info: any)
						table.insert(log, "Layout " .. info.Device)
					end
					function c.Step(_self: any, _now: number, _dt: number)
						if log[#log] ~= "Step" then
							table.insert(log, "Step")
						end
					end
					function c.PlayIntro(_self: any, _t0: number)
						table.insert(log, "PlayIntro")
					end
					function c.QuickPop(_self: any, _t0: number)
						table.insert(log, "QuickPop")
					end
					function c.PlayExit(_self: any, _t0: number)
						table.insert(log, "PlayExit")
					end
					function c.SetFocus(_self: any, on: boolean, _t: number)
						table.insert(log, "SetFocus " .. tostring(on))
					end
					function c.GetPad(_self: any): any
						return { Gear = nil, Buttons = {} }
					end
					function c.Inspect(_self: any): any
						return { Fake = true }
					end
					function c.Destroy(_self: any)
						table.insert(log, "Destroy")
					end
					return c
				end,
			}
			local gui, binder, _c, env, clock = bind(nil, { CornerModule = fake, Corner = nil })
			t.expect(log[1]).toBe("new Screen true")
			t.expect(log[2]).toBe("Layout PC")
			binder:PlayIntro()
			run(binder, clock, 0.1)
			binder:PlayIntro()
			env.Focus = true
			run(binder, clock, 0.1)
			binder:PlayExit()
			t.expect(binder:Inspect().Corner.Fake).toBe(true)
			t.expect(binder:Inspect().HasCorner).toBe(true)
			binder:Destroy()
			local joined = table.concat(log, ",")
			for _, cue in { "PlayIntro", "QuickPop", "SetFocus true", "PlayExit", "Destroy" } do
				t.expect(string.find(joined, cue, 1, true) ~= nil).toBe(true)
			end
			t.expect(string.find(joined, "Layout PC,Step", 1, true) ~= nil or string.find(joined, "Layout PC,PlayIntro", 1, true) ~= nil).toBe(true)
			gui:Destroy()
			-- a corner whose Step throws: the HUD keeps stepping and says why
			local broken = { new = function(): any
				return { Step = function()
					error("boom")
				end }
			end }
			local gui2, binder2, _c2, _e2, clock2 = bind(nil, { CornerModule = broken, Corner = nil })
			run(binder2, clock2, 0.1)
			t.expect(string.find(binder2:Inspect().CornerError or "", "boom", 1, true) ~= nil).toBe(true)
			t.expect(binder2:Inspect().LastStep).toBeCloseTo(clock2.T, 1e-6)
			done(gui2, binder2)
			-- no corner at all
			local gui3, binder3, _c3, _e3, clock3 = bind(nil, { Corner = false })
			run(binder3, clock3, 0.1)
			t.expect(binder3:Inspect().HasCorner).toBe(false)
			done(gui3, binder3)
		end)

		t.it("the gamepad graph (PLAN §3): SPAWN first, down to the middle tab, right to the +, left to the coins +", function()
			local gui, binder = bind()
			local spawn = binder.Spawn :: any
			t.expect(binder:GetDefault()).toBe(spawn)
			t.expect(spawn.NextSelectionDown).toBe(at(gui, "Hotbar.Categories.ShopBtn"))
			t.expect(spawn.NextSelectionRight).toBe(at(gui, "Party.InviteBtn"))
			t.expect(spawn.NextSelectionLeft).toBe(at(gui, "Currency.Coins.AddBtn"))
			t.expect(at(gui, "Currency.Coins.AddBtn").NextSelectionDown).toBe(at(gui, "Currency.Gems.AddBtn"))
			t.expect(at(gui, "Hotbar.Categories.ShopBtn").NextSelectionUp).toBe(spawn)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn").NextSelectionRight).toBe(at(gui, "Hotbar.Categories.GamemodesBtn"))
			t.expect(at(gui, "Party.InviteBtn").NextSelectionLeft).toBe(spawn)
			done(gui, binder)
		end)

		t.it("reduced motion (if it is ever honoured): no opening, the light jumps", function()
			UiFx.Configure({ ReducedMotion = true })
			local gui, binder, _c, _e, clock = bind()
			binder:PlayIntro()
			run(binder, clock, 0.05)
			t.expect(scaleOf(at(gui, "Hotbar.Categories.ShopBtn.Icon"))).toBeCloseTo(1, 1e-3)
			t.expect(scaleOf(at(gui, "SpawnBtn.Title"))).toBeCloseTo(1, 1e-3)
			local shop = UiFx.Get(at(gui, "Hotbar.Categories.ShopBtn")) :: any
			shop.StateChanged:Fire("Hot")
			run(binder, clock, 1 / 60)
			t.expect(binder:Inspect().Light.Weights[3]).toBeCloseTo(1, 1e-6)
			done(gui, binder)
		end)

		t.it("size switches (2026-11-03): the bar grows from the bottom centre, SPAWN stands on it, the party beside it; phones keep theirs; the bar stops short of the coins; a change refits", function()
			local B = Vector2.new(960, 1080) -- the bottom centre (design px = view px at 1920 x 1080)
			local barC = designOf("Hotbar")
			local spawnC = designOf("SpawnBtn")
			local partyC, partyS = designOf("Party")
			-- all three at 1.25: the whole bottom row grows x1.25 about the bottom centre
			local gui, binder, _c, _e, clock = bind({ HotbarSize = 1.25, SpawnSize = 1.25, PartySize = 1.25 })
			binder:Refit(Vector2.new(1920, 1080))
			run(binder, clock, 0.05)
			local i = binder:Inspect()
			t.expect(i.Sizes.Hotbar).toBeCloseTo(1.25, 1e-6)
			for name, c in { Hotbar = barC, Spawn = spawnC, Party = partyC } do
				t.expect(i.Sections[name].Factor).toBeCloseTo(1.25, 1e-6)
				local want = B + (c - B) * 1.25
				t.expect((i.Sections[name].Centre - want).Magnitude).toBeLessThan(0.01)
			end
			-- a change refits at once (back to the Figma size)
			gui:SetAttribute("HotbarSize", 1)
			gui:SetAttribute("SpawnSize", 1)
			gui:SetAttribute("PartySize", 1)
			task.wait()
			run(binder, clock, 0.05)
			i = binder:Inspect()
			t.expect(i.Sizes.Hotbar).toBeCloseTo(1, 1e-6)
			t.expect(i.Sections.Hotbar.Factor).toBeCloseTo(1, 1e-6)
			t.expect((i.Sections.Spawn.Centre - spawnC).Magnitude).toBeLessThan(0.01)
			done(gui, binder)
			-- SPAWN alone at 1.5: it grows about its body's bottom (which stays on the bar); the party keeps its gap
			local gui2, binder2, _c2, _e2, clock2 = bind({ SpawnSize = 1.5 })
			binder2:Refit(Vector2.new(1920, 1080))
			run(binder2, clock2, 0.05)
			i = binder2:Inspect()
			local P = HudPolished.SpawnPivot
			t.expect(i.Sections.Hotbar.Factor).toBeCloseTo(1, 1e-6)
			t.expect(i.Sections.Spawn.Factor).toBeCloseTo(1.5, 1e-6)
			t.expect((i.Sections.Spawn.Centre - (P + (spawnC - P) * 1.5)).Magnitude).toBeLessThan(0.01)
			local hook = Vector2.new(partyC.X - partyS.X / 2, partyC.Y)
			t.expect((i.Sections.Party.Centre - (partyC + (hook - P) * 0.5)).Magnitude).toBeLessThan(0.01)
			t.expect(i.Sections.Party.Factor).toBeCloseTo(1, 1e-6)
			done(gui2, binder2)
			-- a phone keeps its bigger touch size; a 5:4 screen caps the bar 12 px short of the coins
			local gui3, binder3, _c3, _e3, clock3 = bind({ ForceDevice = "Touch", HotbarSize = 1.25, SpawnSize = 1.25, PartySize = 1.25 })
			binder3:Refit(Vector2.new(844, 390))
			run(binder3, clock3, 0.05)
			i = binder3:Inspect()
			t.expect(i.Device).toBe("Phone")
			t.expect(i.Sizes.Hotbar).toBeCloseTo(1, 1e-6)
			t.expect(i.Sections.Hotbar.Factor).toBeCloseTo(1.5, 1e-6)
			t.expect(i.Sections.Spawn.Factor).toBeCloseTo(1.5, 1e-6)
			done(gui3, binder3)
			local gui4, binder4, _c4, _e4, clock4 = bind({ ForceDevice = "PC", HotbarSize = 1.25, SpawnSize = 1.25, PartySize = 1.25 })
			binder4:Refit(Vector2.new(1280, 1024))
			run(binder4, clock4, 0.05)
			i = binder4:Inspect()
			t.expect(i.Sizes.Hotbar).toBeLessThan(1.25)
			t.expect(i.Sizes.Hotbar).toBeGreaterThanOrEqual(1)
			t.expect(rectOf(i.Sections.Hotbar).Min.X - rectOf(i.Sections.Currency).Max.X).toBeCloseTo(12, 0.01)
			done(gui4, binder4)
		end)

		t.it("Destroy leaves nothing behind and never writes into the template", function()
			local gui, binder, _c, _e, clock = bind({ ForceDevice = "Touch" })
			binder:Refit(Vector2.new(844, 390))
			gui.Enabled = true
			binder:PlayIntro()
			binder:SetCurrency(10, 0)
			binder:SetCurrency(60, 5)
			run(binder, clock, 0.5)
			binder:Destroy()
			task.wait()
			local left: { string } = {}
			for _, d in gui:GetDescendants() do
				if d:GetAttribute("LobbyRuntime") ~= nil then
					table.insert(left, d:GetFullName())
				end
			end
			t.expect(left).toEqual({})
			local real = template()
			if real ~= nil then
				for _, d in real:GetDescendants() do
					t.expect(d:GetAttribute("LobbyRuntime")).toBeNil()
				end
			end
			gui:Destroy()
		end)
	end)

	t.describe("the PLAY button (2026-11-06, build/play)", function()
		local function playSample(): ScreenGui?
			local real = playTemplate()
			return if real ~= nil then ScreenCloner.CloneScreen(real, nil, 40) else nil
		end
		-- the drawn button (Figma 863-1057 x 858-932) inside the SpawnBtn box (858.16-1062.16 x 856.04-940.04), px
		local function drawn(i: any): (Vector2, Vector2)
			local sp = i.Sections.Spawn
			local k = i.Info.Unit * sp.Factor
			local c: Vector2 = sp.Centre + Vector2.new(960 - 960.16, 895 - 898.04) * k
			return c, Vector2.new(194, 74) * k
		end

		t.it("the words and pivot default to SPAWN's: SPAWN / SPAWNING, the jelly's pivot", function()
			local word, stem = HudPolished.spawnWords(nil)
			t.expect(word).toBe("SPAWN")
			t.expect(stem).toBe("SPAWNING")
			t.expect(HudPolished.spawnPivot(nil)).toBe(HudPolished.SpawnPivot)
		end)

		t.it("the template: no jelly; Body { Border (a white picture), Fill #141418 }, Title PLAY; pivot = its bottom centre; SpawnSize 1.55", function()
			local real = playTemplate()
			if real == nil then
				return
			end
			t.expect(at(real, "SpawnBtn.Blob") == nil).toBe(true)
			local border = at(real, "SpawnBtn.Body.Border")
			t.expect(border ~= nil and border:IsA("ImageLabel")).toBe(true)
			t.expect(string.find((border :: ImageLabel).Image, "%d+") ~= nil).toBe(true)
			local fill = at(real, "SpawnBtn.Body.Fill")
			t.expect(fill ~= nil and fill:IsA("Frame")).toBe(true)
			t.expect(sameColor((fill :: Frame).BackgroundColor3, Color3.fromRGB(20, 20, 24))).toBe(true)
			t.expect(Common.labelText(at(real, "SpawnBtn.Title"))).toBe("PLAY")
			t.expect(at(real, "SpawnBtn"):GetAttribute("Pivot")).toBe(Vector2.new(960, 932))
			t.expect(real:GetAttribute("SpawnTitle")).toBe("PLAY")
			t.expect(real:GetAttribute("SpawningStem")).toBe("JOINING")
			t.expect(real:GetAttribute("SpawnSize")).toBeCloseTo(1.55, 1e-6)
			for _, d in (at(real, "SpawnBtn") :: Instance):GetDescendants() do
				if d:IsA("GuiObject") then
					t.expect(d.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
				end
			end
		end)

		t.it("the same size as the jelly SPAWN it replaces (its body x its SpawnSize), standing above the bar with the party beside it on every device", function()
			local copy = playSample()
			local jellyReal = template()
			if copy == nil or jellyReal == nil or at(jellyReal, "SpawnBtn.Blob.Body") == nil then
				if copy ~= nil then
					copy:Destroy()
				end
				return
			end
			-- the jelly's body on screen (1920 x 1080, its own template switches)
			local jellyCopy = ScreenCloner.CloneScreen(jellyReal, nil, 40)
			local jg, jb, _jc, _je, jclock = bind(nil, nil, jellyCopy)
			jb:Refit(Vector2.new(1920, 1080))
			run(jb, jclock, 0.1)
			local ji = jb:Inspect()
			local bodyArea = 219 * 100 * (ji.Info.Unit * ji.Sections.Spawn.Factor) ^ 2
			done(jg, jb)
			local gui, binder, _c, _e, clock = bind(nil, nil, copy)
			local cases = {
				{ View = Vector2.new(1920, 1080), Force = nil },
				{ View = Vector2.new(2520, 1080), Force = nil },
				{ View = Vector2.new(1024, 768), Force = "Touch" },
				{ View = Vector2.new(844, 390), Force = "Touch" },
				{ View = Vector2.new(667, 375), Force = "Touch" },
				{ View = Vector2.new(1920, 1080), Force = "TV" },
			}
			for n, case in cases do
				gui:SetAttribute("ForceDevice", case.Force)
				binder:Refit(case.View)
				run(binder, clock, 0.1)
				local i = binder:Inspect()
				local c, s = drawn(i)
				if n == 1 then
					local ratio = (s.X * s.Y) / bodyArea
					t.expect(ratio > 0.85 and ratio < 1.25).toBe(true) -- the jelly's footprint (PLAY 301 x 115 vs 274 x 125 at 1080p)
				end
				local u, bar = i.Info.Unit, i.Sections.Hotbar
				local barTop = bar.Centre.Y + (954 - 989) * u * bar.Factor
				t.expect(c.Y + s.Y / 2 < barTop).toBe(true) -- above the bar's strip
				t.expect(c.X - s.X / 2 >= 0 and c.X + s.X / 2 <= case.View.X and c.Y - s.Y / 2 >= 0).toBe(true)
				local party = i.Sections.Party
				t.expect(party.Centre.X - party.Size.X / 2 > c.X + s.X / 2).toBe(true) -- the party beside it, never over it
				if case.Force == "Touch" then
					t.expect(i.Targets.SpawnBtn.Y >= 44 - 1e-6).toBe(true)
				end
			end
			done(gui, binder)
		end)

		t.it("motion: the opening stamps PLAY; hover keeps Figma's colours (PlayTint: lime); a press pops 0.93 -> 1.06 -> 1 and opens Gamemodes; the shine passes; JOINING... while joining", function()
			local copy = playSample()
			if copy == nil then
				return
			end
			local gui, binder, calls, env, clock = bind(nil, nil, copy)
			env.SpawnAction = "Matchmaking"
			run(binder, clock, 0.1)
			binder:PlayIntro(clock.T)
			run(binder, clock, 2.5)
			local i = binder:Inspect()
			t.expect(i.SpawnTitle).toBe("PLAY")
			t.expect(i.Play ~= nil).toBe(true)
			t.expect(i.Play.Lime).toBeCloseTo(0, 1e-3)
			-- hover
			local handle = UiFx.Get(at(gui, "SpawnBtn")) :: any
			handle.StateChanged:Fire("Hot")
			run(binder, clock, 0.4)
			i = binder:Inspect()
			-- (2026-11-06, later) Figma's colours while hovered (white border, #141418 fill); gui PlayTint = true: the lime option
			t.expect(i.Play.Lime).toBeCloseTo(0, 1e-3)
			t.expect(sameColor(i.Play.Border, Color3.new(1, 1, 1))).toBe(true)
			t.expect(sameColor(i.Play.Fill, Color3.fromRGB(20, 20, 24))).toBe(true)
			gui:SetAttribute("PlayTint", true)
			run(binder, clock, 0.1)
			i = binder:Inspect()
			t.expect(i.Play.Lime).toBeCloseTo(1, 1e-3)
			t.expect(sameColor(i.Play.Border, Motion.Play.Border)).toBe(true)
			t.expect(sameColor(i.Play.Fill, Motion.Play.Fill)).toBe(true)
			gui:SetAttribute("PlayTint", nil)
			handle.StateChanged:Fire("Idle")
			run(binder, clock, 0.4)
			i = binder:Inspect()
			t.expect(i.Play.Lime).toBeCloseTo(0, 1e-3)
			t.expect(sameColor(i.Play.Border, Color3.new(1, 1, 1))).toBe(true)
			-- the shine passes (0.8 s every 2 s)
			local on = 0
			for _ = 1, 40 do
				run(binder, clock, 0.05)
				if binder:Inspect().Play.Shine then
					on += 1
				end
			end
			t.expect(on > 5 and on < 35).toBe(true)
			-- a press: the pop, and the SPAWN test opens Gamemodes
			UiFx.Activate(at(gui, "SpawnBtn"))
			local lo, hi = 9, 0
			for _ = 1, 20 do
				run(binder, clock, 0.02)
				local k = binder:Inspect().Play.Scale
				lo, hi = math.min(lo, k), math.max(hi, k)
			end
			t.expect(lo < 0.96).toBe(true)
			t.expect(hi > 1.04).toBe(true)
			t.expect(table.find(calls.Open, "Gamemodes") ~= nil).toBe(true)
			-- joining: JOINING with its dots, back to PLAY
			binder:SetSpawn("Spawning", true, "Press F")
			local seen: { [string]: boolean } = {}
			for _ = 1, 12 do
				run(binder, clock, 0.1)
				seen[binder:Inspect().SpawnTitle] = true
			end
			t.expect(seen["JOINING."] and seen["JOINING.."] and seen["JOINING..."]).toBe(true)
			binder:SetSpawn("Ready", true, "Press F")
			run(binder, clock, 0.5)
			t.expect(binder:Inspect().SpawnTitle).toBe("PLAY")
			done(gui, binder)
		end)
	end)
end
