--!strict
-- Hud/DeathFlow — the viewer's death flow (Chat 40): DeathCam's target choice and fallbacks (killer, their last
-- position once lost — latched —, the splat spot) and how it takes / gives back the camera (only from Follow,
-- only while still in Spectate; a cut under the respawn cover); RespawnFlow's phases (the HUD hidden while dead,
-- the splatter cover from the timer CoverLead before RespawnAt or from RESPAWN NOW, the swap under the cover only
-- once the respawn and the new character are there, give-ups, aborts); and MatchHud's screen policy (the
-- GameplayHUDScreen / CombatTextScreen hidden while splatted; (2026-10-07) the death screen hidden while the stage map
-- is open). Fakes only: no camera, screens or Workspace.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Bindings = require(MatchHudFolder.Bindings)
local DeathCam = require(MatchHudFolder.DeathCam)
local MatchHud = require(MatchHudFolder)
local RespawnFlow = require(MatchHudFolder.RespawnFlow)
local Store = require(MatchHudFolder.Store)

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
			rig.Me:SetAttribute(ATTR.RespawnAt, workspace:GetServerTimeNow() + 5)
			frame(rig)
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
end
