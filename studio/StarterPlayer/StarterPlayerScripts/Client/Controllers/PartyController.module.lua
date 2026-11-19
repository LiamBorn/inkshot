--!strict
--[[
	PartyController — the client of the party system (2026-11-08, PartyUI build; plan reference/party_ui/PLAN.md, record
	reference/party_ui/build/CHANGES.md). The server's PartyService / PartyCore already run parties (invite, accept,
	decline, leave, kick, promote; 60 s invites; 4 players). This controller is their first client: it listens to
	PartyUpdated, sends RequestPartyAction, and drives
	  * the party screen  UiScreens "PartyScreen" (Figma PartyUI 1761:1812), bound by the child PartyScreen; opened by
	                      LobbyController:OpenScreen("Party") (LobbyFlow, the menu open wipe) from the lobby's "+" / a
	                      party head / P; Back = LobbyController:Back();
	  * the invite notification + news line under the lobby's players list (child PartyToast, its own ScreenGui 61);
	  * your party's heads in the row next to PLAY (child PartyRow).
	Lists: FRIENDS = your Roblox friends (here first: party invite; online elsewhere: Roblox's invite prompt,
	SocialService:PromptGameInvite with InviteUser + LaunchData), ALL = this lobby server. Tag rules: PartyModel.
	Keys (lobby only, never on match servers): P opens / closes; while an invite shows J accepts, N declines, pad Y
	accepts; in the screen Q / E and LB / RB switch tabs, Y searches, B / Backspace close the options / search first.
	Switches (module attributes): Enabled = false makes it inert (the "+" says Soon! again through HudPolished);
	RowStyle "Two" (default: the row next to PLAY stays your headshot + the "+", your 11-02 rule) | "Heads" (D15: every
	member's head); KeyHints = true shows J / N / Y caps on the invite (default off); ToastOverMenus = true lets an
	invite show over any lobby menu (default: over the lobby and the party screen only; never during a search).
	Public: :Open() :Close() :Invite(userId) :GameInvite(userId) :Accept(fromUserId) :Decline(fromUserId) :Leave() :Kick(userId)
	        :Promote(userId) :GetState() :LeaderStartsMatch() :Inspect()   Signals: Changed
	(2026-11-08, PartyUI round 2) D19 :GameInvite also fires { Action = "GameInvite", TargetUserId } before Roblox's prompt (the
	server remembers who you invited); D7 :LeaderStartsMatch() = a party member who isn't the leader (the lobby's PLAY asks);
	D17 the invite card's pad links through the lobby's settings gear (PartyToast.padLinks, padGear).
	Studio only: PartyController.DevBridge (BindableFunction): "State", "Open", "FakeInvite" { FromUserId, Name },
	"FakePeople" { n } (demo players in the lists), "News" text, "Press" "Accept" | "Decline".
	Nothing yields in require, Init or Start.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local UiScreens = require(script.Parent.UiScreens)
local OpenWipe = require(script.Parent.UiScreens.OpenWipe)
local PartyModel = require(script.PartyModel)
local PartyScreen = require(script.PartyScreen)
local PartyToast = require(script.PartyToast)
local PartyRow = require(script.PartyRow)

local PartyController = {
	Name = "PartyController",
	Dependencies = { "UiScreens" } :: { string },
}

PartyController.ScreenName = "PartyScreen"
PartyController.FlowScreen = "Party"
PartyController.FriendsEvery = 30 -- s between GetFriendsOnline refreshes while the screen is shown
PartyController.GameInviteSpacing = 5 -- (2026-11-12, audit client_ui_lobby#14) s between two Roblox invites to one friend
PartyController.Changed = Signal.new()

local player = Players.LocalPlayer
local payload: any = nil
local state = PartyModel.state(nil, if player then player.UserId else 0) -- (no LocalPlayer when a server spec requires it)
local sent: { [number]: PartyModel.Sent } = {}
local answered: { [number]: boolean } = {} -- inviters we answered (until the server drops them)
local pendingExpiry: { [number]: number } = {} -- inviter -> when their invite ends (client clock, from the server's ExpiresIn)
local friendIds: { [number]: boolean } = {}
local friendsOnline: { any } = {}
local friendsAt = -1e9
local gameInvitedAt: { [number]: number } = {} -- (audit client_ui_lobby#14) friend -> when their last Roblox invite went
local fakePeople: { PartyModel.Person }? = nil
local screenBinder: any = nil
local boundGui: ScreenGui? = nil
local toast: any = nil
local row: any = nil
local shown = false
local started = false
local lastMembers: { [number]: string } = {}
local wasLeader = false

local function now(): number
	return os.clock()
end
local function enabled(): boolean
	return script:GetAttribute("Enabled") ~= false
end
local function onMatchServer(): boolean
	return ReplicatedStorage:GetAttribute("ServerRole") == "Match"
end
-- (review #3) the row next to PLAY: "Two" (default, your 11-02 rule: your headshot + the "+") | "Heads" (D15: every member)
local function rowHeads(): boolean
	return script:GetAttribute("RowStyle") == "Heads"
end
local function lobbyGui(): ScreenGui?
	local ok, gui = pcall(function() return UiScreens:Get("LobbyScreen") end)
	return if ok then gui else nil
end
local function lobbyMainShown(): boolean
	local ok, on = pcall(function() return UiScreens:IsShown("LobbyScreen") end)
	return ok and on == true
end
-- (review #6) the lobby's main screen with nothing over it: the settings panel, the bundle card and the Equip frame sit
-- on their own layers, so the lobby still counts as shown under them
PartyController.Covers = { "SettingsScreen", "MonetizationPackScreen", "EquipScreen" }
local function lobbyClear(): boolean
	if not lobbyMainShown() then return false end
	for _, name in PartyController.Covers do
		local ok, on = pcall(function() return UiScreens:IsShown(name) end)
		if ok and on == true then return false end
	end
	return true
end
-- (2026-11-08, PartyUI round 2, D17) the lobby's settings gear while the pad may reach the invite card through it: only
-- with the lobby's main screen in front, nothing over it, the gear shown
local function padGear(): GuiObject?
	if not lobbyClear() then
		return nil
	end
	local gui = lobbyGui()
	local screen = if gui ~= nil and gui.Enabled then gui:FindFirstChild("Screen") else nil
	local bar = if screen ~= nil then screen:FindFirstChild("TopBar") else nil
	local gear = if bar ~= nil then bar:FindFirstChild("SettingsBtn") else nil
	return if gear ~= nil and gear:IsA("GuiObject") and gear.Visible then gear else nil
end
local function device(): string
	if GuiService:IsTenFootInterface() or UserInputService:GetLastInputType().Name:find("Gamepad") then
		return "Pad"
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "Touch"
	end
	return "PC"
end
local function lobbyController(): any
	local ok, lc = pcall(function()
		return require(script.Parent:FindFirstChild("LobbyController") :: any)
	end)
	return if ok then lc else nil
end
-- (review #2) a search is on (Searching / Found / Joining): party changes would cancel it or miss the teleport
local function searching(): boolean
	local ok, st = pcall(function()
		local mc = require(script.Parent:FindFirstChild("MatchmakingController") :: any) :: any
		return mc:GetState().State
	end)
	return ok and (st == "Searching" or st == "Found" or st == "Joining")
end
local function nameOf(userId: number): string?
	local p = Players:GetPlayerByUserId(userId)
	return if p then p.Name else nil
end
local function displayOf(userId: number): string
	local p = Players:GetPlayerByUserId(userId)
	if p then return p.DisplayName end
	for _, m in state.Members do
		if m.UserId == userId then return m.Name end
	end
	for _, f in friendsOnline do
		if f.VisitorId == userId then return f.DisplayName or f.UserName or tostring(userId) end
	end
	return "A player"
end
local function fire(request: { [string]: any })
	local ok, err = pcall(function()
		Net.Client.Fire("RequestPartyAction", request)
	end)
	if not ok then
		warn("[PartyController] RequestPartyAction failed: " .. tostring(err))
	end
end

-- people for the lists: this server's players + online friends (cached; the friends call yields, so it runs spawned)
local friendsBusy = false
local function refreshFriends(force: boolean?)
	if friendsBusy or (not force and now() - friendsAt < PartyController.FriendsEvery) then return end
	friendsBusy = true
	task.spawn(function()
		-- (review #10) GetFriendsOnlineAsync where the engine has it (GetFriendsOnline is deprecated); client only
		local ok, list = pcall(function() return (player :: any):GetFriendsOnlineAsync(200) end)
		if not ok then
			ok, list = pcall(function() return player:GetFriendsOnline(200) end)
		end
		if ok and type(list) == "table" then
			friendsOnline = list
			for _, f in list do
				if type(f.VisitorId) == "number" then friendIds[f.VisitorId] = true end
			end
		end
		for _, p in Players:GetPlayers() do
			if p ~= player and friendIds[p.UserId] == nil and p.UserId > 0 then
				-- (2026-11-13, round 4: audit-server's Low) IsFriendsWithAsync, the current name; the deprecated one only if it fails
				local okF, isFriend = pcall(function() return (player :: any):IsFriendsWithAsync(p.UserId) end)
				if not okF then
					okF, isFriend = pcall(function() return player:IsFriendsWith(p.UserId) end)
				end
				if okF then friendIds[p.UserId] = isFriend == true end
			end
		end
		friendsAt = now()
		friendsBusy = false
		PartyController.Refresh()
	end)
end
local function people(): { PartyModel.Person }
	if fakePeople ~= nil then return fakePeople end
	local out: { PartyModel.Person } = {}
	local here: { [number]: boolean } = {}
	for _, p in Players:GetPlayers() do
		if p ~= player then
			here[p.UserId] = true
			table.insert(out, { UserId = p.UserId, DisplayName = p.DisplayName, Name = p.Name, Friend = friendIds[p.UserId] == true, Where = "Here" })
		end
	end
	for _, f in friendsOnline do
		local id = f.VisitorId
		if type(id) == "number" and not here[id] and f.IsOnline ~= false then
			-- already in InkShot on another server (a lobby or a match): no Roblox invite (accepting would bounce them back
			-- to their match on join); cross-server party invites are phase 2 (PLAN D19 / D23)
			local inGame = f.PlaceId == game.PlaceId
			table.insert(out, { UserId = id, DisplayName = f.DisplayName or f.UserName or tostring(id), Name = f.UserName or tostring(id), Friend = true, Where = if inGame then "InGame" else "Elsewhere" })
		end
	end
	return out
end

-- ------------------------------------------------------------------ the screen
function PartyController.Refresh()
	if screenBinder == nil then return end
	state.Searching = searching()
	state.CanInvite = (state.IsLeader or (ReplicatedStorage.Shared.Config:FindFirstChild("QueueConfig") ~= nil and (require(ReplicatedStorage.Shared.Config.QueueConfig) :: any).Party.MembersCanInvite == true)) and not state.Searching
	local entries = PartyModel.entries(screenBinder:GetTab(), people(), state, screenBinder:GetQuery())
	screenBinder:SetView(state, entries)
end

local function bindScreen(gui: ScreenGui)
	if boundGui == gui then return end
	if screenBinder then screenBinder:Destroy() end
	boundGui = gui
	local ok, binder = pcall(PartyScreen.bind, gui, {
		Invite = function(uid: number) PartyController:Invite(uid) end,
		GameInvite = function(uid: number) PartyController:GameInvite(uid) end,
		Kick = function(uid: number) PartyController:Kick(uid) end,
		Promote = function(uid: number) PartyController:Promote(uid) end,
		Leave = function() PartyController:Leave() end,
		Back = function() PartyController:Close() end,
		Device = device,
		Now = now,
		Name = nameOf,
		SentFor = function(uid: number) return sent[uid] end,
		Changed = function() PartyController.Refresh() end,
	})
	if not ok then
		warn("[PartyController] PartyScreen did not bind: " .. tostring(binder))
		gui:SetAttribute("BindError", tostring(binder))
		return
	end
	screenBinder = binder
	PartyController.Refresh()
end

-- the screen comes into view: the gui is up and the open wipe's hole is opening (Clearing / Done; as ShopController)
local function revealed(): boolean
	local gui = boundGui
	if gui == nil or not gui.Enabled then
		return false
	end
	local okH, handle = pcall(function() return (OpenWipe :: any).GetHandle() end)
	if okH and handle ~= nil then
		local okP, phase = pcall(function() return handle:GetPhase() end)
		return okP and (phase == "Clearing" or phase == "Done")
	end
	return true
end
local function whenRevealed(fn: () -> ())
	local t0 = now()
	task.spawn(function()
		while now() - t0 < 3 and not revealed() do
			task.wait()
		end
		fn()
	end)
end

-- ------------------------------------------------------------------ server updates
local function news(text: string)
	if toast then toast:News(text) end
end
local function onUpdated(p: any)
	payload = p
	local before = state
	state = PartyModel.state(p, player.UserId)
	local t = now()
	-- answers to the invites you sent: joined (now a member) / no answer (expired); declined needs the server's list
	local members: { [number]: string } = {}
	for _, m in state.Members do members[m.UserId] = m.Name end
	for uid, s in sent do
		if s.Answer == nil then
			if members[uid] ~= nil then
				s.Answer, s.AnswerAt = "Joined", t
			elseif type(p) == "table" and type(p.Rejected) == "table" and p.Rejected.Action == "Invite"
				and p.Rejected.TargetUserId == uid and not s.Seen then
				-- the server refused this invite (cooldown, rate limit, party full, they left): the card goes back to idle
				sent[uid] = nil
				news(PartyModel.refusal(p.Rejected.Reason, displayOf(uid)))
			elseif type(p) == "table" and type(p.SentInvites) == "table" then
				local live: any = nil
				for _, inv in p.SentInvites do
					if type(inv) == "table" and inv.UserId == uid then live = inv end
				end
				if live ~= nil then
					-- the server has it: its clock sets the line; an invite is DECLINED only once the server had listed it
					s.Seen = true
					if type(live.ExpiresIn) == "number" then s.ExpiresAt = t + live.ExpiresIn end
				elseif s.Seen and t < s.ExpiresAt - 0.5 then
					s.Answer, s.AnswerAt = "Declined", t
				end
			end
		end
	end
	-- when each invite waiting for you ends: the server's ExpiresIn (an older server: first seen + InviteTtl)
	local info: { [number]: number } = {}
	if type(p) == "table" and type(p.PendingInviteInfo) == "table" then
		for _, inv in p.PendingInviteInfo do
			if type(inv) == "table" and type(inv.UserId) == "number" and type(inv.ExpiresIn) == "number" then
				info[inv.UserId] = t + inv.ExpiresIn
			end
		end
	end
	local ends: { [number]: number } = {}
	for _, id in state.Pending do
		ends[id] = info[id] or pendingExpiry[id] or (t + PartyModel.InviteTtl)
	end
	pendingExpiry = ends
	-- news (M16)
	if before.InParty or state.InParty then
		for uid, name in members do
			if lastMembers[uid] == nil and uid ~= player.UserId and next(lastMembers) ~= nil then
				news(string.format('<font color="#49F365">%s</font> joined your party', PartyToast.escape(name)))
			end
		end
		for uid, name in lastMembers do
			if members[uid] == nil and uid ~= player.UserId and members[player.UserId] ~= nil then
				news(string.format("%s left the party", PartyToast.escape(name)))
			end
		end
	end
	if not before.InParty and state.InParty and state.LeaderUserId ~= player.UserId then
		local leader = state.Members[1]
		news(string.format('You joined <font color="#49F365">%s</font>\'s party', PartyToast.escape(if leader then leader.Name else "a")))
	elseif before.InParty and state.InParty and not wasLeader and state.LeaderUserId == player.UserId then
		news("You're the party leader now")
	elseif before.InParty and not state.InParty then
		news("You left the party")
	end
	lastMembers = members
	wasLeader = state.LeaderUserId == player.UserId
	-- invites waiting for you: the toast shows one at a time
	local pendingSet: { [number]: boolean } = {}
	for _, id in state.Pending do pendingSet[id] = true end
	for id in answered do
		if not pendingSet[id] then answered[id] = nil end
	end
	if row and rowHeads() then row:Set(state.Members) end
	PartyController.Refresh()
	PartyController.Changed:Fire(state)
end

-- (review #6) where an invite may show: over the lobby with nothing on top, or over the party screen; never while your
-- party searches (accepting would cancel the search). ToastOverMenus = true: anywhere in the lobby (the plan's first D11)
local function toastAllowed(): boolean
	if searching() then return false end
	if script:GetAttribute("ToastOverMenus") == true then return true end
	return shown or lobbyClear()
end
local function stepToast()
	if toast == nil or not enabled() or onMatchServer() then return end
	local t = now()
	toast:Step(t)
	local current = toast.Current
	if current == nil and #state.Pending == 0 then return end
	local allowed = toastAllowed()
	if current ~= nil then
		-- the screen it sits on went away, or the invite did (expired, answered elsewhere, the party left): the card goes;
		-- a live invite comes back later with the time it has left
		if not toast.Done and (not allowed or (not current.Fake and pendingExpiry[current.FromUserId] == nil)) then
			toast:Clear()
		end
		return
	end
	if not allowed then return end
	for _, id in state.Pending do
		local ends = pendingExpiry[id] or (t + PartyModel.InviteTtl)
		if not answered[id] and ends > t + 0.5 and Players:GetPlayerByUserId(id) ~= nil then
			toast:Show({ FromUserId = id, Name = displayOf(id), ExpiresAt = ends })
			break
		end
	end
end

-- ------------------------------------------------------------------ actions
function PartyController:Open(): boolean
	-- false = not ready (no screen bound yet, a spec without Start): the lobby's "+" then answers Soon! as before
	if not enabled() or onMatchServer() or not started or screenBinder == nil then return false end
	local lc = lobbyController()
	if lc ~= nil and type(lc.OpenScreen) == "function" then
		local ok, opened = pcall(lc.OpenScreen, lc, PartyController.FlowScreen)
		if ok and opened then return true end
	end
	return UiScreens:Show(PartyController.ScreenName)
end
function PartyController:Close(): boolean
	local lc = lobbyController()
	if lc ~= nil and type(lc.Back) == "function" then
		local ok = pcall(lc.Back, lc)
		if ok then return true end
	end
	return UiScreens:Hide(PartyController.ScreenName)
end
function PartyController:Invite(userId: number)
	local t = now()
	sent[userId] = { At = t, ExpiresAt = t + PartyModel.InviteTtl }
	fire({ Action = "Invite", TargetUserId = userId })
	PartyController.Refresh()
end
function PartyController:GameInvite(userId: number)
	-- (2026-11-12, audit client_ui_lobby#14) one Roblox invite per friend per GameInviteSpacing s: each click used to fire
	-- the remote, ask CanSendGameInviteAsync and open another prompt
	local t = now()
	if t - (gameInvitedAt[userId] or -math.huge) < PartyController.GameInviteSpacing then
		return
	end
	gameInvitedAt[userId] = t
	task.spawn(function()
		local okCan, can = pcall(function() return SocialService:CanSendGameInviteAsync(player, userId) end)
		if okCan and can == false then
			news("Can't invite that player right now")
			return
		end
		-- (2026-11-08, PartyUI round 2, D19) the server remembers this invite first, so a friend who arrives from Roblox's prompt
		-- (LaunchData PartyFrom) lands in your party
		fire({ Action = "GameInvite", TargetUserId = userId })
		pcall(function()
			local options = Instance.new("ExperienceInviteOptions")
			options.InviteUser = userId
			options.LaunchData = HttpService:JSONEncode({ PartyFrom = player.UserId })
			SocialService:PromptGameInvite(player, options)
		end)
	end)
end
function PartyController:Accept(fromUserId: number)
	answered[fromUserId] = true
	fire({ Action = "Accept", TargetUserId = fromUserId })
end
function PartyController:Decline(fromUserId: number)
	answered[fromUserId] = true
	fire({ Action = "Decline", TargetUserId = fromUserId })
end
function PartyController:Leave()
	fire({ Action = "Leave" })
end
function PartyController:Kick(userId: number)
	fire({ Action = "Kick", TargetUserId = userId })
end
function PartyController:Promote(userId: number)
	fire({ Action = "Promote", TargetUserId = userId })
end
-- (2026-11-08, PartyUI round 2, D7) you're a party member and someone else leads it: only the leader starts a match
-- (HudPolished's PLAY asks, lazily). false when the controller is off (Enabled) or on a match server: PLAY as today
function PartyController:LeaderStartsMatch(): boolean
	return enabled() and not onMatchServer() and PartyModel.leaderStarts(state)
end
function PartyController:GetState(): any
	return state
end
function PartyController:Inspect(): { [string]: any }
	return {
		Enabled = enabled(), Started = started, Shown = shown, Bound = screenBinder ~= nil, State = state, Payload = payload,
		Screen = if screenBinder then screenBinder:Inspect() else nil, Toast = if toast then toast:Inspect() else nil,
		Row = if row then row:Inspect() else nil, Device = device(),
	}
end

-- ------------------------------------------------------------------ keys (CAS)
local KEY_ACTION, SCREEN_ACTION = "Inkwave.PartyKeys", "Inkwave.PartyScreen"
local function onKey(_name: string, inputState: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin or not enabled() or onMatchServer() then
		return Enum.ContextActionResult.Pass
	end
	if UserInputService:GetFocusedTextBox() ~= nil then
		return Enum.ContextActionResult.Pass
	end
	local key = input.KeyCode
	if toast ~= nil and toast.Current ~= nil and not toast.Done then
		if key == Enum.KeyCode.J or (key == Enum.KeyCode.ButtonY and lobbyClear()) then
			toast:Press("Accept")
			return Enum.ContextActionResult.Sink
		elseif key == Enum.KeyCode.N then
			toast:Press("Decline")
			return Enum.ContextActionResult.Sink
		end
	end
	if key == Enum.KeyCode.P then
		if shown then
			PartyController:Close()
			return Enum.ContextActionResult.Sink
		elseif lobbyClear() then
			PartyController:Open()
			return Enum.ContextActionResult.Sink
		end
	end
	return Enum.ContextActionResult.Pass
end
local function onScreenKey(_name: string, inputState: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin or not shown or screenBinder == nil then
		return Enum.ContextActionResult.Pass
	end
	local key = input.KeyCode
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	if key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.Backspace then
		if typing and key == Enum.KeyCode.Backspace then return Enum.ContextActionResult.Pass end
		-- the options / the search close first; then B / Backspace closes the screen (the lobby's own Back skips screens it
		-- doesn't route, and "Party" is one of them)
		if not screenBinder:HandleBack() then
			PartyController:Close()
		end
		return Enum.ContextActionResult.Sink
	end
	if typing then return Enum.ContextActionResult.Pass end
	if key == Enum.KeyCode.Q or key == Enum.KeyCode.ButtonL1 then
		screenBinder:CycleTab(-1)
		return Enum.ContextActionResult.Sink
	elseif key == Enum.KeyCode.E or key == Enum.KeyCode.ButtonR1 then
		screenBinder:CycleTab(1)
		return Enum.ContextActionResult.Sink
	elseif key == Enum.KeyCode.ButtonY then
		screenBinder:FocusSearch()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

-- ------------------------------------------------------------------ Studio DevBridge
local function installDevBridge()
	if not RunService:IsStudio() then return end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = "DevBridge"
	bridge.OnInvoke = function(command: string, arg: any): any
		if command == "State" then
			return HttpService:JSONEncode(PartyController:Inspect())
		elseif command == "Open" then
			return PartyController:Open()
		elseif command == "Close" then
			return PartyController:Close()
		elseif command == "FakeInvite" then
			local a = arg or {}
			if toast then toast:Show({ FromUserId = a.FromUserId or 1, Name = a.Name or "InkDasher", ExpiresAt = now() + (a.Ttl or PartyModel.InviteTtl), Fake = true }) end
			return true
		elseif command == "Press" then
			return if toast then toast:Press(arg) else false
		elseif command == "News" then
			news(tostring(arg))
			return true
		elseif command == "FakePeople" then
			local n = if type(arg) == "number" then arg else 12
			local names = { "InkDasher", "SquidKid_7", "SplatQueen", "NovaBlast", "ZapZap", "TidalWave", "Inkling42", "Kelpie", "Moss", "Mango", "BoltBuddy", "Pebble", "TurfLord", "Glimmer", "RollerRiot", "Brine", "Cosmo", "Dew", "Spritz", "Pixel" }
			if n <= 0 then fakePeople = nil else
				local list = {}
				for i = 1, math.min(n, #names) do
					table.insert(list, { UserId = -100 - i, DisplayName = names[i], Name = names[i], Friend = i <= 8, Where = if i == 8 or i == 9 then "Match" elseif i >= 10 and i <= 12 then "Elsewhere" else "Here" })
				end
				fakePeople = list
			end
			PartyController.Refresh()
			return true
		elseif command == "FakeParty" then
			-- arg = { Leader = userId, Members = { { UserId, DisplayName } } } (a local preview of a party payload)
			onUpdated({ PartyId = "FAKE", LeaderUserId = arg.Leader, Members = arg.Members })
			return true
		end
		error("PartyController.DevBridge: unknown command " .. tostring(command), 0)
	end
	bridge.Parent = script
end

-- ------------------------------------------------------------------ lifecycle
function PartyController:Init()
	local ok, err = pcall(function()
		Net.Client.On("PartyUpdated", function(p: any)
			local okU, errU = pcall(onUpdated, p)
			if not okU then warn("[PartyController] PartyUpdated failed: " .. tostring(errU)) end
		end)
		installDevBridge()
	end)
	if not ok then
		warn("[PartyController] Init failed: " .. tostring(err))
	end
end

-- (2026-11-12, audit client_ui_lobby#21) the one PartyBlur: Shown reuses it (a second Shown in a row used to add another
-- that Hidden never removed, leaving the lobby blurred for the session)
local function partyBlur(): BlurEffect
	local lighting = game:GetService("Lighting")
	local blur = lighting:FindFirstChild("PartyBlur")
	if blur ~= nil and blur:IsA("BlurEffect") then
		return blur
	end
	local made = Instance.new("BlurEffect")
	made.Name = "PartyBlur"
	made.Size = 0
	made.Parent = lighting
	return made
end

local startBody: () -> ()
function PartyController:Start()
	started = true
	-- contained: a failure here must never stop the client's boot (the rest of the game keeps working)
	local ok, err = pcall(startBody)
	if not ok then
		warn("[PartyController] Start failed: " .. tostring(err))
		script:SetAttribute("StartError", tostring(err))
	end
end

startBody = function()
	if onMatchServer() then
		return -- parties are a lobby thing (PartyService also runs on match servers; nothing to show there)
	end
	toast = PartyToast.new({
		Lobby = lobbyGui,
		Device = device,
		Now = now,
		-- (review #11) key hints on the invite: off by default (your "no glyphs" / "keys work with no hint" picks)
		KeyHints = function(): boolean return script:GetAttribute("KeyHints") == true end,
		Gear = padGear, -- (2026-11-08, PartyUI round 2, D17) the pad's way to the card
		OnAccept = function(from: number) PartyController:Accept(from) end,
		OnDecline = function(from: number) PartyController:Decline(from) end,
	})
	row = PartyRow.new({ Lobby = lobbyGui, Open = function() PartyController:Open() end })
	ContextActionService:BindActionAtPriority(KEY_ACTION, onKey, false, 3045, Enum.KeyCode.P, Enum.KeyCode.J, Enum.KeyCode.N, Enum.KeyCode.ButtonY)
	-- the screen: bind when UiScreens has it (now or later)
	local function tryBind()
		local gui = UiScreens:Get(PartyController.ScreenName)
		if gui ~= nil then bindScreen(gui) end
	end
	tryBind()
	UiScreens.Bound:Connect(function(name: string)
		if name == PartyController.ScreenName then tryBind() end
		if name == "LobbyScreen" and row and rowHeads() then row:Set(state.Members) end
	end)
	UiScreens.Ready:Connect(function()
		tryBind()
		if row and rowHeads() then row:Set(state.Members) end
	end)
	UiScreens.Shown:Connect(function(name: string)
		if name ~= PartyController.ScreenName or screenBinder == nil then return end
		shown = true
		screenBinder:SetShown(true)
		refreshFriends(true)
		PartyController.Refresh()
		ContextActionService:BindActionAtPriority(SCREEN_ACTION, onScreenKey, false, 3102,
			Enum.KeyCode.Q, Enum.KeyCode.E, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonB, Enum.KeyCode.Backspace)
		local blur = partyBlur() -- (audit client_ui_lobby#21)
		local size = tonumber(boundGui and boundGui:GetAttribute("Blur")) or 12
		game:GetService("TweenService"):Create(blur, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Size = size }):Play()
		whenRevealed(function()
			if shown and screenBinder then screenBinder:PlayIntro() end
		end)
	end)
	UiScreens.Hidden:Connect(function(name: string)
		if name ~= PartyController.ScreenName then return end
		shown = false
		if screenBinder then screenBinder:SetShown(false) end
		ContextActionService:UnbindAction(SCREEN_ACTION)
		local blur = game:GetService("Lighting"):FindFirstChild("PartyBlur")
		if blur then
			game:GetService("TweenService"):Create(blur, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Size = 0 }):Play()
			-- (audit client_ui_lobby#21) every PartyBlur goes, unless the screen came back meanwhile (it reuses the blur)
			task.delay(0.2, function()
				if shown then return end
				for _, b in game:GetService("Lighting"):GetChildren() do
					if b.Name == "PartyBlur" and b:IsA("BlurEffect") then b:Destroy() end
				end
			end)
		end
	end)
	RunService.RenderStepped:Connect(PerfProbe.Wrap("PartyController", function()
		if not enabled() then return end
		if shown and screenBinder then
			-- a search started or ended while the screen is up (your leader pressed PLAY): the tags and options follow
			if searching() ~= (state.Searching == true) then PartyController.Refresh() end
			refreshFriends() -- (2026-11-12, audit client_ui_lobby#22) every FriendsEvery s while shown (it only ran forced)
			screenBinder:Step(now())
		end
		stepToast()
	end))
	-- (2026-11-12, audit client_ui_lobby#22) a player joining or leaving this server changes the ALL list while it is up
	local function playersChanged()
		if shown and screenBinder then
			PartyController.Refresh()
		end
	end
	Players.PlayerAdded:Connect(playersChanged)
	Players.PlayerRemoving:Connect(function()
		task.delay(0.1, playersChanged) -- once the player is out of Players:GetPlayers()
	end)
	refreshFriends(true)
end

return PartyController
