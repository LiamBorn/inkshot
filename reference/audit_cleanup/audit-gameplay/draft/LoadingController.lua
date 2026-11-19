--!strict
--[[
	LoadingController — the client's side of the join's loading screen (ReplicatedFirst.LoadingScreen, feature-detected;
	reference/loading_screen/PLAN.md §4, §5). The screen watches Join and Boot itself; this reports the rest:
	  Save      the first PlayerDataSync (listened in Init, so the first view is not missed)
	  Lobby     the lobby can show: LobbyController has presented its flow (its first StateChanged), or, without the
	            rotation lobby, UiScreens is ready
	  Pictures  the UI preload's first wave: (Loaded + Failed) / Queued from UiScreens:InspectPreload()
	            (2026-11-07, live audit C2: reference/live_audit_2026-11-06/fixes/ui_join, Round 2) only what the reveal
	            shows: attach asks UiScreens:PrioritizePreload for the lobby (a join, a Return) or the match HUD, its
	            loadout pick and the spawn wipe (Match, a match server), plus the screen's own art; the stage ends once
	            that set has been tried (Priority.Done) and the rest warms after the reveal. Logs "Pictures N in X s
	            (...)". The stage's 6 s cap and the 10 s minimum are the screen's own, unchanged.
	  Tips      the device's own: Onboarding's control tips (keys for keyboard, Xbox / PlayStation pads, touch) and the
	            lobby's keys
	  Music     AudioController:HoldMusic(true) while the screen holds the lobby; faded back in over 1 s at Revealing
	  Sounds    the outro's hits (LoadingScreen.Beat): the burst and the zoom's ink shot play AudioConfig cues (the intro
	            plays before any controller runs: silent, like the reference)
	Without the module, or once its screen is gone, nothing here runs. Nothing yields in require, Init or Start.
	(2026-10-20, lobby matchmaking: reference/matchmaking/build/CONTRACT.md, build/tp/CHANGES.md)
	  Roster    on a match server (the screen's Variant "Match"): the share of the match's humans in
	            (MatchRosterReady / MatchRosterExpected); done when they are all in, when the match has started
	            (MatchPhase left Waiting / Lobby) or when this is not a match server (ServerRole). Every poll also hands
	            the screen the seats (LoadingScreen.SetRoster, LoadingController.rosterSnapshot): one per seat, the
	            local player's team first, YOU first in it, bots grey once every human is in or the match started.
	  A later screen (LoadingScreen.Started: the Studio trip's arrival and return) gets the same reports; Save is done
	  at once there when a profile has already synced.
	Owner: loading screen build, 2026-10-10.
]]

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local Players = game:GetService("Players")

local AudioController = require(script.Parent.AudioController)
local InputController = require(script.Parent.InputController)
local LobbyController = require(script.Parent.LobbyController)
local UiScreens = require(script.Parent.UiScreens)

local LoadingController = {
	Name = "LoadingController",
	Dependencies = { "AudioController", "InputController", "LobbyController", "UiScreens" } :: { string },
}

local log = Log.new("LoadingController")

local POLL = 0.2
local MUSIC_FADE = 1.0
local SOUNDS: { [string]: string } = { Burst = "SpecialReady", Zoom = "ShootCharger" } -- outro beat -> AudioConfig cue

local loading: any = nil -- the LoadingScreen module while its screen is up
local connections: { any } = {}
local lobbyPresented = false
-- (2026-10-20, matchmaking) the listeners that outlive a screen (a later screen attaches again), and the trip's state
local persistent: { any } = {}
local attachedScreen: any = nil -- the screen object the reports go to
local profileSeen = false
local started = false
local polling = false
-- (2026-11-07, live audit C2) the Pictures gate's priority screens for the attached screen, and its log line (once)
local pictures: { Names: { string }?, Logged: boolean } = { Names = nil, Logged = false }

local MM: any = (Keys :: any).MatchmakingAttributes or {}
local MATCH: any = (Keys :: any).MatchAttributes or {}
local function attr(table_: any, key: string): string
	return if type(table_[key]) == "string" then table_[key] else key
end
local WAITING_PHASES = { Waiting = true, Lobby = true } -- the match has not started in these
local LIME = Color3.fromRGB(178, 240, 44)
local BOT_INK = Color3.fromRGB(176, 182, 200)
local OTHER_INK = Color3.fromRGB(201, 195, 255)
local TEAM_INKS = { Color3.fromRGB(255, 138, 20), Color3.fromRGB(47, 91, 255) } -- until the match has its colours

-- The join's loading screen, when it is up.
local function findLoading(): any
	local module = ReplicatedFirst:FindFirstChild("LoadingScreen")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok or type(result) ~= "table" or type(result.IsActive) ~= "function" or not result.IsActive() then
		return nil
	end
	return result
end

local function holdMusic(held: boolean, fade: number)
	local hold = (AudioController :: any).HoldMusic
	if type(hold) == "function" then
		local ok, err = pcall(hold, AudioController, held, fade)
		if not ok then
			log:Warn("HoldMusic failed: %s", tostring(err))
		end
	end
end

-- The device's own tips: Onboarding's control tips plus the lobby's keys.
function LoadingController.deviceTips(device: string, style: Glyphs.PadStyle?): { string }
	local list: { string } = {}
	local okO, Onboarding = pcall(require, (script.Parent :: any).UIController.Menus.Model.Onboarding)
	if okO and type(Onboarding) == "table" then
		for _, tip in Onboarding.tips(device, style) do
			table.insert(list, Onboarding.plain(tip))
		end
	end
	local okR, InputRouting = pcall(require, (script.Parent :: any).LobbyController.InputRouting)
	if okR and type(InputRouting) == "table" then
		if device == "Touch" then
			table.insert(list, "Tap SPAWN in the lobby to jump into a match.")
		else
			table.insert(list, "Press [" .. InputRouting.keyText("Deploy", device, style) .. "] in the lobby to jump into a match.")
			table.insert(list, "Press [" .. InputRouting.keyText("Settings", device, style) .. "] to open the settings.")
		end
	end
	if device == "KeyboardMouse" then
		table.insert(list, "Hold [Tab] to see the leaderboard and your weekly quests.")
	end
	return list
end

local function sendTips()
	if loading == nil then
		return
	end
	local okD, device = pcall(function(): any
		return InputController:GetDevice()
	end)
	local style = Glyphs.DetectPadStyle(function(key: Enum.KeyCode): string
		return UserInputService:GetStringForKeyCode(key)
	end)
	local tips = LoadingController.deviceTips(if okD and type(device) == "string" then device else "KeyboardMouse", style)
	if #tips > 0 then
		loading.SetTips(tips)
	end
end

local function lobbyReady(): boolean
	if RotationConfig.Enabled == true then
		return lobbyPresented
	end
	return UiScreens:IsReady()
end

-- (2026-11-07, live audit C2) What the reveal shows, by the screen's Variant and the server's role (pure; specs): a
-- match server's arrival (Variant "Match", or ServerRole "Match") shows the match HUD, the loadout pick and the spawn
-- wipe; a join or a Return arrival shows the lobby.
LoadingController.PriorityScreens = {
	Lobby = { Keys.UiScreens.LobbyScreen },
	Match = { Keys.UiScreens.GameplayHUDScreen, Keys.UiScreens.EquipScreen, Keys.UiScreens.InkSplatterScreen },
}

function LoadingController.priorityScreens(variant: string?, serverRole: any): { string }
	local list = if variant == "Match" or serverRole == "Match"
		then LoadingController.PriorityScreens.Match
		else LoadingController.PriorityScreens.Lobby
	return table.clone(list)
end

-- (2026-11-07) The Pictures stage from UiScreens:InspectPreload() (pure; specs): "Finish" | "Report" (with the
-- fraction) | nil (no news). With a priority set only that set counts (the rest warms after the reveal); without one,
-- the whole first wave, as before.
function LoadingController.picturesStep(info: any): (string?, number?)
	if type(info) ~= "table" then
		return nil, nil
	end
	local priority = info.Priority
	if type(priority) == "table" then
		local queued = tonumber(priority.Queued) or 0
		if priority.Done == true then
			return "Finish", 1
		elseif queued > 0 then
			return "Report", math.clamp((tonumber(priority.Settled) or 0) / queued, 0, 1)
		end
		return nil, nil
	end
	local queued = tonumber(info.Queued) or 0
	local settled = (tonumber(info.Loaded) or 0) + (tonumber(info.Failed) or 0)
	if info.Done == true or (queued > 0 and settled >= queued) then
		return "Finish", 1
	elseif queued > 0 then
		return "Report", settled / queued
	end
	return nil, nil
end

-- (2026-11-07) The log line once the priority set is done (pure; specs), e.g.
-- "Pictures 44 in 0.6 s (LobbyScreen + loading art, 0 failed); 470 more in the background"
function LoadingController.picturesLine(priority: any, names: { string }?, pending: number?): string
	local parts = table.clone(names or {})
	table.insert(parts, "loading art")
	return string.format(
		"Pictures %d in %.1f s (%s, %d failed); %d more in the background",
		tonumber(priority.Queued) or 0,
		tonumber(priority.Seconds) or 0,
		table.concat(parts, " + "),
		tonumber(priority.Failed) or 0,
		tonumber(pending) or 0
	)
end

local function pollPictures()
	local inspect = (UiScreens :: any).InspectPreload
	if type(inspect) ~= "function" then
		return
	end
	local ok, info = pcall(inspect, UiScreens)
	if not ok or type(info) ~= "table" then
		return
	end
	local action, fraction = LoadingController.picturesStep(info)
	local current = loading -- (audit 2026-11-12, client_gameplay#55) nil once the screen is cleaned up
	if current == nil then
		return
	end
	if action == "Finish" then
		current.Finish("Pictures")
		if type(info.Priority) == "table" and not pictures.Logged then
			pictures.Logged = true
			log:Info(LoadingController.picturesLine(info.Priority, pictures.Names, info.Pending))
		end
	elseif action == "Report" then
		current.Report("Pictures", fraction :: number)
	end
end

-- (2026-10-20, matchmaking) The match's seats for the Match variant's roster (pure; specs). info = { Size (seats),
-- TeamSize?, Expected?, Ready?, Started (the match began: bots seated), Live (Intro or later: passed through, the screen
-- stops holding), LocalUserId, LocalTeam?, Players = { { UserId, TeamId } } (those the match knows: MatchTeamId set),
-- TeamColor = (teamId) -> Color3? }. nil without Size.
-- Slots: the local player's team first (YOU first in it), each team's humans then its empty seats; bots take the empty
-- seats once every expected human is in or the match started. Free-for-all: you, the others, then the seats left.
function LoadingController.rosterSnapshot(info: { [string]: any }): { [string]: any }?
	local size = tonumber(info.Size)
	if size == nil or size < 1 then
		return nil
	end
	local total = math.min(8, math.floor(size))
	local expected = tonumber(info.Expected)
	local ready = tonumber(info.Ready) or 0
	local allIn = info.Started == true or (expected ~= nil and expected > 0 and ready >= expected)
	local localId = info.LocalUserId
	local players: { { UserId: number, TeamId: number } } = {}
	for _, p in (info.Players or {}) :: { any } do
		if type(p) == "table" and tonumber(p.TeamId) ~= nil then
			table.insert(players, { UserId = tonumber(p.UserId) or 0, TeamId = tonumber(p.TeamId) :: number })
		end
	end
	table.sort(players, function(a, b)
		if (a.UserId == localId) ~= (b.UserId == localId) then
			return a.UserId == localId
		end
		return a.UserId < b.UserId
	end)
	local function teamInk(teamId: number): Color3
		local colorFn = info.TeamColor
		local c = if type(colorFn) == "function" then colorFn(teamId) else nil
		if typeof(c) == "Color3" then
			return c
		end
		return TEAM_INKS[(teamId - 1) % #TEAM_INKS + 1] or TEAM_INKS[1]
	end
	local slots: { { [string]: any } } = {}
	local teamSize = tonumber(info.TeamSize)
	if teamSize ~= nil and teamSize >= 1 and math.floor(total / teamSize) >= 2 then
		teamSize = math.floor(teamSize)
		local teamCount = math.floor(total / teamSize)
		local order: { number } = {}
		local localTeam = tonumber(info.LocalTeam)
		if localTeam ~= nil and localTeam >= 1 and localTeam <= teamCount then
			table.insert(order, localTeam)
		end
		for t = 1, teamCount do
			if t ~= localTeam then
				table.insert(order, t)
			end
		end
		for _, teamId in order do
			local members = {}
			for _, p in players do
				if p.TeamId == teamId then
					table.insert(members, p)
				end
			end
			for seat = 1, teamSize do
				local p = members[seat]
				if p ~= nil then
					table.insert(slots, { In = true, You = p.UserId == localId, Ink = teamInk(teamId) })
				else
					table.insert(slots, { In = allIn, Bot = true, Ink = BOT_INK })
				end
			end
		end
	else
		for _, p in players do
			if #slots < total then
				table.insert(slots, { In = true, You = p.UserId == localId, Ink = if p.UserId == localId then LIME else OTHER_INK })
			end
		end
		while #slots < total do
			table.insert(slots, { In = allIn, Bot = true, Ink = BOT_INK })
		end
	end
	return { Total = total, Slots = slots, Expected = expected, Ready = ready, Started = info.Started == true, Live = info.Live == true }
end

-- (2026-10-20, matchmaking) the Roster stage and the seats, on a match server's arrival screen
local function pollRoster()
	local variantFn = if loading ~= nil then loading.Variant else nil
	if type(variantFn) ~= "function" or variantFn() ~= "Match" then
		return
	end
	local role = ReplicatedStorage:GetAttribute(attr(MM, "ServerRole"))
	if role ~= nil and role ~= "Match" then
		loading.Finish("Roster") -- not a match server: nobody to wait for
		return
	end
	local phase = ReplicatedStorage:GetAttribute(attr(MATCH, "MatchPhase"))
	local bots = ReplicatedStorage:GetAttribute(attr(MM, "MatchBots"))
	local startedMatch = (type(phase) == "string" and not WAITING_PHASES[phase]) or type(bots) == "number"
	local expected = tonumber(ReplicatedStorage:GetAttribute(attr(MM, "MatchRosterExpected")))
	local ready = tonumber(ReplicatedStorage:GetAttribute(attr(MM, "MatchRosterReady"))) or 0
	if expected ~= nil and expected > 0 then
		loading.Report("Roster", math.clamp(ready / expected, 0, 1))
	end
	local localPlayer = Players.LocalPlayer
	local players = {}
	for _, player in Players:GetPlayers() do
		local teamId = player:GetAttribute(attr(MM, "MatchTeamId"))
		if type(teamId) == "number" then
			table.insert(players, { UserId = player.UserId, TeamId = teamId })
		end
	end
	local snapshot = LoadingController.rosterSnapshot({
		Live = phase == "Intro" or phase == "Playing" or phase == "FinalPhase", -- the round runs: no holding the player
		Size = ReplicatedStorage:GetAttribute(attr(MM, "MatchSize")),
		TeamSize = ReplicatedStorage:GetAttribute(attr(MM, "MatchTeamSize")),
		Expected = expected,
		Ready = ready,
		Started = startedMatch,
		LocalUserId = if localPlayer ~= nil then localPlayer.UserId else 0,
		LocalTeam = if localPlayer ~= nil then localPlayer:GetAttribute(attr(MM, "MatchTeamId")) else nil,
		Players = players,
		TeamColor = function(teamId: number): Color3?
			local teams = ReplicatedStorage:FindFirstChild((Keys :: any).Instances.TeamsFolder)
			local folder = if teams ~= nil then teams:FindFirstChild(tostring(teamId)) else nil
			local color = if folder ~= nil then folder:GetAttribute((Keys :: any).TeamAttributes.Color) else nil
			return if typeof(color) == "Color3" then color else nil
		end,
	})
	if snapshot ~= nil and type(loading.SetRoster) == "function" then
		loading.SetRoster(snapshot)
	end
	if startedMatch or (expected ~= nil and expected > 0 and ready >= expected) then
		loading.Finish("Roster")
	end
end

local function cleanup()
	for _, connection in connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(connections)
	loading = nil
end

-- (2026-10-20, matchmaking) the screen's reports and sounds; again for each later screen (LoadingScreen.Started)
local function attach()
	local screen = loading
	if screen == nil then
		return
	end
	local okGet, current = pcall(screen.Get)
	attachedScreen = if okGet then current else nil
	if profileSeen then
		screen.Finish("Save") -- a later screen: the profile is already here
	end
	-- (2026-11-07, live audit C2) the Pictures gate covers what the reveal shows: those screens' art, and this screen's
	-- own, preload first (UiScreens waits for its preload when it hasn't started yet)
	local okVariant, variant = pcall(function(): any
		return if type(screen.Variant) == "function" then screen.Variant() else nil
	end)
	pictures.Names = LoadingController.priorityScreens(
		if okVariant then variant else nil,
		ReplicatedStorage:GetAttribute(attr(MM, "ServerRole"))
	)
	pictures.Logged = false
	local prioritize = (UiScreens :: any).PrioritizePreload
	if type(prioritize) == "function" then
		local art = if attachedScreen ~= nil then (attachedScreen :: any).Gui else nil
		local okAsk, err = pcall(prioritize, UiScreens, pictures.Names, if typeof(art) == "Instance" then { art } else nil)
		if not okAsk then
			log:Warn("PrioritizePreload failed: %s", tostring(err))
		end
	end
	table.insert(connections, screen.Revealing:Connect(function()
		holdMusic(false, MUSIC_FADE)
	end))
	table.insert(connections, screen.Done:Connect(function()
		holdMusic(false, MUSIC_FADE)
		cleanup()
	end))
	if screen.Beat ~= nil then
		table.insert(connections, screen.Beat:Connect(function(beat: string)
			local cue = SOUNDS[beat]
			if cue ~= nil and AudioController:HasCue(cue) then
				AudioController:Play(cue)
			end
		end))
	end
	table.insert(connections, InputController.DeviceChanged:Connect(sendTips))
	sendTips()
	if polling then
		return -- the loop below is still running: it follows the new screen
	end
	polling = true
	task.spawn(function()
		while loading ~= nil and not loading.IsDone() do
			if lobbyReady() then
				loading.Finish("Lobby")
			end
			pollPictures()
			local ok, err = pcall(pollRoster)
			if not ok then
				log:Warn("roster: %s", tostring(err))
			end
			task.wait(POLL)
		end
		polling = false
		holdMusic(false, MUSIC_FADE)
	end)
end

function LoadingController:Init()
	-- (2026-10-20, matchmaking) the module itself (not only a running screen): a later screen attaches through Started
	local module = ReplicatedFirst:FindFirstChild("LoadingScreen")
	local okModule, required = pcall(function(): any
		return if module ~= nil and module:IsA("ModuleScript") then require(module) else nil
	end)
	local core = if okModule and type(required) == "table" then required else nil
	loading = findLoading()
	if loading == nil and (core == nil or Players.LocalPlayer == nil) then
		return -- (no screen and not a running client: an Edit-mode boot listens to nothing)
	end
	if loading ~= nil then
		-- the lobby track would start under the screen (AudioController plays it while not deployed): hold it
		holdMusic(true, 0)
	end
	local ok, connection = pcall(Net.Client.On, "PlayerDataSync", function()
		profileSeen = true
		if loading ~= nil then
			loading.Finish("Save")
		end
	end)
	if ok then
		table.insert(persistent, connection)
	else
		log:Warn("cannot listen to PlayerDataSync: %s", tostring(connection))
	end
	table.insert(persistent, LobbyController.StateChanged:Connect(function()
		lobbyPresented = true
	end))
	if core ~= nil and typeof(core.Started) == "RBXScriptSignal" then
		table.insert(persistent, core.Started:Connect(function()
			local okGet, screen = pcall(core.Get)
			if okGet and screen ~= nil and screen == attachedScreen then
				return -- the screen we report to already
			end
			cleanup()
			loading = findLoading()
			if loading ~= nil and started then
				holdMusic(true, 0)
				attach()
			end
		end))
	end
end

function LoadingController:Start()
	started = true
	attach()
end

function LoadingController:Inspect(): { [string]: any }
	return {
		Active = loading ~= nil,
		ProfileSeen = profileSeen, -- (2026-10-20, matchmaking)
		Polling = polling,
		Variant = if loading ~= nil and type(loading.Variant) == "function" then loading.Variant() else nil,
		LobbyPresented = lobbyPresented,
		Screen = if loading ~= nil then loading.Inspect() else nil,
		Pictures = { Names = pictures.Names, Logged = pictures.Logged }, -- (2026-11-07) the priority screens
	}
end

return LoadingController
