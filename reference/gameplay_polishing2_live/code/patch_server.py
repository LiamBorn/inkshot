"""Gameplay Polishing (538:2173) live: exact-text edits to the shared configs / types and the server
(Keys, SpecialConfig, ProgressionConfig, Types.Match, ProgressionService.Rewards, MatchService.MatchMachine,
SpecialService). Each old text must match exactly once.

Usage: python3 patch_server.py <dir with <Name>.before.lua> <out dir>
"""
import os
import sys

EDITS = {}

EDITS["Keys"] = [
("""		SpecialReady = "SpecialReady", -- boolean
""", """		SpecialReady = "SpecialReady", -- boolean
		-- (2026-10-07, Gameplay Polishing) number (ServerTime): the special can't be used before this (SpecialConfig.Lock:
		-- the seconds after a spawn and after a use); the HUD's ability slot counts it down
		SpecialLockedUntil = "SpecialLockedUntil",
"""),
]

EDITS["SpecialConfig"] = [
("""		RemoteFastForward = 0.5, -- seconds a client catches a remote canister/cloud up at most
	},
""", """		RemoteFastForward = 0.5, -- seconds a client catches a remote canister/cloud up at most
	},

	-- (2026-10-07, user request: "the only way to unlock them is by waiting for the 5 seconds to be counted down")
	-- the special is locked for Seconds after every spawn and after every use (from the moment it ends), while a
	-- match is live; record attribute SpecialLockedUntil, the HUD's ability slot 1 counts it down
	Lock = {
		Seconds = 5,
	},
"""),
]

EDITS["ProgressionConfig"] = [
("""	PerMedal: number,
	PerLevelUp: number,
}
""", """	PerMedal: number,
	PerLevelUp: number,
	-- (2026-10-07, Gameplay Polishing) kill bonuses (Shared/Modes/KillRewards): a splat whose finishing hit was a
	-- head hit, and the splat that brings the killer's streak to KillBonuses.DominatingStreak
	PerHeadshot: number,
	PerDominating: number,
}
"""),
("""	PerMedal = 20,
	PerLevelUp = 150,
}
""", """	PerMedal = 20,
	PerLevelUp = 150,
	PerHeadshot = 3,
	PerDominating = 5,
}
"""),
("""	CurrencyMax = 1000000000,
""", """	CurrencyMax = 1000000000,

	-- (2026-10-07, Gameplay Polishing) "Dominating!": the splat that makes the killer's streak (splats in a row
	-- without being splatted) reach this count earns Currency.PerDominating (once per streak)
	KillBonuses = {
		DominatingStreak = 3,
	},
"""),
("""		Assists = 200,
		Medals = 16,
""", """		Assists = 200,
		Headshots = 200,
		Dominations = 200,
		Medals = 16,
"""),
]

EDITS["Types.Match"] = [
("""	PlayedSeconds: number?,
	Participation: number?,
}""", """	PlayedSeconds: number?,
	Participation: number?,
	-- (2026-10-07, Gameplay Polishing, additive; MatchService fills them on every row) the combatant's splats whose
	-- finishing hit was a head hit, and its "Dominating" streaks (Shared/Modes/KillRewards); the reward adds their
	-- coins
	Headshots: number?,
	Dominations: number?,
}"""),
]

EDITS["Rewards"] = [
("""	Coins = round(base coins * share + turf * 0.05 + splats * 5 + medals * 20 (+ assists when configured))
""", """	Coins = round(base coins * share + turf * 0.05 + splats * 5 + medals * 20 (+ assists when configured)
	        + headshot splats * 3 + Dominating streaks * 5)   (2026-10-07, Gameplay Polishing: KillRewards)
"""),
("""	Assists: number,
	Medals: { string },
}

export type Reward = {""", """	Assists: number,
	Medals: { string },
	Headshots: number, -- (2026-10-07) splats whose finishing hit was a head hit
	Dominations: number, -- (2026-10-07) "Dominating" streaks (ProgressionConfig.KillBonuses)
}

export type Reward = {"""),
("""		Assists = sanitizeCount(source.Assists, caps.Assists, true),
		Medals = medals,
	}""", """		Assists = sanitizeCount(source.Assists, caps.Assists, true),
		Medals = medals,
		Headshots = sanitizeCount(source.Headshots, caps.Headshots, true),
		Dominations = sanitizeCount(source.Dominations, caps.Dominations, true),
	}"""),
("""		+ stats.Assists * currencyRates.PerAssist
		+ medalCount * currencyRates.PerMedal
""", """		+ stats.Assists * currencyRates.PerAssist
		+ medalCount * currencyRates.PerMedal
		+ stats.Headshots * currencyRates.PerHeadshot
		+ stats.Dominations * currencyRates.PerDominating
"""),
]

EDITS["MatchMachine"] = [
("""	Stats: { [CombatantId]: Stats },
""", """	Stats: { [CombatantId]: Stats },
	-- (2026-10-07, Gameplay Polishing) per combatant: headshot splats, Dominating streaks and the current streak
	-- (splats in a row without being splatted); copied to the results rows (Headshots / Dominations)
	KillBonus: { [CombatantId]: KillBonus },
"""),
("""type Stats = MatchResults.Stats
""", """type Stats = MatchResults.Stats
type KillBonus = { Headshots: number, Dominations: number, Streak: number }
"""),
("""		Loadouts = {},
		Stats = {},
		TeamScores = {},""", """		Loadouts = {},
		Stats = {},
		KillBonus = {},
		TeamScores = {},"""),
("""	if isInteger(killerId) and killerId ~= victimId and match.Roster[killerId :: number] ~= nil then
		involved = true
		self:_addStat(match, killerId :: number, "Kills", 1)
	end
""", """	if isInteger(killerId) and killerId ~= victimId and match.Roster[killerId :: number] ~= nil then
		involved = true
		self:_addStat(match, killerId :: number, "Kills", 1)
	end
	-- (2026-10-07, Gameplay Polishing) the kill bonuses the payout adds (Shared/Modes/KillRewards): any splat ends
	-- the victim's streak; the killer's streak grows, a head-hit finish counts, and reaching the Dominating streak
	-- counts once
	local victimBonus = match.KillBonus[victimId]
	if victimBonus ~= nil then
		victimBonus.Streak = 0
	end
	if isInteger(killerId) and killerId ~= victimId and match.Roster[killerId :: number] ~= nil then
		local bonus = match.KillBonus[killerId :: number]
		if bonus == nil then
			bonus = { Headshots = 0, Dominations = 0, Streak = 0 }
			match.KillBonus[killerId :: number] = bonus
		end
		local entry = bonus :: KillBonus
		entry.Streak += 1
		if event.Headshot == true then
			entry.Headshots += 1
		end
		if KillRewards.isDominating(entry.Streak) then
			entry.Dominations += 1
		end
	end
"""),
("""		row.PlayedSeconds = played
		row.Participation = participationOf(played, duration, match.Roster[id] ~= nil)
	end""", """		row.PlayedSeconds = played
		row.Participation = participationOf(played, duration, match.Roster[id] ~= nil)
		local bonus = match.KillBonus[id]
		row.Headshots = if bonus ~= nil then bonus.Headshots else 0
		row.Dominations = if bonus ~= nil then bonus.Dominations else 0
	end"""),
("""			PlayedSeconds = played,
			Participation = participationOf(played, duration, false),
		})""", """			PlayedSeconds = played,
			Participation = participationOf(played, duration, false),
			Headshots = if match.KillBonus[id] ~= nil then match.KillBonus[id].Headshots else 0,
			Dominations = if match.KillBonus[id] ~= nil then match.KillBonus[id].Dominations else 0,
		})"""),
]

EDITS["SpecialService"] = [
("""	Late joiners (Chat 25): the events of what is still running""", """	(2026-10-07, Gameplay Polishing) Lock: SpecialConfig.Lock.Seconds after every spawn (CharacterService.
	CharacterSpawned) and after every use (from the moment it ends or is cut short) the special is locked:
	submitUse rejects "Locked" (no security report) while a match is live (MatchPhases.IsLive; spec hook
	_SetLockEnforced). Replicated as the record attribute SpecialLockedUntil (ServerTime); reset when a match starts
	loading. :GetLockedUntil(id).
	Late joiners (Chat 25): the events of what is still running"""),
]

EDITS["MatchMachine"].insert(0, ("""local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
""", """local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards)
"""))

EDITS["SpecialService"] += [
("""	NextChargeWrite: number?, -- (Chat 28) os.clock() before which paint-driven charge writes wait
	Connections: { RBXScriptConnection },
}""", """	NextChargeWrite: number?, -- (Chat 28) os.clock() before which paint-driven charge writes wait
	LockedUntil: number?, -- (2026-10-07) ServerTime before which the special can't be used (spawn / use lock)
	Connections: { RBXScriptConnection },
}"""),
("""		LastCharge = nil,
		LastReady = nil,
		Connections = {},
	}
	records[combatant.Id] = created""", """		LastCharge = nil,
		LastReady = nil,
		LockedUntil = nil,
		Connections = {},
	}
	records[combatant.Id] = created"""),
("""-- The combatant is free again: clear the activation (the gauge charges again).
local function finish(record: Record)""", """-- (2026-10-07, Gameplay Polishing) the lock after a spawn / a use: SpecialConfig.Lock.Seconds from `time`,
-- replicated as SpecialLockedUntil (nil clears it). Enforced only while a match is live, unless a spec forces it.
local lockOverride: boolean? = nil
local function setLock(record: Record, untilTime: number?)
	record.LockedUntil = untilTime
	local combatant = CharacterService:GetCombatant(record.Id)
	if combatant ~= nil and combatant.Record ~= nil then
		combatant.Record:SetAttribute(ATTRIBUTES.SpecialLockedUntil, untilTime)
	end
end

local function lockFrom(record: Record, time: number)
	setLock(record, time + SpecialConfig.Lock.Seconds)
end

local function lockEnforced(): boolean
	if lockOverride ~= nil then
		return lockOverride
	end
	return MatchPhases.IsLive(matchPhase())
end

-- The combatant is free again: clear the activation (the gauge charges again).
local function finish(record: Record)"""),
("""	stats.Cancelled += 1
	finish(record)
	fireEvent(record.Id, active.SpecialId, "Cancel", nil, { Reason = reason })""", """	stats.Cancelled += 1
	finish(record)
	lockFrom(record, now()) -- (2026-10-07) a use cut short locks like one that ended
	fireEvent(record.Id, active.SpecialId, "Cancel", nil, { Reason = reason })"""),
("""						stats.Ended += 1
						finish(record)""", """						stats.Ended += 1
						finish(record)
						lockFrom(record, now()) -- (2026-10-07) locked for SpecialConfig.Lock.Seconds after a use"""),
("""	local gauge = record.Gauge
	SpecialGauge.SetCost(gauge, costOf(combatantId))
	if not SpecialGauge.IsReady(gauge) then""", """	-- (2026-10-07, Gameplay Polishing) locked after a spawn / a use (SpecialConfig.Lock), while a match is live
	local lockedUntil = record.LockedUntil
	if lockedUntil ~= nil and time < lockedUntil and lockEnforced() then
		return reject(combatantId, "Locked")
	end
	local gauge = record.Gauge
	SpecialGauge.SetCost(gauge, costOf(combatantId))
	if not SpecialGauge.IsReady(gauge) then"""),
("""			cancelActive(record, "MatchStart")
			SpecialGauge.Consume(record.Gauge)
			publish(record)""", """			cancelActive(record, "MatchStart")
			SpecialGauge.Consume(record.Gauge)
			publish(record)
			setLock(record, nil) -- (2026-10-07) a new match starts unlocked (its spawns lock again)"""),
("""	maid:Add(CharacterService.CharacterSpawned:Connect(function()
		queryDirty = true
	end))""", """	maid:Add(CharacterService.CharacterSpawned:Connect(function(combatant: Combatant?)
		queryDirty = true
		-- (2026-10-07, Gameplay Polishing) every spawn locks the special for SpecialConfig.Lock.Seconds
		if combatant ~= nil then
			local record = recordFor(combatant.Id)
			if record ~= nil then
				lockFrom(record, now())
			end
		end
	end))"""),
("""function SpecialService:_SetUseSequence(""", """-- (2026-10-07, Gameplay Polishing) ServerTime before which the special is locked (nil: not locked).
function SpecialService:GetLockedUntil(id: CombatantId): number?
	local record = records[id]
	return if record ~= nil then record.LockedUntil else nil
end

-- spec-only: force the spawn / use lock on or off (nil: enforced only while a match is live).
function SpecialService:_SetLockEnforced(enforced: boolean?)
	lockOverride = enforced
end

-- spec-only: set (or clear, nil) a combatant's lock.
function SpecialService:_SetLockedUntil(id: CombatantId, untilTime: number?)
	local record = recordFor(id)
	if record ~= nil then
		setLock(record, untilTime)
	end
end

function SpecialService:_SetUseSequence("""),
]


def apply(name, text):
    for old, new in EDITS[name]:
        count = text.count(old)
        if count != 1:
            sys.exit(f"{name}: anchor found {count} times: {old[:80]!r}")
        text = text.replace(old, new)
    return text


if __name__ == "__main__":
    src, out = sys.argv[1], sys.argv[2]
    for name in EDITS:
        text = open(os.path.join(src, name + ".before.lua")).read()
        result = apply(name, text)
        open(os.path.join(out, name + ".lua"), "w").write(result)
        print("wrote", name)
