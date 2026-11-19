--!strict
-- Hud/DeathFlow — the viewer's death flow (Chat 40): DeathCam's target choice and fallbacks (killer, their last
-- position once lost — latched —, the splat spot) and how it takes / gives back the camera (only from Follow,
-- only while still in Spectate; a cut under the respawn cover); RespawnFlow's phases (the HUD hidden while dead,
-- the splatter cover from the timer CoverLead before RespawnAt or from RESPAWN NOW, the swap under the cover only
-- once the respawn and the new character are there, give-ups, aborts); and MatchHud's screen policy (the
-- GameplayHUDScreen / CombatTextScreen hidden while splatted; (2026-10-07) the death screen hidden while the stage map
-- is open). Fakes only: no camera, screens or Workspace.
-- (2026-10-08) A slow client boot bound the designer screens after the death screen's 40 s wait ran out, and the
-- death screen stayed off for the session: MatchHud now binds such a screen when UiScreens has it (Bound / Ready),
-- keeps the other screens' order, and a death screen bound during a splat shows that death (a fake UiScreens
-- over detached, script-free copies of the authored screens).
-- (2026-10-21, DeathScreenFinal: reference/deathscreen_final/build/specs/CHANGES.md) The late-binding checks run on the
-- live template, the DeathScreenFinal card once it is swapped in (it keeps a SplatCard); the preview splat's automatic
-- respawn moved far off so a slow frame can't start the timer's cover before the check.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Bindings = require(MatchHudFolder.Bindings)
local DeathCam = require(MatchHudFolder.DeathCam)
local MatchHud = require(MatchHudFolder)
local RespawnFlow = require(MatchHudFolder.RespawnFlow)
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
local KILLER, ME = 5, 1
local SPOT = Vector3.new(10, 3, 10)

-- A CameraController stand-in: records SetMode / SetSpectateTarget calls.
type FakeCamera = {
	Mode: string,
	Calls: { string },
	Spot: Vector3?,
	Focus: BasePart?,
	GetMode: (self: FakeCamera) -> string,
	SetMode: (self: FakeCamera, mode: string, instant: boolean?) -> (),
	SetSpectateTarget: (self: FakeCamera, position: Vector3?, focus: BasePart?) -> (),
}

local function fakeCamera(mode: string?): FakeCamera
	local camera: FakeCamera = {
		Mode = mode or "Follow",
		Calls = {},
		Spot = nil,
		Focus = nil,
		GetMode = function(self: FakeCamera): string
			return self.Mode
		end,
		SetMode = function(self: FakeCamera, newMode: string, instant: boolean?)
			table.insert(self.Calls, "SetMode:" .. newMode .. (if instant then ":instant" else ""))
			self.Mode = newMode
		end,
		SetSpectateTarget = function(self: FakeCamera, position: Vector3?, focus: BasePart?)
			table.insert(self.Calls, "Target:" .. (if focus ~= nil then focus.Name else "nil"))
			self.Spot = position
			self.Focus = focus
		end,
	}
	return camera
end

type Entry = { Present: boolean, Alive: boolean }

local function fakeStore(entries: { [number]: Entry }): any
	return {
		Get = function(_self: any, id: number?): Entry?
			return if id ~= nil then entries[id] else nil
		end,
	}
end

-- A detached root (never parented: DeathCam only reads it).
local function root(position: Vector3): BasePart
	local part = Instance.new("Part")
	part.Name = "KillerRoot"
	part.Position = position
	return part
end

-- An InkSplatter handle stand-in.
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

type Rig = { Flow: RespawnFlow.RespawnFlow, Splatters: { FakeSplatter }, Plays: { { [string]: any } }, Swaps: number }

local function flowRig(withSplatter: boolean?): Rig
	local rig: Rig = { Flow = nil :: any, Splatters = {}, Plays = {}, Swaps = 0 }
	rig.Flow = RespawnFlow.new({
		Play = if withSplatter == false
			then nil
			else function(options: { [string]: any }): RespawnFlow.Splatter?
				table.insert(rig.Plays, options)
				local splatter = fakeSplatter()
				table.insert(rig.Splatters, splatter)
				return splatter :: any
			end,
		Color = function(): Color3
			return Color3.fromRGB(178, 240, 44)
		end,
		OnSwap = function()
			rig.Swaps += 1
		end,
	})
	return rig
end

-- One RespawnFlow frame at `now` (the server clock = 100 + now).
local function step(rig: Rig, now: number, alive: boolean, respawnAt: number?, ready: boolean?)
	rig.Flow:Step({
		Now = now,
		ServerNow = 100 + now,
		Alive = alive,
		RespawnAt = respawnAt,
		LivePhase = true,
		CharacterReady = ready == true,
	})
end

-- A store with the viewer (id 1) deployed on team 1 in a live round.
local function liveStore(): Store.Store
	local store = Store.new()
	store:ApplyAttribute(1, ATTR.TeamId, 1)
	store:ApplyAttribute(2, ATTR.TeamId, 2)
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	store:SetMatchAttribute(Keys.MatchAttributes.MatchId, "m1")
	store:SetMatchAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
	return store
end

return function(t: TestKit.Context)
	t.describe("DeathCam target", function()
		local function facts(overrides: { [string]: any }): DeathCam.TargetFacts
			local base: { [string]: any } = {
				KillerId = KILLER,
				LocalId = ME,
				KillerPresent = true,
				KillerAlive = true,
				HasRoot = true,
				Lost = false,
				Seen = false,
			}
			for key, value in overrides do
				base[key] = value
			end
			return base :: any
		end

		t.it("follows a present, alive killer with a character", function()
			t.expect(DeathCam.chooseTarget(facts({}))).toBe("Killer")
		end)

		t.it("orbits the splat spot without a killer (environment, sea) or after a self-splat", function()
			local none = facts({})
			none.KillerId = nil
			t.expect(DeathCam.chooseTarget(none)).toBe("Spot")
			t.expect(DeathCam.chooseTarget(facts({ KillerId = ME }))).toBe("Spot")
		end)

		t.it("orbits the killer's last position once they die, leave or lose their character", function()
			t.expect(DeathCam.chooseTarget(facts({ KillerAlive = false, Seen = true }))).toBe("LastSeen")
			t.expect(DeathCam.chooseTarget(facts({ KillerPresent = false, Seen = true }))).toBe("LastSeen")
			t.expect(DeathCam.chooseTarget(facts({ HasRoot = false, Seen = true }))).toBe("LastSeen")
			t.expect(DeathCam.chooseTarget(facts({ Lost = true, Seen = true }))).toBe("LastSeen") -- latched
			-- never seen (e.g. a trade: both splatted at once): the splat spot
			t.expect(DeathCam.chooseTarget(facts({ KillerAlive = false, Seen = false }))).toBe("Spot")
		end)
	end)

	t.describe("DeathCam camera", function()
		t.it("takes the camera only from Follow (the lobby / scripted cameras win)", function()
			for _, mode in { "Scripted", "Overview", "Spectate" } do
				local camera = fakeCamera(mode)
				local cam = DeathCam.new({ Camera = camera, FindRoot = function(): BasePart?
					return nil
				end })
				t.expect(cam:Start(SPOT, KILLER, ME)).toBe(false)
				t.expect(#camera.Calls).toBe(0)
				t.expect(cam:IsActive()).toBe(false)
			end
		end)

		t.it("holds on the spot, follows the killer, then orbits their last position once they die (latched)", function()
			local camera = fakeCamera()
			local killerRoot = root(Vector3.new(40, 3, -8))
			local current: BasePart? = killerRoot
			local entries: { [number]: Entry } = { [KILLER] = { Present = true, Alive = true } }
			local store = fakeStore(entries)
			local cam = DeathCam.new({ Camera = camera, FindRoot = function(id: number): BasePart?
				return if id == KILLER then current else nil
			end })
			t.expect(cam:Start(SPOT, KILLER, ME)).toBe(true)
			t.expect(camera.Calls).toEqual({ "Target:nil", "SetMode:Spectate" })
			t.expect(camera.Spot).toBe(SPOT)
			cam:Step(store, 0.1)
			t.expect(camera.Focus).toBe(killerRoot)
			t.expect(cam:Inspect().Target).toBe("Killer")
			local calls = #camera.Calls
			cam:Step(store, 0.2)
			t.expect(#camera.Calls).toBe(calls) -- nothing changed: no call
			-- the killer moves, then is splatted: orbit their last position
			killerRoot.Position = Vector3.new(44, 3, -10)
			cam:Step(store, 0.3)
			entries[KILLER].Alive = false
			cam:Step(store, 0.4)
			t.expect(cam:Inspect().Target).toBe("LastSeen")
			t.expect(camera.Focus).toBeNil()
			t.expect(camera.Spot).toBe(Vector3.new(44, 3, -10))
			-- they come back to life: the cam stays on the orbit
			entries[KILLER].Alive = true
			cam:Step(store, 0.5)
			t.expect(cam:Inspect().Target).toBe("LastSeen")
			t.expect(cam:Inspect().Lost).toBe(true)
			-- leaving works the same way
			current = nil
			cam:Step(store, 0.6)
			t.expect(cam:Inspect().Target).toBe("LastSeen")
			killerRoot:Destroy()
		end)

		t.it("a killer who left or has no character: the splat spot", function()
			local camera = fakeCamera()
			local cam = DeathCam.new({ Camera = camera, FindRoot = function(): BasePart?
				return nil
			end })
			cam:Start(SPOT, KILLER, ME)
			cam:Step(fakeStore({}), 0.1)
			t.expect(cam:Inspect().Target).toBe("Spot")
			t.expect(camera.Spot).toBe(SPOT)
			t.expect(camera.Focus).toBeNil()
		end)

		t.it("is refined by a later elimination message without restarting", function()
			local camera = fakeCamera()
			local killerRoot = root(Vector3.new(0, 3, 0))
			local cam = DeathCam.new({ Camera = camera, FindRoot = function(): BasePart?
				return killerRoot
			end })
			cam:Start(Vector3.new(1, 3, 1), nil, ME) -- the record said Alive = false first
			cam:Step(fakeStore({}), 0.1)
			t.expect(cam:Inspect().Target).toBe("Spot")
			t.expect(cam:Start(SPOT, KILLER, ME)).toBe(true) -- then the message named the killer
			cam:Step(fakeStore({ [KILLER] = { Present = true, Alive = true } }), 0.2)
			t.expect(cam:Inspect().Target).toBe("Killer")
			local modes = 0
			for _, call in camera.Calls do
				if string.sub(call, 1, 8) == "SetMode:" then
					modes += 1
				end
			end
			t.expect(modes).toBe(1) -- Spectate once
			killerRoot:Destroy()
		end)

		t.it("gives the camera back with a cut under the cover, only while it still spectates", function()
			local camera = fakeCamera()
			local cam = DeathCam.new({ Camera = camera, FindRoot = function(): BasePart?
				return nil
			end })
			cam:Start(SPOT, KILLER, ME)
			cam:Stop(true)
			t.expect(camera.Mode).toBe("Follow")
			t.expect(camera.Calls[#camera.Calls - 1]).toBe("SetMode:Follow:instant")
			t.expect(camera.Calls[#camera.Calls]).toBe("Target:nil")
			t.expect(cam:IsActive()).toBe(false)
			-- someone else took the camera meanwhile (the lobby): it is not touched
			local other = fakeCamera()
			local cam2 = DeathCam.new({ Camera = other, FindRoot = function(): BasePart?
				return nil
			end })
			cam2:Start(SPOT, KILLER, ME)
			other.Mode = "Scripted"
			cam2:Step(fakeStore({}), 0.1)
			t.expect(cam2:IsActive()).toBe(false)
			cam2:Stop(false)
			t.expect(other.Mode).toBe("Scripted")
			t.expect(other.Calls[#other.Calls]).toBe("SetMode:Spectate")
		end)
	end)

	t.describe("RespawnFlow", function()
		t.it("the timer cover is due CoverLead seconds before the respawn, while respawns run", function()
			local lead = RespawnFlow.CoverLead
			t.expect(lead).toBeGreaterThan(0)
			t.expect(RespawnFlow.timerDue(105, 104.4, lead, true)).toBe(false)
			t.expect(RespawnFlow.timerDue(105, 105 - lead, lead, true)).toBe(true)
			t.expect(RespawnFlow.timerDue(105, 106, lead, true)).toBe(true) -- overdue
			t.expect(RespawnFlow.timerDue(105, 105, lead, false)).toBe(false) -- Ended / Results
			t.expect(RespawnFlow.timerDue(nil, 105, lead, true)).toBe(false)
			t.expect(RespawnFlow.timerDue(0 / 0, 105, lead, true)).toBe(false)
		end)

		t.it("auto respawn: dead -> cover before RespawnAt -> swap under the cover once the character is there -> clear", function()
			local rig = flowRig()
			local flow = rig.Flow
			t.expect(flow:GetPhase()).toBe("Idle")
			t.expect(flow:HidesHud()).toBe(false)
			flow:Died(0, true)
			t.expect(flow:GetPhase()).toBe("Dead")
			t.expect(flow:HidesHud()).toBe(true) -- the HUD is hidden while dead
			t.expect(flow:CanRespawnNow()).toBe(true)
			local respawnAt = 105 -- 5 s after the splat at server time 100
			step(rig, 2, false, respawnAt)
			step(rig, 4.4, false, respawnAt)
			t.expect(flow:GetPhase()).toBe("Dead")
			step(rig, 5 - RespawnFlow.CoverLead, false, respawnAt)
			t.expect(flow:GetPhase()).toBe("Covering")
			t.expect(#rig.Plays).toBe(1)
			t.expect(rig.Plays[1].WaitForRelease).toBe(true)
			t.expect(typeof(rig.Plays[1].Color)).toBe("Color3")
			t.expect(flow:CanRespawnNow()).toBe(false)
			t.expect(flow:HidesHud()).toBe(true)
			local splatter = rig.Splatters[1]
			splatter.Covered = true
			step(rig, 5, false, respawnAt)
			t.expect(flow:GetPhase()).toBe("Covered")
			-- the server respawned the viewer; the new character is not in the world yet: still covered
			step(rig, 5.2, true, nil, false)
			t.expect(flow:GetPhase()).toBe("Covered")
			t.expect(rig.Swaps).toBe(0)
			step(rig, 5.3, true, nil, true)
			t.expect(rig.Swaps).toBe(1)
			t.expect(flow:GetPhase()).toBe("Clearing")
			t.expect(flow:HidesHud()).toBe(false) -- the HUD is back at once, under the cover
			t.expect(splatter.Released).toBe(1)
			step(rig, 5.5, true, nil, true)
			t.expect(flow:GetPhase()).toBe("Clearing")
			splatter.Done = true
			step(rig, 6, true, nil, true)
			t.expect(flow:GetPhase()).toBe("Idle")
			t.expect(rig.Swaps).toBe(1)
		end)

		t.it("RESPAWN NOW covers at once; the swap waits for the respawn; a refused request clears back", function()
			local rig = flowRig()
			local flow = rig.Flow
			flow:Died(0, true)
			step(rig, 2.6, false, 110) -- (a long timer: the give-up comes well before it)
			t.expect(flow:Cover("RespawnNow", 2.6)).toBe(true)
			t.expect(flow:Cover("RespawnNow", 2.6)).toBe(false) -- one cover at a time
			t.expect(flow:GetPhase()).toBe("Covering")
			rig.Splatters[1].Covered = true
			step(rig, 3.1, false, 110)
			t.expect(flow:GetPhase()).toBe("Covered")
			-- refused (no respawn): after RespawnNowWait the splats clear back to the death screen
			step(rig, 3.1 + RespawnFlow.RespawnNowWait - 0.05, false, 110)
			t.expect(flow:GetPhase()).toBe("Covered")
			step(rig, 3.1 + RespawnFlow.RespawnNowWait + 0.01, false, 110)
			t.expect(flow:GetPhase()).toBe("Dead")
			t.expect(rig.Splatters[1].Released).toBe(1)
			t.expect(flow:CanRespawnNow()).toBe(true)
			t.expect(rig.Swaps).toBe(0)
			-- the timer still covers before its respawn
			step(rig, 9.55, false, 110)
			t.expect(flow:GetPhase()).toBe("Covering")
			t.expect(#rig.Plays).toBe(2)
		end)

		t.it("a refused RESPAWN NOW stays covered when the timer's respawn is due by then", function()
			local rig = flowRig()
			local flow = rig.Flow
			flow:Died(0, true)
			flow:Cover("RespawnNow", 2.6)
			rig.Splatters[1].Covered = true
			step(rig, 3.1, false, 105)
			step(rig, 3.1 + RespawnFlow.RespawnNowWait + 0.01, false, 105) -- 0.29 s before the timer's respawn
			t.expect(flow:GetPhase()).toBe("Covered")
			t.expect(flow:Inspect().Reason).toBe("Timer")
			t.expect(rig.Splatters[1].Released).toBe(0)
			t.expect(#rig.Plays).toBe(1) -- no second splatter
			step(rig, 5.2, true, nil, true)
			t.expect(rig.Swaps).toBe(1)
		end)

		t.it("a pressed RESPAWN NOW that the server accepts swaps as soon as covered and respawned", function()
			local rig = flowRig()
			local flow = rig.Flow
			flow:Died(0, true)
			flow:Cover("RespawnNow", 2.5)
			step(rig, 2.7, true, nil, true) -- the respawn arrived before the cover was complete
			t.expect(flow:GetPhase()).toBe("Covering")
			t.expect(rig.Swaps).toBe(0) -- never before the cover
			rig.Splatters[1].Covered = true
			step(rig, 3.0, true, nil, true)
			t.expect(rig.Swaps).toBe(1)
			t.expect(flow:GetPhase()).toBe("Clearing")
		end)

		t.it("waits for the record to turn dead before a respawn counts (the message can come first)", function()
			local rig = flowRig()
			local flow = rig.Flow
			flow:Died(0, false) -- CombatantEliminated first: the record still says Alive
			step(rig, 0.05, true, nil, true)
			t.expect(flow:GetPhase()).toBe("Dead")
			step(rig, 0.1, false, 105)
			step(rig, 5.4, true, nil, true) -- respawned (no timer cover: e.g. a match reset)
			t.expect(flow:GetPhase()).toBe("Covering")
			t.expect(flow:Inspect().Reason).toBe("Respawned")
			-- a message without the record ever turning dead still ends after SpuriousWait
			local other = flowRig()
			other.Flow:Died(0, false)
			step(other, RespawnFlow.SpuriousWait - 0.1, true, nil, true)
			t.expect(other.Flow:GetPhase()).toBe("Dead")
			step(other, RespawnFlow.SpuriousWait, true, nil, true)
			t.expect(other.Flow:GetPhase()).toBe("Covering")
		end)

		t.it("without a splatter the swap happens as soon as the respawn is seen", function()
			local rig = flowRig(false)
			local flow = rig.Flow
			flow:Died(0, true)
			step(rig, 1, false, 105)
			t.expect(flow:GetPhase()).toBe("Dead")
			step(rig, 5.1, true, nil, true)
			t.expect(rig.Swaps).toBe(1)
			t.expect(flow:GetPhase()).toBe("Idle")
		end)

		t.it("swaps after CharacterWait even if the new character never shows", function()
			local rig = flowRig()
			local flow = rig.Flow
			flow:Died(0, true)
			step(rig, 4.6, false, 105)
			rig.Splatters[1].Covered = true
			step(rig, 5.1, true, nil, false)
			step(rig, 5.1 + RespawnFlow.CharacterWait - 0.05, true, nil, false)
			t.expect(rig.Swaps).toBe(0)
			step(rig, 5.1 + RespawnFlow.CharacterWait + 0.01, true, nil, false)
			t.expect(rig.Swaps).toBe(1)
		end)

		t.it("one timer cover per pending respawn; a new splat or an abort releases the splatter", function()
			local rig = flowRig()
			local flow = rig.Flow
			flow:Died(0, true)
			step(rig, 4.6, false, 105)
			rig.Splatters[1].Covered = true
			step(rig, 4.7, false, 105)
			step(rig, 4.7 + RespawnFlow.TimerWait + 0.01, false, 105) -- respawns stopped: gives up
			t.expect(flow:GetPhase()).toBe("Dead")
			step(rig, 9, false, 105)
			t.expect(#rig.Plays).toBe(1) -- not again for the same RespawnAt
			step(rig, 9.1, false, 115)
			step(rig, 14.6, false, 115)
			t.expect(#rig.Plays).toBe(2) -- a new pending respawn covers again
			flow:Died(14.7, true) -- splatted again under the cover
			t.expect(rig.Splatters[2].Released).toBe(1)
			t.expect(flow:GetPhase()).toBe("Dead")
			flow:Cover("Timer", 15)
			flow:Abort()
			t.expect(flow:GetPhase()).toBe("Idle")
			t.expect(flow:HidesHud()).toBe(false)
			t.expect(rig.Splatters[3].Released).toBe(1)
		end)
	end)

	t.describe("MatchHud death detection (preview source)", function()
		type Rig = { Hud: any, Root: Folder, Me: Folder, Match: Folder }

		local function record(parent: Instance, id: number, attributes: { [string]: any }): Folder
			local folder = Instance.new("Folder")
			folder.Name = tostring(id)
			for name, value in attributes do
				folder:SetAttribute(name, value)
			end
			folder.Parent = parent
			return folder
		end

		local function hudRig(): Rig
			local root = Instance.new("Folder")
			local folder = Bindings.ensurePreviewFolder(root)
			local combatants = folder:FindFirstChild(Keys.Instances.CombatantsFolder) :: Folder
			local me = record(combatants, 1, { [ATTR.DisplayName] = "Me", [ATTR.TeamId] = 1, [ATTR.Alive] = true })
			record(combatants, 2, { [ATTR.DisplayName] = "Bot", [ATTR.TeamId] = 2, [ATTR.Alive] = true })
			local player = folder:FindFirstChild("Player") :: Folder
			player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
			player:SetAttribute(Keys.PlayerAttributes.Deployed, true)
			local match = folder:FindFirstChild("Match") :: Folder
			match:SetAttribute(Keys.MatchAttributes.MatchId, "m1")
			match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
			local hud = MatchHud.new({ AutoStep = false, Source = Bindings.preview(folder) })
			hud:Step(1 / 60)
			return { Hud = hud, Root = root, Me = me, Match = match }
		end

		local function frame(rig: Rig)
			task.wait() -- attribute signals may be deferred
			rig.Hud:Step(1 / 60)
		end

		t.it("a splat in a live round hides the HUD until the respawn swap", function()
			local rig = hudRig()
			t.expect(rig.Hud:Inspect().HudHidden).toBe(false)
			rig.Me:SetAttribute(ATTR.Alive, false)
			-- (2026-10-21) the automatic respawn far off: a loaded Studio's frame can take seconds, and with it 5 s away
			-- the timer's cover (CoverLead before it) had already started by the check ("Covered", not "Dead")
			rig.Me:SetAttribute(ATTR.RespawnAt, workspace:GetServerTimeNow() + 30)
			frame(rig)
			frame(rig) -- (2026-10-21) as RespawnGrace: a second frame for the deferred attribute signals under load
			local dead = rig.Hud:Inspect()
			t.expect(dead.HudHidden).toBe(true)
			t.expect(dead.Respawn.Phase).toBe("Dead")
			rig.Me:SetAttribute(ATTR.RespawnAt, nil)
			rig.Me:SetAttribute(ATTR.Alive, true)
			frame(rig)
			local back = rig.Hud:Inspect()
			t.expect(back.Respawn.Phase).toBe("Idle") -- previews have no splatter: the swap is immediate
			t.expect(back.HudHidden).toBe(false)
			t.expect(table.find(back.History, "respawn")).never.toBeNil()
			rig.Hud:Destroy()
			rig.Root:Destroy()
		end)

		t.it("a reset's re-spawn outside the live phases is no splat", function()
			local rig = hudRig()
			for _, phase in { "Results", "Resetting", "Lobby" } do
				rig.Match:SetAttribute(Keys.MatchAttributes.MatchPhase, phase)
				frame(rig)
				rig.Me:SetAttribute(ATTR.Alive, false)
				frame(rig)
				t.expect(rig.Hud:Inspect().Respawn.Phase).toBe("Idle")
				t.expect(rig.Hud:Inspect().HudHidden).toBe(false)
				rig.Me:SetAttribute(ATTR.Alive, true)
				frame(rig)
			end
			rig.Match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
			frame(rig)
			rig.Me:SetAttribute(ATTR.Alive, false)
			frame(rig)
			t.expect(rig.Hud:Inspect().Respawn.Phase).toBe("Dead") -- a real splat
			-- the round ends while dead: the death flow ends with it
			rig.Match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Results")
			frame(rig)
			t.expect(rig.Hud:Inspect().Respawn.Phase).toBe("Idle")
			rig.Hud:Destroy()
			rig.Root:Destroy()
		end)
	end)

	t.describe("screen policy while splatted", function()
		t.it("hides the gameplay HUD and the combat text while the death screen is up", function()
			local store = liveStore()
			local alive = MatchHud.wanted(store, true, false, nil, nil, false)
			t.expect(alive[SCREENS.GameplayHUDScreen]).toBe(true)
			t.expect(alive[SCREENS.CombatTextScreen]).toBe(true)
			local dead = MatchHud.wanted(store, true, false, nil, nil, true)
			t.expect(dead[SCREENS.GameplayHUDScreen]).toBe(false)
			t.expect(dead[SCREENS.CombatTextScreen]).toBe(false)
			t.expect(MatchHud.hudAllowed(store, true, nil, nil)).toBe(true) -- the death screen shows
			t.expect(MatchHud.wanted(store, true, true, nil, nil, true)[SCREENS.StageMapScreen]).toBe(true)
			t.expect(MatchHud.hudAllowed(store, false, nil, nil)).toBe(false) -- a menu hides both
		end)

		t.it("(2026-10-07) hides the death screen while the stage map is open and brings it back", function()
			-- splatted, the map opens: hidden, and it stays hidden while the map is open
			local action, hidden = MatchHud.splatGate(true, false, true)
			t.expect(action).toBe("Hide")
			t.expect(hidden).toBe(true)
			action, hidden = MatchHud.splatGate(true, true, true)
			t.expect(action).toBeNil()
			t.expect(hidden).toBe(true)
			-- the map closes: it shows again
			action, hidden = MatchHud.splatGate(true, true, false)
			t.expect(action).toBe("Show")
			t.expect(hidden).toBe(false)
			-- not splatted (or respawned meanwhile): nothing to bring back
			action, hidden = MatchHud.splatGate(false, true, false)
			t.expect(action).toBeNil()
			t.expect(hidden).toBe(false)
			action, hidden = MatchHud.splatGate(false, false, true)
			t.expect(action).toBeNil()
			t.expect(hidden).toBe(false)
		end)
	end)
	t.describe("(2026-10-08) screens bound after their wait ran out (slow boot)", function()
		-- The screens MatchHud binds, in its order.
		local ORDER = {
			SCREENS.GameplayHUDScreen,
			SCREENS.CombatTextScreen,
			SCREENS.SplattedScreen,
			SCREENS.StageMapScreen,
			SCREENS.ResultsScreen,
			SCREENS.JudgingScreen,
			-- (match end build, 2026-10-09) the round-end show's screens
			SCREENS.MVPWinnerScreen,
			SCREENS.JudgingMeterScreen,
			SCREENS.Top5PlayersScreen,
			SCREENS.MapVotingScreen,
			SCREENS.LeaderboardQuestsScreen, -- (2026-10-10) the Tab leaderboard
		}

		-- A detached, script-free copy of the authored screen (as UiScreens' clone).
		local function screenCopy(name: string, host: Instance): ScreenGui?
			local folder = FinalCheckCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local found = if folder ~= nil then folder:FindFirstChild(name) else nil
			return if found ~= nil and found:IsA("ScreenGui") then ScreenCloner.CloneScreen(found, host) else nil
		end

		-- A UiScreens stand-in in the middle of a slow boot: WaitFor never yields and gives nil for a screen that is not
		-- bound yet (its deadline ran out); :Get / :IsReady / Show / Hide like UiScreens; Bound and Ready are real
		-- signals (nil = a UiScreens without that signal).
		type FakeUi = {
			Guis: { [string]: ScreenGui },
			Ready: any,
			Bound: any,
			ReadyNow: boolean,
			Waits: { string },
			Calls: { string },
			WaitFor: (self: FakeUi, name: string, timeout: number?) -> ScreenGui?,
			Get: (self: FakeUi, name: string) -> ScreenGui?,
			IsReady: (self: FakeUi) -> boolean,
			Show: (self: FakeUi, name: string, options: any) -> boolean,
			Hide: (self: FakeUi, name: string, options: any) -> boolean,
			SetDefaultSelection: (self: FakeUi, name: string, object: any) -> (),
		}

		local function fakeUi(withBound: boolean?): FakeUi
			return {
				Guis = {},
				Ready = Signal.new(),
				Bound = if withBound == false then nil else Signal.new(),
				ReadyNow = false,
				Waits = {},
				Calls = {},
				WaitFor = function(self: FakeUi, name: string, _timeout: number?): ScreenGui?
					table.insert(self.Waits, name)
					return self.Guis[name]
				end,
				Get = function(self: FakeUi, name: string): ScreenGui?
					return self.Guis[name]
				end,
				IsReady = function(self: FakeUi): boolean
					return self.ReadyNow
				end,
				Show = function(self: FakeUi, name: string, _options: any): boolean
					table.insert(self.Calls, "show:" .. name)
					local gui = self.Guis[name]
					if gui ~= nil then
						gui.Enabled = true
					end
					return gui ~= nil
				end,
				Hide = function(self: FakeUi, name: string, _options: any): boolean
					table.insert(self.Calls, "hide:" .. name)
					local gui = self.Guis[name]
					if gui ~= nil then
						gui.Enabled = false
					end
					return gui ~= nil
				end,
				SetDefaultSelection = function(_self: FakeUi, _name: string, _object: any) end,
			}
		end

		type LateRig = { Hud: any, Ui: FakeUi, Host: Folder, Root: Folder, Me: Folder, Splatted: ScreenGui }

		-- The viewer (id 1) deployed in a live round on a preview source; every screen bound but the death screen,
		-- whose copy waits in rig.Splatted.
		local function lateRig(withBound: boolean?): LateRig?
			local host = Instance.new("Folder")
			host.Name = "LateScreensSpec"
			local splatted = screenCopy(SCREENS.SplattedScreen, host)
			if splatted == nil then
				host:Destroy()
				return nil
			end
			local ui = fakeUi(withBound)
			for _, name in ORDER do
				if name ~= SCREENS.SplattedScreen then
					local gui = screenCopy(name, host)
					if gui ~= nil then
						ui.Guis[name] = gui
					end
				end
			end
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
			local hud = MatchHud.new({ AutoStep = false, Source = Bindings.preview(folder), UiScreens = ui })
			for _ = 1, 60 do
				if hud:Inspect().Ready then
					break
				end
				task.wait()
			end
			hud:Step(1 / 60)
			return { Hud = hud, Ui = ui, Host = host, Root = root, Me = me, Splatted = splatted }
		end

		local function frame(rig: LateRig)
			task.wait() -- attribute signals may be deferred
			rig.Hud:Step(1 / 60)
		end

		local function cleanup(rig: LateRig)
			rig.Hud:Destroy()
			rig.Root:Destroy()
			rig.Host:Destroy()
		end

		-- UiScreens binds the death screen now: its clone appears, then Bound fires (fire = false: only the clone).
		local function bindSplatted(rig: LateRig, fire: boolean?)
			rig.Ui.Guis[SCREENS.SplattedScreen] = rig.Splatted
			if fire ~= false and rig.Ui.Bound ~= nil then
				rig.Ui.Bound:Fire(SCREENS.SplattedScreen)
			end
		end

		local function binds(history: { string }): { string }
			local list: { string } = {}
			for _, entry in history do
				if string.sub(entry, 1, 5) == "bind:" or string.sub(entry, 1, 5) == "late:" then
					table.insert(list, entry)
				end
			end
			return list
		end

		local function splat(rig: LateRig)
			rig.Me:SetAttribute(ATTR.Alive, false)
			rig.Me:SetAttribute(ATTR.RespawnAt, workspace:GetServerTimeNow() + 5)
			frame(rig)
		end

		t.it("a death screen UiScreens had not bound yet binds when it appears; the other screens keep their order", function()
			local rig = lateRig()
			t.expect(rig).never.toBeNil()
			if rig == nil then
				return
			end
			local first = rig.Hud:Inspect()
			t.expect(first.Ready).toBe(true)
			t.expect(first.Splatted).toBeNil()
			t.expect(first.LateScreens).toEqual({ SCREENS.SplattedScreen })
			t.expect(rig.Ui.Waits).toEqual(ORDER)
			t.expect(binds(first.History)).toEqual({
				"bind:" .. SCREENS.GameplayHUDScreen,
				"bind:" .. SCREENS.CombatTextScreen,
				"late:" .. SCREENS.SplattedScreen,
				"bind:" .. SCREENS.StageMapScreen,
				"bind:" .. SCREENS.ResultsScreen,
				"bind:" .. SCREENS.JudgingScreen,
				"bind:" .. SCREENS.MVPWinnerScreen, -- (match end build)
				"bind:" .. SCREENS.JudgingMeterScreen,
				"bind:" .. SCREENS.Top5PlayersScreen,
				"bind:" .. SCREENS.MapVotingScreen,
				"bind:" .. SCREENS.LeaderboardQuestsScreen, -- (2026-10-10)
			})
			bindSplatted(rig)
			local bound = rig.Hud:Inspect()
			t.expect(bound.Splatted).never.toBeNil()
			t.expect(bound.LateScreens).toEqual({})
			t.expect(bound.History[#bound.History]).toBe("bind:" .. SCREENS.SplattedScreen)
			-- the next splat shows the death screen as on a normal boot
			splat(rig)
			local dead = rig.Hud:Inspect()
			t.expect(dead.Respawn.Phase).toBe("Dead")
			t.expect(dead.Splatted.Showing).toBe(true)
			frame(rig)
			t.expect(table.find(rig.Ui.Calls, "show:" .. SCREENS.SplattedScreen)).never.toBeNil()
			t.expect(rig.Splatted.Enabled).toBe(true)
			local card = rig.Splatted:FindFirstChild("SplatCard", true)
			t.expect(card).never.toBeNil()
			cleanup(rig)
		end)

		t.it("a death screen bound during a splat shows that death at once", function()
			local rig = lateRig()
			if rig == nil then
				t.expect(rig).never.toBeNil()
				return
			end
			splat(rig)
			local dead = rig.Hud:Inspect()
			t.expect(dead.Respawn.Phase).toBe("Dead")
			t.expect(dead.HudHidden).toBe(true)
			t.expect(dead.Splatted).toBeNil() -- nothing to show it on yet
			bindSplatted(rig)
			local caught = rig.Hud:Inspect()
			t.expect(caught.Splatted).never.toBeNil()
			t.expect(caught.Splatted.Showing).toBe(true)
			t.expect(table.find(caught.History, "death:late:?")).never.toBeNil()
			frame(rig)
			t.expect(table.find(rig.Ui.Calls, "show:" .. SCREENS.SplattedScreen)).never.toBeNil()
			t.expect(rig.Splatted.Enabled).toBe(true)
			-- the respawn takes it away as usual (previews have no splatter: the swap is immediate)
			rig.Me:SetAttribute(ATTR.RespawnAt, nil)
			rig.Me:SetAttribute(ATTR.Alive, true)
			frame(rig)
			local back = rig.Hud:Inspect()
			t.expect(back.Splatted.Showing).toBe(false)
			t.expect(back.Respawn.Phase).toBe("Idle")
			cleanup(rig)
		end)

		t.it("UiScreens.Ready binds it when no Bound came (a UiScreens without that signal)", function()
			local rig = lateRig(false)
			if rig == nil then
				t.expect(rig).never.toBeNil()
				return
			end
			bindSplatted(rig, false)
			t.expect(rig.Hud:Inspect().Splatted).toBeNil() -- not looked at before a signal
			rig.Ui.ReadyNow = true
			rig.Ui.Ready:Fire()
			local view = rig.Hud:Inspect()
			t.expect(view.Splatted).never.toBeNil()
			t.expect(view.LateScreens).toEqual({})
			cleanup(rig)
		end)

		t.it("a screen that a ready UiScreens does not have stays off; nothing binds after that or after Destroy", function()
			local rig = lateRig()
			if rig == nil then
				t.expect(rig).never.toBeNil()
				return
			end
			rig.Ui.ReadyNow = true
			rig.Ui.Ready:Fire() -- finished without the death screen
			local view = rig.Hud:Inspect()
			t.expect(view.LateScreens).toEqual({})
			t.expect(view.Splatted).toBeNil()
			bindSplatted(rig) -- (stopped listening)
			t.expect(rig.Hud:Inspect().Splatted).toBeNil()
			cleanup(rig)
			-- destroyed while a screen is late: a later Bound / Ready does nothing
			local other = lateRig()
			if other == nil then
				return
			end
			other.Hud:Destroy()
			bindSplatted(other)
			other.Ui.ReadyNow = true
			other.Ui.Ready:Fire()
			t.expect(other.Hud:Inspect().Splatted).toBeNil()
			other.Root:Destroy()
			other.Host:Destroy()
		end)
	end)
end
