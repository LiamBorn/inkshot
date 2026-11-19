FILE = "Environment.lua"
EDITS = [
(
"""		-- (2026-10-11) seconds since the combatant last lost health (math.huge: not since its last spawn)
		SecondsSinceDamage = function(combatantId: CombatantId): number
			local at = hurtAt[combatantId]
			return if at ~= nil then os.clock() - at else math.huge
		end,
	}
""",
"""		-- (2026-10-11) seconds since the combatant last lost health (math.huge: not since its last spawn)
		SecondsSinceDamage = function(combatantId: CombatantId): number
			local at = hurtAt[combatantId]
			return if at ~= nil then os.clock() - at else math.huge
		end,
		-- (2026-10-12, live fix: slow devices) a human's client has the current map (its MapReady, else the timers):
		-- RespawnService:HasClientMap. True for bots and when the service cannot answer (never holds Loading forever).
		MapReady = function(combatant: Combatant): boolean
			local player: any = if type(combatant) == "table" then combatant.Player else nil
			if typeof(player) ~= "Instance" or not player:IsA("Player") then
				return true
			end
			local ok, has = call("RespawnService", "HasClientMap", player)
			return not ok or has ~= false
		end,
	}
""",
),
(
"""	SecondsSinceDamage = true, -- (2026-10-11)
})
""",
"""	SecondsSinceDamage = true, -- (2026-10-11)
	MapReady = true, -- (2026-10-12)
})
""",
),
]
