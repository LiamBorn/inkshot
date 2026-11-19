"""2026-11-09 GameplayShowcase: time / notification call-outs on a Splat band go through the announcement stack. pull/HudCallouts.lua -> code/HudCallouts.lua"""
import sys; sys.path.insert(0, __file__.rsplit("/", 1)[0])
from hunks_lib import apply
apply("HudCallouts.lua", [("""local function startCallout(self: HudCallouts, showing: Showing, now: number)
	-- (2026-10-21, FinalGameplayHUD) a flag line on the announcement plate keeps the spot: the call-out waits for it (the
""", """local function startCallout(self: HudCallouts, showing: Showing, now: number)
	-- (2026-11-09, GameplayShowcase; reference/gameplay_showcase/build/CHANGES.md) on the Splat band every time and notification
	-- call-out is a row of the announcement stack in the band's look ("1 MINUTE LEFT!", "GO!", "OVERTIME!", the toasts), so
	-- every notification on screen wears the same design; a quest call-out and any other template keep the call-out
	local band = self._root:FindFirstChild("Announce")
	if (showing.Kind == "Time" or showing.Kind == "Note") and band ~= nil and band:GetAttribute("Look") == "Splat" then
		if handOff(self, showing.Text, "Notice", now) then
			return
		end
	end
	-- (2026-10-21, FinalGameplayHUD) a flag line on the announcement plate keeps the spot: the call-out waits for it (the
""")])
