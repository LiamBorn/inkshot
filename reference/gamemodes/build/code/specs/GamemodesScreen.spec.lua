--!strict
--[[
	GamemodesScreen.spec (LobbyHUDNew build, decision D1 ★, Gamemodes session, 2026-10-19;
	reference/lobby_hud_new/build/CONTRACT.md §2, record reference/gamemodes/build/CHANGES.md): the InkShot Gamemodes
	screen. GamemodesController binds a non-Archivable clone of the template (StarterGui.UI.GamemodesScreen when its
	Version is "InkShotGamemodes", else Drafts.GamemodesScreen_V2) parked in ServerStorage, with a fake environment
	(fake LobbyController / SoonBubble, fake rotation payloads, a spec clock): nothing is drawn, nothing stays.
	Checks: the template contract (CONTRACT §2.2), the pure rules (GamemodesModel), the controller inert without a
	screen, Join -> LobbyController:Spawn (Back when Spawn is missing), the Soon cards / invites -> SoonBubble, BACK ->
	Back, the live strip per rotation phase, the version line, the headshot, the gamepad default, the entrance / reset
	and the hover look.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Controller = require(Controllers.GamemodesController) :: any
local Model = require(Controllers.GamemodesController.GamemodesModel) :: any
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx) :: any

local FOLDER = "GamemodesScreenSpec"
local SCALER_BYTES, SCALER_SUM = 4123, 4277262801
local BULLET = "\u{2022}"
local MODES = {
	Duel1v1Card = "Duel",
	Duo2v2Card = "Duo",
	Trio3v3Card = "Trio",
	Squad4v4Card = "Squad",
	RankedCard = "Ranked",
	GunGameCard = "GunGame",
	TeamDeathmatchCard = "TeamDeathmatch",
	FreeForAllCard = "FreeForAll",
}
local SECTIONS = {
	Duel1v1Card = "Competitive",
	Duo2v2Card = "Competitive",
	Trio3v3Card = "Competitive",
	Squad4v4Card = "Competitive",
	RankedCard = "Competitive",
	GunGameCard = "Arcade",
	TeamDeathmatchCard = "Arcade",
	FreeForAllCard = "Arcade",
}

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("GamemodesScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "InkShotGamemodes" then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("GamemodesScreen_V2") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

local function find(root: Instance, path: string): Instance?
	local current: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(part)
	end
	return current
end

local function sum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

local function count(list: { string }, value: string): number
	local n = 0
	for _, item in list do
		if item == value then
			n += 1
		end
	end
	return n
end

type Rig = {
	Gui: ScreenGui,
	Folder: Folder,
	Calls: { string },
	State: { Clock: number, Server: number, Revealed: boolean, Shown: boolean, Spawn: boolean, Pick: any },
}

local function rig(): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = (template() :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Parent = folder
	local calls: { string } = {}
	local state = { Clock = 100, Server = 1000000, Revealed = true, Shown = false, Spawn = true, Pick = nil :: any }
	local lobby = {
		Spawn = function(_self: any): boolean
			table.insert(calls, "Spawn")
			return true
		end,
		Back = function(_self: any): boolean
			table.insert(calls, "Back")
			return true
		end,
	}
	local lobbyWithoutSpawn = {
		Back = lobby.Back,
	}
	Controller:Stop()
	Controller:UseEnv({
		Clock = function(): number
			return state.Clock
		end,
		ServerNow = function(): number
			return state.Server
		end,
		UserId = function(): number
			return 156
		end,
		Lobby = function(): any
			return if state.Spawn then lobby else lobbyWithoutSpawn
		end,
		Soon = function(): any
			return {
				show = function(button: GuiObject): boolean
					table.insert(calls, "Soon " .. button.Name)
					return true
				end,
			}
		end,
		Revealed = function(): boolean
			return state.Revealed
		end,
		Country = function(): string
			return "US"
		end,
		Ping = function(): number
			return 31.4
		end,
		PlaceVersion = function(): number
			return 12544
		end,
		IsShown = function(): boolean
			return state.Shown
		end,
		Hide = function(): boolean
			table.insert(calls, "Hide")
			return true
		end,
		RegisterDefault = function(pick: any): boolean
			state.Pick = pick
			return true
		end,
	})
	Controller:Bind(gui)
	return { Gui = gui, Folder = folder, Calls = calls, State = state }
end

local function done(r: Rig)
	Controller:Stop()
	r.Folder:Destroy()
end

-- spec clock: env.Clock and the binder's dt move together
local function steps(r: Rig, seconds: number)
	for _ = 1, math.ceil(seconds * 60) do
		r.State.Clock += 1 / 60
		Controller:Step(1 / 60)
	end
end

local function binder(): any
	return Controller:GetBinder()
end

local function card(r: Rig, name: string): GuiButton
	return find(r.Gui, "Screen." .. SECTIONS[name] .. "." .. name) :: GuiButton
end

local function inspectCard(name: string): any
	for _, item in binder():Inspect().Cards do
		if item.Name == name then
			return item
		end
	end
	return nil
end

local ROUND = { Phase = "Round", MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", RoundEndsAt = 1000151, Deployed = false }

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("GamemodesScreen (the InkShot Gamemodes template is not in this place)", function() end)
		return
	end
	t.afterEach(function()
		Controller:Stop()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("template (CONTRACT §2.2)", function()
		t.it("has the screen settings, the marks and the standard Scaler", function()
			local gui = template() :: ScreenGui
			t.expect(gui:GetAttribute("Version")).toBe("InkShotGamemodes")
			t.expect(gui:GetAttribute("Figma")).toBe("962:26 Gamemodes")
			t.expect(gui:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(1080)
			t.expect(gui.Enabled).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.DeviceSafeInsets)
			t.expect(gui.ZIndexBehavior).toBe(Enum.ZIndexBehavior.Sibling)
			t.expect(gui.ResetOnSpawn).toBe(false)
			local scaler = gui:FindFirstChild("Scaler")
			t.expect(scaler ~= nil and scaler:IsA("LocalScript")).toBe(true)
			local source = (scaler :: any).Source :: string
			t.expect(#source).toBe(SCALER_BYTES)
			t.expect(sum(source)).toBe(SCALER_SUM)
		end)

		t.it("names every mode card with its ModeId; only Team Deathmatch is playable", function()
			local gui = template() :: ScreenGui
			for name, modeId in MODES do
				local button = find(gui, "Screen." .. SECTIONS[name] .. "." .. name)
				t.expect(button ~= nil and button:IsA("ImageButton")).toBe(true)
				t.expect((button :: Instance):GetAttribute("ModeId")).toBe(modeId)
				t.expect((button :: Instance):GetAttribute("Playable")).toBe(name == "TeamDeathmatchCard")
			end
		end)

		t.it("has BACK, the version line, the party row and the Join card's strip", function()
			local gui = template() :: ScreenGui
			t.expect((find(gui, "Screen.BackBtn") :: Instance):IsA("GuiButton")).toBe(true)
			t.expect((find(gui, "Screen.Version") :: Instance):IsA("TextLabel")).toBe(true)
			t.expect((find(gui, "Screen.Party.Me") :: Instance):IsA("ImageLabel")).toBe(true)
			for i = 1, 3 do
				t.expect((find(gui, "Screen.Party.Invite" .. i) :: Instance):IsA("GuiButton")).toBe(true)
			end
			local tdm = "Screen.Arcade.TeamDeathmatchCard."
			for _, path in { "NowPlaying.Label", "Live.Text", "Live.Join.Label", "Live.Dot", "JoinGlow" } do
				t.expect(find(gui, tdm .. path) ~= nil).toBe(true)
			end
		end)

		t.it("anchors every GuiObject at 0.5, 0.5 and has no full-screen Active frame", function()
			local gui = template() :: ScreenGui
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") then
					if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
						t.fail("anchor not 0.5, 0.5: " .. d:GetFullName())
					end
					if d.Active and not d:IsA("GuiButton") and d.Size.X.Scale >= 0.99 and d.Size.Y.Scale >= 0.99 then
						t.fail("full-screen Active frame: " .. d:GetFullName())
					end
				end
			end
			local backdrop = find(gui, "Screen.Backdrop") :: GuiObject
			t.expect(backdrop ~= nil).toBe(true)
			t.expect(backdrop.Active).toBe(false)
		end)
	end)

	t.describe("GamemodesModel", function()
		t.it("formats the countdown (rounded up, never negative)", function()
			t.expect(Model.clock(151)).toBe("2:31")
			t.expect(Model.clock(150.2)).toBe("2:31")
			t.expect(Model.clock(59.4)).toBe("1:00")
			t.expect(Model.clock(0)).toBe("0:00")
			t.expect(Model.clock(-5)).toBe("0:00")
			t.expect(Model.clock(nil)).toBe("0:00")
			t.expect(Model.clock(0 / 0)).toBe("0:00")
		end)

		t.it("names maps short, from the vote, or prettified", function()
			t.expect(Model.mapName("TidewaterPlaza")).toBe("Tidewater")
			t.expect(Model.mapName("TestingMap")).toBe("Testing Map")
			local vote = { Options = { { MapId = "CoralDocks", DisplayName = "Coral Docks Deluxe", Votes = 0, Voters = {} } } }
			t.expect(Model.mapName("CoralDocks", vote)).toBe("Coral Docks Deluxe")
			t.expect(Model.mapName("CoralDocks")).toBe("Coral Docks")
			t.expect(Model.mapName(nil)).toBe("")
		end)

		t.it("builds the strip for every rotation phase", function()
			local catalog = function(id: string): string
				return ({ CaptureTheFlag = "Capture the Flag", TeamDeathmatch = "Team Deathmatch" } :: any)[id] or id
			end
			local round = Model.strip(ROUND, 1000000, catalog)
			t.expect(round.Text).toBe("Capture the Flag on Tidewater " .. BULLET .. " 2:31")
			t.expect(round.Chip).toBe("NOW PLAYING")
			t.expect(round.Live).toBe(true)
			local noClock = Model.strip({ Phase = "Round", MapId = "TestingMap", ModeId = "TeamDeathmatch" }, 1000000, catalog)
			t.expect(noClock.Text).toBe("Team Deathmatch on Testing Map")
			for _, phase in { "Results", "Voting", "Loading" } do
				local between = Model.strip({ Phase = phase, MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag" }, 1000000, catalog)
				t.expect(between.Text).toBe("Next round soon")
				t.expect(between.Chip).toBe("NEXT ROUND")
				t.expect(between.Live).toBe(false)
			end
			t.expect(Model.strip(nil, nil).Text).toBe("Next round soon")
		end)

		t.it("keeps the version line's shape without LoadoutModel", function()
			t.expect(Model.version(12544, "US", 31.4)).toBe("v12544 (BETA) " .. BULLET .. " US " .. BULLET .. " 31ms")
			t.expect(Model.version(12544, nil, nil)).toBe("v12544 (BETA)")
		end)
	end)

	t.describe("GamemodesController", function()
		t.it("stays inert without a screen: no binder, no warnings", function()
			Controller:Stop()
			Controller:Bind(nil)
			Controller:HandleRotation(ROUND)
			Controller:SetShown(true)
			Controller:Step(1 / 60)
			Controller:SetShown(false)
			local state = Controller:Inspect()
			t.expect(state.Bound).toBe(false)
			t.expect(state.Warnings).toBe(0)
			t.expect(Controller:Press("TeamDeathmatchCard")).toBe(false)
		end)

		t.it("binds the screen and registers the Join card as the gamepad default", function()
			local r = rig()
			t.expect(Controller:Inspect().Bound).toBe(true)
			t.expect(Controller:Inspect().DefaultRegistered).toBe(true)
			t.expect(r.State.Pick ~= nil).toBe(true)
			t.expect(r.State.Pick()).toBe(card(r, "TeamDeathmatchCard"))
			t.expect(binder():Inspect().Join).toBe("TeamDeathmatchCard")
			done(r)
		end)

		t.it("Join (Team Deathmatch) presses the lobby's SPAWN, else goes Back", function()
			local r = rig()
			t.expect(Controller:Press("TeamDeathmatchCard")).toBe(true)
			t.expect(count(r.Calls, "Spawn")).toBe(1)
			t.expect(has(r.Calls, "Back")).toBe(false)
			r.State.Spawn = false
			Controller:Press("TeamDeathmatchCard")
			t.expect(count(r.Calls, "Spawn")).toBe(1)
			t.expect(has(r.Calls, "Back")).toBe(true)
			done(r)
		end)

		t.it("a real click path (UiFx.Activate) on the Join card presses SPAWN", function()
			local r = rig()
			UiFx.Activate(card(r, "TeamDeathmatchCard"))
			task.wait()
			t.expect(count(r.Calls, "Spawn")).toBe(1)
			done(r)
		end)

		t.it("every other card and the invite slots answer Soon!, BACK goes Back", function()
			local r = rig()
			for name in MODES do
				if name ~= "TeamDeathmatchCard" then
					Controller:Press(name)
					t.expect(has(r.Calls, "Soon " .. name)).toBe(true)
				end
			end
			for i = 1, 3 do
				Controller:Press("Invite" .. i)
				t.expect(has(r.Calls, "Soon Invite" .. i)).toBe(true)
			end
			t.expect(has(r.Calls, "Spawn")).toBe(false)
			Controller:Press("BackBtn")
			t.expect(count(r.Calls, "Back")).toBe(1)
			done(r)
		end)

		t.it("shows the live round on the Join card and counts it down", function()
			local r = rig()
			Controller:HandleRotation(ROUND)
			local labels = binder():Inspect().StripLabels
			t.expect(labels.Text).toBe("Capture the Flag on Tidewater " .. BULLET .. " 2:31")
			t.expect(labels.Chip).toBe("NOW PLAYING")
			t.expect(labels.Join).toBe("JOIN")
			r.State.Shown = true
			Controller:SetShown(true)
			r.State.Server += 60
			steps(r, 0.1)
			t.expect(binder():Inspect().StripLabels.Text).toBe("Capture the Flag on Tidewater " .. BULLET .. " 1:31")
			for _, phase in { "Results", "Voting", "Loading" } do
				Controller:HandleRotation({ Phase = phase, MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", Deployed = false })
				labels = binder():Inspect().StripLabels
				t.expect(labels.Text).toBe("Next round soon")
				t.expect(labels.Chip).toBe("NEXT ROUND")
				t.expect(labels.Join).toBe("JOIN")
			end
			done(r)
		end)

		t.it("writes the version line and your headshot", function()
			local r = rig()
			local view = binder():Inspect()
			t.expect(view.Version).toBe("v12544 (BETA) " .. BULLET .. " United States " .. BULLET .. " 31ms")
			t.expect(view.Headshot).toBe("rbxthumb://type=AvatarHeadShot&id=156&w=150&h=150")
			t.expect((find(r.Gui, "Screen.Party.Me") :: ImageLabel).Image).toBe(view.Headshot)
			done(r)
		end)

		t.it("lands the cards when the screen is revealed and resets when hidden", function()
			local r = rig()
			r.State.Revealed = false
			r.State.Shown = true
			Controller:SetShown(true)
			steps(r, 0.5)
			local view = binder():Inspect()
			t.expect(view.Entrance.Prepared).toBe(true)
			t.expect(view.Entrance.Count).toBe(0)
			t.expect(card(r, "Duel1v1Card").Visible).toBe(false)
			r.State.Revealed = true
			steps(r, 0.25)
			t.expect(binder():Inspect().Entrance.Count).toBe(1)
			t.expect(card(r, "Duel1v1Card").Visible).toBe(true)
			t.expect(card(r, "FreeForAllCard").Visible).toBe(false) -- the last card lands ~0.9 s in
			steps(r, 3)
			view = binder():Inspect()
			t.expect(view.Entrance.Playing).toBe(false)
			for _, item in view.Cards do
				t.expect(item.Visible).toBe(true)
				t.expect(item.Scale).toBeCloseTo(1, 1e-3)
			end
			-- hidden mid-entrance: everything back at rest
			Controller:SetShown(true)
			steps(r, 0.25)
			Controller:SetShown(false)
			for _, item in binder():Inspect().Cards do
				t.expect(item.Visible).toBe(true)
				t.expect(item.Scale).toBeCloseTo(1, 1e-3)
			end
			done(r)
		end)

		t.it("lifts, grows and yellows a hovered card, and lets go", function()
			local r = rig()
			r.State.Shown = true
			Controller:SetShown(true)
			steps(r, 3)
			local button = card(r, "GunGameCard")
			local baseY = button.Position.Y.Scale
			binder():SetHover("GunGameCard", true)
			steps(r, 1)
			local item = inspectCard("GunGameCard")
			t.expect(item.Hover).toBeCloseTo(1, 1e-3)
			t.expect(item.Scale).toBeCloseTo(1.04, 1e-3)
			t.expect(item.TitleYellow).toBe(true)
			t.expect(baseY - button.Position.Y.Scale).toBeGreaterThan(0)
			binder():SetHover("GunGameCard", false)
			steps(r, 1)
			item = inspectCard("GunGameCard")
			t.expect(item.Scale).toBeCloseTo(1, 1e-3)
			t.expect(item.TitleYellow).toBe(false)
			t.expect(button.Position.Y.Scale).toBeCloseTo(baseY, 1e-6)
			done(r)
		end)

		t.it("leaves the clone at rest and the template untouched when it stops", function()
			local r = rig()
			r.State.Shown = true
			Controller:SetShown(true)
			steps(r, 0.3)
			binder():SetHover("RankedCard", true)
			steps(r, 0.2)
			Controller:Stop()
			local source = template() :: ScreenGui
			for name in MODES do
				local live = card(r, name)
				local original = find(source, "Screen." .. SECTIONS[name] .. "." .. name) :: GuiButton
				t.expect(live.Size).toBe(original.Size)
				t.expect(live.Position).toBe(original.Position)
				t.expect(live.Rotation).toBe(original.Rotation)
				t.expect(live.Visible).toBe(true)
			end
			t.expect(source.Enabled).toBe(false)
			r.Folder:Destroy()
		end)
	end)
end
