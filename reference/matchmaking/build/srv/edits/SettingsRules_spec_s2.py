SRC = "../before/specs/Social.SettingsRules.spec.lua"
OUT = "../after/specs/Social.SettingsRules.spec.lua"

EDITS = [
    (
        """			t.expect(decoded.Duration).toBeNil()
			t.expect(decoded.TimeOfDay).toBeNil()
			t.expect(decoded.TeamAssignments).toEqual({ [5] = 1 })
		end)
	end)
end""",
        """			t.expect(decoded.Duration).toBeNil()
			t.expect(decoded.TimeOfDay).toBeNil()
			t.expect(decoded.TeamAssignments).toEqual({ [5] = 1 })
		end)

		-- (matchmaking 2026-10-20, BACKEND A3) a queued duel's size and the no-rewards flag reach the match server
		t.it("keeps TeamSize and NoRewards through the stored form and drops bad values", function()
			local settings = (apply({}))
			settings.TeamSize = 3
			settings.NoRewards = true
			local store = MockMemoryStore.new()
			local map = store:GetSortedMap("Records")
			map:SetAsync("duel", SettingsRules.ToStorable(settings), 60)
			local decoded = SettingsRules.FromStorable((map:GetAsync("duel"))) :: any
			t.expect(decoded.TeamSize).toBe(3)
			t.expect(decoded.NoRewards).toBe(true)
			for _, bad in { 0, 9, 2.5, "4", -1 } do
				local dropped = SettingsRules.FromStorable({
					ModeId = "Duel",
					MapId = "SpecArena",
					TeamSize = bad,
					NoRewards = "yes",
				}) :: any
				t.expect(dropped.TeamSize).toBeNil()
				t.expect(dropped.NoRewards).toBeNil()
			end
		end)
	end)
end""",
    ),
]
