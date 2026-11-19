--!strict
-- Audit/Hud/LeaveTiming (2026-11-14, round 6 item 0: the user's mid-round leave, "Yes, fix it"; ROUND6.md) — the death
-- screen's LOBBY across the round's leave lock, with the respawn loadout (EquipController's EquipScreen, a Popup over the
-- death card) open the whole time. Pinned: a press inside the lock is IN COMBAT on the card and sends nothing; once the
-- lock is over the first press (L / pad Y through MatchHud:PressDeathLobby, or a click on the card's LOBBY) sends the ONE
-- request and the next sends nothing more. The loadout changes nothing the LOBBY reads (playtests 2026-11-14 on studio
-- f5befaa2: under it L arrives unprocessed, pad Y reaches MatchHud's binding, HudAllowed stays true, the card shows, and
-- the leave goes out after the lock; round6/playtest/NOTES.md). MatchHud on a preview source over a fake UiScreens holding
-- detached copies of the DeathScreenFinal template and an empty EquipScreen; the place is only read. (Later on 11-14) +
-- a player held dead past the automatic respawn: SplattedScreenV2.LobbyBack brings LOBBY back once the cover gives up.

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
local RespawnFlow = require(MatchHudFolder.RespawnFlow)
local CardV2 = require(MatchHudFolder.Screens.SplattedScreenV2) :: any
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

		t.it("held dead past the automatic respawn: when the timer cover gives up, LOBBY comes back and a press sends (off: it stays gone, the press is ignored)", function()
			for _, back in { true, false } do
				local was = CardV2.LobbyBack
				CardV2.LobbyBack = back
				local r = rig()
				t.expect(r).never.toBeNil()
				if r == nil then
					CardV2.LobbyBack = was
					return
				end
				local ok, problem = pcall(function()
					-- a gun splat whose lock is long over; the automatic respawn is due now, but none comes (the server holds the
					-- player)
					local now = Workspace:GetServerTimeNow()
					r.Events:Fire("CombatantEliminated", {
						VictimId = 1,
						KillerId = 2,
						KillerName = "Bot",
						WeaponId = "InkSniper",
						SourceKind = "Weapon",
						ServerTime = now - 20,
					})
					r.Me:SetAttribute(ATTR.Alive, false)
					r.Me:SetAttribute(ATTR.RespawnReadyAt, now - 4)
					r.Me:SetAttribute(ATTR.RespawnAt, now + 0.1)
					for _ = 1, 30 do
						frame(r)
					end
					t.expect(r.Hud:Inspect().Respawn.Phase).toBe("Covered") -- the timer's cover (no splatter on a preview source)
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
						t.expect(sent(r)).toBe(0) -- and the press ignored
					end
				end)
				cleanup(r)
				CardV2.LobbyBack = was
				if not ok then
					error(problem, 0)
				end
			end
			t.expect(CardV2.LobbyBack).toBe(true) -- the default: on (the user's "fix it")
		end)
	end)
end
