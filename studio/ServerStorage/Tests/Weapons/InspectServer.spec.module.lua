--!strict
--[[
	Weapons/InspectServer (gun inspect build, stream D, 2026-10-10; reference/gun_inspect/PLAN.md §6-§7), Edit mode:
	the server side of the cosmetic gun inspect (RequestWeaponAction BeginInspect / EndInspect -> the combatant record
	attribute InspectEndsAt that other clients play the motion from).
	* InspectRules (pure, WeaponService/InspectRules): every BeginInspect refusal and their order, the spacing
	  (InspectConfig.Server.MinSpacing less the timing slack), the report category / class / severities, the gun
	  actions that end an inspect, and when a published one is over (the controls lock is covered here only: an
	  Edit-mode spec never writes the match phase).
	* WeaponService on fresh module copies (the TestRunner's FreshRequire, the RefillAmmo pattern): CharacterService's
	  GetCombatant / GetState / GetInk / GetRootPart are stood in for one fake bot combatant (a new id per test, so every
	  test starts without an inspect history) and put back afterwards. BeginInspect publishes InspectEndsAt; the shared
	  checks and the rules refuse; EndInspect, a fire request, the gun actions, a reload start, a slot switch, an equip,
	  ResetCombatant and the Heartbeat step (expiry, death, cannot fire, no character) clear it; a player's refusals are
	  reported as "Weapon.Inspect" (SecurityService.ReportViolation stood in).
	The live service (the Net validator, a real shot, a splat and a respawn, the Heartbeat) is
	Integration/InspectLive. The WeaponService part is skipped in a running game: the live services are never patched.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow) -- (2026-11-10, weapon inspect build)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local InspectRules = require(ServerScriptService.Server.Services.WeaponService.InspectRules)

local ATTR = Keys.CombatantAttributes
local STATE = CharacterState.Id
-- (2026-11-10, weapon inspect build) the InkAK's inspect: its Showcase preset's length (Style "Classic": the 3 s)
local DURATION = InspectShow.duration(InspectShow.presetFor("InkAK"))
local HOLD_MAX = InspectConfig.Showcase.Hold.Max
local MIN_SPACING = InspectConfig.Server.MinSpacing
local SLACK = WeaponData.Framework.Magazine.TimingSlack -- WeaponService's TIMING_SLACK
local AK_LOADOUT = { WeaponId = "InkAK", SubWeaponId = "", SpecialId = "" }
local STAND_INS = { "GetCombatant", "GetState", "GetInk", "GetRootPart" }
local FIRST_ID = 987300

-- Facts of an alive, armed combatant with no recent start, with `overrides`.
local function facts(overrides: { [string]: any }?): InspectRules.Facts
	local base: { [string]: any } = {
		ControlsLocked = false,
		Alive = true,
		CanFire = true,
		Reloading = false,
		Zoomed = false,
	}
	if overrides ~= nil then
		for key, value in overrides do
			base[key] = value
		end
	end
	return base :: any
end

-- SecurityService's class of a category (SuspicionModel.Classify: exact id, first matching prefix, default).
local function classOf(category: string): string
	local exact = (SecurityConfig.Categories :: any)[category]
	if exact ~= nil then
		return exact
	end
	for _, rule in SecurityConfig.Prefixes do
		if string.sub(category, 1, #rule.Prefix) == rule.Prefix then
			return rule.Class
		end
	end
	return SecurityConfig.DefaultClass
end

return function(t: TestKit.Context)
	t.describe("InspectRules", function()
		t.it("starts an inspect for an alive, armed combatant with no recent start", function()
			local ok, refusal = InspectRules.CanBegin(facts(), 100, MIN_SPACING, SLACK)
			t.expect(refusal).toBeNil()
			t.expect(ok).toBe(true)
			-- jumping or standing in enemy ink are CanFire states: nothing refuses them
			for _, state in { STATE.KidGround, STATE.KidAir, STATE.KidEnemyInk } do
				t.expect(CharacterState.GetInfo(state).CanFire).toBe(true)
			end
		end)

		t.it("refuses for each rule, the first one in Refusals order winning", function()
			t.expect(InspectRules.Refusals).toEqual({ "ControlsLocked", "Dead", "CannotFire", "Reloading", "Zoomed", "Spacing" })
			local single: { { Refusal: string, Facts: { [string]: any } } } = {
				{ Refusal = "ControlsLocked", Facts = { ControlsLocked = true } },
				{ Refusal = "Dead", Facts = { Alive = false, CanFire = false } },
				{ Refusal = "CannotFire", Facts = { CanFire = false } },
				{ Refusal = "Reloading", Facts = { Reloading = true } },
				{ Refusal = "Zoomed", Facts = { Zoomed = true } },
				{ Refusal = "Spacing", Facts = { LastStart = 99.9 } },
			}
			for _, case in single do
				local ok, refusal = InspectRules.CanBegin(facts(case.Facts), 100, MIN_SPACING, SLACK)
				t.expect(ok).toBe(false)
				t.expect(refusal).toBe(case.Refusal)
			end
			-- everything wrong at once: fixing the facts one by one walks the order
			local all: { [string]: any } = {
				ControlsLocked = true,
				Alive = false,
				CanFire = false,
				Reloading = true,
				Zoomed = true,
				LastStart = 100,
			}
			local fixes: { { Refusal: string, Field: string, Value: any } } = {
				{ Refusal = "ControlsLocked", Field = "ControlsLocked", Value = false },
				{ Refusal = "Dead", Field = "Alive", Value = true },
				{ Refusal = "CannotFire", Field = "CanFire", Value = true },
				{ Refusal = "Reloading", Field = "Reloading", Value = false },
				{ Refusal = "Zoomed", Field = "Zoomed", Value = false },
				{ Refusal = "Spacing", Field = "LastStart", Value = nil },
			}
			for _, fix in fixes do
				local ok, refusal = InspectRules.CanBegin(all :: any, 100, MIN_SPACING, SLACK)
				t.expect(ok).toBe(false)
				t.expect(refusal).toBe(fix.Refusal)
				all[fix.Field] = fix.Value
			end
			t.expect((InspectRules.CanBegin(all :: any, 100, MIN_SPACING, SLACK))).toBe(true)
		end)

		t.it("spaces starts by MinSpacing less the timing slack: a restart in the window is refused", function()
			local last = 100
			local boundary = last + MIN_SPACING - SLACK
			local function canStart(at: number): (boolean, string?)
				return InspectRules.CanBegin(facts({ LastStart = last }), at, MIN_SPACING, SLACK)
			end
			t.expect(select(2, canStart(last))).toBe("Spacing") -- the same instant
			t.expect(select(2, canStart(last + 0.1))).toBe("Spacing") -- a quick restart
			t.expect(select(2, canStart(boundary - 0.001))).toBe("Spacing")
			t.expect((canStart(boundary))).toBe(true)
			t.expect((canStart(last + MIN_SPACING))).toBe(true)
			t.expect((canStart(last + 5))).toBe(true)
			t.expect(select(2, canStart(last - 1))).toBe("Spacing") -- before the last start (a forward-dated one)
			-- without slack: exactly MinSpacing
			t.expect(select(2, InspectRules.CanBegin(facts({ LastStart = last }), last + MIN_SPACING - 0.001, MIN_SPACING, 0))).toBe("Spacing")
			t.expect((InspectRules.CanBegin(facts({ LastStart = last }), last + MIN_SPACING, MIN_SPACING, 0))).toBe(true)
		end)

		t.it("never refuses a restart the client allows: server spacing within the client's RestartSpacing", function()
			t.expect(MIN_SPACING > 0).toBe(true)
			t.expect(MIN_SPACING <= InspectConfig.RestartSpacing).toBe(true)
			t.expect(SLACK >= 0 and SLACK < MIN_SPACING).toBe(true)
			t.expect(DURATION > MIN_SPACING).toBe(true)
		end)

		t.it("reports refusals as Weapon.Inspect (Noise class): Low when the client predicts them, Info for races", function()
			t.expect(InspectRules.Category).toBe("Weapon.Inspect")
			t.expect(classOf(InspectRules.Category)).toBe("Noise")
			local expected: { [string]: string } = {
				ControlsLocked = "Info",
				Dead = "Info",
				CannotFire = "Info",
				Reloading = "Low",
				Zoomed = "Low",
				Spacing = "Low",
			}
			for _, refusal in InspectRules.Refusals do
				t.expect(InspectRules.SeverityOf(refusal)).toBe(expected[refusal])
			end
			t.expect(InspectRules.SeverityOf("SomethingElse")).toBe("Info")
			t.expect(SecurityConfig.SeverityWeights.Info).toBe(0) -- an Info report never scores
		end)

		t.it("ends an inspect on the gun actions: trigger press and release, secondary, zoom in", function()
			local ending: { string } = {}
			for name, on in InspectRules.EndingActions do
				if on then
					table.insert(ending, name)
				end
			end
			table.sort(ending)
			t.expect(ending).toEqual({ "BeginPrimary", "BeginZoom", "EndPrimary", "Secondary" })
			for _, kind in { "EndZoom", "BeginInspect", "EndInspect" } do
				t.expect(InspectRules.EndingActions[kind]).toBeNil()
			end
		end)

		t.it("is over once expired, dead, unable to fire or locked; reloading or zooming alone never end it here", function()
			t.expect(InspectRules.IsOver(10, 9.99, facts())).toBe(false)
			t.expect(InspectRules.IsOver(10, 10, facts())).toBe(true)
			t.expect(InspectRules.IsOver(10, 11, facts())).toBe(true)
			t.expect(InspectRules.IsOver(10, 5, facts({ Alive = false, CanFire = false }))).toBe(true)
			t.expect(InspectRules.IsOver(10, 5, facts({ CanFire = false }))).toBe(true)
			t.expect(InspectRules.IsOver(10, 5, facts({ ControlsLocked = true }))).toBe(true)
			t.expect(InspectRules.IsOver(10, 5, facts({ Reloading = true, Zoomed = true, LastStart = 4.9 }))).toBe(false)
		end)

		t.it("(2026-11-10) says where an inspect stands for a hold, and when a held one ends once it runs again", function()
			-- a 4.8 s inspect that ends at 104.8 began at 100
			t.expect(InspectRules.HoldAt(104.8, 100, 4.8)).toBeCloseTo(0, 1e-6)
			t.expect(InspectRules.HoldAt(104.8, 102, 4.8)).toBeCloseTo(2, 1e-6)
			t.expect(InspectRules.HoldAt(104.8, 99, 4.8)).toBe(0) -- before its start: held at the start
			t.expect(InspectRules.HoldAt(104.8, 104.8, 4.8)).toBeNil() -- over: nothing to hold
			t.expect(InspectRules.HoldAt(104.8, 110, 4.8)).toBeNil()
			t.expect(InspectRules.HoldAt(104.8, 102, 0)).toBeNil()
			t.expect(InspectRules.HoldAt(0 / 0, 102, 4.8)).toBeNil()
			t.expect(InspectRules.ResumeEndsAt(2, 200, 4.8)).toBeCloseTo(202.8, 1e-6)
			t.expect(InspectRules.ResumeEndsAt(9, 200, 4.8)).toBe(200) -- held past the end: over at once
			t.expect(InspectRules.ResumeEndsAt(-1, 200, 4.8)).toBeCloseTo(204.8, 1e-6)
			-- a held inspect never runs out by time; the rules still end it
			t.expect(InspectRules.IsOver(math.huge, 1e9, facts())).toBe(false)
			t.expect(InspectRules.IsOver(math.huge, 5, facts({ Alive = false }))).toBe(true)
		end)
	end)

	if RunService:IsRunning() then
		t.skip("WeaponService inspect (Edit mode only: the live services are never patched)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local CharacterService = (require :: any)(Services.CharacterService)
	local SecurityService = (require :: any)(Services.SecurityService)
	local WeaponService = (require :: any)(Services.WeaponService)

	local saved: { [string]: any } = {}
	local nextId = FIRST_ID
	local id = 0
	local folder: Folder? = nil
	local root: BasePart? = nil
	local state: number = STATE.KidGround
	local rooted = true
	local fakePlayer: any = nil -- a player's requests are reported to SecurityService

	local function now(): number
		return Workspace:GetServerTimeNow()
	end

	local function endsAt(): any
		return (folder :: Folder):GetAttribute(ATTR.InspectEndsAt)
	end

	local function act(kind: string, clientTime: number?, weaponId: string?): (boolean, string?)
		return WeaponService:SubmitAction(id, {
			Seq = WeaponService:GetSequence(id, "Action") + 1,
			WeaponId = weaponId or "InkAK",
			Action = kind,
			ClientTime = clientTime or now(),
		})
	end

	local function begin(clientTime: number?): (boolean, string?)
		return act("BeginInspect", clientTime)
	end

	local function reload(): (boolean, string?)
		return WeaponService:SubmitReload(id, {
			Seq = WeaponService:GetSequence(id, "Reload") + 1,
			Slot = WeaponService:GetActiveSlot(id),
			ClientTime = now(),
		})
	end

	local function switch(slot: number): (boolean, string?)
		return WeaponService:SubmitSwitchSlot(id, {
			Seq = WeaponService:GetSequence(id, "Switch") + 1,
			Slot = slot,
			ClientTime = now(),
		})
	end

	-- A well-formed fire request (`seqStep` 0 repeats the last Seq: a stale request).
	local function fire(weaponId: string, seqStep: number?): (boolean, string?)
		return WeaponService:SubmitFire(id, {
			Seq = WeaponService:GetFireSequence(id) + (seqStep or 1),
			WeaponId = weaponId,
			Origin = Vector3.zero,
			Direction = Vector3.new(0, 0, -1),
			ClientTime = now(),
		})
	end

	t.describe("WeaponService", function()
		t.beforeEach(function()
			nextId += 1
			id = nextId
			state = STATE.KidGround
			rooted = true
			fakePlayer = nil
			local record = Instance.new("Folder")
			record.Name = "InspectServerSpec"
			folder = record
			local part = Instance.new("Part")
			part.Name = "InspectServerSpecRoot"
			root = part
			local combatant: { [string]: any } = { Id = id, Name = "InspectServerSpec", Player = nil, Record = record }
			for _, name in STAND_INS do
				saved[name] = rawget(CharacterService, name)
			end
			CharacterService.GetCombatant = function(_self: any, which: number): any
				if which ~= id then
					return nil
				end
				combatant.Player = fakePlayer
				return combatant
			end
			CharacterService.GetState = function(_self: any, _which: number): any
				return state
			end
			CharacterService.GetInk = function(_self: any, _which: number): number
				return 100
			end
			CharacterService.GetRootPart = function(_self: any, _which: number): any
				return if rooted then root else nil
			end
			assert(WeaponService:Equip(id, AK_LOADOUT), "InspectServer: the fake combatant could not equip the InkAK")
		end)

		t.afterEach(function()
			for _, name in STAND_INS do
				CharacterService[name] = saved[name]
			end
			table.clear(saved)
			if folder ~= nil then
				folder:Destroy()
				folder = nil
			end
			if root ~= nil then
				root:Destroy()
				root = nil
			end
		end)

		t.it("publishes InspectEndsAt = arrival + Duration for the gun in hand; EndInspect clears it", function()
			t.expect(endsAt()).toBeNil()
			local before = now()
			local ok, reason = begin()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			local value = endsAt()
			t.expect(type(value)).toBe("number")
			t.expect(value).toBeGreaterThanOrEqual(before + DURATION)
			t.expect(value).toBeLessThanOrEqual(now() + DURATION)
			t.expect((act("EndInspect"))).toBe(true)
			t.expect(endsAt()).toBeNil()
			t.expect((act("EndInspect"))).toBe(true) -- none running: accepted, nothing changes
			t.expect(endsAt()).toBeNil()
		end)

		t.it("accepts EndInspect for any gun and any clock (it may trail a slot switch)", function()
			t.expect((begin())).toBe(true)
			t.expect((act("EndInspect", 0, "InkPistol"))).toBe(true)
			t.expect(endsAt()).toBeNil()
		end)

		t.it("restarts at most once per MinSpacing (less the slack); a restart in the window changes nothing", function()
			local start = now() - 0.9
			t.expect((begin(start))).toBe(true)
			local first = endsAt()
			local refused, why = begin(start + 0.2)
			t.expect(refused).toBe(false)
			t.expect(why).toBe("Spacing")
			t.expect(endsAt()).toBe(first)
			t.expect(select(2, begin(start + MIN_SPACING - SLACK - 0.005))).toBe("Spacing")
			local ok, reason = begin(start + MIN_SPACING - SLACK + 0.005)
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(endsAt()).toBeGreaterThanOrEqual(first)
			-- the next one is spaced from that restart
			t.expect(select(2, begin(start + MIN_SPACING - SLACK + 0.1))).toBe("Spacing")
		end)

		t.it("refuses another gun, the grenade slot, a malformed action, a bad clock and a stale Seq", function()
			t.expect(select(2, act("BeginInspect", nil, "InkPistol"))).toBe("NotEquipped")
			t.expect(select(2, act("BeginInspect", 0))).toBe("ClockSkew")
			t.expect(select(2, act("Inspect"))).toBe("Malformed")
			local stale, staleWhy = WeaponService:SubmitAction(id, {
				Seq = WeaponService:GetSequence(id, "Action"),
				WeaponId = "InkAK",
				Action = "BeginInspect",
				ClientTime = now(),
			})
			t.expect(stale).toBe(false)
			t.expect(staleWhy).toBe("Duplicate")
			t.expect(endsAt()).toBeNil()
			-- the utility slot holds the grenade, not a gun
			t.expect((switch(3))).toBe(true)
			t.expect(select(2, act("BeginInspect", nil, "InkAK"))).toBe("NotEquipped")
			t.expect(endsAt()).toBeNil()
		end)

		t.it("refuses while zoomed, reloading, dead or unable to fire (squid form, no character)", function()
			t.expect((act("BeginZoom"))).toBe(true)
			t.expect(select(2, begin())).toBe("Zoomed")
			t.expect((act("EndZoom"))).toBe(true)
			WeaponService:_SetAmmo(id, 0)
			t.expect((reload())).toBe(true)
			t.expect(WeaponService:IsReloading(id)).toBe(true)
			t.expect(select(2, begin())).toBe("Reloading")
			WeaponService:_SetAmmo(id, math.huge) -- full again: the reload is cancelled
			t.expect(WeaponService:IsReloading(id)).toBe(false)
			state = STATE.Dead
			t.expect(select(2, begin())).toBe("Dead")
			state = STATE.SquidSwimming
			t.expect(select(2, begin())).toBe("CannotFire")
			state = STATE.KidGround
			rooted = false
			t.expect(select(2, begin())).toBe("CannotFire")
			rooted = true
			t.expect(endsAt()).toBeNil()
			-- every refusal left the spacing alone: the first accepted start of this combatant
			t.expect((begin())).toBe(true)
			t.expect(endsAt()).never.toBeNil()
		end)

		t.it("ends on a fresh fire request for the gun in hand, whatever the shot checks decide", function()
			t.expect((begin())).toBe(true)
			t.expect(select(2, fire("InkPistol"))).toBe("NotEquipped") -- refused before it counts
			t.expect(endsAt()).never.toBeNil()
			t.expect(select(2, fire("InkAK", 0))).toBe("Duplicate") -- a stale request
			t.expect(endsAt()).never.toBeNil()
			state = STATE.SquidDry -- the shot itself is refused (the shooter cannot fire) ...
			t.expect(select(2, fire("InkAK"))).toBe("CannotFire")
			t.expect(endsAt()).toBeNil() -- ... the inspect still ended
		end)

		for _, kind in { "BeginPrimary", "EndPrimary", "Secondary", "BeginZoom" } do
			t.it(string.format("ends on %s for the gun in hand", kind), function()
				t.expect((begin())).toBe(true)
				act(kind)
				t.expect(endsAt()).toBeNil()
			end)
		end

		t.it("keeps playing through EndZoom, a gun action for another gun and a refused one", function()
			t.expect((begin())).toBe(true)
			t.expect((act("EndZoom"))).toBe(true) -- not zoomed: nothing changes
			t.expect(select(2, act("BeginPrimary", nil, "InkPistol"))).toBe("NotEquipped")
			t.expect(select(2, act("BeginZoom", 0))).toBe("ClockSkew")
			t.expect(endsAt()).never.toBeNil()
		end)

		t.it("ends on a reload start (a refused reload changes nothing)", function()
			t.expect((begin())).toBe(true)
			t.expect(select(2, reload())).toBe("Full")
			t.expect(endsAt()).never.toBeNil()
			WeaponService:_SetAmmo(id, 0)
			t.expect(endsAt()).never.toBeNil() -- refilling or emptying a magazine is not a gun use
			t.expect((reload())).toBe(true)
			t.expect(endsAt()).toBeNil()
		end)

		t.it("ends on a slot switch (the same slot changes nothing)", function()
			t.expect((begin())).toBe(true)
			t.expect((switch(1))).toBe(true) -- already in hand
			t.expect(endsAt()).never.toBeNil()
			t.expect((switch(2))).toBe(true)
			t.expect(endsAt()).toBeNil()
		end)

		t.it("ends on an equip and on ResetCombatant", function()
			local start = now() - 0.9
			t.expect((begin(start))).toBe(true)
			t.expect(WeaponService:Equip(id, AK_LOADOUT)).toBe(true)
			t.expect(endsAt()).toBeNil()
			t.expect((begin(start + MIN_SPACING))).toBe(true)
			WeaponService:ResetCombatant(id)
			t.expect(endsAt()).toBeNil()
		end)

		t.it("ends on the Heartbeat step once expired; jumping or enemy ink keep it playing", function()
			t.expect((begin())).toBe(true)
			local value = endsAt()
			state = STATE.KidAir
			WeaponService:_StepInspects()
			state = STATE.KidEnemyInk
			WeaponService:_StepInspects()
			state = STATE.KidGround
			WeaponService:_StepInspects(value - 0.01)
			t.expect(endsAt()).toBe(value)
			WeaponService:_StepInspects(value)
			t.expect(endsAt()).toBeNil()
		end)

		t.it("ends on the Heartbeat step when the combatant dies, cannot fire or loses its character", function()
			local start = now() - 0.95
			t.expect((begin(start))).toBe(true)
			state = STATE.Dead
			WeaponService:_StepInspects()
			t.expect(endsAt()).toBeNil()
			state = STATE.KidGround
			t.expect((begin(start + MIN_SPACING))).toBe(true)
			state = STATE.SuperJumpTravel
			WeaponService:_StepInspects()
			t.expect(endsAt()).toBeNil()
			state = STATE.KidGround
			t.expect((begin(start + 2 * MIN_SPACING))).toBe(true)
			rooted = false
			WeaponService:_StepInspects()
			t.expect(endsAt()).toBeNil()
		end)

		-- (2026-11-10, weapon inspect build) the hold: RequestWeaponAction HoldInspect / ResumeInspect -> InspectHoldAt
		local function holdAt(): any
			return (folder :: Folder):GetAttribute(ATTR.InspectHoldAt)
		end

		t.it("(2026-11-10) HoldInspect stands the inspect still (InspectHoldAt); ResumeInspect runs it again", function()
			if InspectShow.style() ~= "Showcase" then
				print("[InspectServer] Style is Classic: the hold is off")
				t.expect((begin())).toBe(true)
				t.expect((act("HoldInspect"))).toBe(true)
				t.expect(holdAt()).toBeNil()
				return
			end
			t.expect((act("HoldInspect"))).toBe(true) -- none playing: accepted, nothing changes
			t.expect(holdAt()).toBeNil()
			t.expect((begin())).toBe(true)
			local first = endsAt()
			t.expect(holdAt()).toBeNil()
			t.expect((act("HoldInspect"))).toBe(true)
			local at = holdAt()
			t.expect(type(at)).toBe("number")
			t.expect(at).toBeGreaterThanOrEqual(0)
			t.expect(at).toBeLessThan(0.5) -- it had only just begun
			t.expect(endsAt()).toBe(first) -- a hold only writes InspectHoldAt
			t.expect((act("HoldInspect"))).toBe(true) -- already held: nothing changes
			t.expect(holdAt()).toBe(at)
			WeaponService:_StepInspects(first + 1) -- held: it does not run out, however late the Heartbeat looks
			t.expect(endsAt()).toBe(first)
			t.expect(holdAt()).toBe(at)
			local before = now()
			t.expect((act("ResumeInspect", 0, "InkPistol"))).toBe(true) -- any gun, any clock (like EndInspect)
			t.expect(holdAt()).toBeNil()
			local value = endsAt()
			t.expect(value).toBeGreaterThanOrEqual(before + DURATION - at - 1e-3)
			t.expect(value).toBeLessThanOrEqual(now() + DURATION - at + 1e-3)
			t.expect((act("ResumeInspect"))).toBe(true) -- not held: nothing changes
			t.expect(endsAt()).toBe(value)
		end)

		t.it("(2026-11-10) a hold ends by itself after Hold.Max, and the rules still end a held inspect", function()
			if InspectShow.style() ~= "Showcase" then
				return
			end
			t.expect((begin())).toBe(true)
			t.expect((act("HoldInspect"))).toBe(true)
			local at = holdAt()
			local held = now()
			WeaponService:_StepInspects(held + HOLD_MAX - 0.5)
			t.expect(holdAt()).toBe(at)
			WeaponService:_StepInspects(held + HOLD_MAX + 0.05)
			t.expect(holdAt()).toBeNil()
			t.expect(endsAt()).toBeCloseTo(held + HOLD_MAX + 0.05 + DURATION - at, 0.02)
			t.expect((act("HoldInspect"))).toBe(true) -- held again, then the combatant dies: over at once
			t.expect(holdAt()).never.toBeNil()
			state = STATE.Dead
			WeaponService:_StepInspects()
			t.expect(endsAt()).toBeNil()
			t.expect(holdAt()).toBeNil()
		end)

		t.it("(2026-11-10) a restart and a gun action clear a hold", function()
			if InspectShow.style() ~= "Showcase" then
				return
			end
			local start = now() - 0.9
			t.expect((begin(start))).toBe(true)
			t.expect((act("HoldInspect"))).toBe(true)
			t.expect(holdAt()).never.toBeNil()
			t.expect((begin(start + MIN_SPACING))).toBe(true) -- a restart: from the top, running
			t.expect(holdAt()).toBeNil()
			t.expect((act("HoldInspect"))).toBe(true)
			t.expect(holdAt()).never.toBeNil()
			act("BeginPrimary")
			t.expect(endsAt()).toBeNil()
			t.expect(holdAt()).toBeNil()
		end)

		t.it("reports a player's refusals to SecurityService as Weapon.Inspect; a bot's never", function()
			if table.isfrozen(SecurityService) then
				print("[InspectServer] SecurityService is frozen: reports not observed")
				return
			end
			local reports: { { Category: string, Severity: string } } = {}
			local original = rawget(SecurityService, "ReportViolation")
			SecurityService.ReportViolation = function(_self: any, _player: any, category: string, severity: string, _detail: string?)
				table.insert(reports, { Category = category, Severity = severity })
			end
			local ok, problem = pcall(function()
				fakePlayer = { Name = "InspectServerSpecPlayer", UserId = -1 }
				t.expect((begin())).toBe(true)
				t.expect(select(2, begin())).toBe("Spacing")
				state = STATE.Dead
				t.expect(select(2, begin())).toBe("Dead")
				state = STATE.KidGround
				fakePlayer = nil -- a bot: logged at Debug, never reported
				t.expect(select(2, begin())).toBe("Spacing")
			end)
			SecurityService.ReportViolation = original
			fakePlayer = nil
			if not ok then
				error(problem, 0)
			end
			t.expect(reports).toEqual({
				{ Category = "Weapon.Inspect", Severity = "Low" },
				{ Category = "Weapon.Inspect", Severity = "Info" },
			})
		end)
	end)
end
