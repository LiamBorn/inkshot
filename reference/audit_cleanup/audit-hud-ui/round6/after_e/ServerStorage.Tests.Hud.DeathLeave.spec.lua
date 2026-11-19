--!strict
-- Hud/DeathLeave (2026-10-21, DeathScreenFinal; plan reference/deathscreen_final/PLAN.md §6.4 / §8 / §9, contract
-- reference/deathscreen_final/build/CONTRACT.md, record reference/deathscreen_final/build/specs/CHANGES.md) — MatchHud's
-- side of the death screen's LOBBY:
--   * :RequestLeave, the death screen's host.RequestLeave: the Lobby row's own request (LobbyLeave:Press with the
--     match's MatchId and phase), allowed while the death screen shows; the server's answer on the card (SetLeave),
--     held there while splatted; on a lobby server the respawn's splat wipe covers the way out (RespawnFlow "Leave",
--     D10) and the lobby swaps in under it once the player is out of the round;
--   * :PressDeathLobby, what L and pad Y / TRIANGLE press while the death screen shows its LOBBY: the card's TryLeave
--     (a locked LOBBY answers itself: IN COMBAT, nothing sent); false without a LOBBY, so L does what it did before;
--   * the key lines: KeyHints' Jump and DeathLobby texts per device (none on touch);
--   * the death info's lock fields: LobbyLockUntil (MatchHud.leaveLock: the round's lock from a gun / grenade / special
--     splat, none for the sea, an admin or on a match server) and LobbyAllowed (a match to leave).
-- MatchHud on a preview source over a fake UiScreens holding a detached, script-free copy of the DeathScreenFinal
-- template (live once swapped in, else Drafts.SplattedScreen_Final); RespawnFlow with a fake splatter. The place is only
-- read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Bindings = require(MatchHudFolder.Bindings)
local KeyHints = require(MatchHudFolder.KeyHints)
local MatchHud = require(MatchHudFolder)
local RespawnFlow = require(MatchHudFolder.RespawnFlow)
local ScreenCloner = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes
local SCREENS = Keys.UiScreens
local GRACE = PlayerConfig.Respawn.RespawnNow.AutoGrace

-- DeathScreenFinal: the live template once swapped in (gui Spawn = "Final"), else the draft.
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

-- The round's leave lock as MatchHud reads it (RotationService's QuitCombatLock attribute, else the rotation's 5 s);
-- nil when this place gives no lock (a match server, the policy off).
local function expectedLock(): number?
	local value = ReplicatedStorage:GetAttribute("QuitCombatLock")
	local lock = if type(value) == "number" and value == value and value >= 0 then value else 5
	if MatchHud.isMatchServer() or lock <= 0 then
		return nil
	end
	return lock
end

-- A UiScreens stand-in holding only a detached, script-free copy of the death screen.
local function fakeUi(guis: { [string]: ScreenGui }): any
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
		Show = function(_self: any, name: string, _options: any): boolean
			local gui = guis[name]
			if gui ~= nil then
				gui.Enabled = true
			end
			return gui ~= nil
		end,
		Hide = function(_self: any, name: string, _options: any): boolean
			local gui = guis[name]
			if gui ~= nil then
				gui.Enabled = false
			end
			return gui ~= nil
		end,
		SetDefaultSelection = function(_self: any, _name: string, _object: any) end,
	}
end

type Rig = {
	Hud: any,
	Host: Folder,
	Root: Folder,
	Me: Folder,
	Player: Folder,
	Match: Folder,
	Events: BindableEvent,
	Device: { Value: string },
}

-- The viewer (id 1, team 1) deployed in a live round ("m1", Playing) on a preview source, a bot (2) on the other team.
local function rig(): Rig?
	local template = final()
	if template == nil then
		return nil
	end
	local host = Instance.new("Folder")
	host.Name = "DeathLeaveSpec"
	local gui = ScreenCloner.CloneScreen(template, host)
	gui.Name = SCREENS.SplattedScreen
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
	local device = { Value = "KeyboardMouse" }
	local hud = MatchHud.new({
		AutoStep = false,
		Source = Bindings.preview(folder),
		UiScreens = fakeUi({ [SCREENS.SplattedScreen] = gui }),
		Input = {
			GetDevice = function(_self: any): string
				return device.Value
			end,
		},
	})
	for _ = 1, 60 do
		if hud:Inspect().Ready then
			break
		end
		task.wait()
	end
	local events = folder:FindFirstChild("Events") :: BindableEvent
	local r: Rig = { Hud = hud, Host = host, Root = root, Me = me, Player = player, Match = match, Events = events, Device = device }
	return r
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

-- The viewer is splatted now: by the bot with a gun ("Weapon"), a grenade ("Bomb"), a special, or into the sea
-- ("Environment"); ready in 30 s, the automatic respawn the grace after (far enough that a slow frame under load
-- never starts the timer's cover mid-test, lead 2026-10-21). Returns the splat's server time.
local function splat(r: Rig, sourceKind: string): number
	local now = Workspace:GetServerTimeNow()
	r.Events:Fire("CombatantEliminated", {
		VictimId = 1,
		KillerId = if sourceKind == "Environment" then nil else 2,
		KillerName = if sourceKind == "Environment" then nil else "Bot",
		WeaponId = if sourceKind == "Weapon" then "InkSniper" else nil,
		SubWeaponId = if sourceKind == "Bomb" then "InkGrenade" else nil,
		SpecialId = if sourceKind == "Special" then "TidalSlam" else nil,
		SourceKind = sourceKind,
		ServerTime = now,
	})
	r.Me:SetAttribute(ATTR.Alive, false)
	r.Me:SetAttribute(ATTR.RespawnReadyAt, now + 30)
	r.Me:SetAttribute(ATTR.RespawnAt, now + 30 + GRACE)
	frame(r)
	frame(r)
	return now
end

local function card(r: Rig): any
	local view = r.Hud:Inspect().Splatted
	return if view ~= nil then view.View else {}
end

local function lobbyOf(r: Rig): any
	return card(r).Lobby or {}
end

local function history(r: Rig, entry: string): boolean
	return table.find(r.Hud:Inspect().History, entry) ~= nil
end

-- MatchService's answer to RequestLeaveMatch (Notify LeftMatch).
local function reply(r: Rig, ok: boolean, reason: string?)
	r.Events:Fire("Notify", { Kind = "LeftMatch", Data = { MatchId = "m1", Ok = ok, Reason = reason } })
	frame(r)
end

type FakeSplatter = {
	Covered: boolean,
	Done: boolean,
	Released: number,
	IsCovered: (self: FakeSplatter) -> boolean,
	IsDone: (self: FakeSplatter) -> boolean,
	Release: (self: FakeSplatter) -> (),
}

local function fakeSplatter(): FakeSplatter
	return {
		Covered = false,
		Done = false,
		Released = 0,
		IsCovered = function(self: FakeSplatter): boolean
			return self.Covered
		end,
		IsDone = function(self: FakeSplatter): boolean
			return self.Done
		end,
		Release = function(self: FakeSplatter)
			self.Released += 1
		end,
	}
end

return function(t: TestKit.Context)
	t.describe("MatchHud death leave: pure rules", function()
		t.it("leaveLock: the round's lock from a gun / grenade / special splat (or none known yet); none for the sea, an admin, a match server or the policy off", function()
			t.expect(MatchHud.leaveLock("Weapon", 100, 5, false)).toBe(105)
			t.expect(MatchHud.leaveLock("Bomb", 100, 5, false)).toBe(105)
			t.expect(MatchHud.leaveLock("Special", 100, 5, false)).toBe(105)
			t.expect(MatchHud.leaveLock(nil, 100, 5, false)).toBe(105) -- no elimination message yet: count it as a hit
			t.expect(MatchHud.leaveLock("Weapon", 100, 3, false)).toBe(103) -- the published QuitCombatLock
			t.expect(MatchHud.leaveLock("Environment", 100, 5, false)).toBeNil() -- the sea / a kill volume: no hit
			t.expect(MatchHud.leaveLock("System", 100, 5, false)).toBeNil() -- an admin kill
			t.expect(MatchHud.leaveLock("Weapon", 100, 5, true)).toBeNil() -- a match server sets no lock
			t.expect(MatchHud.leaveLock("Weapon", 100, 0, false)).toBeNil() -- the policy is off
			t.expect(MatchHud.leaveLock("Weapon", 100, nil, false)).toBeNil()
			t.expect(type(MatchHud.isMatchServer())).toBe("boolean")
		end)

		t.it("KeyHints DeathLobby: the Lobby key on a keyboard (L unless rebound), Y / TRIANGLE on a pad, nothing on touch; the HUD's Lobby keeps no pad key", function()
			t.expect(KeyHints.text("DeathLobby", "KeyboardMouse")).toBe(KeyHints.text("Lobby", "KeyboardMouse"))
			t.expect(KeyHints.text("DeathLobby", "KeyboardMouse")).never.toBe("")
			local pad = KeyHints.text("DeathLobby", "Gamepad")
			t.expect(pad == "Y" or pad == "TRIANGLE").toBe(true)
			t.expect(KeyHints.text("DeathLobby", "Touch")).toBe("")
			t.expect(KeyHints.text("Lobby", "Gamepad")).toBe("") -- on the round HUD pad Y is the Special
		end)
	end)

	t.describe("MatchHud death leave: the card's LOBBY", function()
		t.it("the death info carries the lock: a gun splat locks LOBBY for the round's lock; a sea splat lands it lit; no match to leave hides it", function()
			local r = rig()
			t.expect(r).never.toBeNil()
			if r == nil then
				return
			end
			local ok, problem = pcall(function()
				local diedAt = splat(r, "Weapon")
				local view = card(r)
				t.expect(view.Mode).toBe("Final")
				local lock = expectedLock()
				local lobby = lobbyOf(r)
				if lock ~= nil then
					t.expect(lobby.LockedUntil).toBeCloseTo(diedAt + lock, 0.05)
					-- (lead 2026-10-21) under load the frames above can outlast the 5 s lock: Locked only while it runs
					if Workspace:GetServerTimeNow() < diedAt + lock - 0.25 then
						t.expect(lobby.State).toBe("Locked")
					else
						t.expect(lobby.State == "Locked" or lobby.State == "Lit").toBe(true)
					end
				else
					t.expect(lobby.LockedUntil).toBeNil()
					t.expect(lobby.State).toBe("Lit")
				end
			end)
			cleanup(r)
			if not ok then
				error(problem, 0)
			end
			-- the sea: no hit, LOBBY lit at once
			local sea = rig() :: Rig
			ok, problem = pcall(function()
				splat(sea, "Environment")
				t.expect(lobbyOf(sea).LockedUntil).toBeNil()
				t.expect(lobbyOf(sea).State).toBe("Lit")
			end)
			cleanup(sea)
			if not ok then
				error(problem, 0)
			end
			-- no MatchId (nothing to leave): LobbyAllowed = false, LOBBY hidden
			local none = rig() :: Rig
			ok, problem = pcall(function()
				none.Match:SetAttribute(Keys.MatchAttributes.MatchId, nil)
				frame(none)
				splat(none, "Environment")
				t.expect(lobbyOf(none).State).toBe("Hidden")
				t.expect(none.Hud:PressDeathLobby()).toBe(false) -- no LOBBY up: L does what it did before
			end)
			cleanup(none)
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("RequestLeave while splatted: one LobbyLeave press with the match's id and phase, LEAVING... on the card, the leave's cover; not twice, not without the death screen", function()
			local r = rig()
			t.expect(r).never.toBeNil()
			if r == nil then
				return
			end
			local ok, problem = pcall(function()
				-- not splatted: no death screen, nothing to leave from
				t.expect(r.Hud:RequestLeave()).toBe(false)
				t.expect(r.Hud:Inspect().Lobby.Sent).toBe(0)
				splat(r, "Environment")
				t.expect(r.Hud:Inspect().Respawn.Phase).toBe("Dead")
				t.expect(r.Hud:RequestLeave()).toBe(true)
				local lobby = r.Hud:Inspect().Lobby
				t.expect(lobby.Stage).toBe("Sending")
				t.expect(lobby.Sent).toBe(1)
				t.expect((r.Hud :: any)._lobbyLeave.MatchId).toBe("m1")
				t.expect(history(r, "leave:send")).toBe(true)
				frame(r)
				t.expect(lobbyOf(r).State).toBe("Leaving") -- the row's label on the card (SetLeave "busy")
				t.expect(string.upper(tostring(lobbyOf(r).Text))).toBe("LEAVING...")
				if not MatchHud.isMatchServer() then
					t.expect(r.Hud:Inspect().Lobby.Leaving).toBe(true) -- D10: the splat wipe covers the way out
				end
				-- one request at a time
				t.expect(r.Hud:RequestLeave()).toBe(false)
				t.expect(r.Hud:Inspect().Lobby.Sent).toBe(1)
			end)
			cleanup(r)
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("the server's answer: a refusal shows on the card and holds while splatted (the cover clears back); Ok + out of the round swaps the lobby in under the cover", function()
			-- (2026-11-14, round 6 item 0) pins SplattedScreenV2.LeaveQueue OFF (before 11-14): the queue is Audit/Hud/LeaveTiming's
			local QueueCard = require(MatchHudFolder.Screens.SplattedScreenV2) :: any
			local wasQueue = QueueCard.LeaveQueue
			QueueCard.LeaveQueue = false
			local okQueue, problemQueue = pcall(function()
				local r = rig()
				t.expect(r).never.toBeNil()
				if r == nil then
					return
				end
				local ok, problem = pcall(function()
					splat(r, "Environment")
					t.expect(r.Hud:RequestLeave()).toBe(true)
					frame(r)
					reply(r, false, "InCombat")
					frame(r)
					frame(r)
					local lobby = r.Hud:Inspect().Lobby
					t.expect(lobby.Stage).toBe("Refused") -- not reset while the death screen shows
					t.expect(lobby.Reason).toBe("InCombat")
					t.expect(lobby.Leaving).toBe(false) -- the leave's cover cleared back to the death screen
					t.expect(r.Hud:Inspect().Respawn.Phase).toBe("Dead")
					t.expect(r.Hud:Inspect().Splatted.Showing).toBe(true)
					t.expect(lobbyOf(r).State).toBe("Refused")
					t.expect(string.upper(tostring(lobbyOf(r).Key))).toBe("IN COMBAT")
				end)
				cleanup(r)
				if not ok then
					error(problem, 0)
				end
				-- Ok, then the rotation benches the player (Deployed = false): the lobby swaps in under the leave's cover
				local out = rig() :: Rig
				ok, problem = pcall(function()
					splat(out, "Environment")
					t.expect(out.Hud:RequestLeave()).toBe(true)
					frame(out)
					reply(out, true, nil)
					t.expect(out.Hud:Inspect().Lobby.Stage).toBe("Left")
					t.expect(lobbyOf(out).State).toBe("Leaving")
					out.Player:SetAttribute(Keys.PlayerAttributes.Deployed, false)
					frame(out)
					frame(out)
					t.expect(out.Hud:Inspect().Splatted.Showing).toBe(false)
					if not MatchHud.isMatchServer() then
						t.expect(history(out, "leave:swap")).toBe(true)
					end
				end)
				cleanup(out)
				if not ok then
					error(problem, 0)
				end
			end)
			QueueCard.LeaveQueue = wasQueue
			if not okQueue then
				error(problemQueue, 0)
			end
		end)

		t.it("L / pad Y while splatted press the card's LOBBY (PressDeathLobby): locked = IN COMBAT on the card and nothing sent; lit = one request; no death screen = false", function()
			-- (2026-11-14, round 6 item 0) pins SplattedScreenV2.LeaveQueue OFF (before 11-14): the queue is Audit/Hud/LeaveTiming's
			local QueueCard = require(MatchHudFolder.Screens.SplattedScreenV2) :: any
			local wasQueue = QueueCard.LeaveQueue
			QueueCard.LeaveQueue = false
			local okQueue, problemQueue = pcall(function()
				local r = rig()
				t.expect(r).never.toBeNil()
				if r == nil then
					return
				end
				local ok, problem = pcall(function()
					t.expect(r.Hud:PressDeathLobby()).toBe(false) -- not splatted: L presses the HUD's Lobby row as before
					local diedAt = splat(r, "Weapon")
					local lock = expectedLock()
					-- (lead 2026-10-21) under load the splat's frames can outlast the 5 s lock: check the locked press only
					-- while it still runs (1 s margin for the press and its frame)
					local stillLocked = lock ~= nil and Workspace:GetServerTimeNow() < diedAt + lock - 1
					t.expect(r.Hud:PressDeathLobby()).toBe(true)
					t.expect(history(r, "leave:key")).toBe(true)
					frame(r)
					if stillLocked then
						t.expect(r.Hud:Inspect().Lobby.Sent).toBe(0) -- answered by the card: nothing sent
						t.expect(lobbyOf(r).State).toBe("Refused")
						t.expect(lobbyOf(r).Reason).toBe("InCombat")
						t.expect(string.upper(tostring(lobbyOf(r).Key))).toBe("IN COMBAT")
					elseif lock == nil then
						t.expect(r.Hud:Inspect().Lobby.Sent).toBe(1)
					else
						-- the lock ran out around the press (load): refused or sent are both right
						local sent = r.Hud:Inspect().Lobby.Sent
						t.expect(sent == 0 or sent == 1).toBe(true)
					end
				end)
				cleanup(r)
				if not ok then
					error(problem, 0)
				end
				local lit = rig() :: Rig
				ok, problem = pcall(function()
					splat(lit, "Environment")
					t.expect(lit.Hud:PressDeathLobby()).toBe(true)
					t.expect(lit.Hud:Inspect().Lobby.Sent).toBe(1)
					t.expect(lit.Hud:Inspect().Lobby.Stage).toBe("Sending")
					frame(lit)
					t.expect(lobbyOf(lit).State).toBe("Leaving")
					t.expect(lit.Hud:PressDeathLobby()).toBe(true) -- still the card's (it ignores it: a leave is out)
					t.expect(lit.Hud:Inspect().Lobby.Sent).toBe(1)
				end)
				cleanup(lit)
				if not ok then
					error(problem, 0)
				end
			end)
			QueueCard.LeaveQueue = wasQueue
			if not okQueue then
				error(problemQueue, 0)
			end
		end)

		t.it("the key lines follow the device: [SPACE] (Jump) and [L] (DeathLobby) on a keyboard, the pad's buttons on a pad, none on touch", function()
			local r = rig()
			t.expect(r).never.toBeNil()
			if r == nil then
				return
			end
			local ok, problem = pcall(function()
				splat(r, "Environment")
				local function line(key: string): string
					return if key == "" then "" else "[" .. key .. "]"
				end
				local view = card(r)
				t.expect(view.SpawnKey).toBe(line(KeyHints.text("Jump", "KeyboardMouse")))
				t.expect(lobbyOf(r).Key).toBe(line(KeyHints.text("DeathLobby", "KeyboardMouse")))
				t.expect(lobbyOf(r).Key).never.toBe("")
				r.Device.Value = "Gamepad"
				frame(r)
				t.expect(card(r).SpawnKey).toBe(line(KeyHints.text("Jump", "Gamepad")))
				t.expect(card(r).SpawnKey).never.toBe("")
				local pad = lobbyOf(r).Key
				t.expect(pad == "[Y]" or pad == "[TRIANGLE]").toBe(true)
				r.Device.Value = "Touch"
				frame(r)
				t.expect(card(r).SpawnKey).toBe("")
				t.expect(lobbyOf(r).Key).toBe("")
				r.Device.Value = "KeyboardMouse"
				frame(r)
				t.expect(lobbyOf(r).Key).toBe(line(KeyHints.text("DeathLobby", "KeyboardMouse")))
			end)
			cleanup(r)
			if not ok then
				error(problem, 0)
			end
		end)
	end)

	t.describe("RespawnFlow: the leave's cover (D10)", function()
		local function rigFlow(): (any, { FakeSplatter }, { swaps: number, leaves: number })
			local splatters: { FakeSplatter } = {}
			local counts = { swaps = 0, leaves = 0 }
			local flow = RespawnFlow.new({
				Play = function(_options: { [string]: any }): any
					local splatter = fakeSplatter()
					table.insert(splatters, splatter)
					return splatter
				end,
				OnSwap = function()
					counts.swaps += 1
				end,
				OnLeave = function()
					counts.leaves += 1
				end,
			} :: any)
			return flow, splatters, counts
		end

		-- One frame of MatchHud's facts: splatted in a live round, the automatic respawn far off (`facts` override them;
		-- NoRespawnAt = out of the round, no respawn pending).
		local function step(flow: any, now: number, facts: { [string]: any }?)
			local base: { [string]: any } = {
				Now = now,
				ServerNow = 100 + now,
				Alive = false,
				RespawnAt = 110 + GRACE,
				LivePhase = true,
				CharacterReady = false,
			}
			for key, value in facts or {} do
				base[key] = value
			end
			if base.NoRespawnAt == true then
				base.NoRespawnAt = nil
				base.RespawnAt = nil
			end
			flow:Step(base)
		end

		t.it("Cover Leave at the press; covered, the lobby swaps in (OnLeave) once out of the round, then the cover opens", function()
			local flow, splatters, counts = rigFlow()
			flow:Died(0, true)
			step(flow, 1)
			t.expect(flow:Cover("Leave", 1)).toBe(true)
			t.expect(flow:Inspect().Reason).toBe("Leave")
			t.expect(flow:IsLeaving()).toBe(true)
			t.expect(flow:LeaveHolds()).toBe(true) -- still covering: the lobby waits
			t.expect(#splatters).toBe(1)
			splatters[1].Covered = true
			step(flow, 1.6)
			t.expect(flow:GetPhase()).toBe("Covered")
			t.expect(flow:LeaveHolds()).toBe(false)
			t.expect(flow:IsLeaving()).toBe(true)
			step(flow, 2, { Left = true, LivePhase = false, NoRespawnAt = true })
			t.expect(counts.leaves).toBe(1)
			t.expect(counts.swaps).toBe(0)
			t.expect(flow:GetPhase()).toBe("Clearing")
			t.expect(splatters[1].Released).toBe(1)
			splatters[1].Done = true
			step(flow, 3, { Left = true, LivePhase = false, NoRespawnAt = true })
			t.expect(flow:GetPhase()).toBe("Idle")
			t.expect(flow:IsLeaving()).toBe(false)
		end)

		t.it("a refused leave clears back to the death screen; one whose timer respawn is due stays covered for it; none after LeaveWait gives up", function()
			local flow, splatters, counts = rigFlow()
			flow:Died(0, true)
			step(flow, 1)
			t.expect(flow:Cover("Leave", 1)).toBe(true)
			splatters[1].Covered = true
			step(flow, 1.5)
			step(flow, 2, { LeaveRefused = true })
			t.expect(flow:GetPhase()).toBe("Dead")
			t.expect(flow:IsLeaving()).toBe(false)
			t.expect(splatters[1].Released).toBe(1)
			t.expect(counts.leaves).toBe(0)
			-- refused right when the timer's respawn is due: stays covered for it (as a refused RESPAWN NOW)
			local due, dueSplatters = rigFlow()
			due:Died(0, true)
			step(due, 1)
			t.expect(due:Cover("Leave", 1)).toBe(true)
			dueSplatters[1].Covered = true
			step(due, 1.2)
			t.expect(due:GetPhase()).toBe("Covered")
			step(due, 1.3, { RespawnAt = 101.5, LeaveRefused = true }) -- the respawn is due 0.2 s from now
			t.expect(due:GetPhase()).toBe("Covered")
			t.expect(due:Inspect().Reason).toBe("Timer")
			-- no answer: give up after LeaveWait
			t.expect(RespawnFlow.giveUpAfter("Leave")).toBe(RespawnFlow.LeaveWait)
			local quiet, quietSplatters = rigFlow()
			quiet:Died(0, true)
			step(quiet, 1)
			t.expect(quiet:Cover("Leave", 1)).toBe(true)
			quietSplatters[1].Covered = true
			step(quiet, 1.2)
			step(quiet, 1.2 + RespawnFlow.LeaveWait - 0.1)
			t.expect(quiet:GetPhase()).toBe("Covered")
			step(quiet, 1.2 + RespawnFlow.LeaveWait + 0.1)
			t.expect(quiet:GetPhase()).toBe("Dead")
		end)
	end)
end
