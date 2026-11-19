		t.it("(death goo) DeathBurst: the burst Part, goo strings and a ripple; no loose globs or ground ring", function()
			local recipe = (FXConfig.Recipes :: any).DeathBurst
			local found: { [string]: boolean } = {}
			for _, line in recipe.Ink do
				found[line.Kind .. ":" .. tostring(line.Set or line.Preset)] = true
				t.expect(line.Kind ~= "Ring" and line.Kind ~= "Globs").toBe(true)
			end
			t.expect(found["Set:Body"]).toBe(true)
			t.expect(found["Goo:Death"]).toBe(true)
			t.expect(found["Set:JumpRipple"]).toBe(true)
			t.expect(recipe.Critical).toBe(true)
			t.expect(recipe.Sound).toBe("SplatBig")
		end)

