-- audit-hud-ui round 6 item 0, step A: my spec Audit/Hud/LeaveTiming -> v2 (the leave queue + LobbyBack cases; own spec,
-- no rollback copy) and a run of it on the old code (it must fail). Result in DevTools attribute HudR6E.
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local PLAN = {}
table.insert(PLAN, { Inst = game.ServerStorage.Tests.Audit.Hud:FindFirstChild("LeaveTiming.spec"), Base = 1433845710, After = 1785989650, Swaps = {
	{ [==[--!strict
-- Audit/Hud/LeaveTiming (2026-11-14, round 6 item 0: the user's mid-round leave, "Yes, fix it"; ROUND6.md) — the death
-- screen's LOBBY across the round's leave lock, with the respawn loadout (EquipController's EquipScreen, a Popup over the
-- death card) open the whole time. Pinned: a press inside the lock is IN COMBAT on the card and sends nothing; once the
-- lock is over the first press (L / pad Y through MatchHud:PressDeathLobby, or a click on the card's LOBBY) sends the ONE
-- request and the next sends nothing more. The loadout changes nothing the LOBBY reads (playtests 2026-11-14 on studio
-- f5befaa2: under it L arrives unprocessed, pad Y reaches MatchHud's binding, HudAllowed stays true, the card shows, and
-- the leave goes out after the lock; round6/playtest/NOTES.md). MatchHud on a preview source over a fake UiScreens holding
-- detached copies of the DeathScreenFinal template and an empty EquipScreen; the place is only read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local Bindings = require(MatchHudFolder.Bindings)
local MatchHud = require(MatchHudFolder)
local Ui = require(MatchHudFolder.Ui)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes
local SCREENS = Keys.UiScreens
local GRACE = PlayerConfig.Respawn.RespawnNow.AutoGrace
local EQUIP = (SCREENS :: any).EquipScreen or "EquipScreen"

-- DeathScreenFinal: the live template (gui Spawn = "Final"), else the parked draft.
local function final(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("SplattedScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Spawn") == "Final" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("SplattedScreen_Final") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

-- The round's leave lock as MatchHud reads it; nil when this place gives none (a match server, the policy off).
local function expectedLock(): number?
	local value = ReplicatedStorage:GetAttribute("QuitCombatLock")
	local lock = if type(value) == "number" and value == value and value >= 0 then value else 5
	if MatchHud.isMatchServer() or lock <= 0 then
		return nil
	end
	return lock
end

-- A UiScreens stand-in over the given detached screens; `shown` records what is up.
local function fakeUi(guis: { [string]: ScreenGui }, shown: { [string]: boolean }): any
	return {
		Ready = Signal.new(),
		Bound = Signal.new(),
		WaitFor = function(_self: any, name: string, _timeout: number?): ScreenGui?
			return guis[name]
		end,
		Get = function(_self: any, name: string): ScreenGui?
			return guis[name]
		end,
		IsReady = function(_self: any): boolean
			return false
		end,
		IsShown = function(_self: any, name: string): boolean
			return shown[name] == true
		end,
		Show = function(_self: any, name: string, _options: any): boolean
			local gui = guis[name]
			if gui ~= nil then
				gui.Enabled = true
				shown[name] = true
			end
			return gui ~= nil
		end,
		Hide = function(_self: any, name: string, _options: any): boolean
			local gui = guis[name]
			if gui ~= nil then
				gui.Enabled = false
				shown[name] = nil
			end
			return gui ~= nil
		end,
		SetDefaultSelection = function(_self: any, _name: string, _object: any) end,
	}
end

type Rig = { Hud: any, Host: Folder, Root: Folder, Me: Folder, Events: BindableEvent, Ui: any, Card: ScreenGui }

-- The viewer (id 1, team 1) deployed in a live round ("m1", Playing) on a preview source, a bot (2) on the other team.
local function rig(): Rig?
	local template = final()
	if template == nil then
		return nil
	end
	local host = Instance.new("Folder")
	host.Name = "LeaveTimingSpec"
	local gui = ScreenCloner.CloneScreen(template, host)
	gui.Name = SCREENS.SplattedScreen
	local equip = Instance.new("ScreenGui") -- the respawn loadout's screen (what it draws is EquipController's)
	equip.Name = EQUIP
	equip.Enabled = false
	equip.Parent = host
	local root = Instance.new("Folder")
	local folder = Bindings.ensurePreviewFolder(root)
	local combatants = folder:FindFirstChild(Keys.Instances.CombatantsFolder) :: Folder
	local function record(id: number, attributes: { [string]: any }): Folder
		local entry = Instance.new("Folder")
		entry.Name = tostring(id)
		for name, value in attributes do
			entry:SetAttribute(name, value)
		end
		entry.Parent = combatants
		return entry
	end
	local me = record(1, { [ATTR.DisplayName] = "Me", [ATTR.TeamId] = 1, [ATTR.Alive] = true })
	record(2, { [ATTR.DisplayName] = "Bot", [ATTR.TeamId] = 2, [ATTR.Alive] = true })
	local player = folder:FindFirstChild("Player") :: Folder
	player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
	player:SetAttribute(Keys.PlayerAttributes.Deployed, true)
	local match = folder:FindFirstChild("Match") :: Folder
	match:SetAttribute(Keys.MatchAttributes.MatchId, "m1")
	match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
	local ui = fakeUi({ [SCREENS.SplattedScreen] = gui, [EQUIP] = equip }, {})
	local hud = MatchHud.new({
		AutoStep = false,
		Source = Bindings.preview(folder),
		UiScreens = ui,
		Input = {
			GetDevice = function(_self: any): string
				return "KeyboardMouse"
			end,
		},
	})
	for _ = 1, 60 do
		if hud:Inspect().Ready then
			break
		end
		task.wait()
	end
	return { Hud = hud, Host = host, Root = root, Me = me, Events = folder:FindFirstChild("Events") :: BindableEvent, Ui = ui, Card = gui }
end

local function frame(r: Rig)
	task.wait() -- attribute signals and preview events may be deferred
	r.Hud:Step(1 / 60)
end

local function cleanup(r: Rig)
	r.Hud:Destroy()
	r.Root:Destroy()
	r.Host:Destroy()
end

-- A gun splat by the bot that happened `ago` seconds before now (so the lock ends `lock - ago` from now); ready in 30 s,
-- the automatic respawn the grace after (no timer cover during the test). Returns the splat's server time.
local function splatAgo(r: Rig, ago: number): number
	local now = Workspace:GetServerTimeNow()
	local diedAt = now - ago
	r.Events:Fire("CombatantEliminated", {
		VictimId = 1,
		KillerId = 2,
		KillerName = "Bot",
		WeaponId = "InkSniper",
		SourceKind = "Weapon",
		ServerTime = diedAt,
	})
	r.Me:SetAttribute(ATTR.Alive, false)
	r.Me:SetAttribute(ATTR.RespawnReadyAt, now + 30)
	r.Me:SetAttribute(ATTR.RespawnAt, now + 30 + GRACE)
	frame(r)
	frame(r)
	return diedAt
end

local function lobbyOf(r: Rig): any
	local view = r.Hud:Inspect().Splatted
	local card = if view ~= nil then view.View else nil
	return if card ~= nil and card.Lobby ~= nil then card.Lobby else {}
end

local function sent(r: Rig): number
	return r.Hud:Inspect().Lobby.Sent
end

-- Steps frames until the server clock passes `at` (the card reads the server clock), then two more.
local function waitUntil(r: Rig, at: number)
	local guard = os.clock()
	while Workspace:GetServerTimeNow() < at and os.clock() - guard < 10 do
		frame(r)
	end
	frame(r)
	frame(r)
end

return function(t: TestKit.Context)
	t.describe("the death screen's LOBBY across the leave lock, the respawn loadout open (round 6 item 0)", function()
		t.it("L / pad Y (PressDeathLobby): IN COMBAT inside the lock, nothing sent; the first press after it sends the one request", function()
			local lock = expectedLock()
			if lock == nil then
				return -- this place gives no lock (a match server, the policy off): Hud/DeathLeave's lit case covers it
			end
			local r = rig()
			t.expect(r).never.toBeNil()
			if r == nil then
				return
			end
			local ok, problem = pcall(function()
				local diedAt = splatAgo(r, lock - 1.5) -- the lock ends 1.5 s from now
				r.Ui:Show(EQUIP) -- the loadout opens over the death screen (EquipController opens it 0.55 s in)
				frame(r)
				t.expect(r.Hud:Inspect().HudAllowed).toBe(true)
				t.expect(r.Hud:Inspect().Splatted.Showing).toBe(true)
				t.expect(lobbyOf(r).State).toBe("Locked")
				t.expect(r.Hud:PressDeathLobby()).toBe(true) -- the card takes it
				frame(r)
				t.expect(sent(r)).toBe(0)
				t.expect(lobbyOf(r).State).toBe("Refused")
				t.expect(string.upper(tostring(lobbyOf(r).Key))).toBe("IN COMBAT")
				waitUntil(r, diedAt + lock + 0.05) -- the lock runs out with the loadout still open
				t.expect(r.Ui:IsShown(EQUIP)).toBe(true)
				t.expect(r.Hud:PressDeathLobby()).toBe(true)
				t.expect(sent(r)).toBe(1)
				t.expect(r.Hud:Inspect().Lobby.Stage).toBe("Sending")
				frame(r)
				t.expect(lobbyOf(r).State).toBe("Leaving")
				t.expect(r.Hud:PressDeathLobby()).toBe(true) -- one press = one request
				frame(r)
				t.expect(sent(r)).toBe(1)
			end)
			cleanup(r)
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("the card's LOBBY click: IN COMBAT inside the lock, nothing sent; after it one click sends the one request", function()
			local lock = expectedLock()
			if lock == nil then
				return
			end
			local r = rig()
			t.expect(r).never.toBeNil()
			if r == nil then
				return
			end
			local ok, problem = pcall(function()
				local diedAt = splatAgo(r, lock - 1.2)
				r.Ui:Show(EQUIP)
				local button = Ui.find(r.Card, "Screen.Board.SplatCard.LobbyButton")
				t.expect(button ~= nil and button:IsA("GuiButton")).toBe(true)
				Ui.Fx.Activate(button :: GuiButton)
				task.wait()
				frame(r)
				t.expect(sent(r)).toBe(0)
				t.expect(lobbyOf(r).State).toBe("Refused")
				waitUntil(r, diedAt + lock + 0.05)
				Ui.Fx.Activate(button :: GuiButton)
				task.wait()
				frame(r)
				t.expect(sent(r)).toBe(1)
				t.expect(lobbyOf(r).State).toBe("Leaving")
				Ui.Fx.Activate(button :: GuiButton)
				task.wait()
				frame(r)
				t.expect(sent(r)).toBe(1)
			end)
			cleanup(r)
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end
]==], [==[--!strict
-- Audit/Hud/LeaveTiming (2026-11-14, round 6 item 0: the user's mid-round leave, "Yes, fix it"; ROUND6.md) — the death
-- screen's LOBBY across the round's leave lock, with the respawn loadout (EquipController's EquipScreen, a Popup over the
-- death card) open. The window between the lock's end (5 s) and the automatic respawn (FFA 3 + 5 = 8 s, TDM 5.5 + 5 =
-- 10.5 s; its cover starts just before) is short, so SplattedScreenV2.LeaveQueue (default on) QUEUES a press made inside
-- the lock: LOBBY keeps its look, its key line counts "LEAVING IN n", and the one request goes out by itself right after
-- the lock; a second press cancels it, SPAWN respawns and cancels it, a press while a respawn is under way plays the
-- error cue, and a server "InCombat" (a match server's lock the card cannot see) queues ONE retry for the round's lock
-- end. LeaveQueue off = before 11-14 (IN COMBAT, nothing kept; pinned). SplattedScreenV2.LobbyBack (default on): a player
-- held dead past the automatic respawn gets LOBBY back once the timer's cover gives up. MatchHud on a preview source over a
-- fake UiScreens holding detached copies of the DeathScreenFinal template and an empty EquipScreen; the place is only read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local Bindings = require(MatchHudFolder.Bindings)
local MatchHud = require(MatchHudFolder)
local Ui = require(MatchHudFolder.Ui)
local RespawnFlow = require(MatchHudFolder.RespawnFlow)
local CardV2 = require(MatchHudFolder.Screens.SplattedScreenV2) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes
local SCREENS = Keys.UiScreens
local EQUIP = (SCREENS :: any).EquipScreen or "EquipScreen"
-- the automatic respawn after a splat: (ready, respawn) s, RespawnService's Delay + PlayerConfig AutoGrace
local MODES = { { Name = "FFA", Ready = 3, Respawn = 8 }, { Name = "TDM", Ready = 5.5, Respawn = 10.5 } }

-- DeathScreenFinal: the live template (gui Spawn = "Final"), else the parked draft.
local function final(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("SplattedScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Spawn") == "Final" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("SplattedScreen_Final") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

-- The round's leave lock as MatchHud reads it; nil when this place gives none (a match server, the policy off).
local function expectedLock(): number?
	local value = ReplicatedStorage:GetAttribute("QuitCombatLock")
	local lock = if type(value) == "number" and value == value and value >= 0 then value else 5
	if MatchHud.isMatchServer() or lock <= 0 then
		return nil
	end
	return lock
end

-- A UiScreens stand-in over the given detached screens; `shown` records what is up.
local function fakeUi(guis: { [string]: ScreenGui }, shown: { [string]: boolean }): any
	return {
		Ready = Signal.new(),
		Bound = Signal.new(),
		WaitFor = function(_self: any, name: string, _timeout: number?): ScreenGui?
			return guis[name]
		end,
		Get = function(_self: any, name: string): ScreenGui?
			return guis[name]
		end,
		IsReady = function(_self: any): boolean
			return false
		end,
		IsShown = function(_self: any, name: string): boolean
			return shown[name] == true
		end,
		Show = function(_self: any, name: string, _options: any): boolean
			local gui = guis[name]
			if gui ~= nil then
				gui.Enabled = true
				shown[name] = true
			end
			return gui ~= nil
		end,
		Hide = function(_self: any, name: string, _options: any): boolean
			local gui = guis[name]
			if gui ~= nil then
				gui.Enabled = false
				shown[name] = nil
			end
			return gui ~= nil
		end,
		SetDefaultSelection = function(_self: any, _name: string, _object: any) end,
	}
end

type Rig = { Hud: any, Host: Folder, Root: Folder, Me: Folder, Events: BindableEvent, Ui: any, Card: ScreenGui }

-- The viewer (id 1, team 1) deployed in a live round ("m1", Playing) on a preview source, a bot (2) on the other team.
local function rig(): Rig?
	local template = final()
	if template == nil then
		return nil
	end
	local host = Instance.new("Folder")
	host.Name = "LeaveTimingSpec"
	local gui = ScreenCloner.CloneScreen(template, host)
	gui.Name = SCREENS.SplattedScreen
	local equip = Instance.new("ScreenGui") -- the respawn loadout's screen (what it draws is EquipController's)
	equip.Name = EQUIP
	equip.Enabled = false
	equip.Parent = host
	local root = Instance.new("Folder")
	local folder = Bindings.ensurePreviewFolder(root)
	local combatants = folder:FindFirstChild(Keys.Instances.CombatantsFolder) :: Folder
	local function record(id: number, attributes: { [string]: any }): Folder
		local entry = Instance.new("Folder")
		entry.Name = tostring(id)
		for name, value in attributes do
			entry:SetAttribute(name, value)
		end
		entry.Parent = combatants
		return entry
	end
	local me = record(1, { [ATTR.DisplayName] = "Me", [ATTR.TeamId] = 1, [ATTR.Alive] = true })
	record(2, { [ATTR.DisplayName] = "Bot", [ATTR.TeamId] = 2, [ATTR.Alive] = true })
	local player = folder:FindFirstChild("Player") :: Folder
	player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
	player:SetAttribute(Keys.PlayerAttributes.Deployed, true)
	local match = folder:FindFirstChild("Match") :: Folder
	match:SetAttribute(Keys.MatchAttributes.MatchId, "m1")
	match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
	local ui = fakeUi({ [SCREENS.SplattedScreen] = gui, [EQUIP] = equip }, {})
	local hud = MatchHud.new({
		AutoStep = false,
		Source = Bindings.preview(folder),
		UiScreens = ui,
		Input = {
			GetDevice = function(_self: any): string
				return "KeyboardMouse"
			end,
		},
	})
	for _ = 1, 60 do
		if hud:Inspect().Ready then
			break
		end
		task.wait()
	end
	return { Hud = hud, Host = host, Root = root, Me = me, Events = folder:FindFirstChild("Events") :: BindableEvent, Ui = ui, Card = gui }
end

local function frame(r: Rig)
	task.wait() -- attribute signals and preview events may be deferred
	r.Hud:Step(1 / 60)
end

local function cleanup(r: Rig)
	r.Hud:Destroy()
	r.Root:Destroy()
	r.Host:Destroy()
end

-- A splat at server time `diedAt` (a gun by the bot, or the sea), ready `ready` s and respawning `respawn` s after it
-- (RespawnService's record attributes). Returns diedAt.
local function splat(r: Rig, diedAt: number, ready: number, respawn: number, sourceKind: string?): number
	local kind = sourceKind or "Weapon"
	r.Events:Fire("CombatantEliminated", {
		VictimId = 1,
		KillerId = if kind == "Environment" then nil else 2,
		KillerName = if kind == "Environment" then nil else "Bot",
		WeaponId = if kind == "Weapon" then "InkSniper" else nil,
		SourceKind = kind,
		ServerTime = diedAt,
	})
	r.Me:SetAttribute(ATTR.Alive, false)
	r.Me:SetAttribute(ATTR.RespawnReadyAt, diedAt + ready)
	r.Me:SetAttribute(ATTR.RespawnAt, diedAt + respawn)
	frame(r)
	frame(r)
	return diedAt
end

local function lobbyOf(r: Rig): any
	local view = r.Hud:Inspect().Splatted
	local card = if view ~= nil then view.View else nil
	return if card ~= nil and card.Lobby ~= nil then card.Lobby else {}
end

local function sent(r: Rig): number
	return r.Hud:Inspect().Lobby.Sent
end

-- Steps frames until the server clock passes `at` (the card reads the server clock), then two more.
local function waitUntil(r: Rig, at: number)
	local guard = os.clock()
	while Workspace:GetServerTimeNow() < at and os.clock() - guard < 15 do
		frame(r)
	end
	frame(r)
	frame(r)
end

-- MatchService's answer to RequestLeaveMatch (Notify LeftMatch).
local function reply(r: Rig, ok: boolean, reason: string?)
	r.Events:Fire("Notify", { Kind = "LeftMatch", Data = { MatchId = "m1", Ok = ok, Reason = reason } })
	frame(r)
end

-- `body` with the card's switches set (restored after) and the UI cues recorded in `played`.
local function with(queue: boolean, back: boolean, body: (played: { string }) -> ())
	local wasQueue, wasBack, wasPlay = CardV2.LeaveQueue, CardV2.LobbyBack, Ui.Fx.PlaySound
	local played: { string } = {}
	CardV2.LeaveQueue, CardV2.LobbyBack = queue, back
	Ui.Fx.PlaySound = function(cue: any)
		table.insert(played, tostring(cue))
	end
	local ok, err = pcall(body, played)
	CardV2.LeaveQueue, CardV2.LobbyBack, Ui.Fx.PlaySound = wasQueue, wasBack, wasPlay
	if not ok then
		error(err, 0)
	end
end

local function count(list: { string }, value: string): number
	local n = 0
	for _, entry in list do
		if entry == value then
			n += 1
		end
	end
	return n
end

return function(t: TestKit.Context)
	t.describe("the death screen's LOBBY across the leave lock, the respawn loadout open (round 6 item 0)", function()
		t.it("the defaults: LeaveQueue and LobbyBack on (the user's \"Yes, fix it\")", function()
			t.expect(CardV2.LeaveQueue).toBe(true)
			t.expect(CardV2.LobbyBack).toBe(true)
		end)

		t.it("LeaveQueue off (before 11-14): IN COMBAT inside the lock, nothing sent; the first press after it sends the one request", function()
			local lock = expectedLock()
			if lock == nil then
				return -- this place gives no lock (a match server, the policy off): Hud/DeathLeave's lit case covers it
			end
			with(false, true, function()
				local r = rig() :: Rig
				t.expect(r).never.toBeNil()
				local ok, problem = pcall(function()
					local diedAt = splat(r, Workspace:GetServerTimeNow() - (lock - 1.5), 30, 30 + 5) -- the lock ends 1.5 s from now
					r.Ui:Show(EQUIP) -- the loadout opens over the death screen (EquipController opens it 0.55 s in)
					frame(r)
					t.expect(r.Hud:Inspect().HudAllowed).toBe(true)
					t.expect(lobbyOf(r).State).toBe("Locked")
					t.expect(r.Hud:PressDeathLobby()).toBe(true)
					frame(r)
					t.expect(sent(r)).toBe(0)
					t.expect(lobbyOf(r).State).toBe("Refused")
					t.expect(string.upper(tostring(lobbyOf(r).Key))).toBe("IN COMBAT")
					waitUntil(r, diedAt + lock + 0.05)
					t.expect(r.Hud:PressDeathLobby()).toBe(true)
					t.expect(sent(r)).toBe(1)
					frame(r)
					t.expect(lobbyOf(r).State).toBe("Leaving")
					t.expect(r.Hud:PressDeathLobby()).toBe(true) -- one press = one request
					frame(r)
					t.expect(sent(r)).toBe(1)
				end)
				cleanup(r)
				if not ok then
					error(problem, 0)
				end
			end)
		end)

		t.it("LeaveQueue on (FFA 8 s, TDM 10.5 s): a press at +0.5 s queues (LEAVING IN n, nothing sent); the leave goes out by itself right after the lock", function()
			local lock = expectedLock()
			if lock == nil then
				return
			end
			for _, mode in MODES do
				with(true, true, function(played: { string })
					local r = rig() :: Rig
					t.expect(r).never.toBeNil()
					local ok, problem = pcall(function()
						local diedAt = splat(r, Workspace:GetServerTimeNow() - 0.5, mode.Ready, mode.Respawn)
						r.Ui:Show(EQUIP)
						frame(r)
						t.expect(r.Hud:PressDeathLobby()).toBe(true) -- L / pad Y (the click is the same TryLeave)
						frame(r)
						t.expect(mode.Name .. " sent " .. sent(r)).toBe(mode.Name .. " sent 0")
						t.expect(lobbyOf(r).Queued).toBe(true)
						t.expect(lobbyOf(r).State).toBe("Locked")
						t.expect(string.match(tostring(lobbyOf(r).Key), "^LEAVING IN %d$") ~= nil).toBe(true)
						t.expect(count(played, "UiConfirm")).toBe(1)
						waitUntil(r, diedAt + lock - 0.2) -- just before the lock ends: still queued
						t.expect(sent(r)).toBe(0)
						waitUntil(r, diedAt + lock + CardV2.QueueMargin + 0.1) -- right after it: sent by itself
						t.expect(mode.Name .. " sent " .. sent(r)).toBe(mode.Name .. " sent 1")
						t.expect(lobbyOf(r).State).toBe("Leaving")
						t.expect(lobbyOf(r).Queued).toBe(false)
						t.expect(Workspace:GetServerTimeNow() < diedAt + mode.Respawn - 1).toBe(true) -- well before the respawn
					end)
					cleanup(r)
					if not ok then
						error(problem, 0)
					end
				end)
			end
		end)

		t.it("a second press cancels the queued leave; SPAWN respawns and cancels it; nothing is sent after the lock", function()
			local lock = expectedLock()
			if lock == nil then
				return
			end
			with(true, true, function(played: { string })
				local r = rig() :: Rig
				t.expect(r).never.toBeNil()
				local ok, problem = pcall(function()
					local now = Workspace:GetServerTimeNow()
					local diedAt = splat(r, now - (lock - 1.2), lock - 1.3, 30) -- RESPAWN NOW ready, the lock ends in 1.2 s
					for _ = 1, 3 do
						frame(r)
					end
					t.expect(r.Hud:PressDeathLobby()).toBe(true)
					t.expect(lobbyOf(r).Queued).toBe(true)
					t.expect(r.Hud:PressDeathLobby()).toBe(true) -- the second press
					frame(r)
					t.expect(lobbyOf(r).Queued).toBe(false)
					t.expect(count(played, "UiBack")).toBe(1)
					t.expect(r.Hud:PressDeathLobby()).toBe(true) -- queued again
					t.expect(lobbyOf(r).Queued).toBe(true)
					t.expect(r.Hud:TryRespawnNow()).toBe(true) -- SPAWN wins
					frame(r)
					t.expect(lobbyOf(r).Queued).toBe(false)
					waitUntil(r, diedAt + lock + CardV2.QueueMargin + 0.2)
					t.expect(sent(r)).toBe(0)
				end)
				cleanup(r)
				if not ok then
					error(problem, 0)
				end
			end)
		end)

		t.it("a press while the respawn's cover is up is refused with the error cue, not silently", function()
			with(true, true, function(played: { string })
				local r = rig() :: Rig
				t.expect(r).never.toBeNil()
				local ok, problem = pcall(function()
					local now = Workspace:GetServerTimeNow()
					splat(r, now - 20, -15, 20.1) -- the lock long over, the automatic respawn due now
					for _ = 1, 30 do
						frame(r)
					end
					t.expect(r.Hud:Inspect().Respawn.Phase).toBe("Covered") -- the timer's cover (no splatter on a preview)
					t.expect(lobbyOf(r).State).toBe("Gone")
					local before = count(played, "UiError")
					t.expect(r.Hud:PressDeathLobby()).toBe(true)
					t.expect(count(played, "UiError")).toBe(before + 1)
					t.expect(sent(r)).toBe(0)
				end)
				cleanup(r)
				if not ok then
					error(problem, 0)
				end
			end)
		end)

		t.it("a server \"InCombat\" (a lock the card cannot see) queues ONE retry for the round's lock end", function()
			with(true, true, function(_played: { string })
				local r = rig() :: Rig
				t.expect(r).never.toBeNil()
				local ok, problem = pcall(function()
					local lock = expectedLock() or 5
					local now = Workspace:GetServerTimeNow()
					-- a sea splat (no lock on the card) whose round lock, as the server counts it, ends 1.2 s from now
					local diedAt = splat(r, now - (lock - 1.2), 30, 35, "Environment")
					t.expect(lobbyOf(r).State).toBe("Lit")
					t.expect(r.Hud:PressDeathLobby()).toBe(true)
					t.expect(sent(r)).toBe(1) -- sent at once
					reply(r, false, "InCombat")
					frame(r)
					t.expect(lobbyOf(r).Queued).toBe(true) -- the one retry waits for the round's lock end
					waitUntil(r, diedAt + lock + CardV2.QueueMargin + 0.1)
					t.expect(sent(r)).toBe(2)
					reply(r, false, "InCombat")
					frame(r)
					t.expect(lobbyOf(r).Queued).toBe(false) -- no third request
					waitUntil(r, Workspace:GetServerTimeNow() + 1.3)
					t.expect(sent(r)).toBe(2)
				end)
				cleanup(r)
				if not ok then
					error(problem, 0)
				end
			end)
		end)

		t.it("held dead past the automatic respawn: when the timer cover gives up, LOBBY comes back and a press sends (LobbyBack off: it stays gone)", function()
			for _, back in { true, false } do
				with(true, back, function(_played: { string })
					local r = rig() :: Rig
					t.expect(r).never.toBeNil()
					local ok, problem = pcall(function()
						local now = Workspace:GetServerTimeNow()
						splat(r, now - 20, -15, 20.1) -- the lock long over, the automatic respawn due now; none comes
						for _ = 1, 30 do
							frame(r)
						end
						t.expect(r.Hud:Inspect().Respawn.Phase).toBe("Covered")
						t.expect(lobbyOf(r).State).toBe("Gone")
						for _ = 1, math.ceil((RespawnFlow.TimerWait + 0.3) * 60) do
							frame(r)
						end
						t.expect(r.Hud:Inspect().Respawn.Phase).toBe("Dead") -- it gave up: still splatted
						t.expect(r.Hud:PressDeathLobby()).toBe(true)
						if back then
							t.expect(sent(r)).toBe(1)
							frame(r)
							t.expect(lobbyOf(r).State).toBe("Leaving")
						else
							t.expect(lobbyOf(r).State).toBe("Gone") -- before 11-14: gone for the rest of that death
							t.expect(sent(r)).toBe(0)
						end
					end)
					cleanup(r)
					if not ok then
						error(problem, 0)
					end
				end)
			end
		end)
	end)
end
]==] },
} })
local ready = {}
for _, p in PLAN do
	if p.Inst == nil then
		return "REFUSED (nothing landed): a script is missing"
	end
	local text = p.Inst.Source
	if sum(text) ~= p.Base then
		return string.format("REFUSED (nothing landed): %s live %d, expected base %d", p.Inst:GetFullName(), sum(text), p.Base)
	end
	for i, swap in p.Swaps do
		local a, b = string.find(text, swap[1], 1, true)
		if a == nil or string.find(text, swap[1], b + 1, true) ~= nil then
			return string.format("REFUSED (nothing landed): %s swap %d not unique", p.Inst:GetFullName(), i)
		end
		text = string.sub(text, 1, a - 1) .. swap[2] .. string.sub(text, b + 1)
	end
	if sum(text) ~= p.After then
		return string.format("REFUSED (nothing landed): %s draft %d, predicted %d", p.Inst:GetFullName(), sum(text), p.After)
	end
	local fn, cerr = loadstring(text, "=" .. p.Inst.Name)
	if fn == nil then
		return "REFUSED (nothing landed): " .. p.Inst:GetFullName() .. " does not compile: " .. tostring(cerr)
	end
	table.insert(ready, { Inst = p.Inst, Text = text, P = p })
end
for _, r in ready do
	local text = r.Text
	SES:UpdateSourceAsync(r.Inst, function()
		return text
	end)
end
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR6E", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/LeaveTiming > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, filter .. (string.match(tostring(run.Report), "^[^\n]*") or "?"))
			for i, f in run.Failures do
				if i > 8 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 300))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR6E", table.concat(lines, "\n"))
end)
return string.format("SPEC v2 %d (predicted %d); runs in 0.2 s", sum(ready[1].Inst.Source), ready[1].P.After)
