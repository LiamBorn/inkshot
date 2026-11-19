--!strict
--[[
	MatchTripController — the trip to a match server and back, on the client (reference/matchmaking/build/CONTRACT.md,
	PLAN.md §2 steps 6-8 and §5, code_map/BACKEND.md E6 and F, notes/mm-teleport.md §2; user 2026-10-20: "make it
	live"). Owner: matchmaking build (mm-tp), 2026-10-20.

	On a match server (the arrival screen's Variant "Match"; ReplicatedStorage ServerRole "Match"):
	  * the arrival screen's reveal (LoadingScreen.Revealing): EquipController:OpenPrematch() while the match has not
	    started (the opening pick, D12), and the mode line "TIDEWATER · 2V2 DUEL" stamps in at the top (T7); the reveal's
	    blur (stopped at 14) is released once the Equip frame's own blur is up. The line dries when the frame locks (or
	    after LineHold s without a frame).
	  * the match start: a team-ink SplatWipe covers the spawn (Intro: MatchMachine spawns everyone) and opens on the
	    base; in a Duel, ROUND 1 stamps over a team-ink splat RoundBeforeGo s before the round goes live and GO! when it
	    does (the Duel's Notify "Banner" RoundStart, or MatchPhase Playing); later rounds: ROUND n at their RoundStart
	    banner, GO! RoundBeforeGo s later (T9)
	  * the trip back (D13, T11, T12; the server teleports at Resetting + 1 s, a QUIT at once): the travel picture
	    (TeleportScreen.Prepare: RETURNING TO LOBBY) is set at the arrival and again at Results start with the match's
	    coins ("+60 COINS · quests saved"); RETURNING TO LOBBY shows under a lime wipe
	    ReturnLead s before Results end, at Resetting, or on Notify MatchTrip { Phase = "Leave" } (whichever comes
	    first), ahead of the server's TeleportAsync
	In Studio only the client that came through the trip's arrival counts as in the match (an early quitter is sent back
	while ServerRole stays "Match" for the others): the stamps and the return screen are theirs alone.
	The Studio trip (BACKEND F; Studio only: the server's StudioTrip sends Notify MatchTrip, since Studio can't teleport):
	"Arrive" { Hint } plays what the real client sees: the teleport screen (shown now if the banner's flow hasn't),
	solid, a held frame for TransferHold s (the transfer), then the Match arrival screen takes over from it
	(LoadingScreen.StartArrival { Variant = "Match", Arriving }); "Return" { Hint } the same into a Return arrival screen
	(the lobby's gate opens at its reveal).
	The module attribute Enabled = false: nothing here runs (rollback). DevBridge (Studio, a child BindableFunction):
	"State", "Arrive" { Hint? }, "Return" { Hint? }, "Round" { Round, Go? }, "ModeLine" { Text? }, "Leave", "LeaveNow",
	"LeaveAfterMatch" (2026-11-06: what L does after the match).
	(map voting 2026-10-22, mv-match; reference/map_voting/PLAN.md §17 B8, build/CONTRACT.md "Match servers") On an
	arcade vote server (ReplicatedStorage MatchNextVote = true: the server votes after the show and plays the next match
	here) RETURNING TO LOBBY shows only for a player who leaves: on the server's Notify MatchTrip { Phase = "Leave" } (the
	vote's leave now, or a server that sends everyone back after all), never ReturnLead s before Results end nor at
	Resetting. There the show's LOBBY (UIController.MainMenuRequested, the results' LOBBY / the V1 vote's X) means leave
	now: RequestMapVote { OptionId = "Lobby" } (the vote's reserved option; the server answers Leave, or
	LeaveRefused while a match is live: QUIT MATCH is the way out then). Each next match on the same server plays its
	start like the first one's (the team-ink wipe at its Intro, the new mode line from the server's attributes).
	(2026-11-06, live audit #2; reference/live_audit_2026-11-06/fixes/lobby_button/CHANGES.md) On any other match server
	(a Duel: no vote) where LobbyController is off (a live match server: its "Inkwave.Lobby" keys are not bound), the
	show's LOBBY leaves now too: RETURNING TO LOBBY at once (that server sends everyone back after the show anyway, so the
	cover is never wrong) and the same RequestMapVote { OptionId = "Lobby" } (RotationService.MatchLeave hands it to the
	receiver's Leave: the trip back LeaveLead s later). Before, LOBBY only dismissed the results there and the player stood
	on the bare map until the trip back (~18 s). Where the lobby's keys are bound (a lobby server, and Studio's trip, which
	keeps the lobby client) nothing changes: LobbyController shows the lobby. leaveRoute decides (pure).
	(2026-11-06, live audit #2 round 2) The HUD's own leave after the match (L, the Lobby hint's click / tap:
	MatchHud:PressLobby, whose RequestLeaveMatch the server refuses once the match is over) asks :LeaveAfterMatch first:
	the same leave now wherever the show's LOBBY would leave (hudLeaveRoute, pure); during a live match, on a lobby server
	and in Studio's trip it is not taken and the press goes on as before.
	(audit 2026-11-12, client_gameplay#1) A trip back that never came (no teleport ReturnGiveUp s after RETURNING TO
	LOBBY showed) clears the return: the LOBBY button and L ask again (leaveRoute / hudLeaveRoute), the same phase does
	not cover the screen again (ReturnGaveUp) and the HUD's notification pill says so (ReturnFailedText). A vote
	server's next match starts with no leave pending.
	(audit 2026-11-12, client_gameplay#12) MatchLoadedIn goes once per arrival: at the Match reveal (the mode line can
	no longer stop it), at Start when that screen revealed before Start ran, or after LoadedInFallback s on a live match
	server whose screen never revealed as a Match arrival (no teleport data).
	Nothing yields in require, Init or Start.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)

local UiScreens = require(script.Parent.UiScreens)
local EquipController = require(script.Parent.EquipController)

local MatchTripController = {
	Name = "MatchTripController",
	Dependencies = { "UiScreens", "EquipController" } :: { string },
}

local log = Log.new("MatchTripController")

MatchTripController.LineAt = 0.1 -- the mode line stamps in this long after the reveal starts
MatchTripController.LineHold = 3.0 -- without an Equip frame it dries after this
MatchTripController.BlurRelease = 1.0 -- the reveal's blur eases out this long after the Equip frame opened (its blur is up)
MatchTripController.RoundBeforeGo = 1.15 -- ROUND n, then GO! this long after
MatchTripController.GoHold = 0.85 -- GO! dries after this
MatchTripController.ReturnLead = 1.6 -- RETURNING TO LOBBY shows this long before Results end
MatchTripController.ReturnGiveUp = 25 -- no teleport by then (a failed trip back): the screen goes, the match's screens return
-- (audit 2026-11-12, client_gameplay#1) then the match HUD's notification pill (UIController:ShowCallout "Toast")
MatchTripController.ReturnFailedText = "Couldn't reach the lobby. Press LOBBY to try again."
MatchTripController._noticeUi = nil :: any -- specs: a stand-in for UIController (ShowCallout)
MatchTripController.TransferHold = 1.1 -- (Studio trip) the held frame between the servers
MatchTripController.TeleportUpMin = 1.6 -- (Studio trip) the teleport screen is up at least this long before it leaves
MatchTripController.Order = 56 -- the mode line / round stamps' ScreenGui: over the Equip frame (53), under settings (57)
-- (map voting 2026-10-22) the vote's reserved option = leave now (MatchmakingService.MatchVote.LEAVE), and how long a
-- press waits for the server's answer before another press sends again
MatchTripController.LeaveOption = "Lobby"
MatchTripController.LeaveRetry = 2.0
-- (2026-11-06, live audit #2) LobbyController's key binding (its ACTION_NAME): bound wherever the lobby client runs (a
-- lobby server, and Studio's trip, which keeps it); none on a live match server (LobbyController is off there)
MatchTripController.LobbyKeysAction = "Inkwave.Lobby"
-- (audit 2026-11-12, client_gameplay#12) a live match server where no Match arrival screen revealed by then still sends
-- MatchLoadedIn (the loading screen caps at 45 s)
MatchTripController.LoadedInFallback = 50

local MM: any = (Keys :: any).MatchmakingAttributes or {}
local MATCH: any = (Keys :: any).MatchAttributes or {}
local function attr(group: any, key: string): string
	return if type(group[key]) == "string" then group[key] else key
end
local LIME = Color3.fromRGB(178, 240, 44)
local DARK = Color3.fromRGB(10, 7, 18)
local SPLAT = "rbxassetid://89322531316842" -- InkSplat's Splat3 (loading screen v2's art)

-- Other sessions' modules, required safely: a missing one switches its part off, the client still boots
local function try(parent: Instance?, path: { string }): any
	local node: Instance? = parent
	for _, name in path do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	if node == nil or not node:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, node)
	return if ok then result else nil
end
local Client = script.Parent.Parent
local TeleportScreen: any = try(Client, { "UI", "TeleportScreen" })
local SplatWipe: any = try(Client, { "UI", "SplatWipe" })
local OpenWipe: any = try(script.Parent, { "UiScreens", "OpenWipe" })
local Catalog: any = try(script.Parent, { "UIController", "Catalog" })

local connections: { any } = {}
local started = false
local bridge: BindableFunction? = nil
local uiModule: any = nil -- (audit 2026-11-12) UIController, found at Start: the return-failed notice

type Stamp = { Text: string, At: number, GoAt: number?, DryAt: number?, Ink: Color3, Round: number }
local fx: { Gui: ScreenGui, Board: Frame, Line: TextLabel, LineScale: UIScale, Round: Frame, RoundScale: UIScale, Splat: ImageLabel, Hi: ImageLabel, Text: TextLabel, Strokes: { [UIStroke]: number }, Texts: { [TextLabel]: number } }? = nil
local state = {
	Arrived = false, -- this client came through the Match arrival screen (or the Studio trip's)
	ArrivedAt = nil :: number?,
	Line = nil :: { At: number, DryAt: number?, Text: string }?,
	Prematch = false, -- the prematch Equip frame opened
	PrematchClosedAt = nil :: number?,
	BlurReleased = false,
	Wiped = false, -- the match start's team-ink wipe played
	Stamp = nil :: Stamp?,
	RoundOneAt = nil :: number?, -- (round 1) ROUND 1's planned time, GO! waits for the round
	ReturnPrepared = false,
	ReturnShown = false,
	ReturnShownAt = nil :: number?,
	-- (audit 2026-11-12, client_gameplay#1) the trip back gave up in this phase: no automatic RETURNING TO LOBBY again
	-- until the phase changes (a press of LOBBY / L still asks)
	ReturnGaveUp = false,
	LoadedInSent = false, -- (audit 2026-11-12, client_gameplay#12) MatchLoadedIn went for this arrival
	CoinsAtArrival = nil :: number?,
	Coins = nil :: number?,
	Phase = nil :: string?,
	Trip = nil :: string?, -- (Studio trip) "Arrive" | "Return" while it plays
	TripHint = nil :: { [string]: any }?, -- (Studio trip) the arrival's hint (no teleport data in Studio)
	-- (map voting 2026-10-22) an arcade vote server: the match being played (MatchId), how many this client played
	-- here, the next match's mode line owed at its Intro, and the last leave-now request
	MatchId = nil :: string?,
	Matches = 0,
	LineAtIntro = false,
	LeaveAsked = nil :: number?,
	Log = {} :: { string },
}
MatchTripController._state = state -- specs (audit 2026-11-12)

local function now(): number
	return os.clock()
end

local function note(text: string)
	table.insert(state.Log, string.format("%.2f %s", now(), text))
	if #state.Log > 40 then
		table.remove(state.Log, 1)
	end
end

local function enabled(): boolean
	return script:GetAttribute("Enabled") ~= false
end

local function matchServer(): boolean
	return ReplicatedStorage:GetAttribute(attr(MM, "ServerRole")) == "Match"
end

-- this client plays the match server's match: on a published match server every client does; in the Studio trip only
-- one that came through its arrival and hasn't been sent back (an early quitter returns while ServerRole is still
-- "Match" for the others)
local function inMatch(): boolean
	if not matchServer() then
		return false
	end
	return state.Arrived or not RunService:IsStudio()
end

-- (map voting 2026-10-22) an arcade vote server: the server votes after the show and plays the next match here
local function voteServer(): boolean
	return matchServer() and ReplicatedStorage:GetAttribute(attr(MM, "MatchNextVote")) == true
end

-- (2026-11-06, live audit #2) LobbyController runs here (its keys are bound): it shows the lobby for the show's LOBBY
local function lobbyKeysBound(): boolean
	local ok, info = pcall(function(): any
		return ContextActionService:GetBoundActionInfo(MatchTripController.LobbyKeysAction)
	end)
	return ok and type(info) == "table" and next(info) ~= nil
end
MatchTripController._lobbyKeysBound = lobbyKeysBound -- specs

-- (map voting 2026-10-22) no match is live (the show, the vote, the gap between two matches): leave now is the server's
local OVER_PHASES: { [string]: boolean } = { Ended = true, Results = true, Resetting = true, Lobby = true, Waiting = true }
local function matchOver(): boolean
	local phase = ReplicatedStorage:GetAttribute(attr(MATCH, "MatchPhase"))
	return type(phase) == "string" and OVER_PHASES[phase] == true
end

-- (2026-11-06, live audit #2 round 2) a match just ended here: the HUD's L leaves only then (not in the wait before a
-- match, where the arrival screen is up and the server would refuse NotStarted)
local AFTER_PHASES: { [string]: boolean } = { Ended = true, Results = true, Resetting = true }
local function afterMatch(): boolean
	local phase = ReplicatedStorage:GetAttribute(attr(MATCH, "MatchPhase"))
	return type(phase) == "string" and AFTER_PHASES[phase] == true
end

local function loadingModule(): any
	local module = ReplicatedFirst:FindFirstChild("LoadingScreen")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok and type(result) == "table" then result else nil
end

local function v2(): any
	return try(ReplicatedFirst, { "LoadingScreen", "V2" })
end

------------------------------------------------------------------------------------------------
-- Words
------------------------------------------------------------------------------------------------

-- the arrival's hint: the teleport data, else the match server's attributes
local function matchHint(): { [string]: any }
	local data: any = nil
	pcall(function()
		data = TeleportService:GetLocalPlayerTeleportData()
	end)
	local hint: { [string]: any } = if type(data) == "table" and data.Kind == "Match" then table.clone(data)
		elseif state.TripHint ~= nil then table.clone(state.TripHint :: any)
		else { Kind = "Match" }
	hint.ModeId = hint.ModeId or ReplicatedStorage:GetAttribute(attr(MATCH, "ModeId"))
	hint.MapId = hint.MapId or ReplicatedStorage:GetAttribute(attr(MATCH, "MapId"))
	hint.QueueId = hint.QueueId or ReplicatedStorage:GetAttribute(attr(MM, "MatchQueueId"))
	hint.TeamSize = hint.TeamSize or ReplicatedStorage:GetAttribute(attr(MM, "MatchTeamSize"))
	return hint
end

-- (map voting 2026-10-22) a later match on the same server: its mode and map from the server's attributes (the
-- arrival's teleport data names the first match)
local function attrHint(): { [string]: any }
	return {
		Kind = "Match",
		ModeId = ReplicatedStorage:GetAttribute(attr(MATCH, "ModeId")),
		MapId = ReplicatedStorage:GetAttribute(attr(MATCH, "MapId")),
		QueueId = ReplicatedStorage:GetAttribute(attr(MM, "MatchQueueId")),
		TeamSize = ReplicatedStorage:GetAttribute(attr(MM, "MatchTeamSize")),
	}
end

-- "TIDEWATER · 2V2 DUEL": white map, a lavender dot, the lime mode (RichText)
function MatchTripController.modeLine(hint: { [string]: any }, texts: any?): string?
	local h = table.clone(hint)
	if Catalog ~= nil then
		if h.MapName == nil and type(h.MapId) == "string" then
			local ok, name = pcall(Catalog.mapName, h.MapId)
			h.MapName = if ok and type(name) == "string" and name ~= "" then name else nil
		end
		if h.ModeName == nil and type(h.ModeId) == "string" and h.ModeId ~= "Duel" then
			local ok, name = pcall(Catalog.modeName, h.ModeId)
			h.ModeName = if ok and type(name) == "string" and name ~= "" then name else nil
		end
	end
	local mode = if texts ~= nil then texts.modeText(h) else nil
	local map = if texts ~= nil then texts.mapText(h) else nil
	if mode == nil and map == nil then
		return nil
	end
	local parts = {}
	if map ~= nil then
		table.insert(parts, '<font color="#FFFFFF">' .. map .. "</font>")
	end
	if mode ~= nil then
		if map ~= nil then
			table.insert(parts, '<font color="#C9C3FF">  \u{00B7}  </font>')
		end
		table.insert(parts, '<font color="#B2F02C">' .. mode .. "</font>")
	end
	return table.concat(parts)
end

-- the coins from a profile view (PlayerDataSync): Inventory.Coins, else Coins / Currency
local function coinsOf(view: any): number?
	if type(view) ~= "table" then
		return nil
	end
	local inventory = view.Inventory
	local value = if type(inventory) == "table" then inventory.Coins else nil
	value = value or view.Coins or view.Currency
	return tonumber(value)
end

-- the return's status line: "+60 COINS · quests saved" (the coins this match paid), else nil (BACK TO THE LOBBY)
function MatchTripController.rewardLine(before: number?, after: number?): string?
	if before == nil or after == nil then
		return nil
	end
	local gained = math.floor(after - before + 0.5)
	if gained <= 0 then
		return nil
	end
	return string.format("+%d COINS \u{00B7} quests saved", gained)
end

local function returnHint(): { [string]: any }
	return {
		Kind = "Return",
		FromMatchId = ReplicatedStorage:GetAttribute(attr(MATCH, "MatchId")),
		RewardLine = MatchTripController.rewardLine(state.CoinsAtArrival, state.Coins),
	}
end

-- the trip back's travel picture (TeleportScreen.Prepare): set at the arrival, since a QUIT or an aborted match
-- teleports at once, and again at Results with the match's coins
local function prepareReturn()
	if TeleportScreen == nil or TeleportScreen.IsShown() then
		return
	end
	local ok, err = pcall(TeleportScreen.Prepare, returnHint())
	if not ok then
		log:Warn("return picture: %s", tostring(err))
	end
end

-- the local player's team ink (the SPAWN wipe's rule: OpenWipe.inkColor), else lime
local function teamInk(): Color3
	if OpenWipe ~= nil and type(OpenWipe.inkColor) == "function" then
		local ok, color = pcall(OpenWipe.inkColor)
		if ok and typeof(color) == "Color3" then
			return color
		end
	end
	return LIME
end

------------------------------------------------------------------------------------------------
-- The mode line and the round stamps (a ScreenGui of their own, built here; 1920 x 1080 design px on a 16:9 board)
------------------------------------------------------------------------------------------------

local function P(x: number, y: number): UDim2
	return UDim2.fromScale(x / 1920, y / 1080)
end

local function makeFx(): any
	if fx ~= nil and (fx :: any).Gui.Parent ~= nil then
		return fx
	end
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	if playerGui == nil then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "MatchTripFx"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = MatchTripController.Order
	local board = Instance.new("Frame")
	board.Name = "Board"
	board.AnchorPoint = Vector2.new(0.5, 0.5)
	board.Position = UDim2.fromScale(0.5, 0.5)
	board.Size = UDim2.fromScale(1, 1)
	board.BackgroundTransparency = 1
	board.Parent = gui
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 16 / 9
	aspect.AspectType = Enum.AspectType.FitWithinMaxSize
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = board
	local strokes: { [UIStroke]: number } = {}
	local texts: { [TextLabel]: number } = {}
	local function label(name: string, parent: Instance, x: number, y: number, w: number, h: number, size: number, outline: number): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = P(x, y)
		l.Size = P(w, h)
		l.BackgroundTransparency = 1
		l.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
		l.TextColor3 = Color3.new(1, 1, 1)
		l.RichText = true
		l.TextScaled = false
		l.TextWrapped = false
		l.Text = ""
		l.TextTransparency = 1
		l.ZIndex = 5
		local stroke = Instance.new("UIStroke")
		stroke.Color = DARK
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Transparency = 1
		stroke.Parent = l
		strokes[stroke] = outline
		texts[l] = size
		l.Parent = parent
		return l
	end
	-- the mode line, top centre (y 60), FredokaOne 40 px with a dark outline (T7)
	local line = label("ModeLine", board, 960, 60, 1600, 64, 40, 4.5)
	local lineScale = Instance.new("UIScale")
	lineScale.Name = "Pop"
	lineScale.Parent = line
	-- ROUND n / GO! over a team-ink splat, at (960, 478) (T9)
	local round = Instance.new("Frame")
	round.Name = "Round"
	round.AnchorPoint = Vector2.new(0.5, 0.5)
	round.Position = P(960, 478)
	round.Size = P(700, 700)
	round.BackgroundTransparency = 1
	round.Visible = false
	round.Parent = board
	local roundScale = Instance.new("UIScale")
	roundScale.Name = "Pop"
	roundScale.Parent = round
	local splat = Instance.new("ImageLabel")
	splat.Name = "Splat"
	splat.Image = SPLAT
	splat.AnchorPoint = Vector2.new(0.5, 0.5)
	splat.Position = UDim2.fromScale(0.5, 8 / 700 + 0.5)
	splat.Size = UDim2.fromScale(660 / 700, 660 / 700)
	splat.BackgroundTransparency = 1
	splat.ImageTransparency = 1
	splat.ZIndex = 2
	splat.Parent = round
	local hi = Instance.new("ImageLabel")
	hi.Name = "Hi"
	hi.Image = SPLAT
	hi.AnchorPoint = Vector2.new(0.5, 0.5)
	hi.Position = UDim2.fromScale(0.5 - 20 / 700, 0.5 - 62 / 700)
	hi.Size = UDim2.fromScale(200 / 700, 200 / 700)
	hi.BackgroundTransparency = 1
	hi.ImageColor3 = Color3.fromRGB(255, 226, 190)
	hi.ImageTransparency = 1
	hi.ZIndex = 3
	hi.Parent = round
	local text = label("Text", round, 350, 350, 1200, 200, 140, 8)
	text.Position = UDim2.fromScale(0.5, 0.5)
	text.Size = UDim2.fromScale(1200 / 700, 200 / 700)
	local built = { Gui = gui, Board = board, Line = line, LineScale = lineScale, Round = round, RoundScale = roundScale, Splat = splat, Hi = hi, Text = text, Strokes = strokes, Texts = texts }
	local function rescale()
		local k = board.AbsoluteSize.Y / 1080
		if k <= 0 then
			return
		end
		for stroke, base in strokes do
			stroke.Thickness = base * k
		end
		for l, base in texts do
			l.TextSize = math.max(8, math.floor(base * k + 0.5))
		end
	end
	board:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	gui.Parent = playerGui
	rescale()
	fx = built :: any
	return fx
end

local function clamp01(u: number): number
	return math.clamp(u, 0, 1)
end
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end
local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end
-- a text stamp: 1.3 -> 0.96 -> 1 in 0.3 s (full speed: it is feedback)
local function stampScale(u: number): number
	if u <= 0 then
		return 1.3
	end
	if u < 0.1 then
		return lerp(1.3, 0.96, outQuart(u / 0.1))
	end
	return lerp(0.96, 1, outCubic(clamp01((u - 0.1) / 0.2)))
end
local function punch(t: number, peak: number, up: number, down: number): number
	if t <= 0 or t >= up + down then
		return 1
	end
	if t < up then
		return lerp(1, peak, outQuart(t / up))
	end
	return lerp(peak, 1, outCubic((t - up) / down))
end
-- ink landing (the splat): small -> 1.06 -> 1, a slow ink look
local function landScale(t: number): number
	if t <= 0 then
		return 0.25
	end
	if t < 0.14 then
		return lerp(0.25, 1.06, outQuart(t / 0.14))
	end
	return lerp(1.06, 1, outCubic(clamp01((t - 0.14) / 0.3)))
end
-- drying: shrinks to 0.85 and fades over 0.35 s
local function dry(t: number): (number, number)
	local u = clamp01(t / 0.35)
	return lerp(1, 0.85, outCubic(u)), 1 - u
end

local function setStrokeAlpha(label: TextLabel, a: number)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke ~= nil then
		stroke.Transparency = 1 - a
	end
end

local function renderFx()
	local f = fx
	if f == nil then
		return
	end
	local t = now()
	-- the mode line
	local line = state.Line
	if line ~= nil and t >= line.At then
		local lt = t - line.At
		local s, a = stampScale(lt), clamp01(lt / 0.06)
		if line.DryAt ~= nil and t >= (line.DryAt :: number) then
			local ds, da = dry(t - (line.DryAt :: number))
			s *= ds
			a *= da
			if da <= 0 then
				state.Line = nil
			end
		end
		if f.Line.Text ~= line.Text then
			f.Line.Text = line.Text
		end
		f.LineScale.Scale = s
		f.Line.TextTransparency = 1 - a
		setStrokeAlpha(f.Line, a)
	else
		f.Line.TextTransparency = 1
		setStrokeAlpha(f.Line, 0)
	end
	-- the round stamp
	local stamp = state.Stamp
	if stamp ~= nil and t >= stamp.At then
		local lt = t - stamp.At
		local a, s2 = 1, 1
		if stamp.DryAt ~= nil and t >= (stamp.DryAt :: number) then
			local ds, da = dry(t - (stamp.DryAt :: number))
			s2, a = ds, da
			if da <= 0 then
				state.Stamp = nil
			end
		end
		f.Round.Visible = true
		local ls = landScale(lt)
		f.Splat.ImageColor3 = stamp.Ink
		f.Splat.Size = UDim2.fromScale(660 / 700 * ls * s2, 660 / 700 * ls * s2)
		f.Splat.Rotation = lerp(-14, -8, outCubic(clamp01(lt / 0.4)))
		f.Splat.ImageTransparency = 1 - 0.95 * clamp01(lt / 0.06) * a
		f.Hi.ImageTransparency = 1 - 0.45 * clamp01(lt / 0.06) * a
		f.Hi.Size = UDim2.fromScale(200 / 700 * ls * s2, 200 / 700 * ls * s2)
		local go = stamp.GoAt ~= nil and t >= (stamp.GoAt :: number)
		local text = if go then "GO!" else stamp.Text
		local st = if go then stampScale(t - (stamp.GoAt :: number)) * punch(t - (stamp.GoAt :: number) - 0.3, 1.08, 0.06, 0.18) else stampScale(lt - 0.08)
		f.Text.Text = text
		local base = if go then 170 else 140
		f.Texts[f.Text] = base
		local k = f.Board.AbsoluteSize.Y / 1080
		f.Text.TextSize = math.max(8, math.floor(base * k * st * s2 + 0.5))
		local ta = clamp01((lt - 0.08) / 0.06) * a
		f.Text.TextTransparency = 1 - ta
		setStrokeAlpha(f.Text, ta)
	else
		f.Round.Visible = false
	end
end

local function showLine(hint: { [string]: any }, at: number)
	local text = MatchTripController.modeLine(hint, v2())
	if text == nil then
		return
	end
	if makeFx() == nil then
		return
	end
	state.Line = { At = at, DryAt = nil, Text = text }
	note("mode line " .. string.gsub(text, "<[^>]*>", ""))
end

local function dryLine(at: number)
	local line = state.Line
	if line ~= nil and line.DryAt == nil then
		line.DryAt = at
	end
end

local function stampRound(round: number, at: number, goAt: number?)
	if makeFx() == nil then
		return
	end
	local go = goAt
	state.Stamp = {
		Text = "ROUND " .. tostring(round),
		At = at,
		GoAt = go,
		DryAt = if go ~= nil then (go :: number) + MatchTripController.GoHold else nil,
		Ink = teamInk(),
		Round = round,
	}
	note(string.format("ROUND %d", round))
end

local function go(at: number)
	local stamp = state.Stamp
	if stamp == nil then
		stampRound(1, at - MatchTripController.RoundBeforeGo, at)
		return
	end
	if stamp.GoAt == nil then
		stamp.GoAt = at
		stamp.DryAt = at + MatchTripController.GoHold
	end
end

------------------------------------------------------------------------------------------------
-- The match server's flow
------------------------------------------------------------------------------------------------

local function releaseBlur()
	if state.BlurReleased then
		return
	end
	state.BlurReleased = true
	local LS = loadingModule()
	if LS ~= nil and type(LS.ReleaseRevealBlur) == "function" then
		pcall(LS.ReleaseRevealBlur)
	end
end

-- (2026-11-08) MatchLoadedIn: the round's countdown starts once everyone here sent it. (audit 2026-11-12,
-- client_gameplay#12) Once per arrival: from the reveal, or from Start's checks.
local function sendLoadedIn(reason: string)
	if state.LoadedInSent then
		return
	end
	state.LoadedInSent = true
	local okFire, fireProblem = pcall(Net.Client.Fire, "MatchLoadedIn", {})
	if not okFire then
		log:Warn("MatchLoadedIn: %s", tostring(fireProblem))
	end
	note("loaded in (" .. reason .. ")")
end
MatchTripController._sendLoadedIn = sendLoadedIn -- specs

-- the arrival screen revealed the match server's world: the opening pick and the mode line
local function arrived()
	if state.Arrived or not enabled() then
		return
	end
	state.Arrived = true
	state.ArrivedAt = now()
	state.CoinsAtArrival = state.Coins
	local opened = false
	local ok, result = pcall(function(): boolean
		return EquipController:OpenPrematch()
	end)
	opened = ok and result == true
	state.Prematch = opened
	local t = now()
	-- (audit 2026-11-12, client_gameplay#12) the line, the blur and the return picture never stop MatchLoadedIn below
	local okShow, showProblem = pcall(function()
		showLine(matchHint(), t + MatchTripController.LineAt)
		if opened then
			task.delay(MatchTripController.BlurRelease, releaseBlur)
		else
			dryLine(t + MatchTripController.LineAt + MatchTripController.LineHold)
		end
		prepareReturn()
	end)
	if not okShow then
		log:Warn("arrival: %s", tostring(showProblem))
	end
	-- (2026-11-08) this player is in: the round's countdown starts once everyone here is
	sendLoadedIn("arrived")
	note("arrived; prematch " .. tostring(opened))
end

-- the match start: the team-ink wipe over the spawn (Intro), once
local function startWipe()
	if state.Wiped then
		return
	end
	state.Wiped = true
	dryLine(now())
	if SplatWipe == nil then
		return
	end
	local ok, err = pcall(function()
		local screen = UiScreens:Get((Keys.UiScreens :: any).InkSplatterScreen or "InkSplatterScreen")
		if not SplatWipe.Supports(screen) or SplatWipe.IsPlaying() then
			return
		end
		-- (2026-11-06, user: speed up spawning into a match) SplatWipe.spawnSpeed(): reference/wipe_speed
		local handle = SplatWipe.Play({ Color = teamInk(), Hold = 0.25, Screen = screen, Speed = SplatWipe.spawnSpeed() })
		handle.Covered:Connect(function()
			task.delay(0.25, function()
				handle:Release()
			end)
		end)
	end)
	if not ok then
		log:Warn("start wipe: %s", tostring(err))
	end
end

-- RETURNING TO LOBBY under a lime wipe, ahead of the server's TeleportAsync (once)
local function showReturn(hint: { [string]: any }?)
	if state.ReturnShown or TeleportScreen == nil then
		return
	end
	state.ReturnShown = true
	state.ReturnShownAt = now()
	local h = hint or returnHint()
	local ok, err = pcall(TeleportScreen.ShowUnderWipe, h)
	if not ok then
		log:Warn("return screen: %s", tostring(err))
	end
	note("returning")
end

-- (map voting 2026-10-22) a vote server's next match (a new MatchId): its start plays like the first one's (the wipe,
-- the mode line at its Intro, the return picture at its Results)
local function nextMatch()
	local matchId = ReplicatedStorage:GetAttribute(attr(MATCH, "MatchId"))
	if type(matchId) ~= "string" or matchId == state.MatchId then
		return
	end
	local first = state.MatchId == nil
	state.MatchId = matchId
	state.Matches += 1
	if first or not voteServer() then
		return
	end
	state.Wiped = false
	state.ReturnPrepared = false
	state.RoundOneAt = nil
	state.Stamp = nil
	state.LineAtIntro = true
	-- (audit 2026-11-12, client_gameplay#1) a leave whose trip back never came does not carry into this match (its
	-- LOBBY, L and RETURNING TO LOBBY work again); a return screen still up keeps its ReturnGiveUp timer
	if state.ReturnShownAt == nil or TeleportScreen == nil or not TeleportScreen.IsShown() then
		state.ReturnShown = false
		state.ReturnShownAt = nil
	end
	note("next match here: " .. matchId)
end

local function onPhase()
	local phase = ReplicatedStorage:GetAttribute(attr(MATCH, "MatchPhase"))
	if phase == state.Phase then
		return
	end
	state.Phase = phase
	state.ReturnGaveUp = false -- (audit 2026-11-12, client_gameplay#1) a new phase may cover the screen again
	if not enabled() or not inMatch() then
		return
	end
	if phase == "Loading" or phase == "Intro" then
		nextMatch()
	end
	if phase == "Intro" then
		if state.Arrived then
			startWipe()
		end
		if state.LineAtIntro then
			state.LineAtIntro = false
			local t = now()
			showLine(attrHint(), t + MatchTripController.LineAt)
			dryLine(t + MatchTripController.LineAt + MatchTripController.LineHold)
		end
		-- ROUND 1 RoundBeforeGo s before the round goes live (the Duel's first round starts with Playing)
		if ReplicatedStorage:GetAttribute(attr(MATCH, "ModeId")) == "Duel" then
			local endsAt = ReplicatedStorage:GetAttribute(attr(MATCH, "PhaseEndsAt"))
			local lead = if type(endsAt) == "number" then endsAt - Workspace:GetServerTimeNow() else 4
			state.RoundOneAt = now() + math.max(0.9, lead - MatchTripController.RoundBeforeGo)
		end
	elseif phase == "Playing" then
		if state.RoundOneAt ~= nil then
			go(now())
			state.RoundOneAt = nil
		end
	elseif phase == "Results" then
		if not state.ReturnPrepared then
			state.ReturnPrepared = true
			prepareReturn() -- now with the match's coins
		end
	elseif phase == "Resetting" then
		if not voteServer() then -- (map voting 2026-10-22) a vote server plays on: only a leaver gets the screen
			showReturn(nil)
		end
	end
end

export type LeaveView = {
	Enabled: boolean,
	MatchServer: boolean,
	VoteServer: boolean,
	InMatch: boolean,
	MatchOver: boolean, -- no match is live (Ended, Results, Resetting, Lobby, Waiting)
	ReturnShown: boolean, -- RETURNING TO LOBBY is up already (the server is sending everyone back)
	LobbyKeys: boolean, -- LobbyController's keys are bound: it runs here and shows the lobby itself
	-- (2026-11-06, round 2) the phase is Ended, Results or Resetting: a match just ended here (never the wait before one)
	AfterMatch: boolean?,
}

--[[
	(2026-11-06, live audit #2) What the show's LOBBY (UIController.MainMenuRequested) does on this client. Pure:
	  "Vote"   (map voting 2026-10-22) an arcade vote server: RequestMapVote { OptionId = "Lobby" }; RETURNING TO LOBBY
	           comes with the server's Notify MatchTrip Leave (a refusal leaves the player on the show), as before
	  "Return" any other match server without LobbyController (a live Duel): RETURNING TO LOBBY now and the same request
	           (RotationService.MatchLeave -> the receiver's Leave: the trip back LeaveLead s later)
	  nil      nothing here: a lobby server, Studio's trip (the lobby's keys are bound: LobbyController shows the lobby), a
	           match still live, RETURNING TO LOBBY already up (the server is sending everyone back), or switched off
]]
function MatchTripController.leaveRoute(view: LeaveView): string?
	if not view.Enabled or not view.MatchServer or not view.InMatch or view.ReturnShown or not view.MatchOver then
		return nil
	end
	if view.VoteServer then
		return "Vote"
	end
	if view.LobbyKeys then
		return nil
	end
	return "Return"
end

local function leaveView(): LeaveView
	return {
		Enabled = enabled(),
		MatchServer = matchServer(),
		VoteServer = voteServer(),
		InMatch = inMatch(),
		MatchOver = matchOver(),
		ReturnShown = state.ReturnShown,
		LobbyKeys = lobbyKeysBound(),
		AfterMatch = afterMatch(),
	}
end

-- (2026-11-06, live audit #2) specs: stand-ins for the view, the request and the cover
type LeaveEffects = {
	View: () -> LeaveView,
	Fire: (name: string, payload: any) -> (),
	Show: () -> (),
}

--[[
	(map voting 2026-10-22; 2026-11-06, live audit #2) The show's LOBBY on a match server (UIController.MainMenuRequested):
	leave now, by leaveRoute. The server answers Notify MatchTrip Leave (RETURNING TO LOBBY, then the trip back) or
	LeaveRefused. Returns whether a request is out (on the "Return" route also when only the cover went up).
]]
local function leaveNow(effects: LeaveEffects?): boolean
	local view = if effects ~= nil then effects.View() else leaveView()
	local route = MatchTripController.leaveRoute(view)
	if route == nil then
		return false
	end
	local t = now()
	if state.LeaveAsked ~= nil and t - (state.LeaveAsked :: number) < MatchTripController.LeaveRetry then
		return true -- asked already: the answer is on its way
	end
	state.LeaveAsked = t
	local fire: any = Net.Client.Fire
	if effects ~= nil then
		fire = effects.Fire
	end
	local ok, err = pcall(fire, "RequestMapVote", { OptionId = MatchTripController.LeaveOption })
	if route == "Return" then
		-- never the bare match world: this server sends everyone back after the show anyway
		if effects ~= nil then
			effects.Show()
		else
			showReturn(nil)
		end
	end
	if not ok then
		state.LeaveAsked = nil
		log:Warn("leave now: %s", tostring(err))
		return route == "Return"
	end
	note("leave now asked (" .. route .. ")")
	return true
end
MatchTripController._leaveNow = leaveNow -- specs

--[[
	(2026-11-06, live audit #2 round 2) What the HUD's own leave (L, the Lobby hint; MatchHud:PressLobby) does. Pure:
	  "Leave"  a match just ended here (AfterMatch: Ended / Results / Resetting) and the show's LOBBY would leave
	           (leaveRoute, the return not up yet): leave now the same way
	  "Done"   the same, with RETURNING TO LOBBY up already: the trip back is on its way, nothing more to do
	  nil      not taken: a live match (RequestLeaveMatch and its lock, as before), the wait before a match, a lobby
	           server, Studio's trip (the lobby's keys are bound), switched off
]]
function MatchTripController.hudLeaveRoute(view: LeaveView): string?
	if view.AfterMatch ~= true then
		return nil
	end
	local open = table.clone(view)
	open.ReturnShown = false
	if MatchTripController.leaveRoute(open) == nil then
		return nil
	end
	return if view.ReturnShown then "Done" else "Leave"
end

-- (2026-11-06, live audit #2 round 2) MatchHud:PressLobby after the match: true = taken here (hudLeaveRoute)
local function leaveAfterMatch(effects: LeaveEffects?): boolean
	local view = if effects ~= nil then effects.View() else leaveView()
	local route = MatchTripController.hudLeaveRoute(view)
	if route == nil then
		return false
	end
	if route == "Done" then
		return true
	end
	note("lobby key after the match")
	return leaveNow(effects)
end
MatchTripController._leaveAfterMatch = leaveAfterMatch -- specs

-- (2026-11-06, live audit #2 round 2) MatchHud asks this at an L / Lobby hint press (looked up then, never at load)
function MatchTripController:LeaveAfterMatch(): boolean
	return leaveAfterMatch(nil)
end

-- (audit 2026-11-12, client_gameplay#1) the trip back gave up: the match HUD's notification pill says so (the same
-- UIController:ShowCallout "Toast" path MapController and CrateController use)
local function returnFailedNotice()
	local ui: any = MatchTripController._noticeUi or uiModule
	if type(ui) ~= "table" or type(ui.ShowCallout) ~= "function" then
		return
	end
	local ok, err = pcall(ui.ShowCallout, ui, "Toast", { Text = MatchTripController.ReturnFailedText })
	if not ok then
		log:Warn("return failed notice: %s", tostring(err))
	end
end

-- a trip back that never came: the screen goes after ReturnGiveUp s (the Studio trip hands it off long before).
-- (audit 2026-11-12, client_gameplay#1) The player is still here: the LOBBY button and L ask again (leaveRoute,
-- hudLeaveRoute), this phase does not cover the screen again, and the HUD's pill says so.
local function checkReturnGiveUp(t: number)
	if state.ReturnShownAt == nil or t - (state.ReturnShownAt :: number) < MatchTripController.ReturnGiveUp or state.Trip ~= nil then
		return
	end
	state.ReturnShownAt = nil
	state.ReturnShown = false
	state.ReturnGaveUp = true
	state.LeaveAsked = nil
	if TeleportScreen ~= nil and TeleportScreen.IsShown() then
		pcall(TeleportScreen.Hide)
		note("return gave up")
	end
	returnFailedNotice()
end
MatchTripController._checkReturnGiveUp = checkReturnGiveUp -- specs

local function step()
	if not enabled() then
		return
	end
	local t = now()
	-- ROUND 1 at its time (round 1 only: later rounds stamp at their banner)
	if state.RoundOneAt ~= nil and t >= (state.RoundOneAt :: number) and (state.Stamp == nil or state.Stamp.Round ~= 1) then
		stampRound(1, t, nil)
	end
	-- the prematch frame locked: the line dries (the wipe follows the phase)
	if state.Prematch and state.PrematchClosedAt == nil and not EquipController:IsOpen() then
		state.PrematchClosedAt = t
		dryLine(t)
		releaseBlur()
	end
	checkReturnGiveUp(t) -- a trip back that never came (audit 2026-11-12: it also clears the return)
	-- the trip back: ReturnLead s before Results end ((map voting 2026-10-22) not on a vote server: it plays on)
	if inMatch() and state.Phase == "Results" and not state.ReturnShown and not state.ReturnGaveUp and not voteServer() then
		local endsAt = ReplicatedStorage:GetAttribute(attr(MATCH, "PhaseEndsAt"))
		if type(endsAt) == "number" and Workspace:GetServerTimeNow() >= endsAt - MatchTripController.ReturnLead then
			showReturn(nil)
		end
	end
	renderFx()
end

------------------------------------------------------------------------------------------------
-- The Studio trip (BACKEND F): the same screens, no real teleport
------------------------------------------------------------------------------------------------

local function studioTrip(phase: string, hint: { [string]: any }?)
	if TeleportScreen == nil or state.Trip ~= nil then
		return
	end
	local LS = loadingModule()
	if LS == nil or type(LS.StartArrival) ~= "function" then
		return
	end
	state.Trip = phase
	local variant = if phase == "Return" then "Return" else "Match"
	local h: { [string]: any } = if type(hint) == "table" then table.clone(hint) else { Kind = variant }
	h.Kind = variant
	if variant == "Match" then
		state.TripHint = h
	end
	if variant == "Return" and h.RewardLine == nil then
		h.RewardLine = MatchTripController.rewardLine(state.CoinsAtArrival, state.Coins) -- the server's hint has none
	end
	note("studio trip " .. phase)
	-- the teleport screen: up already (the banner's TELEPORTING, or our RETURNING TO LOBBY at the results), or now under
	-- a lime wipe (a QUIT or an aborted trip comes back without a Results phase)
	if not TeleportScreen.IsShown() then
		pcall(TeleportScreen.Prepare, h)
		pcall(TeleportScreen.ShowUnderWipe, h)
	end
	task.spawn(function()
		local deadline = now() + 3
		while not TeleportScreen.IsShown() and now() < deadline do
			task.wait(0.05) -- the wipe is still covering
		end
		pcall(TeleportScreen.SetPhase, "Joining") -- solid: the world doesn't travel
		local info = TeleportScreen.Inspect()
		local upFor = if type(info.Live) == "table" then tonumber(info.Live.Shown) or 0 else 0
		task.wait(math.max(0.6, MatchTripController.TeleportUpMin - upFor))
		pcall(TeleportScreen.Freeze, true) -- between the servers nothing runs
		task.delay(MatchTripController.TransferHold, function()
			local okHand, gui = pcall(TeleportScreen.Handoff)
			local okStart, err = pcall(LS.StartArrival, {
				Variant = variant,
				Hint = h,
				Arriving = if okHand then gui else nil,
			})
			if not okStart then
				log:Warn("studio trip arrival: %s", tostring(err))
				if okHand and gui ~= nil then
					gui:Destroy()
				end
			end
			state.Trip = nil
			if variant == "Return" then
				-- out of the trip's match (it may play on for others): a new match next time
				state.Arrived, state.Prematch, state.PrematchClosedAt, state.BlurReleased = false, false, nil, false
				state.Wiped, state.ReturnPrepared, state.ReturnShown, state.RoundOneAt = false, false, false, nil
				state.ReturnShownAt = nil
				state.LoadedInSent = false -- (audit 2026-11-12) the next trip's arrival sends its own
				state.CoinsAtArrival, state.TripHint, state.Stamp = nil, nil, nil
				-- (map voting 2026-10-22) the vote server's matches and the leave request go with the trip
				state.MatchId, state.Matches, state.LineAtIntro, state.LeaveAsked = nil, 0, false, nil
				dryLine(now())
			end
		end)
	end)
end

------------------------------------------------------------------------------------------------
-- Messages
------------------------------------------------------------------------------------------------

local function onNotify(payload: any)
	if type(payload) ~= "table" or not enabled() then
		return
	end
	local data = if type(payload.Data) == "table" then payload.Data else {}
	if payload.Kind == "MatchTrip" then
		if data.Phase == "Leave" then
			-- (map voting 2026-10-22) the server's hint has no coins line: add this client's
			local hint: { [string]: any } = if type(data.Hint) == "table" then table.clone(data.Hint) else returnHint()
			if hint.RewardLine == nil then
				hint.RewardLine = MatchTripController.rewardLine(state.CoinsAtArrival, state.Coins)
			end
			state.LeaveAsked = nil
			showReturn(hint)
		elseif data.Phase == "LeaveRefused" then
			state.LeaveAsked = nil -- (map voting 2026-10-22) e.g. MatchLive: QUIT MATCH is the way out then
			note("leave refused: " .. tostring(data.Reason))
		elseif (data.Phase == "Arrive" or data.Phase == "Return") and RunService:IsStudio() then
			studioTrip(data.Phase, if type(data.Hint) == "table" then data.Hint else nil)
		end
	elseif payload.Kind == "Banner" and data.Id == "RoundStart" and inMatch() then
		local round = tonumber(data.Round) or 1
		local t = now()
		if round == 1 and state.Stamp ~= nil and state.Stamp.Round == 1 then
			go(t) -- ROUND 1 is up: the round went live
			state.RoundOneAt = nil
		elseif round == 1 and state.RoundOneAt ~= nil then
			go(t)
			state.RoundOneAt = nil
		else
			stampRound(round, t, t + MatchTripController.RoundBeforeGo)
		end
	end
end

local function onProfile(payload: any)
	local coins = coinsOf(payload)
	if coins ~= nil then
		state.Coins = coins
		if state.CoinsAtArrival == nil and matchServer() then
			state.CoinsAtArrival = coins
		end
	end
end

------------------------------------------------------------------------------------------------
-- Dev bridge (Studio)
------------------------------------------------------------------------------------------------

local function installDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local existing = script:FindFirstChild("DevBridge")
	if existing ~= nil then
		existing:Destroy()
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "DevBridge"
	bindable.Archivable = false
	bindable.OnInvoke = function(command: any, argument: any): any
		local args = if type(argument) == "table" then argument else {}
		if command == "Arrive" or command == "Return" then
			studioTrip(command, if type(args.Hint) == "table" then args.Hint else nil)
		elseif command == "Round" then
			local t = now()
			stampRound(tonumber(args.Round) or 1, t, if args.Go == false then nil else t + MatchTripController.RoundBeforeGo)
		elseif command == "ModeLine" then
			showLine(if type(args.Hint) == "table" then args.Hint else matchHint(), now())
			dryLine(now() + MatchTripController.LineHold)
		elseif command == "Leave" then
			showReturn(nil)
		elseif command == "LeaveNow" then
			leaveNow() -- what the show's LOBBY does on a match server (map voting 2026-10-22; 2026-11-06 Duels too)
		elseif command == "LeaveAfterMatch" then
			leaveAfterMatch(nil) -- (2026-11-06, round 2) what L / the Lobby hint does after the match
		elseif command ~= "State" then
			error("MatchTripController DevBridge: unknown command " .. tostring(command), 0)
		end
		return MatchTripController:Inspect()
	end
	bindable.Parent = script
	bridge = bindable
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function MatchTripController:Init()
	for _, entry in { { "Notify", onNotify }, { "PlayerDataSync", onProfile } } do
		local ok, connection = pcall(Net.Client.On, entry[1], entry[2])
		if ok then
			table.insert(connections, connection)
		else
			log:Warn("cannot listen to %s: %s", entry[1], tostring(connection))
		end
	end
end

function MatchTripController:Start()
	if started then
		return
	end
	started = true
	-- a problem here never stops the client's boot (the Loader fails fast): the trip's extras are just off then
	local ok, err = pcall(function()
		MatchTripController._start()
	end)
	if not ok then
		log:Warn("off: %s", tostring(err))
	end
end

function MatchTripController._start()
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal(attr(MATCH, "MatchPhase")):Connect(onPhase))
	local LS = loadingModule()
	if LS ~= nil and typeof(LS.Revealing) == "RBXScriptSignal" then
		table.insert(connections, LS.Revealing:Connect(function()
			-- at Revealing the arrival screen is still the current one: its variant says where we are
			local okVariant, variant = pcall(function(): any
				return if type(LS.Variant) == "function" then LS.Variant() else nil
			end)
			if okVariant and variant == "Match" then
				arrived()
			end
		end))
	end
	local stepWarnedAt = -math.huge -- (audit 2026-11-12, client_gameplay#53) a failing step warns every 5 s, not every frame
	-- (audit 2026-11-14, Round 6, client_gameplay#69) PreRender, RenderStepped's replacement: still after every render
	-- step binding; step only moves this controller's own timers and FX
	table.insert(connections, RunService.PreRender:Connect(function()
		local ok, err = pcall(step)
		if not ok and os.clock() - stepWarnedAt >= 5 then
			stepWarnedAt = os.clock()
			log:Warn("step: %s", tostring(err))
		end
	end))
	-- (map voting 2026-10-22) the show's LOBBY (the results' LOBBY / the V1 vote's X) on an arcade vote server = leave now;
	-- (2026-11-06, live audit #2) on any match server without LobbyController too (leaveRoute)
	local ui: any = try(script.Parent, { "UIController" })
	uiModule = ui -- (audit 2026-11-12, client_gameplay#1) the return-failed notice
	local lobbySignal: any = if type(ui) == "table" then ui.MainMenuRequested else nil
	if type(lobbySignal) == "table" and type(lobbySignal.Connect) == "function" then
		local okConnect, connection = pcall(lobbySignal.Connect, lobbySignal, function()
			leaveNow()
		end)
		if okConnect and connection ~= nil then
			table.insert(connections, connection)
		end
	end
	state.Phase = nil
	onPhase()
	installDevBridge()
	-- (audit 2026-11-12, client_gameplay#12) the Match arrival screen revealed before this Start (a slow boot): the
	-- arrival runs now; a live match server whose screen never revealed as a Match arrival still says it is in
	local okEarly, revealedEarly = pcall(function(): boolean
		local screen: any = if LS ~= nil and type(LS.Get) == "function" then LS.Get() else nil
		return screen ~= nil and screen.Variant == "Match" and screen:IsDone() == true
	end)
	if okEarly and revealedEarly then
		arrived()
	end
	if matchServer() and not RunService:IsStudio() then
		task.delay(MatchTripController.LoadedInFallback, function()
			if started and enabled() and matchServer() and not state.LoadedInSent then
				sendLoadedIn("fallback")
			end
		end)
	end
end

function MatchTripController:Stop()
	for _, connection in connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(connections)
	if fx ~= nil then
		(fx :: any).Gui:Destroy()
		fx = nil
	end
	if bridge ~= nil then
		(bridge :: BindableFunction):Destroy()
		bridge = nil
	end
	started = false
end

function MatchTripController:Inspect(): { [string]: any }
	return {
		Enabled = enabled(),
		MatchServer = matchServer(),
		InMatch = inMatch(),
		Arrived = state.Arrived,
		Prematch = state.Prematch,
		PrematchClosed = state.PrematchClosedAt ~= nil,
		Line = if state.Line ~= nil then string.gsub((state.Line :: any).Text, "<[^>]*>", "") else nil,
		Stamp = if state.Stamp ~= nil then { Text = (state.Stamp :: Stamp).Text, Go = (state.Stamp :: Stamp).GoAt ~= nil } else nil,
		Wiped = state.Wiped,
		ReturnPrepared = state.ReturnPrepared,
		ReturnShown = state.ReturnShown,
		ReturnGaveUp = state.ReturnGaveUp, -- (audit 2026-11-12)
		LoadedInSent = state.LoadedInSent, -- (audit 2026-11-12)
		Coins = state.Coins,
		CoinsAtArrival = state.CoinsAtArrival,
		Phase = state.Phase,
		Trip = state.Trip,
		-- (map voting 2026-10-22)
		VoteServer = voteServer(),
		MatchId = state.MatchId,
		Matches = state.Matches,
		LeaveAsked = state.LeaveAsked ~= nil,
		-- (2026-11-06, live audit #2) what the show's LOBBY would do now ("Vote" | "Return" | nil)
		LobbyKeys = lobbyKeysBound(),
		LeaveRoute = MatchTripController.leaveRoute(leaveView()),
		HudLeaveRoute = MatchTripController.hudLeaveRoute(leaveView()), -- (round 2) what L would do now
		Missing = {
			TeleportScreen = TeleportScreen == nil,
			SplatWipe = SplatWipe == nil,
			OpenWipe = OpenWipe == nil,
			Catalog = Catalog == nil,
		},
		Log = table.clone(state.Log),
	}
end

return MatchTripController
