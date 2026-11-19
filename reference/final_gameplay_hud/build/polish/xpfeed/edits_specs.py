# Spec edits the 10-27 polish swap needs (the FinalV2 template's CoinFeed says Style = "XP", its Version is "FinalV2").
FINALCOINS = [
    (
        """			for _, name in { "CoinFeed", "Currency", "FlyingCoins" } do
				local part = root:FindFirstChild(name)
				if part ~= nil then
					local copy = part:Clone()
					copy.Parent = screen
				end
			end""",
        """			for _, name in { "CoinFeed", "Currency", "FlyingCoins" } do
				local part = root:FindFirstChild(name)
				if part ~= nil then
					local copy = part:Clone()
					if name == "CoinFeed" then
						-- (2026-10-27 polish) the orange line's own parts: a FinalV2 template's feed says Style = "XP"
						-- (Final.XPFeed shows the lines; Hud/FinalXPFeed tests that style)
						copy:SetAttribute("Style", nil)
					end
					copy.Parent = screen
				end
			end""",
    ),
]
FINALHUD = [
    (
        """			t.expect(gui:GetAttribute("Version")).toBe("FinalV1")""",
        """			-- (2026-10-27 polish) FinalV2 = the XP Feed + NewCrossHair template (build/polish), FinalV1 its parked rollback
			local version = gui:GetAttribute("Version")
			t.expect(if version == "FinalV1" or version == "FinalV2" then "FinalV1 / FinalV2" else tostring(version)).toBe("FinalV1 / FinalV2")""",
    ),
]
