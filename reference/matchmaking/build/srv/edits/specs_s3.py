SRC = "../before/specs/Social.SocialKit.spec.lua"
OUT = "../after/specs/Social.SocialKit.spec.lua"

EDITS = [
    (
        """	t.describe("Deployment", function()
		t.it("describes the phase 1 deployment", function()
			t.expect(Deployment.IsLobbyAndMatch()).toBe(false)
			t.expect(Deployment.IsMatchServer()).toBe(false)
			local jobId = Deployment.GetJobId()""",
        """	t.describe("Deployment", function()
		-- (matchmaking 2026-10-20) phase 2 on reserved servers of THIS place; Studio is a lobby (Social/ServerRole)
		t.it("describes the phase 2 deployment: same place, a lobby here", function()
			t.expect(Deployment.IsLobbyAndMatch()).toBe(true)
			t.expect(Deployment.IsMatchServer()).toBe(false)
			t.expect(Deployment.Role()).toBe("Lobby")
			local here = if game.PlaceId ~= 0 then game.PlaceId else 1
			t.expect(Deployment.GetMatchPlaceId()).toBe(here)
			t.expect(Deployment.GetLobbyPlaceId()).toBe(here)
			local jobId = Deployment.GetJobId()""",
    ),
]
