"""Applies the matchmaking (mm-tp) edits to Client.Controllers.LoadingController: before/LoadingController.lua ->
code/LoadingController.lua (exact strings, each once).  python3 patch_controller.py
"""
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent
src = (ROOT / "before" / "LoadingController.lua").read_text()
EDITS = []


def edit(old, new):
    EDITS.append((old, new))


edit(
    """	Without the module, or once its screen is gone, nothing here runs. Nothing yields in require, Init or Start.
	Owner: loading screen build, 2026-10-10.
]]""",
    """	Without the module, or once its screen is gone, nothing here runs. Nothing yields in require, Init or Start.
	(2026-10-20, lobby matchmaking: reference/matchmaking/build/CONTRACT.md, build/tp/CHANGES.md)
	  Roster    on a match server (the screen's Variant "Match"): the share of the match's humans in
	            (MatchRosterReady / MatchRosterExpected); done when they are all in, when the match has started
	            (MatchPhase left Waiting / Lobby) or when this is not a match server (ServerRole). Every poll also hands
	            the screen the seats (LoadingScreen.SetRoster, LoadingController.rosterSnapshot): one per seat, the
	            local player's team first, YOU first in it, bots grey once every human is in or the match started.
	  A later screen (LoadingScreen.Started: the Studio trip's arrival and return) gets the same reports; Save is done
	  at once there when a profile has already synced.
	Owner: loading screen build, 2026-10-10.
]]""",
)
edit(
    """local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)""",
    """local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)""",
)
edit(
    """local loading: any = nil -- the LoadingScreen module while its screen is up
local connections: { any } = {}
local lobbyPresented = false""",
    """local loading: any = nil -- the LoadingScreen module while its screen is up
local connections: { any } = {}
local lobbyPresented = false
-- (2026-10-20, matchmaking) the listeners that outlive a screen (a later screen attaches again), and the trip's state
local persistent: { any } = {}
local attachedScreen: any = nil -- the screen object the reports go to
local profileSeen = false
local started = false
local polling = false

local MM: any = (Keys :: any).MatchmakingAttributes or {}
local MATCH: any = (Keys :: any).MatchAttributes or {}
local function attr(table_: any, key: string): string
	return if type(table_[key]) == "string" then table_[key] else key
end
local WAITING_PHASES = { Waiting = true, Lobby = true } -- the match has not started in these
local LIME = Color3.fromRGB(178, 240, 44)
local BOT_INK = Color3.fromRGB(176, 182, 200)
local OTHER_INK = Color3.fromRGB(201, 195, 255)
local TEAM_INKS = { Color3.fromRGB(255, 138, 20), Color3.fromRGB(47, 91, 255) } -- until the match has its colours""",
)
edit(
    """local function cleanup()
	for _, connection in connections do""",
    """-- (2026-10-20, matchmaking) The match's seats for the Match variant's roster (pure; specs). info = { Size (seats),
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
	for _, connection in connections do""",
)
edit(
    """local Net = require(ReplicatedStorage.Shared.Networking.Net)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)""",
    """local Net = require(ReplicatedStorage.Shared.Networking.Net)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local Players = game:GetService("Players")""",
)
# Init / Start: the per-screen part moves into attach(); the listeners that outlive a screen go in `persistent`
edit(
    """function LoadingController:Init()
	loading = findLoading()
	if loading == nil then
		return
	end
	-- the lobby track would start under the screen (AudioController plays it while not deployed): hold it
	holdMusic(true, 0)
	local ok, connection = pcall(Net.Client.On, "PlayerDataSync", function()
		if loading ~= nil then
			loading.Finish("Save")
		end
	end)
	if ok then
		table.insert(connections, connection)
	else
		log:Warn("cannot listen to PlayerDataSync: %s", tostring(connection))
	end
	table.insert(connections, LobbyController.StateChanged:Connect(function()
		lobbyPresented = true
	end))
end

function LoadingController:Start()
	local screen = loading
	if screen == nil then
		return
	end
	table.insert(connections, screen.Revealing:Connect(function()""",
    """-- (2026-10-20, matchmaking) the screen's reports and sounds; again for each later screen (LoadingScreen.Started)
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
	table.insert(connections, screen.Revealing:Connect(function()""",
)
edit(
    """	table.insert(connections, InputController.DeviceChanged:Connect(sendTips))
	sendTips()
	task.spawn(function()
		while loading ~= nil and not loading.IsDone() do
			if lobbyReady() then
				loading.Finish("Lobby")
			end
			pollPictures()
			task.wait(POLL)
		end
		holdMusic(false, MUSIC_FADE)
	end)
end""",
    """	table.insert(connections, InputController.DeviceChanged:Connect(sendTips))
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
end""",
)
edit(
    """function LoadingController:Inspect(): { [string]: any }
	return {
		Active = loading ~= nil,
		LobbyPresented = lobbyPresented,""",
    """function LoadingController:Inspect(): { [string]: any }
	return {
		Active = loading ~= nil,
		ProfileSeen = profileSeen, -- (2026-10-20, matchmaking)
		Polling = polling,
		Variant = if loading ~= nil and type(loading.Variant) == "function" then loading.Variant() else nil,
		LobbyPresented = lobbyPresented,""",
)

for old, new in EDITS:
    count = src.count(old)
    assert count == 1, f"expected once, found {count}: {old[:100]!r}"
    src = src.replace(old, new)

(ROOT / "code" / "LoadingController.lua").write_text(src)
print("code/LoadingController.lua", len(src.encode()), "bytes")
