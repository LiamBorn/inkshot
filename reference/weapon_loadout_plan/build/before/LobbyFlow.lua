--!strict
--[[
	LobbyFlow — the out-of-round flow as a pure state machine (Documentation/WAVE_H.md §3): the lobby
	while the player is not deployed (LobbyScreen -> Loadout / Loadout editor / Shop), SPAWN ->
	RequestDeploy -> deployed (the ink splatter covers the switch) -> back to the lobby when the server
	takes the player out of the round (round over).

	Events are tables { Kind = ..., ... }; LobbyFlow.handle mutates the state and returns true when it
	changed; LobbyFlow.present derives what the client shows (screen, lobby view, input context, HUD,
	splatter, SPAWN plate) from the state alone, so the flow is testable without Studio.

	Deploy: Idle -> (SPAWN pressed, spawning allowed) Requesting -> (Deployed) Entering -> (the splatter
	covers the screen) Covered: the lobby leaves, the camera cuts into the round -> (splatter done) Idle.
	A refusal or DeployTimeout seconds without an answer go back to Idle with a notice; an Entering that
	never finishes is closed after EnterTimeout seconds.
	Rotation phases (RotationState.Phase): Round = spawning allowed; Loading = lobby with SPAWN off;
	Results / Voting = no lobby screen (the results and map vote screens own the screen) until the player
	asks for the lobby (the results screen's LOBBY button: event LobbyRequested; then the lobby shows under
	the map vote); unknown (no rotation state yet) = allowed (the server decides).
	(Chat 43) Closing the map vote with X asks for the lobby too (LobbyRequested). The round is over in
	Results / Voting / Loading: a player who asked for the lobby gets it then even while the server still
	counts them deployed (they stay deployed until the round resets), the request holds until the next round
	(Round), and the server's "not deployed" at the reset keeps the screen they are on. SPAWN reads "Round
	over" in Results and "Next round..." while the next map is voted and loads. Event Vote { Value = { Open,
	EndsAt } } follows the vote (open for ballots): the lobby screen offers its VOTE plate meanwhile
	(Presentation.Vote; the plate reopens the vote panel).
	(2026-10-22, map voting D4; reference/map_voting/PLAN.md §16, build/CONTRACT.md) Results / Voting hide the lobby
	screens of the round's players only (Deployed): a lobby player (not deployed) keeps whatever menu they are on, and
	MatchHud plays them no round end (no results show; their vote starts closed); the lobby's Vote button (HudNew's
	Gamemodes button while a vote takes ballots: Presentation.Vote) opens the vote, and closing it (the vote's Esc / B /
	tap outside, the old X) asks for the lobby as before. LobbyFlow.PullLobbyIntoRoundEnd = true is the rollback: everyone
	is pulled into the results and the vote again (MatchHud reads the same switch). LobbyFlow.nextNotice is the lobby's
	line at the lock ("Next: TDM · Tidewater Plaza").
]]

local LobbyFlow = {}

export type ScreenId = string -- "Lobby" | "Loadouts" | "LoadoutEdit" | "Shop" | "Inventory" | "Gamemodes" | "Pass" | "Party" | "UpdateList"
export type DeployPhase = "Idle" | "Requesting" | "Entering"
export type ShopMode = "Shop" | "Picker"
export type SpawnState = "Ready" | "Spawning" | "Loading" | "Waiting" | "Off"

export type State = {
	Enabled: boolean, -- rotation mode (false: the lobby never shows)
	Ready: boolean, -- the designer screens are bound
	Deployed: boolean,
	Phase: string?,
	Deploy: DeployPhase,
	RequestedAt: number,
	EnteringAt: number,
	Covered: boolean,
	Stack: { ScreenId },
	EditIndex: number,
	ShopMode: ShopMode,
	PickSlot: string?,
	Now: number,
	Notice: string?,
	NoticeUntil: number,
	LobbyRequested: boolean, -- the player left the results / the vote for the lobby (until the next round)
	VoteOpen: boolean, -- (Chat 43) a map vote takes ballots
	VoteEndsAt: number?, -- (Chat 43) ServerTime the vote locks
}

export type Event = {
	Kind: string,
	Value: any?,
	Screen: ScreenId?,
	Index: number?,
	Slot: string?,
	Mode: ShopMode?,
	Reason: string?,
	Now: number?,
}

export type Presentation = {
	Lobby: boolean, -- lobby view (camera on the avatar), HUD hidden, Menu input context
	ScreenId: ScreenId?,
	Screen: string?, -- the designer screen (Keys.UiScreens) on display
	SpawnEnabled: boolean,
	Spawn: SpawnState,
	Context: ("Menu" | "Gameplay")?, -- nil: not in rotation mode (leave the context alone)
	HudVisible: boolean?,
	Splatter: boolean, -- the deploy splatter runs
	Notice: string?,
	EditIndex: number,
	ShopMode: ShopMode,
	PickSlot: string?,
	Vote: boolean, -- (Chat 43) the lobby screen shows its VOTE plate (a vote is open, the panel was closed)
}

LobbyFlow.DeployTimeout = 8 -- seconds without Deployed after a request
LobbyFlow.EnterTimeout = 6 -- seconds an Entering may last before it is closed
LobbyFlow.NoticeTime = 4
-- (2026-10-22, map voting D4) false = only the round's players are taken into the results and the vote (lobby players
-- keep their menus); true = the rollback: everyone, as before. MatchHud reads it too (one switch for both)
LobbyFlow.PullLobbyIntoRoundEnd = false
-- (2026-11-13, Gamemode Selector build D22; reference/gamemode_selector/build/lead/CHANGES.md) the party screen opened
-- from the Gamemodes screen (its "+" or a party square) stacks over it, so Back returns to Gamemodes; false = the
-- rollback (Party always opens one level above the lobby, Back lands on the lobby)
LobbyFlow.PartyOverGamemodes = true

-- (2026-10-13, Weapons screen; reference/weapons_redesign) the "Loadouts" screen id shows the WEAPONS screen, which
-- replaces the loadout cards and the loadout editor: "LoadoutEdit" (and "Weapons") open it too.
LobbyFlow.ScreenNames = table.freeze({
	Lobby = "LobbyScreen",
	Loadouts = "WeaponsScreen",
	LoadoutEdit = "WeaponsScreen",
	Shop = "WeaponShopScreen",
	Inventory = "InventoryScreen", -- (2026-10-13, Inventory build; reference/inventory) InventoryController fills it
	-- (2026-10-19, LobbyHUDNew build; reference/lobby_hud_new/build/CONTRACT.md) the lobby's Gamemodes button (D1:
	-- GamemodesController) and its Pass button (D2: this week's quests, PassController)
	Gamemodes = "GamemodesScreen",
	Pass = "PassScreen",
	-- (2026-11-08, PartyUI build; reference/party_ui/build/CHANGES.md) the party screen (PartyController opens it: the
	-- lobby's "+", a party head, P)
	Party = "PartyScreen",
	-- (2026-11-11, Update List build D1 / D22; reference/update_list/build/ul-lobby/CHANGES.md) the top bar's Update List
	-- (UpdateListController opens it: News, and the join's pop D14)
	UpdateList = "UpdateListScreen",
} :: { [string]: string })

-- Refusal reasons (RotationService) -> the line shown in the lobby.
-- Chat 31's RotationService:Deploy reasons (+ MatchService:AddParticipant's) and the client's own.
local REASONS: { [string]: string } = {
	NotAvailable = "Spawning is not available yet",
	Timeout = "No answer from the server - try again",
	SendFailed = "Could not reach the server - try again",
	Disabled = "Spawning is off on this server",
	RoundOver = "The round is over - next round soon",
	Loading = "The next round is loading",
	NotRunning = "The next round is loading",
	NotJoinable = "The round cannot be joined right now",
	AlreadyDeployed = "You are already in the round",
	AlreadyIn = "You are already in the round",
	Full = "The round is full",
	NoTeam = "No team has room right now",
	NoCombatant = "Still loading your character - try again",
	BadLoadout = "That loadout is not ready",
	Cooldown = "Please wait a moment",
	RateLimited = "Please wait a moment",
}

function LobbyFlow.reasonText(reason: string?): string
	if reason == nil or reason == "" then
		return "Could not spawn - try again"
	end
	return REASONS[reason] or ("Could not spawn: " .. reason)
end

--[[
	(2026-10-22, map voting B10; reference/map_voting/build/CONTRACT.md) The lobby's line when the vote it ran under locks
	(RotationVote with its winner): "Next: TDM · Tidewater Plaza" — the winning option's (WinnerOptionId) mode short name
	(`shortName(modeId)`, ModeCatalog's ShortName; the mode id without one) and its map's DisplayName (the MapId without
	one). A vote without modes (map-only options: the RotationConfig.VoteModes rollback, an older server) keeps "Next
	map: <Map>". nil without a winner. Pure.
]]
function LobbyFlow.nextNotice(vote: any, shortName: ((modeId: string) -> string?)?): string?
	if type(vote) ~= "table" then
		return nil
	end
	local winnerOption: any = vote.WinnerOptionId
	local winnerMap: any = vote.WinnerMapId
	local options: { any } = if type(vote.Options) == "table" then vote.Options else {}
	local chosen: any = nil
	if type(winnerOption) == "string" then
		for _, option in options do
			if type(option) == "table" and option.Id == winnerOption then
				chosen = option
				break
			end
		end
	end
	if chosen == nil and type(winnerMap) == "string" then
		for _, option in options do
			if type(option) == "table" and option.MapId == winnerMap then
				chosen = option
				break
			end
		end
	end
	local mapId: string? = if chosen ~= nil and type(chosen.MapId) == "string"
		then chosen.MapId
		elseif type(winnerMap) == "string" then winnerMap
		else nil
	local name: string? = if chosen ~= nil and type(chosen.DisplayName) == "string" and chosen.DisplayName ~= ""
		then chosen.DisplayName
		else mapId
	if name == nil or name == "" then
		return nil
	end
	local modeId: string? = if chosen ~= nil and type(chosen.ModeId) == "string" and chosen.ModeId ~= "" then chosen.ModeId else nil
	if modeId == nil then
		return "Next map: " .. name
	end
	local short: string? = nil
	if shortName ~= nil then
		local ok, value = pcall(shortName, modeId)
		short = if ok and type(value) == "string" and value ~= "" then value else nil
	end
	return string.format("Next: %s · %s", short or modeId, name)
end

function LobbyFlow.new(enabled: boolean, now: number?): State
	return {
		Enabled = enabled,
		Ready = false,
		Deployed = false,
		Phase = nil,
		Deploy = "Idle",
		RequestedAt = 0,
		EnteringAt = 0,
		Covered = false,
		Stack = { "Lobby" },
		EditIndex = 1,
		ShopMode = "Shop",
		PickSlot = nil,
		Now = now or 0,
		Notice = nil,
		NoticeUntil = 0,
		LobbyRequested = false,
		VoteOpen = false,
		VoteEndsAt = nil,
	}
end

local function top(state: State): ScreenId
	return state.Stack[#state.Stack] or "Lobby"
end

-- (Chat 43) The rotation's round is over (results, the vote, the next map loading).
local function roundOver(phase: string?): boolean
	return phase == "Results" or phase == "Voting" or phase == "Loading"
end

LobbyFlow.roundOver = roundOver

local function lobbyActive(state: State): boolean
	return state.Enabled
		and (
			not state.Deployed
			or (state.Deploy == "Entering" and not state.Covered)
			-- (Chat 43) the round is over and the player asked for the lobby (LOBBY, the vote's X)
			or (roundOver(state.Phase) and state.LobbyRequested)
		)
end

local function phaseAllowsSpawn(phase: string?): boolean
	return phase == nil or phase == "Round"
end

local function screensHidden(state: State): boolean
	local phase = state.Phase
	-- (2026-10-22, map voting D4) only the round's players: a lobby player (not deployed) keeps their menus
	return (phase == "Results" or phase == "Voting")
		and not state.LobbyRequested
		and (state.Deployed or LobbyFlow.PullLobbyIntoRoundEnd == true)
end

local function notice(state: State, text: string?)
	state.Notice = text
	state.NoticeUntil = if text ~= nil then state.Now + LobbyFlow.NoticeTime else 0
end

function LobbyFlow.canSpawn(state: State): boolean
	return lobbyActive(state)
		and state.Ready
		and not state.Deployed
		and state.Deploy == "Idle"
		and top(state) == "Lobby"
		and phaseAllowsSpawn(state.Phase)
end

local function backToLobby(state: State)
	state.Stack = { "Lobby" }
	state.ShopMode = "Shop"
	state.PickSlot = nil
end

local function onDeployed(state: State, deployed: boolean): boolean
	if state.Deployed == deployed then
		return false
	end
	local wasLobby = lobbyActive(state) and state.Ready
	state.Deployed = deployed
	if deployed then
		if state.Deploy == "Requesting" or wasLobby then
			state.Deploy = "Entering"
			state.EnteringAt = state.Now
			state.Covered = false
		else
			state.Deploy = "Idle"
			state.Covered = true
		end
		notice(state, nil)
	else
		state.Deploy = "Idle"
		state.Covered = false
		if not wasLobby then
			backToLobby(state) -- (Chat 43) a player already in the round-over lobby keeps their screen
		end
	end
	return true
end

local function open(state: State, event: Event): boolean
	if not lobbyActive(state) or state.Deploy ~= "Idle" then
		return false
	end
	local screen = event.Screen
	if screen == "Lobby" then
		local changed = #state.Stack ~= 1
		backToLobby(state)
		return changed
	elseif screen == "Loadouts" or screen == "Weapons" or screen == "LoadoutEdit" then
		-- (2026-10-13, Weapons screen) one screen for the loadouts and the editor; an editor index selects nothing here
		if type(event.Index) == "number" and event.Index >= 1 and event.Index <= 4 and event.Index == math.floor(event.Index) then
			state.EditIndex = event.Index
		end
		if top(state) == "Loadouts" then
			return false
		end
		backToLobby(state)
		table.insert(state.Stack, "Loadouts")
		return true
	elseif screen == "Inventory" or screen == "Gamemodes" or screen == "Pass" or screen == "Party" or screen == "UpdateList" then
		-- (2026-11-11, Update List build D22) the Update List too, like Party
		-- (2026-10-13, Inventory build) one level above the lobby, like the shop; (2026-10-19, LobbyHUDNew) so are the
		-- Gamemodes and Pass screens; (2026-11-08, PartyUI build) and the party screen
		if top(state) == screen then
			return false
		end
		-- (2026-11-13, Gamemode Selector D22) Party over the Gamemodes screen: Back returns to it
		if screen == "Party" and top(state) == "Gamemodes" and LobbyFlow.PartyOverGamemodes == true then
			table.insert(state.Stack, "Party")
			return true
		end
		backToLobby(state)
		table.insert(state.Stack, screen :: string)
		return true
	elseif screen == "Shop" then
		local mode: ShopMode = if event.Mode == "Picker" then "Picker" else "Shop"
		if mode == "Picker" then
			if top(state) ~= "LoadoutEdit" or type(event.Slot) ~= "string" then
				return false
			end
			state.PickSlot = event.Slot
		else
			backToLobby(state)
			state.PickSlot = nil
		end
		state.ShopMode = mode
		table.insert(state.Stack, "Shop")
		return true
	end
	return false
end

-- Applies one event; true when the state changed.
function LobbyFlow.handle(state: State, event: Event): boolean
	local kind = event.Kind
	if kind == "Tick" then
		local now = event.Now
		if type(now) ~= "number" then
			return false
		end
		state.Now = now
		local changed = false
		if state.Deploy == "Requesting" and now - state.RequestedAt > LobbyFlow.DeployTimeout then
			state.Deploy = "Idle"
			notice(state, LobbyFlow.reasonText("Timeout"))
			changed = true
		elseif state.Deploy == "Entering" and now - state.EnteringAt > LobbyFlow.EnterTimeout then
			state.Deploy = "Idle"
			state.Covered = true
			changed = true
		end
		if state.Notice ~= nil and now >= state.NoticeUntil then
			notice(state, nil)
			changed = true
		end
		return changed
	elseif kind == "Ready" then
		if state.Ready then
			return false
		end
		state.Ready = true
		return true
	elseif kind == "Deployed" then
		return onDeployed(state, event.Value == true)
	elseif kind == "Phase" then
		local phase = if type(event.Value) == "string" then event.Value else nil
		if state.Phase == phase then
			return false
		end
		local fromResults = state.Phase == "Results" or state.Phase == "Voting"
		state.Phase = phase
		if phase == "Results" and not fromResults then
			state.LobbyRequested = false -- a new results screen
		elseif not roundOver(phase) then
			state.LobbyRequested = false -- (Chat 43) kept while the next map loads, until the next round
		end
		if screensHidden(state) then
			backToLobby(state) -- a round ended: menus close under the results
		end
		return true
	elseif kind == "LobbyRequested" then
		-- the results screen's LOBBY button, (Chat 43) the map vote's X (UIController.MainMenuRequested)
		local changed = not state.LobbyRequested or #state.Stack ~= 1
		state.LobbyRequested = true
		backToLobby(state)
		return changed
	elseif kind == "Vote" then
		-- (Chat 43) the map vote: { Open = boolean, EndsAt = ServerTime? }
		local value: any = event.Value
		local open = type(value) == "table" and value.Open == true
		local endsAt = if type(value) == "table" and type(value.EndsAt) == "number" then value.EndsAt else nil
		if state.VoteOpen == open and state.VoteEndsAt == endsAt then
			return false
		end
		state.VoteOpen = open
		state.VoteEndsAt = if open then endsAt else nil
		return true
	elseif kind == "Open" then
		return open(state, event)
	elseif kind == "Back" then
		if #state.Stack <= 1 or state.Deploy ~= "Idle" then
			return false
		end
		local leaving = table.remove(state.Stack)
		if leaving == "Shop" then
			state.ShopMode = "Shop"
			state.PickSlot = nil
		end
		return true
	elseif kind == "DeployPressed" then
		if not LobbyFlow.canSpawn(state) then
			return false
		end
		state.Deploy = "Requesting"
		state.RequestedAt = state.Now
		notice(state, nil)
		return true
	elseif kind == "DeployRefused" then
		if state.Deploy ~= "Requesting" then
			return false
		end
		state.Deploy = "Idle"
		notice(state, LobbyFlow.reasonText(event.Reason))
		return true
	elseif kind == "Covered" then
		if state.Deploy ~= "Entering" or state.Covered then
			return false
		end
		state.Covered = true
		backToLobby(state)
		return true
	elseif kind == "Entered" then
		if state.Deploy ~= "Entering" then
			return false
		end
		state.Deploy = "Idle"
		state.Covered = true
		return true
	elseif kind == "Notice" then
		notice(state, if type(event.Reason) == "string" then event.Reason else nil)
		return true
	end
	return false
end

function LobbyFlow.present(state: State): Presentation
	local lobby = lobbyActive(state)
	local screenId: ScreenId? = nil
	if lobby and state.Ready and not screensHidden(state) then
		screenId = top(state)
	end
	local spawn: SpawnState = "Off"
	if lobby then
		if state.Deploy ~= "Idle" then
			spawn = "Spawning"
		elseif state.Phase == "Loading" or state.Phase == "Voting" then
			spawn = "Loading" -- (Chat 43) "Next round..." while the next map is voted and loads
		elseif state.Phase == "Results" then
			spawn = "Waiting"
		else
			spawn = "Ready"
		end
	end
	return {
		Lobby = lobby,
		ScreenId = screenId,
		Screen = if screenId ~= nil then LobbyFlow.ScreenNames[screenId] else nil,
		SpawnEnabled = LobbyFlow.canSpawn(state),
		Spawn = spawn,
		Context = if not state.Enabled then nil elseif lobby then "Menu" else "Gameplay",
		HudVisible = if state.Enabled then not lobby else nil,
		Splatter = state.Deploy == "Entering",
		Notice = state.Notice,
		EditIndex = state.EditIndex,
		ShopMode = state.ShopMode,
		PickSlot = state.PickSlot,
		Vote = screenId == "Lobby" and state.VoteOpen and state.Phase == "Voting",
	}
end

function LobbyFlow.same(a: Presentation?, b: Presentation?): boolean
	if a == nil or b == nil then
		return a == b
	end
	return a.Lobby == b.Lobby
		and a.Screen == b.Screen
		and a.SpawnEnabled == b.SpawnEnabled
		and a.Spawn == b.Spawn
		and a.Context == b.Context
		and a.HudVisible == b.HudVisible
		and a.Splatter == b.Splatter
		and a.Notice == b.Notice
		and a.EditIndex == b.EditIndex
		and a.ShopMode == b.ShopMode
		and a.PickSlot == b.PickSlot
		and a.Vote == b.Vote
end

return LobbyFlow
