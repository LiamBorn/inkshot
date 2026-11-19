--!strict
-- Tests for CharacterVisualController/TeamOutline: who is an enemy / ally of the local player and
-- the match phases that show team outlines.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local TeamOutline = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.TeamOutline)

return function(t: TestKit.Context)
	t.describe("TeamOutline", function()
		t.it("classifies combatants like the aim targets (team 0 is hostile to everyone)", function()
			t.expect(TeamOutline.classify(true, true, 1, 1)).toBe("Self")
			t.expect(TeamOutline.classify(true, false, 1, 2)).toBe("Self")
			t.expect(TeamOutline.classify(false, true, 1, 1)).toBe("Ally")
			t.expect(TeamOutline.classify(false, true, 1, 2)).toBe("Enemy")
			t.expect(TeamOutline.classify(false, true, 0, 0)).toBe("Enemy")
			t.expect(TeamOutline.classify(false, true, 2, 0)).toBe("Enemy")
			-- unknown teams and non-gameplay phases keep the ink outline
			t.expect(TeamOutline.classify(false, true, nil, 2)).toBe("None")
			t.expect(TeamOutline.classify(false, true, 1, nil)).toBe("None")
			t.expect(TeamOutline.classify(false, false, 1, 2)).toBe("None")
		end)

		t.it("shows outlines only in the gameplay phases", function()
			for _, phase in { "Intro", "Playing", "FinalPhase", "Ended" } do
				t.expect(TeamOutline.isActivePhase(phase)).toBe(true)
			end
			for _, phase in { "Waiting", "Lobby", "Loading", "Results", "Resetting" } do
				t.expect(TeamOutline.isActivePhase(phase)).toBe(false)
			end
			t.expect(TeamOutline.isActivePhase(nil)).toBe(false)
		end)
	end)
end
