--!strict
--[[
	Lobby/PassScreen (LobbyHUDNew build, Pass session, 2026-10-19; reference/lobby_hud_new/build/CONTRACT.md §3.3,
	record reference/pass_quests/build/CHANGES.md): the lobby's Pass screen shows this week's quests (plan D2).
	  * The template: StarterGui.UI.PassScreen when its Version is "QuestsPass" (after the swap), else
	    Drafts.PassScreen_QuestsPass. ScreenGui settings, gui attributes, parts (BackBtn, Version, Backdrop, Heading,
	    Quests with Panel / Quest1-3), every GuiObject anchored 0.5, 0.5 and in Scale, no Active frame, no script but
	    the standard Scaler (CONTRACT.md §3.1 as updated 2026-10-19), and the TAB board's own Quests untouched.
	  * PassController on a non-Archivable clone with a stand-in environment (:UseEnv): inert without a screen (no
	    warnings, no step, no yield), the quests panel bound with fake quests (rows; a re-send only on a new table; the
	    countdown only in view), BACK -> LobbyController:Back() (press hook and UiFx activation; no lobby flow: the
	    screen hides), the version line and its live ping, the gamepad default (LobbyController.Defaults), the
	    entrance (waits for the reveal,
	    the panel lands, the heading stamps, at rest; the timeout; hidden mid-way = at rest), and Unbind.
	Edit mode: nothing is drawn, nothing stays (the clone lives in a non-Archivable ServerStorage folder).
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local PassController = require(Controllers.PassController) :: any
local UiScreens = require(Controllers.UiScreens) :: any

local FOLDER = "PassScreenSpec"
local MARK = "QuestsPass"
local SERVER = 1760000000
local SCALER_BYTES, SCALER_SUM = 4123, 4277262801 -- the standard Scaler every live screen carries

local function sum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("PassScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == MARK then
		return live
	end
	-- (2026-11-04, Missions build) once Missions is the live PassScreen, the quests screen is parked as
	-- Drafts.PassScreen_QuestsPass (the swap's rollback). (2026-11-13, audit dead specs) the old last resort,
	-- Drafts.PassScreen_V2, went live in the 10-19 swap and nothing parks it under that name again: dropped
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("PassScreen_QuestsPass") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

local function find(root: Instance, path: string): Instance?
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(part)
	end
	return node
end

-- This week's quests as the profile view sends them (QuestController:GetQuests()).
local function quests(firstProgress: number?, resetsIn: number?): any
	return {
		Enabled = true,
		Week = 2900,
		ResetsAt = SERVER + (resetsIn or 3 * 86400 + 3600),
		Slots = {
			{ Text = "Win 3 rounds", Target = 3, Progress = firstProgress or 1, Reward = { Kind = "Coins", Amount = 250 } },
			{ Text = "Splat 25 enemies", Target = 25, Progress = 7, Reward = { Kind = "Coins", Amount = 500 } },
			{ Text = "Ink 5,000p of turf", Target = 5000, Progress = 5000, Done = true, Reward = { Kind = "Coins", Amount = 1000 } },
		},
	}
end

type World = {
	Now: number,
	Server: number,
	Quests: any,
	Revealed: boolean,
	Country: string?,
	Ping: number?,
	Place: number,
	Backs: number,
	BackResult: boolean,
	NoLobby: boolean,
	Opens: { string },
	Hides: number,
	DefaultPick: (() -> any)?,
}

local function world(): (World, { [string]: any })
	local w: World = {
		Now = 100,
		Server = SERVER,
		Quests = nil,
		Revealed = true,
		Country = "US",
		Ping = 31.4,
		Place = 12544,
		Backs = 0,
		BackResult = true,
		NoLobby = false,
		Opens = {},
		Hides = 0,
		DefaultPick = nil,
	}
	local lobby = {
		Back = function(_self: any): boolean
			w.Backs += 1
			return w.BackResult
		end,
		OpenScreen = function(_self: any, id: string): boolean
			table.insert(w.Opens, id)
			return true
		end,
	}
	local env = {
		Clock = function(): number
			return w.Now
		end,
		ServerNow = function(): number
			return w.Server
		end,
		Quests = function(): any
			return w.Quests
		end,
		Lobby = function(): any
			return if w.NoLobby then nil else lobby
		end,
		Revealed = function(): boolean
			return w.Revealed
		end,
		Country = function(): string?
			return w.Country
		end,
		Ping = function(): number?
			return w.Ping
		end,
		PlaceVersion = function(): number
			return w.Place
		end,
		Hide = function(): boolean
			w.Hides += 1
			return true
		end,
		RegisterDefault = function(pick: () -> any): boolean
			w.DefaultPick = pick
			return true
		end,
		Reduced = function(): boolean
			return false
		end,
	}
	return w, env
end

type Rig = { W: World, Gui: ScreenGui, Folder: Folder }

local function rig(setup: ((w: World) -> ())?): Rig
	PassController:Stop()
	local w, env = world()
	if setup ~= nil then
		setup(w)
	end
	PassController:UseEnv(env)
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = (template() :: ScreenGui):Clone()
	gui.Archivable = false
	-- (2026-10-29, Lobby Minimal) these specs test the quests screen (LobbyStyle "Current"): the coming-soon frame
	-- (Lobby/SoonMinimal.spec) is dropped from the clone so PassController binds the quests panel
	local minimal = gui:FindFirstChild("Minimal")
	if minimal ~= nil then
		minimal:Destroy()
	end
	gui.Enabled = true
	gui.Parent = folder
	PassController:Bind(gui)
	return { W = w, Gui = gui, Folder = folder }
end

local function done(r: Rig)
	PassController:Stop()
	r.Folder:Destroy()
end

-- The controller's frames on the world's clocks (60 fps).
local function steps(r: Rig, seconds: number)
	for _ = 1, math.max(1, math.round(seconds * 60)) do
		r.W.Now += 1 / 60
		r.W.Server += 1 / 60
		PassController:Step(1 / 60)
	end
end

local function rows(): { any }
	local panel = PassController:Inspect().Panel
	return if panel ~= nil then panel.Rows else {}
end

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("Lobby/PassScreen (no QuestsPass screen, live or Drafts.PassScreen_QuestsPass)", function() end)
		return
	end
	t.afterEach(function()
		PassController:Stop()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("template", function()
		t.it("is the QuestsPass screen with the Figma screens' ScreenGui settings", function()
			local gui = template() :: ScreenGui
			t.expect(gui:GetAttribute("Version")).toBe(MARK)
			t.expect(gui:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(1080)
			t.expect(gui.Enabled).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.DeviceSafeInsets)
			t.expect(gui.ZIndexBehavior).toBe(Enum.ZIndexBehavior.Sibling)
			t.expect(gui.ResetOnSpawn).toBe(false)
		end)

		t.it("has the parts the controller and the lead's specs use", function()
			local gui = template() :: ScreenGui
			local back = find(gui, "Screen.BackBtn")
			t.expect(back ~= nil and back:IsA("GuiButton")).toBe(true)
			local version = find(gui, "Screen.Version")
			t.expect(version ~= nil and version:IsA("TextLabel")).toBe(true)
			local backdrop = find(gui, "Screen.Backdrop")
			t.expect(backdrop ~= nil and backdrop:IsA("GuiObject")).toBe(true)
			t.expect((backdrop :: GuiObject).Active).toBe(false)
			t.expect((find(gui, "Screen.Heading.Title.Text") :: TextLabel).Text).toBe("PASS")
			t.expect((find(gui, "Screen.Heading.Subtitle") :: TextLabel).Text).toBe("This week's quests")
			for _, path in { "Panel", "Panel.Title", "Panel.Subtitle", "Panel.Timer", "Panel.Quest1", "Panel.Quest2", "Panel.Quest3" } do
				t.expect(find(gui, "Screen.Quests." .. path)).never.toBeNil()
			end
			for _, path in { "Screen.Quests.Pose", "Screen.Heading.Pose" } do
				local scale = find(gui, path)
				t.expect(scale ~= nil and scale:IsA("UIScale")).toBe(true)
			end
		end)

		t.it("anchors every GuiObject at 0.5, 0.5, in Scale only, with no Active frame and no script but the Scaler", function()
			local gui = template() :: ScreenGui
			local anchors, offsets, active, scripts, count = {}, {}, {}, {}, 0
			-- (2026-10-29, Lobby Minimal) the coming-soon frame (gui.Minimal: a pixel-sized canvas under a Fit UIScale) is
			-- checked by Lobby/SoonMinimal.spec; this walk covers the quests screen's Figma parts
			local minimalFrame = gui:FindFirstChild("Minimal")
			for _, item in gui:GetDescendants() do
				if minimalFrame ~= nil and (item == minimalFrame or item:IsDescendantOf(minimalFrame)) then
					continue
				end
				if item:IsA("LuaSourceContainer") then
					if item.Parent ~= gui or item.Name ~= "Scaler" then
						table.insert(scripts, item:GetFullName())
					end
				elseif item:IsA("GuiObject") then
					count += 1
					if item.AnchorPoint ~= Vector2.new(0.5, 0.5) then
						table.insert(anchors, item:GetFullName())
					end
					local p, s = item.Position, item.Size
					if p.X.Offset ~= 0 or p.Y.Offset ~= 0 or s.X.Offset ~= 0 or s.Y.Offset ~= 0 then
						table.insert(offsets, item:GetFullName())
					end
					if item.Active and not item:IsA("GuiButton") then
						table.insert(active, item:GetFullName())
					end
				end
			end
			t.expect(count).toBeGreaterThan(40)
			t.expect(anchors).toEqual({})
			t.expect(offsets).toEqual({})
			t.expect(active).toEqual({})
			t.expect(scripts).toEqual({})
			local scaler = gui:FindFirstChild("Scaler")
			t.expect(scaler ~= nil and scaler:IsA("LocalScript")).toBe(true)
			local source = (scaler :: LocalScript).Source
			t.expect(#source).toBe(SCALER_BYTES)
			t.expect(sum(source)).toBe(SCALER_SUM)
		end)

		t.it("is a centred, scaled-up copy of the TAB board's Quests; the board's own is untouched", function()
			local gui = template() :: ScreenGui
			local quests = find(gui, "Screen.Quests") :: GuiObject
			local board = find(StarterGui, "UI.LeaderboardQuestsScreen.Screen.Quests") :: GuiObject
			t.expect(board).never.toBeNil()
			-- the board's: 300 x 472 design px, outline 3
			t.expect(board.Size.X.Scale).toBeCloseTo(300 / 1920, 1e-4)
			t.expect(board.Size.Y.Scale).toBeCloseTo(472 / 1080, 1e-4)
			local boardStroke = (board :: any).Panel:FindFirstChildOfClass("UIStroke") :: UIStroke
			t.expect(boardStroke:GetAttribute("BaseThickness")).toBe(3)
			-- ours: 1.55 times, centred, the same aspect lock and proportional outlines
			t.expect(quests.Position.X.Scale).toBe(0.5)
			t.expect(quests.Size.X.Scale).toBeCloseTo(465 / 1920, 1e-4)
			t.expect(quests.Size.Y.Scale).toBeCloseTo(472 * 1.55 / 1080, 1e-4)
			local ours = (quests :: any):FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint
			local theirs = (board :: any):FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint
			t.expect(ours.AspectRatio).toBeCloseTo(theirs.AspectRatio, 1e-6)
			local stroke = (quests :: any).Panel:FindFirstChildOfClass("UIStroke") :: UIStroke
			t.expect(stroke:GetAttribute("BaseThickness")).toBeCloseTo(3 * 1.55, 1e-6)
		end)

		t.it("puts the heading above the panel, BACK bottom left and the version line at the bottom", function()
			local gui = template() :: ScreenGui
			local heading = find(gui, "Screen.Heading") :: GuiObject
			local quests = find(gui, "Screen.Quests") :: GuiObject
			local back = find(gui, "Screen.BackBtn") :: GuiObject
			local version = find(gui, "Screen.Version") :: GuiObject
			t.expect(heading.Position.Y.Scale + heading.Size.Y.Scale / 2).toBeLessThan(quests.Position.Y.Scale - quests.Size.Y.Scale / 2 + 0.02)
			t.expect(back.Position.X.Scale).toBeLessThan(0.2)
			t.expect(back.Position.Y.Scale).toBeGreaterThan(0.85)
			t.expect(version.Position.Y.Scale).toBeGreaterThan(0.95)
			t.expect(version.Position.X.Scale).toBe(0.5)
		end)
	end)

	t.describe("inert without a screen", function()
		t.it("starts with no PassScreen registered: nothing bound, no frame step, no warnings, no yield", function()
			PassController:Stop()
			t.expect(UiScreens:Get(PassController.ScreenName)).toBeNil()
			local co = coroutine.create(function()
				PassController:Init()
				PassController:Start()
			end)
			local ok, err = coroutine.resume(co)
			t.expect(ok).toBe(true)
			t.expect(err).toBeNil()
			t.expect(coroutine.status(co)).toBe("dead")
			PassController:Step(1 / 60)
			local s = PassController:Inspect()
			t.expect(s.Bound).toBe(false)
			t.expect(s.Registered).toBe(false)
			t.expect(s.Stepping).toBe(false)
			t.expect(s.Warnings).toBe(0)
			t.expect(s.Shown).toBe(false)
			PassController:Stop()
		end)

		t.it("reads the screen name from Keys when registered, else PassScreen", function()
			t.expect(PassController.ScreenName).toBe("PassScreen")
			t.expect(PassController.FlowScreen).toBe("Pass")
			t.expect(PassController.Name).toBe("PassController")
			t.expect(PassController.Dependencies).toEqual({ "UiScreens" })
		end)
	end)

	t.describe("quests", function()
		t.it("binds the quests panel and shows this week's rows", function()
			local r = rig(function(w)
				w.Quests = quests()
			end)
			local s = PassController:Inspect()
			t.expect(s.Bound).toBe(true)
			t.expect(s.Design).toBe(MARK)
			t.expect(s.Warnings).toBe(0)
			t.expect(s.Panel.Mode).toBe("Quests")
			t.expect(s.Panel.Subtitle).toBe("New quests every week")
			local list = rows()
			t.expect(#list).toBe(3)
			t.expect(list[1].Visible).toBe(true)
			t.expect(list[1].Text).toBe("Win 3 rounds")
			t.expect(list[1].Count).toBe("1/3")
			t.expect(list[1].Reward).toBe("250 Coins")
			t.expect(list[2].Count).toBe("7/25")
			t.expect(list[2].Reward).toBe("500 Coins")
			t.expect(list[3].Count).toBe("Done!")
			t.expect(list[3].Done).toBe(true)
			t.expect(list[3].Check).toBe(true)
			t.expect(string.find(s.Panel.Timer, "Till reset", 1, true)).never.toBeNil()
			done(r)
		end)

		t.it("re-sends the quests only when their table changes", function()
			local r = rig(function(w)
				w.Quests = quests()
			end)
			t.expect(PassController:Inspect().Sends).toBe(1)
			steps(r, 0.5)
			t.expect(PassController:Inspect().Sends).toBe(1)
			r.W.Quests = quests(2)
			steps(r, 1 / 60)
			t.expect(PassController:Inspect().Sends).toBe(2)
			t.expect(rows()[1].Count).toBe("2/3")
			steps(r, 0.5)
			t.expect(PassController:Inspect().Sends).toBe(2)
			done(r)
		end)

		t.it("shows no rows without quests, and the countdown still runs", function()
			local r = rig()
			local s = PassController:Inspect()
			t.expect(s.Panel.Mode).toBe("None")
			for _, row in rows() do
				t.expect(row.Visible).toBe(false)
			end
			t.expect(string.find(s.Panel.Timer, "Till reset", 1, true)).never.toBeNil()
			t.expect(s.Warnings).toBe(0)
			done(r)
		end)

		t.it("counts down only while the screen is shown and in view", function()
			local r = rig(function(w)
				w.Quests = quests(nil, 600) -- 10 minutes left: the text changes every second
				w.Revealed = false
			end)
			PassController:SetShown(true)
			local before = PassController:Inspect().Panel.Timer
			steps(r, 1.2) -- still under the open wipe's cover
			t.expect(PassController:Inspect().Panel.Timer).toBe(before)
			r.W.Revealed = true
			steps(r, 1.2)
			t.expect(PassController:Inspect().Panel.Timer).never.toBe(before)
			done(r)
		end)
	end)

	t.describe("back", function()
		t.it("BACK goes back through the lobby flow (the press and UiFx's activation)", function()
			local r = rig()
			t.expect(PassController:Press("BackBtn")).toBe(true)
			t.expect(r.W.Backs).toBe(1)
			local back = find(r.Gui, "Screen.BackBtn") :: GuiButton
			UiScreens.Fx.Activate(back)
			task.wait()
			t.expect(r.W.Backs).toBe(2)
			t.expect(r.W.Hides).toBe(0)
			done(r)
		end)

		t.it("just hides the screen without a lobby flow", function()
			local r = rig(function(w)
				w.NoLobby = true
			end)
			t.expect(PassController:Back()).toBe(true)
			t.expect(r.W.Hides).toBe(1)
			t.expect(r.W.Backs).toBe(0)
			done(r)
		end)

		t.it("refuses a hidden BACK", function()
			local r = rig()
			local back = find(r.Gui, "Screen.BackBtn") :: GuiButton
			back.Visible = false
			t.expect(PassController:Press("BackBtn")).toBe(false)
			t.expect(r.W.Backs).toBe(0)
			done(r)
		end)

		t.it("opens through the lobby flow's Pass id", function()
			local r = rig()
			t.expect(PassController:Open()).toBe(true)
			t.expect(r.W.Opens).toEqual({ "Pass" })
			done(r)
		end)
	end)

	t.describe("version line and gamepad", function()
		t.it("writes the lobby's version line", function()
			local r = rig()
			local label = find(r.Gui, "Screen.Version") :: TextLabel
			t.expect(label.Text).toBe("v12544 (BETA) • United States • 31ms")
			t.expect(PassController.versionText(12544, "US", 31.4)).toBe("v12544 (BETA) • United States • 31ms")
			t.expect(PassController.versionText(12544, nil, nil)).toBe("v12544 (BETA)")
			done(r)
		end)

		t.it("refreshes the ping every second while shown", function()
			local r = rig()
			local label = find(r.Gui, "Screen.Version") :: TextLabel
			PassController:SetShown(true)
			r.W.Ping = 48
			steps(r, 0.5)
			t.expect(label.Text).toBe("v12544 (BETA) • United States • 31ms")
			steps(r, 0.6)
			t.expect(label.Text).toBe("v12544 (BETA) • United States • 48ms")
			done(r)
		end)

		t.it("registers BACK as the gamepad's default selection with the lobby flow", function()
			local r = rig()
			local pick = r.W.DefaultPick
			t.expect(pick).never.toBeNil()
			t.expect(PassController:Inspect().DefaultRegistered).toBe(true)
			local back = find(r.Gui, "Screen.BackBtn") :: GuiButton
			t.expect((pick :: () -> any)()).toBe(back)
			back.Visible = false
			t.expect((pick :: () -> any)()).toBeNil()
			PassController:Unbind()
			t.expect((pick :: () -> any)()).toBeNil()
			done(r)
		end)
	end)

	t.describe("entrance", function()
		t.it("waits for the reveal, then the panel lands and the heading stamps", function()
			local r = rig(function(w)
				w.Quests = quests()
				w.Revealed = false
			end)
			PassController:SetShown(true)
			local s = PassController:Inspect()
			t.expect(s.Entrance).toBe("Waiting")
			t.expect(s.Parts.Quests.Visible).toBe(false)
			t.expect(s.Parts.Heading.Visible).toBe(false)
			t.expect(s.Parts.Quests.Scale).toBeCloseTo(0.6, 1e-6)
			steps(r, 0.5)
			t.expect(PassController:Inspect().Entrance).toBe("Waiting")
			r.W.Revealed = true
			steps(r, 0.2)
			s = PassController:Inspect()
			t.expect(s.Entrance).toBe("Playing")
			t.expect(s.Parts.Quests.Visible).toBe(true)
			t.expect(s.Parts.Quests.Scale).toBeGreaterThan(0.6)
			t.expect(s.Parts.Heading.Visible).toBe(false) -- it stamps 0.32 s after the panel
			steps(r, 0.25)
			s = PassController:Inspect()
			t.expect(s.Parts.Heading.Visible).toBe(true)
			t.expect(s.Parts.Heading.Scale).toBeGreaterThan(1)
			steps(r, 0.35)
			t.expect(PassController:Inspect().Entrance).toBe("Playing") -- about 1 s at the kit's 1/4 speed
			steps(r, 0.4)
			s = PassController:Inspect()
			t.expect(s.Entrance).toBe("Rest")
			t.expect(s.Entrances).toBe(1)
			for _, name in { "Quests", "Heading" } do
				t.expect(s.Parts[name].Scale).toBe(1)
				t.expect(s.Parts[name].Rotation).toBe(0)
				t.expect(s.Parts[name].Visible).toBe(true)
			end
			done(r)
		end)

		t.it("plays at the latest EntranceTimeout s after Shown", function()
			local r = rig(function(w)
				w.Revealed = false
			end)
			PassController:SetShown(true)
			steps(r, PassController.EntranceTimeout - 0.1)
			t.expect(PassController:Inspect().Entrance).toBe("Waiting")
			steps(r, 0.2)
			t.expect(PassController:Inspect().Entrance).toBe("Playing")
			steps(r, 1.3)
			t.expect(PassController:Inspect().Entrance).toBe("Rest")
			done(r)
		end)

		t.it("is at rest at once when the screen hides mid-way", function()
			local r = rig()
			PassController:SetShown(true)
			steps(r, 0.15)
			t.expect(PassController:Inspect().Entrance).toBe("Playing")
			PassController:SetShown(false)
			local s = PassController:Inspect()
			t.expect(s.Entrance).toBe("Rest")
			t.expect(s.Parts.Quests.Scale).toBe(1)
			t.expect(s.Parts.Quests.Visible).toBe(true)
			t.expect(s.Parts.Heading.Visible).toBe(true)
			done(r)
		end)
	end)

	t.describe("unbind", function()
		t.it("removes what the quests panel built and leaves the template's look", function()
			local r = rig(function(w)
				w.Quests = quests()
			end)
			t.expect(r.Gui:FindFirstChild("QuestDone", true)).never.toBeNil()
			PassController:SetShown(true)
			steps(r, 0.2)
			PassController:Unbind()
			t.expect(PassController:Inspect().Bound).toBe(false)
			t.expect(r.Gui:FindFirstChild("QuestDone", true)).toBeNil()
			t.expect(r.Gui:FindFirstChild("QuestPulse", true)).toBeNil()
			t.expect((find(r.Gui, "Screen.Quests.Pose") :: UIScale).Scale).toBe(1)
			t.expect((find(r.Gui, "Screen.Quests") :: GuiObject).Visible).toBe(true)
			done(r)
		end)
	end)
end
