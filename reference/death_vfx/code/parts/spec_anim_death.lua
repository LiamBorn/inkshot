		t.it("(death goo) swells a moment, then hides and fires Died once", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			local before = anim.KidScale.Y
			anim:Step(input(ID.Dead, Vector3.zero))
			t.expect(anim.Hidden).toBe(false) -- still shown: puffing up
			t.expect(hasEvent(anim, "Died")).toBe(false)
			local died, grew = 0, false
			for _ = 1, math.ceil((CharacterVisualConfig :: any).Death.SwellTime / DT) + 1 do
				anim:Step(input(ID.Dead, Vector3.zero))
				grew = grew or anim.KidScale.Y > before + 0.05
				if hasEvent(anim, "Died") then
					died += 1
				end
			end
			t.expect(grew).toBe(true)
			t.expect(died).toBe(1)
			t.expect(anim.Hidden).toBe(true)
			t.expect(anim.KidVisible).toBe(false)
			anim:Step(input(ID.Dead, Vector3.zero))
			t.expect(hasEvent(anim, "Died")).toBe(false)
		end)

		t.it("(death goo) pops at once without a root, and a respawn during the swell still fires Died", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			anim:Step(input(ID.Dead, Vector3.zero))
			local rootless = input(ID.Dead, Vector3.zero)
			rootless.HasRoot = false
			anim:Step(rootless)
			t.expect(hasEvent(anim, "Died")).toBe(true)
			t.expect(anim.Hidden).toBe(true)
			local other = PuppetAnimator.new()
			other:Reset(ID.KidGround)
			other:Step(input(ID.KidGround, Vector3.zero))
			other:Step(input(ID.Dead, Vector3.zero))
			other:Step(input(ID.Respawning, Vector3.zero))
			t.expect(hasEvent(other, "Died")).toBe(true)
			t.expect(other.Hidden).toBe(true)
		end)

		t.it("(death goo) a submerged squid pops at once (no swell: the Dead state would surface it)", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.SquidSwimming)
			anim:Step(input(ID.SquidSwimming, Vector3.zero))
			anim:Step(input(ID.Dead, Vector3.zero))
			t.expect(hasEvent(anim, "Died")).toBe(true)
			t.expect(anim.Hidden).toBe(true)
		end)
