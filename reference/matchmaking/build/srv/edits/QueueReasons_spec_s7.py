SRC = "../before/specs/Menus.QueueReasons.spec.lua"
OUT = "../after/specs/Menus.QueueReasons.spec.lua"

EDITS = [
    (
        """	"JoinCheckFailed", -- (Chat 28) QueueCore join filter
}
""",
        """	"JoinCheckFailed", -- (Chat 28) QueueCore join filter
}

-- (matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md "Status sequence") the reasons the matchmaking server
-- adds (QueueRules, the deploy cancel, the Solo cooldown, TeleportWatch, a failed solo launch). The old menus stay
-- silent in settings-only mode; the new banner (MatchmakingController.MatchmakingModel) explains them.
local MATCHMAKING_REASONS = {
	"RotationRunning",
	"InRound",
	"Deployed",
	"MatchServer",
	"Cooldown",
	"TeleportRetry",
	"TeleportFailed",
	"Full",
	"ReserveFailed",
	"RecordFailed",
	"NoMatchPlace",
}
""",
    ),
    (
        """		t.it("QueueModel: Requeued is not a refusal; the new search simply starts", function()""",
        """		-- (matchmaking 2026-10-20)
		t.it("the matchmaking banner explains every reason the server sends, old and new", function()
			local controller = StarterPlayer.StarterPlayerScripts.Client.Controllers:FindFirstChild("MatchmakingController")
			local modelScript = if controller then controller:FindFirstChild("MatchmakingModel") else nil
			if modelScript == nil then
				return -- the banner's model is not in this place
			end
			local MatchmakingModel = (require :: any)(modelScript)
			local known = MatchmakingModel.knownReasons()
			for _, list in { SERVER_REASONS, MATCHMAKING_REASONS } do
				for _, reason in list do
					if known[reason] == nil then
						t.fail("no banner text for QueueStatus.Reason " .. reason)
					end
				end
			end
		end)

		t.it("QueueModel: Requeued is not a refusal; the new search simply starts", function()""",
    ),
]
