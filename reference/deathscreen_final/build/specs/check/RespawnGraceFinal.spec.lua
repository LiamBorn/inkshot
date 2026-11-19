--!strict
-- Hud/RespawnGrace — (2026-10-11, user request: "it should auto respawn you when you didn't click respawn after the
-- timer reached 0 seconds and like i said after 5 seconds") the client side of the respawn grace: MatchHud's Store
-- reads the record's RespawnReadyAt; MatchHud hands it to the death screen (DeathInfo.ReadyAt), whose countdown counts
-- to it, after which RESPAWN NOW is ready and "Auto respawn in n" counts to RespawnAt; RespawnFlow's timer cover leads
-- the AUTOMATIC respawn (nothing happens at the ready time) and a RESPAWN NOW in the grace covers at the press; the
-- stage map's line while splatted; the Studio preview's Death scene. Fakes and detached screen copies only.
-- (2026-10-21, DeathScreenFinal: reference/deathscreen_final/build/specs/CHANGES.md) The MatchHud check drives the live
-- template, the DeathScreenFinal card once it is swapped in (V2's Final mode: the same count, SPAWN and Auto words). Its
-- countdown digits are bounded by the server times read around the frames instead of exact: under a loaded Studio the
-- frames' real waits took a second and the count read 4 (or 2) instead of 5.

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
local MatchHud = require(MatchHudFolder)
local Preview = require(MatchHudFolder.Preview)
local RespawnFlow = require(MatchHudFolder.RespawnFlow)
local StageMapScreen = require(MatchHudFolder.Screens.StageMapScreen)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens.ScreenCloner)

-- (ds-specs, 2026-10-21) TEMPORARY CHECK COPY (never under ServerStorage.Tests): the templates folder as this spec
-- sees it, with StarterGui.UI.Drafts.SplattedScreen_Final standing in for the live SplattedScreen (the DeathScreenFinal
-- template before its swap; a detached clone is all the spec ever drives).
local FinalCheckCloner = (function(): any
	local real = ScreenCloner :: any
	local ui = game:GetService("StarterGui"):FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local finalTemplate = if drafts ~= nil then drafts:FindFirstChild("SplattedScreen_Final") else nil
	assert(finalTemplate ~= nil, "Drafts.SplattedScreen_Final is missing")
	return setmetatable({
		FindTemplates = function(...: any): any
			local folder = real.FindTemplates(...)
			if folder == nil then
				return nil
			end
			return setmetatable({}, {
				__index = function(_self: any, key: string): any
					if key == "FindFirstChild" then
						return function(_proxy: any, name: string, recursive: boolean?): Instance?
							if name == "SplattedScreen" then
								return finalTemplate
							end
							return folder:FindFirstChild(name, recursive)
						end
					end
					local value = folder[key]
					if type(value) == "function" then
						return function(_proxy: any, ...: any): any
							return value(folder, ...)
						end
					end
					return value
				end,
			})
		end,
	}, { __index = real })
end)()

local ATTR = Keys.CombatantAttributes
local SCREENS = Keys.UiScreens
local GRACE = PlayerConfig.Respawn.RespawnNow.AutoGrace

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
	t.describe("Store", function()
		t.it("keeps the record's RespawnReadyAt next to RespawnAt", function()
			local store = Store.new()
			store:ApplyAttribute(1, ATTR.TeamId, 1)
			store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
			t.expect((store:Local() :: any).RespawnReadyAt).toBeNil()
			t.expect(store:ApplyAttribute(1, ATTR.RespawnReadyAt, 105)).toBe(true)
			t.expect(store:ApplyAttribute(1, ATTR.RespawnAt, 110)).toBe(true)
			t.expect(store:ApplyAttribute(1, ATTR.RespawnReadyAt, 105)).toBe(false) -- unchanged
			local me = store:Local() :: any
			t.expect(me.RespawnReadyAt).toBe(105)
			t.expect(me.RespawnAt).toBe(110)
			store:ApplyAttribute(1, ATTR.RespawnReadyAt, nil)
			t.expect((store:Local() :: any).RespawnReadyAt).toBeNil()
		end)
	end)

	t.describe("RespawnFlow", function()
		local function rig(): (RespawnFlow.RespawnFlow, { FakeSplatter }, { string })
			local splatters: { FakeSplatter } = {}
			local swaps: { string } = {}
			local flow = RespawnFlow.new({
				Play = function(_options: { [string]: any }): RespawnFlow.Splatter?
					local splatter = fakeSplatter()
					table.insert(splatters, splatter)
					return splatter :: any
				end,
				OnSwap = function()
					table.insert(swaps, "swap")
				end,
			})
			return flow, splatters, swaps
		end

		local function step(flow: RespawnFlow.RespawnFlow, now: number, alive: boolean, respawnAt: number?)
			flow:Step({
				Now = now,
				ServerNow = 100 + now,
				Alive = alive,
				RespawnAt = respawnAt,
				LivePhase = true,
				CharacterReady = alive,
			})
		end

		t.it("no cover at the countdown's 0: the timer's cover leads the automatic respawn, the grace later", function()
			local flow, splatters = rig()
			flow:Died(0, true)
			local respawnAt = 105 + GRACE -- ready at 105 (5 s after the splat at 100), automatic 5 s later
			step(flow, 5, false, respawnAt)
			step(flow, 5 + GRACE - RespawnFlow.CoverLead - 0.05, false, respawnAt)
			t.expect(flow:GetPhase()).toBe("Dead")
			t.expect(flow:CanRespawnNow()).toBe(true) -- the button may still start the respawn
			t.expect(#splatters).toBe(0)
			step(flow, 5 + GRACE - RespawnFlow.CoverLead, false, respawnAt)
			t.expect(flow:GetPhase()).toBe("Covering")
			t.expect(flow:Inspect().Reason).toBe("Timer")
			t.expect(#splatters).toBe(1)
		end)

		t.it("RESPAWN NOW pressed in the grace covers at the press and swaps with the respawn", function()
			local flow, splatters, swaps = rig()
			flow:Died(0, true)
			local respawnAt = 105 + GRACE
			step(flow, 6, false, respawnAt)
			t.expect(flow:Cover("RespawnNow", 6)).toBe(true)
			t.expect(#splatters).toBe(1)
			splatters[1].Covered = true
			step(flow, 6.5, false, respawnAt)
			t.expect(flow:GetPhase()).toBe("Covered")
			step(flow, 6.7, true, nil) -- the server respawned the player
			t.expect(#swaps).toBe(1)
			t.expect(flow:GetPhase()).toBe("Clearing")
		end)
	end)

	t.describe("StageMapScreen", function()
		t.it("counts to the ready time, then to the automatic respawn", function()
			t.expect(StageMapScreen.splattedLine(110, 105, 101)).toBe("Respawn in 4")
			t.expect(StageMapScreen.splattedLine(110, 105, 104.2)).toBe("Respawn in 1")
			t.expect(StageMapScreen.splattedLine(110, 105, 105)).toBe("Auto respawn in 5")
			t.expect(StageMapScreen.splattedLine(110, 105, 109.5)).toBe("Auto respawn in 1")
			t.expect(StageMapScreen.splattedLine(110, 105, 110)).toBe("Respawning...")
			-- no grace (a ready time equal to the respawn, or none): as before
			t.expect(StageMapScreen.splattedLine(105, 105, 101)).toBe("Respawn in 4")
			t.expect(StageMapScreen.splattedLine(105, nil, 101)).toBe("Respawn in 4")
			t.expect(StageMapScreen.splattedLine(105, 105, 105)).toBe("Respawning...")
			t.expect(StageMapScreen.splattedLine(nil, 105, 101)).toBeNil()
			t.expect(StageMapScreen.autoRespawnLine(0)).toBe("Respawning...")
			t.expect(StageMapScreen.autoRespawnLine(2.2)).toBe("Auto respawn in 3")
		end)
	end)

	t.describe("Preview", function()
		t.it("the Death scene counts 5 s down, then the automatic respawn AutoGrace s later", function()
			local root = Instance.new("Folder")
			local noop = function(...: any) end
			local hud = setmetatable({}, {
				__index = function(_self: any, _key: any): any
					return noop
				end,
			})
			local preview = Preview.new(hud :: any, root)
			local before = Workspace:GetServerTimeNow()
			preview:Scene("Death", nil)
			local folder = Bindings.ensurePreviewFolder(root)
			local me = (folder:FindFirstChild(Keys.Instances.CombatantsFolder) :: Folder):FindFirstChild("1") :: Folder
			t.expect(me).never.toBeNil()
			local ready = me:GetAttribute(ATTR.RespawnReadyAt) :: number
			local auto = me:GetAttribute(ATTR.RespawnAt) :: number
			t.expect(me:GetAttribute(ATTR.Alive)).toBe(false)
			t.expect(math.abs(ready - (before + 5)) < 1).toBe(true)
			t.expect(auto - ready).toBeCloseTo(GRACE, 1e-6)
			preview:Destroy()
			root:Destroy()
		end)
	end)

	t.describe("MatchHud to the death screen", function()
		-- A UiScreens stand-in holding only a detached, script-free copy of the authored death screen.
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

		t.it("the record's RespawnReadyAt drives the countdown; then Respawn Now and Auto respawn in n", function()
			local templates = FinalCheckCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local template = if templates ~= nil then templates:FindFirstChild(SCREENS.SplattedScreen) else nil
			if template == nil or not template:IsA("ScreenGui") then
				t.fail("the SplattedScreen template is missing")
				return
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(template, host)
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
			local hud = MatchHud.new({
				AutoStep = false,
				Source = Bindings.preview(folder),
				UiScreens = fakeUi({ [SCREENS.SplattedScreen] = gui }),
			})
			local ok, problem = pcall(function()
				for _ = 1, 60 do
					if hud:Inspect().Ready then
						break
					end
					task.wait()
				end
				local function frame()
					task.wait() -- attribute signals may be deferred
					hud:Step(1 / 60)
				end
				frame()
				-- splatted: ready 3 s from now, the automatic respawn the grace after that (as RespawnModel publishes)
				local now = Workspace:GetServerTimeNow()
				me:SetAttribute(ATTR.Alive, false)
				me:SetAttribute(ATTR.RespawnReadyAt, now + 3)
				me:SetAttribute(ATTR.RespawnAt, now + 3 + GRACE)
				frame()
				frame()
				local deadAt = Workspace:GetServerTimeNow()
				local dead = hud:Inspect()
				t.expect(dead.Respawn.Phase).toBe("Dead")
				local view = dead.Splatted.View
				-- (2026-10-21) The frames wait on the real clock, so under load a second may pass before the screen counts:
				-- a count lies between its value when the times were written (`high`) and its value at the check (`at`).
				local function counts(value: number?, high: number, target: number, at: number)
					t.expect(value).never.toBeNil()
					if value ~= nil then
						t.expect(value).toBeLessThanOrEqual(high)
						t.expect(value).toBeGreaterThanOrEqual(math.max(1, math.ceil(target - at)))
					end
				end
				counts(tonumber(view.Count), 3, now + 3, deadAt) -- the countdown counts to the ready time, not the automatic respawn
				t.expect(view.RespawnNow).toBe("Waiting")
				t.expect(view.AutoText).toBe("")
				-- the countdown is over (the server's times, moved back)
				local later = Workspace:GetServerTimeNow()
				me:SetAttribute(ATTR.RespawnReadyAt, later - 0.05)
				me:SetAttribute(ATTR.RespawnAt, later - 0.05 + GRACE)
				frame()
				frame()
				local readyAt = Workspace:GetServerTimeNow()
				local ready = hud:Inspect().Splatted.View
				if ready.Design == "V2" then
					-- (2026-10-17) the InkShot death screen: the corner number counts on to the automatic respawn (lime)
					-- and the button reads SPAWN (2026-10-21: the DeathScreenFinal card too)
					counts(tonumber(ready.Count), GRACE, later - 0.05 + GRACE, readyAt)
					t.expect(ready.CountPhase).toBe("Auto")
					t.expect(ready.ButtonText).toBe("SPAWN")
				else
					t.expect(ready.Count).toBe("GO")
					t.expect(ready.ButtonText).toBe("Respawn Now")
				end
				t.expect(ready.RespawnNow).toBe("Ready")
				counts(tonumber(string.match(ready.AutoText, "^Auto respawn in (%d+)$")), GRACE, later - 0.05 + GRACE, readyAt)
				t.expect(hud:Inspect().Respawn.Phase).toBe("Dead") -- nothing automatic at the countdown's 0
			end)
			hud:Destroy()
			root:Destroy()
			host:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end
