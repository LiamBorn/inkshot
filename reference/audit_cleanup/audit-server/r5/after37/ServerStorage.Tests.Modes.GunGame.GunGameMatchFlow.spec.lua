--!strict
-- GunGameMode on the real MatchMachine (Chat 09's MatchFakes): Progression weapons are equipped by
-- the mode through MatchContext:SetCombatantWeapon (MatchService's Equip entry), splats climb the
-- ladder, an uncredited splat demotes, finishing the ladder ends the match with a Combatant winner,
-- and pre-match loadouts come back at Resetting (MatchService's restore since Chat 09B).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GunGameConfig = require(ServerScriptService.Server.Modes.GunGameMode.GunGameConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local GunGameMode = require(ServerScriptService.Server.Modes.GunGameMode)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local STEP = 0.1
local resolveLadder: (((string) -> boolean)?) -> { string } = (GunGameMode :: any).ResolveLadder

local function runTo(h: MatchFakes.Harness, phase: string, maxSeconds: number): boolean
	return h:RunUntil(function(): boolean
		return h:Phase() == phase
	end, maxSeconds, STEP)
end

-- Weapons equipped for `id`, in order.
local function equipsFor(fake: MatchFakes.FakeEnvironment, id: number): { string }
	local list: { string } = {}
	for _, args in fake:CallsNamed("Equip") do
		if args[1] == id then
			table.insert(list, args[2])
		end
	end
	return list
end

return function(t: TestKit.Context)
	t.it("equips the ladder through MatchService, climbs on splats and ends when the ladder is finished", function()
		local roster = {}
		for id = 1, 3 do
			table.insert(roster, MatchFakes.combatant(id, "Bot"))
		end
		roster[2].Record:SetAttribute(Keys.CombatantAttributes.WeaponId, "SwellRoller") -- 2's loadout weapon
		local h = MatchFakes.harness({ Modes = { GunGameMode }, Combatants = roster })
		local fake = h.Fake
		local ownLoadout = { WeaponId = "SwellRoller", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" }
		fake.Loadouts[2] = table.clone(ownLoadout) -- what MatchService snapshots at Loading
		h.Machine:StartMatch({ ModeId = "GunGame", MapId = "TestMap" })
		t.expect(fake:CountCalls("Equip")).toBe(0) -- Progression: MatchService equips nothing itself
		local delays = fake:CallsNamed("SetRespawnDelay")
		t.expect(delays[#delays][1]).toBe(GunGameConfig.RespawnDelay)
		t.expect(runTo(h, "Playing", 30)).toBe(true)

		local weapons = resolveLadder(nil) -- what this build can equip (stand-ins for missing archetypes)
		for id = 1, 3 do
			t.expect(equipsFor(fake, id)).toEqual({ weapons[1] })
		end

		-- 1 climbs to step 3, falls into the sea (no credit): back to step 2.
		for _ = 1, 4 do
			fake:Eliminate(2, 1)
		end
		fake.Signals.Eliminated:Fire({
			VictimId = 1,
			KillerId = nil,
			AssistIds = {},
			SourceKind = "Environment",
			Position = Vector3.zero,
			ServerTime = fake.Time,
		})
		h:Run(0.5, STEP)
		local scores = fake:MessagesNamed("MatchScoreUpdated")
		local byId: { [number]: number } = {}
		for _, entry in scores[#scores].Combatants do
			byId[entry.Id] = entry.Score
		end
		t.expect(byId[1]).toBe(1) -- steps cleared, shown live

		-- 2 x 7 more steps + 1 final splat finishes the ladder (9 steps: Ink RPG and Ink Pistol).
		for index = 1, 15 do
			fake:Eliminate(if index % 2 == 0 then 2 else 3, 1)
		end
		t.expect(runTo(h, "Ended", 2)).toBe(true)
		t.expect(runTo(h, "Results", 10)).toBe(true)
		local results = h.Ended[1]
		t.expect(results.Winner).toEqual({ Kind = "Combatant", CombatantId = 1, Reason = "Ladder complete" })
		t.expect(results.Teams).toEqual({})
		local rows: { [number]: any } = {}
		for _, entry in results.Combatants do
			rows[entry.CombatantId] = entry
		end
		t.expect(rows[1].Score).toBe(#GunGameConfig.Ladder)
		t.expect(rows[1].Kills).toBe(19)
		t.expect(rows[1].Deaths).toBe(1)
		t.expect(results.ModeData.Weapons).toEqual(weapons)

		-- Every weapon change of 1 went through Equip; at Resetting MatchService gave 2 its own
		-- loadout back (Chat 09B).
		local equipped = equipsFor(fake, 1)
		t.expect(equipped[1]).toBe(weapons[1])
		t.expect(equipped[#equipped]).toBe(weapons[#weapons])
		t.expect(runTo(h, "Resetting", 30)).toBe(true)
		local twos = equipsFor(fake, 2)
		t.expect(twos[#twos]).toBe("SwellRoller")
		t.expect(fake.Loadouts[2]).toEqual(ownLoadout)
		for _, line in h.Log do
			t.expect(string.sub(line, 1, 5)).never.toBe("ERROR")
		end
	end)
end
