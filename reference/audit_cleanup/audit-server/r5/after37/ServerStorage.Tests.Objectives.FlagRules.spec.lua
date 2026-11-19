--!strict
-- FlagRules (Shared/Objectives): the Capture the Flag state machine with hand-made participant
-- snapshots — pickup, carrier restrictions, drops, returns, captures and their events.
-- (2026-10-11) Captures with the carrier's own flag away (RequireOwnFlagHome = false, the default) and the
-- classic rule (true, the rollback) are both pinned with explicit settings, so the suite holds either way.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local FlagRules = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagRules) -- (audit 2026-11-13, round 4: shared#37) server only
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local SETTINGS = { TouchRadius = 5, TouchHeight = 8, ReturnTime = 15, PickupCooldown = 1.5 }
local HOME1 = Vector3.new(0, 0, -60) -- team 1's flag and base
local HOME2 = Vector3.new(0, 0, 60) -- team 2's flag and base
local KINDS = FlagRules.Kinds

local function newRules(requireOwnFlagHome: boolean?): FlagRules.FlagRules
	local settings: any = table.clone(SETTINGS)
	settings.RequireOwnFlagHome = requireOwnFlagHome
	local rules = FlagRules.new(settings)
	rules:AddFlag("Flag2", 2, HOME2)
	rules:AddFlag("Flag1", 1, HOME1)
	return rules
end

-- A living kid-form participant at `position` (root position).
local function kid(id: number, teamId: number, position: Vector3?): FlagRules.Participant
	return { Id = id, TeamId = teamId, Position = position, Alive = true, CanCarry = true }
end

local function kinds(events: { any }): { string }
	local list: { string } = {}
	for _, event in events do
		table.insert(list, event.Kind)
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("setup", function()
		t.it("starts every flag at home, ordered by team", function()
			local rules = newRules()
			local flags = rules:GetFlags()
			t.expect(#flags).toBe(2)
			t.expect(flags[1].ObjectiveId).toBe("Flag1")
			t.expect(flags[2].ObjectiveId).toBe("Flag2")
			t.expect(flags[1].Status).toBe("Home")
			t.expect(flags[1].Position).toBe(HOME1)
			t.expect((rules:GetFlagOfTeam(2) :: FlagRules.Flag).ObjectiveId).toBe("Flag2")
			t.expect(rules:GetFlag("Nope")).toBeNil()
		end)

		t.it("rejects bad flags and settings", function()
			local rules = newRules()
			t.expect(function()
				rules:AddFlag("Flag1", 3, HOME1)
			end).toThrow("already exists")
			t.expect(function()
				rules:AddFlag("Other", 1, HOME1)
			end).toThrow("team 1 already has a flag")
			t.expect(function()
				rules:AddFlag("", 3, HOME1)
			end).toThrow("objectiveId")
			t.expect(function()
				rules:AddFlag("X", 0, HOME1)
			end).toThrow("teamId")
			t.expect(function()
				rules:AddFlag("X", 3, nil :: any)
			end).toThrow("homePosition")
			t.expect(function()
				FlagRules.new({ TouchRadius = -1, TouchHeight = 8, ReturnTime = 15, PickupCooldown = 1 })
			end).toThrow("TouchRadius")
			t.expect(function()
				rules:Step(0 / 0, {})
			end).toThrow("now")
		end)
	end)

	t.describe("pickup", function()
		t.it("lets an enemy take a flag from its base by touching it", function()
			local rules = newRules()
			local events = rules:Step(1, { kid(7, 1, HOME2 + Vector3.new(4.9, 3, 0)) })
			t.expect(kinds(events)).toEqual({ KINDS.Taken })
			t.expect(events[1]).toEqual({
				ObjectiveId = "Flag2",
				Kind = KINDS.Taken,
				CombatantId = 7,
				TeamId = 1,
				Position = HOME2 + Vector3.new(4.9, 3, 0),
				Data = { FlagTeamId = 2, FromBase = true },
			})
			local flag = rules:GetFlag("Flag2") :: FlagRules.Flag
			t.expect(flag.Status).toBe("Carried")
			t.expect(flag.CarrierId).toBe(7)
			t.expect(rules:GetCarried(7)).toBe("Flag2")
		end)

		t.it("needs a real touch: outside the radius or height nothing happens", function()
			local rules = newRules()
			t.expect(rules:Step(1, { kid(7, 1, HOME2 + Vector3.new(5.1, 0, 0)) })).toEqual({})
			t.expect(rules:Step(2, { kid(7, 1, HOME2 + Vector3.new(0, 8.5, 0)) })).toEqual({})
			t.expect(rules:Step(3, { kid(7, 1, nil) })).toEqual({})
		end)

		t.it("never lets the owning team, the dead, squids or teamless combatants take it", function()
			local rules = newRules()
			local events = rules:Step(1, {
				kid(1, 2, HOME2), -- owner at home
				{ Id = 2, TeamId = 1, Position = HOME2, Alive = false, CanCarry = false },
				{ Id = 3, TeamId = 1, Position = HOME2, Alive = true, CanCarry = false }, -- squid
				kid(4, 0, HOME2), -- no team
			})
			t.expect(events).toEqual({})
			t.expect((rules:GetFlag("Flag2") :: FlagRules.Flag).Status).toBe("Home")
		end)

		t.it("gives the flag to the nearest toucher, then the lower id", function()
			local rules = newRules()
			local events = rules:Step(1, { kid(9, 1, HOME2 + Vector3.new(3, 0, 0)), kid(8, 1, HOME2 + Vector3.new(1, 0, 0)) })
			t.expect(events[1].CombatantId).toBe(8)
			local tie = newRules()
			local tied = tie:Step(1, { kid(9, 1, HOME2 + Vector3.new(2, 0, 0)), kid(8, 1, HOME2 + Vector3.new(-2, 0, 0)) })
			t.expect(tied[1].CombatantId).toBe(8)
		end)
	end)

	t.describe("carrying and dropping", function()
		t.it("follows the carrier while it moves in kid form", function()
			local rules = newRules()
			rules:Step(1, { kid(7, 1, HOME2) })
			local moved = Vector3.new(10, 0, 20)
			t.expect(rules:Step(2, { kid(7, 1, moved) })).toEqual({})
			t.expect((rules:GetFlag("Flag2") :: FlagRules.Flag).Position).toBe(moved)
		end)

		t.it("drops the flag where a carrier turns into a squid, with a pickup cooldown", function()
			local rules = newRules()
			rules:Step(1, { kid(7, 1, HOME2) })
			local spot = Vector3.new(4, 0, 30)
			local squid = { Id = 7, TeamId = 1, Position = spot, Alive = true, CanCarry = false }
			local events = rules:Step(2, { squid })
			t.expect(kinds(events)).toEqual({ KINDS.Dropped })
			t.expect(events[1].Data).toEqual({ FlagTeamId = 2, Reason = "Squid", ReturnAt = 17 })
			t.expect(events[1].Position).toBe(spot)
			local flag = rules:GetFlag("Flag2") :: FlagRules.Flag
			t.expect(flag.Status).toBe("Dropped")
			t.expect(flag.DroppedAt).toBe(2)
			-- Back in kid form on the flag: still cooling down, then it can take it again.
			t.expect(rules:Step(3, { kid(7, 1, spot) })).toEqual({})
			local retaken = rules:Step(3.6, { kid(7, 1, spot) })
			t.expect(kinds(retaken)).toEqual({ KINDS.Taken })
			t.expect((retaken[1].Data :: any).FromBase).toBe(false)
		end)

		t.it("drops the flag where the carrier is splatted, resting where the resolver puts it", function()
			local rules = newRules()
			rules:Step(1, { kid(7, 1, HOME2) })
			local air = Vector3.new(0, 12, 20)
			local events = rules:Step(2, { { Id = 7, TeamId = 1, Position = air, Alive = false, CanCarry = false } }, function(position: Vector3): Vector3?
				return Vector3.new(position.X, 0, position.Z)
			end)
			t.expect((events[1].Data :: any).Reason).toBe("Splatted")
			t.expect(events[1].CombatantId).toBe(7)
			t.expect(events[1].TeamId).toBe(1)
			t.expect((rules:GetFlag("Flag2") :: FlagRules.Flag).Position).toBe(Vector3.new(0, 0, 20))
		end)

		t.it("sends a flag lost in the sea straight home", function()
			local rules = newRules()
			rules:Step(1, { kid(7, 1, HOME2) })
			local events = rules:Step(2, { { Id = 7, TeamId = 1, Position = Vector3.new(0, -20, 0), Alive = false, CanCarry = false } }, function(): Vector3?
				return nil
			end)
			t.expect(kinds(events)).toEqual({ KINDS.Dropped, KINDS.Returned })
			t.expect(events[2].Data).toEqual({ FlagTeamId = 2, Reason = "Lost" })
			t.expect(events[2].CombatantId).toBeNil()
			t.expect((rules:GetFlag("Flag2") :: FlagRules.Flag).Status).toBe("Home")
		end)

		t.it("drops the flag at the last known position when the carrier leaves the match", function()
			local rules = newRules()
			rules:Step(1, { kid(7, 1, HOME2) })
			local last = Vector3.new(5, 0, 40)
			rules:Step(2, { kid(7, 1, last) })
			local events = rules:Step(3, {})
			t.expect(events[1].Kind).toBe(KINDS.Dropped)
			t.expect((events[1].Data :: any).Reason).toBe("Left")
			t.expect(events[1].Position).toBe(last)
		end)

		t.it("drops on request with the pickup cooldown; nothing to drop for a non-carrier", function()
			local rules = newRules()
			rules:Step(1, { kid(7, 1, HOME2) })
			t.expect(rules:Drop(8, nil, 2, "Request")).toEqual({})
			local events = rules:Drop(7, Vector3.new(0, 0, 50), 2, "Request")
			t.expect((events[1].Data :: any).Reason).toBe("Request")
			t.expect(rules:Step(2.5, { kid(7, 1, Vector3.new(0, 0, 50)) })).toEqual({})
			t.expect(rules:GetCarried(7)).toBeNil()
		end)
	end)

	t.describe("returns", function()
		local function droppedAt(position: Vector3): FlagRules.FlagRules
			local rules = newRules()
			rules:Step(1, { kid(7, 1, HOME2) })
			rules:Step(2, { { Id = 7, TeamId = 1, Position = position, Alive = false, CanCarry = false } })
			return rules
		end

		t.it("returns a dropped flag when its own team touches it, before an enemy can take it", function()
			local spot = Vector3.new(0, 0, 20)
			local rules = droppedAt(spot)
			local events = rules:Step(3, { kid(8, 1, spot), kid(5, 2, spot + Vector3.new(1, 0, 0)) })
			t.expect(kinds(events)).toEqual({ KINDS.Returned })
			t.expect(events[1]).toEqual({
				ObjectiveId = "Flag2",
				Kind = KINDS.Returned,
				CombatantId = 5,
				TeamId = 2,
				Position = HOME2,
				Data = { FlagTeamId = 2, Reason = "Touch" },
			})
		end)

		t.it("returns a flag by itself after the return time", function()
			local rules = droppedAt(Vector3.new(0, 0, 20))
			t.expect(rules:Step(16.9, {})).toEqual({})
			local events = rules:Step(17, {})
			t.expect(events[1].Data).toEqual({ FlagTeamId = 2, Reason = "Timeout" })
			t.expect((rules:GetFlag("Flag2") :: FlagRules.Flag).Status).toBe("Home")
		end)

		t.it("lets another enemy pick a dropped flag up", function()
			local spot = Vector3.new(0, 0, 20)
			local rules = droppedAt(spot)
			local events = rules:Step(3, { kid(9, 1, spot) })
			t.expect(events[1].Kind).toBe(KINDS.Taken)
			t.expect(events[1].Data).toEqual({ FlagTeamId = 2, FromBase = false })
		end)
	end)

	t.describe("captures", function()
		t.it("scores when the carrier reaches its own base while its own flag is home", function()
			local rules = newRules()
			rules:Step(1, { kid(7, 1, HOME2) })
			local events = rules:Step(2, { kid(7, 1, HOME1 + Vector3.new(0, 3, 0)) })
			t.expect(kinds(events)).toEqual({ KINDS.Captured })
			t.expect(events[1]).toEqual({
				ObjectiveId = "Flag2",
				Kind = KINDS.Captured,
				CombatantId = 7,
				TeamId = 1,
				Position = HOME1,
				Data = { FlagTeamId = 2 },
			})
			t.expect((rules:GetFlag("Flag2") :: FlagRules.Flag).Status).toBe("Home")
			t.expect(rules:GetCarried(7)).toBeNil()
		end)

		t.it("(2026-10-11) follows FlagConfig.RequireOwnFlagHome unless the settings say otherwise", function()
			t.expect(FlagConfig.RequireOwnFlagHome).toBe(false) -- the user's rule (true = rollback)
			t.expect(newRules():RequiresOwnFlagHome()).toBe(FlagConfig.RequireOwnFlagHome)
			t.expect(FlagRules.new():RequiresOwnFlagHome()).toBe(FlagConfig.RequireOwnFlagHome)
			t.expect(newRules(true):RequiresOwnFlagHome()).toBe(true)
			t.expect(newRules(false):RequiresOwnFlagHome()).toBe(false)
			t.expect(function()
				FlagRules.new({ TouchRadius = 5, TouchHeight = 8, ReturnTime = 15, PickupCooldown = 1, RequireOwnFlagHome = 1 :: any })
			end).toThrow("RequireOwnFlagHome")
		end)

		t.it("(2026-10-11) scores while the own flag is carried by an enemy, who keeps carrying it", function()
			local rules = newRules(false)
			rules:Step(1, { kid(7, 1, HOME2), kid(8, 2, HOME1) })
			t.expect(rules:GetCarried(7)).toBe("Flag2")
			t.expect(rules:GetCarried(8)).toBe("Flag1")
			local away = Vector3.new(0, 0, 10)
			-- just outside the stand: nothing yet
			t.expect(rules:Step(2, { kid(7, 1, HOME1 + Vector3.new(5.1, 0, 0)), kid(8, 2, away) })).toEqual({})
			local events = rules:Step(3, { kid(7, 1, HOME1 + Vector3.new(0, 3, 0)), kid(8, 2, away) })
			t.expect(events).toEqual({
				{
					ObjectiveId = "Flag2",
					Kind = KINDS.Captured,
					CombatantId = 7,
					TeamId = 1,
					Position = HOME1,
					Data = { FlagTeamId = 2 },
				},
			})
			-- the captured flag is home; the carrier's own flag stays with its enemy carrier
			t.expect((rules:GetFlag("Flag2") :: FlagRules.Flag).Status).toBe("Home")
			t.expect(rules:GetCarried(7)).toBeNil()
			local own = rules:GetFlag("Flag1") :: FlagRules.Flag
			t.expect(own.Status).toBe("Carried")
			t.expect(own.CarrierId).toBe(8)
			t.expect(own.Position).toBe(away)
		end)

		t.it("(2026-10-11) scores while the own flag lies dropped, which keeps its spot and return timer", function()
			local rules = newRules(false)
			rules:Step(1, { kid(7, 1, HOME2), kid(8, 2, HOME1) })
			local spot = Vector3.new(0, 0, -20)
			local dropped = rules:Step(2, { kid(7, 1, Vector3.new(0, 0, 20)), { Id = 8, TeamId = 2, Position = spot, Alive = false, CanCarry = false } })
			t.expect(kinds(dropped)).toEqual({ KINDS.Dropped })
			local events = rules:Step(3, { kid(7, 1, HOME1) })
			t.expect(kinds(events)).toEqual({ KINDS.Captured })
			t.expect(events[1].CombatantId).toBe(7)
			local own = rules:GetFlag("Flag1") :: FlagRules.Flag
			t.expect(own.Status).toBe("Dropped")
			t.expect(own.Position).toBe(spot)
			t.expect(own.ReturnAt).toBe(2 + SETTINGS.ReturnTime)
			-- and it still goes home by itself on time
			t.expect(kinds(rules:Step(2 + SETTINGS.ReturnTime, {}))).toEqual({ KINDS.Returned })
		end)

		t.it("(2026-10-11) one arrival scores exactly once; both carriers of a standoff score on the same tick", function()
			local rules = newRules(false)
			rules:Step(1, { kid(7, 1, HOME2), kid(8, 2, HOME1) })
			local both = rules:Step(2, { kid(7, 1, HOME1), kid(8, 2, HOME2) })
			t.expect(kinds(both)).toEqual({ KINDS.Captured, KINDS.Captured })
			t.expect(both[1].ObjectiveId).toBe("Flag1")
			t.expect(both[1].CombatantId).toBe(8)
			t.expect(both[1].TeamId).toBe(2)
			t.expect(both[2].ObjectiveId).toBe("Flag2")
			t.expect(both[2].CombatantId).toBe(7)
			t.expect(both[2].TeamId).toBe(1)
			-- still standing on their stands: the same tick again and later ticks add nothing
			t.expect(rules:Step(2, { kid(7, 1, HOME1), kid(8, 2, HOME2) })).toEqual({})
			for step = 1, 5 do
				t.expect(rules:Step(2 + step * 0.05, { kid(7, 1, HOME1), kid(8, 2, HOME2) })).toEqual({})
			end
			t.expect((rules:GetFlag("Flag1") :: FlagRules.Flag).Status).toBe("Home")
			t.expect((rules:GetFlag("Flag2") :: FlagRules.Flag).Status).toBe("Home")
		end)

		t.it("classic rule (RequireOwnFlagHome = true): waits while the carrier's own flag is away, and scores once it is returned", function()
			local rules = newRules(true)
			-- Both flags stolen at once.
			rules:Step(1, { kid(7, 1, HOME2), kid(8, 2, HOME1) })
			t.expect(rules:GetCarried(7)).toBe("Flag2")
			t.expect(rules:GetCarried(8)).toBe("Flag1")
			-- 7 is home but its flag is carried by 8: no capture.
			t.expect(rules:Step(2, { kid(7, 1, HOME1), kid(8, 2, Vector3.zero) })).toEqual({})
			-- 8 is splatted, 7's teammate returns flag 1; 7 then scores standing on the base.
			rules:Step(3, { kid(7, 1, HOME1), { Id = 8, TeamId = 2, Position = Vector3.zero, Alive = false, CanCarry = false } })
			local returned = rules:Step(4, { kid(7, 1, HOME1), kid(3, 1, Vector3.zero) })
			t.expect(kinds(returned)).toEqual({ KINDS.Returned, KINDS.Captured })
			t.expect(returned[1].CombatantId).toBe(3)
			t.expect(returned[2].CombatantId).toBe(7)
		end)

		t.it("puts every flag home on ResetAll", function()
			local rules = newRules()
			rules:Step(1, { kid(7, 1, HOME2) })
			rules:ResetAll()
			t.expect((rules:GetFlag("Flag2") :: FlagRules.Flag).Status).toBe("Home")
			t.expect(rules:GetCarried(7)).toBeNil()
		end)
	end)
end
