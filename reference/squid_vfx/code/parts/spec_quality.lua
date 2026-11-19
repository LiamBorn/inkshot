		t.it("(squid VFX) the squid splashes burst landing globs, pale rings and bubbles; the floor wake draws a share", function()
			for _, name in { "FormSplash", "DiveSplash" } do
				local found: { [string]: boolean } = {}
				for _, line in (FXConfig.Recipes :: any)[name].Ink do
					if line.Kind == "Globs" then
						t.expect(line.Land).toBe(true)
						t.expect(line.Ground).toBe(true)
						t.expect(line.Count >= 12).toBe(true)
						found.Globs = true
					elseif line.Kind == "Set" then
						found[line.Set] = true
					end
				end
				t.expect(found.Globs and found.DiveRipple and found.Bubbles).toBe(true)
			end
			local wake = (FXConfig.Recipes :: any).SwimWake
			for _, line in wake.Ink do
				t.expect(line.Ground).toBe(true)
				t.expect(line.Chance ~= nil and line.Chance > 0 and line.Chance < 1).toBe(true)
			end
			t.expect((FXConfig.Recipes :: any).WallWake.Ink[1].Set).toBe("Wake")
		end)

