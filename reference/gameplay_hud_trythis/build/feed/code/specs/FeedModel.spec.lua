--!strict
-- Hud/FeedModel — kill feed lines (killer, the icon of what made the kill, victim; the viewer's own lines
-- marked; no headshot marks since Chat 42) and the queue (newest last, oldest dropped, lifetime). Chat 42: every
-- line is complete — names from the event, else the HUD cache, else "Player <id>"; a splat nobody caused names
-- its cause ("The sea") with a skull; specials, bombs and weapons without a model get a pictogram.
-- (2026-10-19, Trythis D15; reference/gameplay_hud_trythis/build/feed/CHANGES.md) event lines for the strip feed: a
-- teammate's special ready, CTF flag banners (FeedModel.eventLine / specialText / flagText).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local FeedModel = require(UIController.MatchHud.Models.FeedModel)
local Icons = require(UIController.UI.Icons)

local LOOKUP = {
	Name = function(id: number): string
		return "P" .. id
	end,
	Team = function(id: number): number
		return if id % 2 == 1 then 1 else 2
	end,
}

-- A HUD that never saw anybody (a late joiner, a record removed before the message arrived).
local EMPTY = {
	Name = function(_id: number): string
		return ""
	end,
	Team = function(_id: number): number
		return 0
	end,
}

local function event(overrides: { [string]: any }): any
	local base: { [string]: any } = {
		VictimId = 2,
		KillerId = 3,
		AssistIds = {},
		SourceKind = "Weapon",
		WeaponId = "InkAK",
		Position = Vector3.zero,
		ServerTime = 10,
	}
	for key, value in overrides do
		base[key] = value
	end
	return base
end

local function line(overrides: { [string]: any }, lookup: any?, localId: number?): FeedModel.Line
	return FeedModel.describe(event(overrides), lookup or LOOKUP, localId) :: FeedModel.Line
end

return function(t: TestKit.Context)
	t.describe("FeedModel lines", function()
		t.it("names killer and victim with their teams and the weapon's model; never a headshot mark", function()
			local entry = line({ Headshot = true }, nil, 7)
			t.expect(entry.KillerName).toBe("P3")
			t.expect(entry.KillerTeam).toBe(1)
			t.expect(entry.HasKiller).toBe(true)
			t.expect(entry.VictimName).toBe("P2")
			t.expect(entry.VictimTeam).toBe(2)
			t.expect(entry.IconKind).toBe("Weapon")
			t.expect(entry.ModelId).toBe("InkAK")
			t.expect(entry.Pictogram).toBe("Shooter")
			t.expect((entry :: any).Headshot).toBeNil()
			t.expect(entry.Mine).toBe(false)
		end)

		t.it("takes the names from the event first: a killer whose record is gone keeps its name", function()
			local entry = line({ KillerName = "cartermvp", VictimName = "Sam188" }, EMPTY)
			t.expect(entry.KillerName).toBe("cartermvp")
			t.expect(entry.VictimName).toBe("Sam188")
			-- the event's name wins over the HUD's cache too (the server's name at the splat)
			t.expect(line({ KillerName = "Rhys07" }).KillerName).toBe("Rhys07")
		end)

		t.it("falls back to the HUD cache, then to 'Player <id>': never an empty name", function()
			t.expect(line({}).KillerName).toBe("P3")
			local unknown = line({ KillerName = "" }, EMPTY)
			t.expect(unknown.KillerName).toBe("Player 3")
			t.expect(unknown.VictimName).toBe("Player 2")
			local broken = {
				Name = function(_id: number): string
					error("no store")
				end,
				Team = function(_id: number): number
					error("no store")
				end,
			}
			local safe = line({}, broken)
			t.expect(safe.KillerName).toBe("Player 3")
			t.expect(safe.KillerTeam).toBe(0)
		end)

		t.it("marks the viewer's kills, deaths and assists", function()
			t.expect(line({ KillerId = 7 }, nil, 7).Mine).toBe(true)
			t.expect(line({ VictimId = 7 }, nil, 7).Mine).toBe(true)
			t.expect(line({ AssistIds = { 7 } }, nil, 7).Mine).toBe(true)
			t.expect(line({}, nil, nil).Mine).toBe(false)
		end)

		t.it("gives every kill source an icon: models for guns and the grenade, pictograms for the rest", function()
			local cases: { { Event: { [string]: any }, Kind: string, Model: string?, Pictogram: string } } = {
				{ Event = { WeaponId = "InkPistol" }, Kind = "Weapon", Model = "InkPistol", Pictogram = "Pistol" },
				{ Event = { WeaponId = "InkBurstRifle" }, Kind = "Weapon", Model = "InkBurstRifle", Pictogram = "BurstRifle" },
				{ Event = { WeaponId = "InkShotgun" }, Kind = "Weapon", Model = "InkShotgun", Pictogram = "Shotgun" },
				{ Event = { WeaponId = "InkSniper" }, Kind = "Weapon", Model = "InkSniper", Pictogram = "Charger" },
				{ Event = { WeaponId = "InkRPG" }, Kind = "Weapon", Model = "InkRPG", Pictogram = "RPG" },
				-- the grenade: SourceKind Bomb wins over the thrower's primary in WeaponId
				{ Event = { SourceKind = "Bomb", SubWeaponId = "InkGrenade" }, Kind = "Bomb", Model = "InkGrenade", Pictogram = "Bomb" },
				{ Event = { SourceKind = "Special", SpecialId = "TidalSlam" }, Kind = "Special", Model = nil, Pictogram = "TidalSlam" },
				{ Event = { SourceKind = "Special", SpecialId = "InkTempest", WeaponId = "InkAK" }, Kind = "Special", Model = nil, Pictogram = "InkTempest" },
				-- a retired weapon without a model: the archetype pictogram (the screen falls back when the model is missing)
				{ Event = { WeaponId = "SwellRoller" }, Kind = "Weapon", Model = "SwellRoller", Pictogram = "Roller" },
				-- a weapon kill that names nothing: still an icon
				{ Event = { WeaponId = Vector3.zero }, Kind = "Unknown", Model = nil, Pictogram = "Skull" },
				{ Event = { SourceKind = "Special" }, Kind = "Weapon", Model = "InkAK", Pictogram = "Shooter" },
			}
			for _, case in cases do
				local entry = line(case.Event)
				t.expect(entry.IconKind).toBe(case.Kind)
				t.expect(entry.ModelId).toBe(case.Model)
				t.expect(entry.Pictogram).toBe(case.Pictogram)
				t.expect(Icons.exists(entry.Pictogram)).toBe(true)
				t.expect(entry.KillerName).toBe("P3")
			end
		end)

		t.it("names the cause of a splat nobody caused (the sea, a fall) and shows the skull", function()
			local sea = event({ SourceKind = "Environment", WeaponId = nil, VictimName = "Liam" })
			sea.KillerId = nil
			local entry = FeedModel.describe(sea, EMPTY, nil) :: FeedModel.Line
			t.expect(entry.HasKiller).toBe(false)
			t.expect(entry.KillerId).toBeNil()
			t.expect(entry.KillerName).toBe(FeedModel.Causes.Environment)
			t.expect(entry.KillerName).toBe("The sea")
			t.expect(entry.KillerTeam).toBe(0)
			t.expect(entry.VictimName).toBe("Liam")
			t.expect(entry.IconKind).toBe("Environment")
			t.expect(entry.ModelId).toBeNil()
			t.expect(entry.Pictogram).toBe("Skull")
			-- credited (the last attacker within SeaDeath.KillCreditWindow): the killer + the skull
			local credited = line({ SourceKind = "Environment", WeaponId = nil, KillerName = "cartermvp" })
			t.expect(credited.HasKiller).toBe(true)
			t.expect(credited.KillerName).toBe("cartermvp")
			t.expect(credited.Pictogram).toBe("Skull")
			-- enemy ink (never lethal by the rules, but complete if it ever is)
			local inked = event({ SourceKind = "EnemyInk", WeaponId = nil })
			inked.KillerId = nil
			local ink = FeedModel.describe(inked, LOOKUP, nil) :: FeedModel.Line
			t.expect(ink.KillerName).toBe("Enemy ink")
			t.expect(ink.Pictogram).toBe("Droplet")
		end)

		t.it("self splats have no killer column but a cause; system removals have no line", function()
			local own = line({ KillerId = 2 })
			t.expect(own.KillerId).toBeNil()
			t.expect(own.HasKiller).toBe(false)
			t.expect(own.KillerName).toBe("Splatted")
			t.expect(own.ModelId).toBe("InkAK") -- what did it is still shown
			t.expect(FeedModel.describe(event({ SourceKind = "System" }), LOOKUP, nil)).toBeNil()
		end)
	end)

	t.describe("FeedModel queue", function()
		t.it("keeps the newest MaxItems lines for Lifetime seconds", function()
			local queue = FeedModel.new(3, 5)
			local entry = line({})
			for index = 1, 4 do
				local _, dropped = queue:Push(entry, index)
				if index == 4 then
					t.expect(dropped and dropped.Id).toBe(1)
				end
			end
			local items = queue:GetItems()
			t.expect(#items).toBe(3)
			t.expect(items[3].Id).toBe(4)
			t.expect(#queue:Step(6.5)).toBe(0) -- the oldest left (pushed at 2) is 4.5 s old
			t.expect(#queue:Step(7.2)).toBe(1) -- now 5.2 s: gone
			t.expect(#queue:GetItems()).toBe(2)
			queue:Clear()
			t.expect(#queue:GetItems()).toBe(0)
		end)
	end)

	-- (2026-10-19, Trythis D15) "OKKO TIDAL SLAM READY", "FROND TOOK YOUR FLAG": the player on the killer side, the words
	-- in Event.Text, Event.Key naming the event (no duplicates), never Mine (an event row is never gold or red)
	t.describe("FeedModel event lines", function()
		t.it("words a special by its name in capitals, and the flag banners from the viewer's side", function()
			t.expect(FeedModel.specialText("TidalSlam")).toBe("TIDAL SLAM READY")
			t.expect(FeedModel.specialText("InkTempest")).toBe("INK TEMPEST READY")
			t.expect(FeedModel.specialText("NoSuchSpecial")).toBeNil()
			t.expect(FeedModel.specialText(nil)).toBeNil()
			t.expect(FeedModel.flagText("FlagTaken", 1, 1)).toBe("TOOK YOUR FLAG")
			t.expect(FeedModel.flagText("FlagTaken", 2, 1)).toBe("TOOK THE FLAG")
			t.expect(FeedModel.flagText("FlagDropped", 1, 1)).toBe("DROPPED YOUR FLAG")
			t.expect(FeedModel.flagText("FlagCaptured", 2, 1)).toBe("CAPTURED THE FLAG")
			t.expect(FeedModel.flagText("FlagReturned", 1, 1)).toBe("RETURNED YOUR FLAG")
			t.expect(FeedModel.flagText("FlagReturned", 2, 1)).toBe("RETURNED THEIR FLAG")
			t.expect(FeedModel.flagText("FlagTaken", 1, 0)).toBe("TOOK THE FLAG") -- no team: never "your"
			t.expect(FeedModel.flagText("Banner", 1, 1)).toBeNil()
		end)

		t.it("makes a special's line: the player and their team, the words, a key; nothing for an unknown one", function()
			local entry = FeedModel.eventLine({ Kind = "Special", CombatantId = 3, SpecialId = "TidalSlam" }, LOOKUP, 1) :: FeedModel.Line
			t.expect(entry.KillerName).toBe("P3")
			t.expect(entry.KillerTeam).toBe(1)
			t.expect(entry.KillerId).toBe(3)
			t.expect(entry.HasKiller).toBe(true)
			t.expect(entry.VictimName).toBe("")
			t.expect(entry.Mine).toBe(false)
			local info = entry.Event :: FeedModel.EventInfo
			t.expect(info.Kind).toBe("Special")
			t.expect(info.Text).toBe("TIDAL SLAM READY")
			t.expect(info.Key).toBe("Special:3:TidalSlam")
			t.expect(FeedModel.eventLine({ Kind = "Special", CombatantId = 3, SpecialId = "Nope" }, LOOKUP, 1)).toBeNil()
			t.expect(FeedModel.eventLine({ Kind = "Special", SpecialId = "TidalSlam" }, LOOKUP, 1)).toBeNil()
			t.expect(FeedModel.eventLine({ Kind = "Unknown" }, LOOKUP, 1)).toBeNil()
			-- a player the HUD never saw still has a name
			local stranger = FeedModel.eventLine({ Kind = "Special", CombatantId = 9, SpecialId = "InkTempest" }, EMPTY, 1) :: FeedModel.Line
			t.expect(stranger.KillerName).toBe("Player 9")
			t.expect(stranger.HasKiller).toBe(false) -- no team known: drawn as a cause (grey)
		end)

		t.it("makes a flag banner's line: the actor, or the flag's team when it went home by itself", function()
			local taken = FeedModel.eventLine({ Kind = "Flag", Id = "FlagTaken", CombatantId = 4, TeamId = 2, FlagTeamId = 1 }, LOOKUP, 1) :: FeedModel.Line
			t.expect(taken.KillerName).toBe("P4")
			t.expect(taken.KillerTeam).toBe(2)
			t.expect((taken.Event :: FeedModel.EventInfo).Text).toBe("TOOK YOUR FLAG")
			t.expect((taken.Event :: FeedModel.EventInfo).Key).toBe("Flag:FlagTaken:4:1")
			-- the banner's team when the HUD doesn't know the actor's
			local unseen = FeedModel.eventLine({ Kind = "Flag", Id = "FlagCaptured", CombatantId = 8, TeamId = 2, FlagTeamId = 1 }, EMPTY, 1) :: FeedModel.Line
			t.expect(unseen.KillerTeam).toBe(2)
			t.expect((unseen.Event :: FeedModel.EventInfo).Text).toBe("CAPTURED YOUR FLAG")
			-- home by itself (a timeout, lost at sea): the flag's team names it
			local named = table.clone(LOOKUP) :: any
			named.TeamName = function(teamId: number): string
				return if teamId == 1 then "Pink" else "Lime"
			end
			local home = FeedModel.eventLine({ Kind = "Flag", Id = "FlagReturned", TeamId = 1, FlagTeamId = 1 }, named, 1) :: FeedModel.Line
			t.expect(home.KillerName).toBe("Pink")
			t.expect(home.KillerTeam).toBe(1)
			t.expect((home.Event :: FeedModel.EventInfo).Text).toBe(FeedModel.FlagHome)
			t.expect((FeedModel.eventLine({ Kind = "Flag", Id = "FlagReturned", FlagTeamId = 2 }, LOOKUP, 1) :: FeedModel.Line).KillerName).toBe("Flag")
			t.expect(FeedModel.eventLine({ Kind = "Flag", Id = "FlagTaken", FlagTeamId = 1 }, LOOKUP, 1)).toBeNil() -- taken by nobody
			t.expect(FeedModel.eventLine({ Kind = "Flag", Id = "FlagReturned" }, LOOKUP, 1)).toBeNil()
			-- the queue keeps event lines next to the kills
			local queue = FeedModel.new(5, 8)
			queue:Push(taken, 1)
			queue:Push(line({}), 2)
			local items = queue:GetItems()
			t.expect(items[1].Event ~= nil).toBe(true)
			t.expect(items[2].Event).toBeNil()
		end)
	end)
end
