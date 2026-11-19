"""tools/edit_specs_v2.py (2026-10-28, hit markers, second pass): after/HudScreens.spec.lua -> v2/after/HudScreens.spec.lua.
Two new CombatTextScreen cases for tools/edit_combattext_v2.py:
- slow hits keep one running total (20, 40, 60, and 80 while it fades), InkHold after the last hit it starts over;
- the number sits beside the enemy's shoulder (shoulderPlace against the Studio camera: left, Right, and the flip at the
  screen's edges), the screen takes DamageNumbers' Side, and the shards burst from the chest / head / hit point.
The live file was re-pulled first (v2/pull: 62675 / 796676394, the same as after/).
"""
import pathlib
here = pathlib.Path(__file__).resolve().parent.parent
src = (here / "v2" / "pull" / "HudScreens.spec.lua").read_text()
assert src == (here / "after" / "HudScreens.spec.lua").read_text()

def sub(old, new, count=1):
    global src
    n = src.count(old)
    assert n == count, (n, old[:90])
    src = src.replace(old, new)

sub("""			t.expect(view.Look).toBe("Classic")
			t.expect(view.Numbers).toEqual({ "30:White" })
			t.expect(view.Shards).toBe(0)
			host:Destroy()
		end)
""", """			t.expect(view.Look).toBe("Classic")
			t.expect(view.Numbers).toEqual({ "30:White" })
			t.expect(view.Shards).toBe(0)
			host:Destroy()
		end)

		-- (2026-10-28, second pass; the user: "Instead of it showing 20, 20, 20 it'll show 20, 40, 60") hits further apart
		-- than the old 1 s hold keep one running total for InkHold s (and through its fade); after that a hit starts over
		t.it("(2026-10-28) Ink look: slow hits keep one running total (20, 40, 60); InkHold after the last hit it starts over", function()
			local screen, holder, host = inkScreen()
			if screen == nil or holder == nil then
				t.fail("the template has no DamageNumbers.InkHit / Spike")
				host:Destroy()
				return
			end
			local camera = Workspace.CurrentCamera
			local function at(now: number)
				screen:Step({ Dt = 1 / 60, Now = now, Camera = camera })
			end
			local hold, fadeFor = CombatTextScreen.InkHold, CombatTextScreen.NumberFade
			t.expect(hold > 1.4).toBe(true) -- longer than the slowest gun's time between shots (the RPG's 1.4 s)
			screen:OnHit(7, 20, "Body", ahead(), false, false, 1)
			t.expect(screen:Inspect().Numbers).toEqual({ "20:Ink" })
			at(2.4) -- 1.4 s on: past the old 1 s hold, still counting
			t.expect(screen:Inspect().ActiveNumbers).toBe(1)
			screen:OnHit(7, 20, "Body", ahead(), false, false, 2.5)
			t.expect(screen:Inspect().Numbers).toEqual({ "40:Ink" })
			at(3.9)
			screen:OnHit(7, 20, "Body", ahead(), false, false, 4)
			local view = screen:Inspect()
			t.expect(view.Numbers).toEqual({ "60:Ink" })
			t.expect(view.ActiveNumbers).toBe(1)
			-- a hit while it fades still adds on
			local fading = 4 + hold + fadeFor * 0.5
			at(fading)
			t.expect(screen:Inspect().ActiveNumbers).toBe(1)
			screen:OnHit(7, 20, "Body", ahead(), false, false, fading)
			t.expect(screen:Inspect().Numbers).toEqual({ "80:Ink" })
			-- InkHold and the fade without a hit: gone, and the next hit starts over
			at(fading + hold + fadeFor + 0.05)
			t.expect(screen:Inspect().ActiveNumbers).toBe(0)
			screen:OnHit(7, 20, "Body", ahead(), false, false, fading + hold + fadeFor + 0.1)
			t.expect(screen:Inspect().Numbers).toEqual({ "20:Ink" })
			host:Destroy()
		end)

		-- (2026-10-28, second pass; the user: "have it play on the right or left on the players shoulder (See Video)")
		t.it("(2026-10-28) Ink look: the number sits beside the enemy's shoulder, left or right (Side); shards from the chest", function()
			local camera = Workspace.CurrentCamera
			local view = camera.ViewportSize
			if view.X < 200 or view.Y < 200 then
				t.fail("Studio isn't drawing (camera viewport " .. tostring(view) .. ")")
				return
			end
			local chest = ahead()
			local across = camera.CFrame.RightVector
			across = Vector3.new(across.X, 0, across.Z).Unit
			local line = chest + Vector3.new(0, CombatTextScreen.ShoulderLift, 0)
			local function project(world: Vector3): Vector2
				local p = camera:WorldToViewportPoint(world)
				return Vector2.new(p.X, p.Y)
			end
			local leftShoulder = project(line - across * CombatTextScreen.ShoulderOut)
			local rightShoulder = project(line + across * CombatTextScreen.ShoulderOut)
			t.expect(leftShoulder.X < rightShoulder.X).toBe(true)
			t.expect(leftShoulder.Y < project(chest).Y).toBe(true) -- the shoulders sit above the chest
			local width = 80
			local gap = CombatTextScreen.InkGap
			-- Left (the reference): the number's right edge just left of the screen-left shoulder, on its line
			local centre, side = CombatTextScreen.shoulderPlace(camera, chest, "Left", width, 1)
			t.expect(side).toBe("Left")
			t.expect((centre :: Vector2).X + width / 2).toBeCloseTo(leftShoulder.X - gap, 0.01)
			t.expect((centre :: Vector2).Y).toBeCloseTo(leftShoulder.Y, 0.01)
			-- Right: its left edge just right of the other shoulder
			centre, side = CombatTextScreen.shoulderPlace(camera, chest, "Right", width, 1)
			t.expect(side).toBe("Right")
			t.expect((centre :: Vector2).X - width / 2).toBeCloseTo(rightShoulder.X + gap, 0.01)
			-- an enemy at the screen's left edge takes its right shoulder; at the right edge, its left one
			local leftRay = camera:ViewportPointToRay(20, view.Y / 2)
			centre, side = CombatTextScreen.shoulderPlace(camera, leftRay.Origin + leftRay.Direction * 30, "Left", width, 1)
			t.expect(side).toBe("Right")
			t.expect((centre :: Vector2).X - width / 2 >= 0).toBe(true)
			local rightRay = camera:ViewportPointToRay(view.X - 20, view.Y / 2)
			centre, side = CombatTextScreen.shoulderPlace(camera, rightRay.Origin + rightRay.Direction * 30, "Right", width, 1)
			t.expect(side).toBe("Left")
			t.expect((centre :: Vector2).X + width / 2 <= view.X).toBe(true)
			-- behind the camera: nowhere
			centre = CombatTextScreen.shoulderPlace(camera, camera.CFrame.Position - camera.CFrame.LookVector * 30, "Left", width, 1)
			t.expect(centre).toBeNil()
			-- the screen: the template's side, DamageNumbers' Side, and where the shards burst
			local screen, holder, host = inkScreen()
			if screen == nil or holder == nil then
				t.fail("the template has no DamageNumbers.InkHit / Spike")
				host:Destroy()
				return
			end
			t.expect(holder:GetAttribute("Side")).toBe("Left")
			screen:SetLocate(function(id: number): Vector3?
				return if id == 7 then chest else nil
			end)
			local feet = chest - Vector3.new(0, 3.5, 0) -- CombatFeedback's Position: the victim's feet
			screen:OnHit(7, 20, "Body", feet, false, false, 1)
			t.expect(screen:Inspect().ShardFrom).toBe("Chest")
			screen:Step({ Dt = 1 / 60, Now = 1.05, Camera = camera })
			t.expect(screen:Inspect().NumberSides).toEqual({ "Left" })
			holder:SetAttribute("Side", "Right")
			screen:Step({ Dt = 1 / 60, Now = 1.1, Camera = camera })
			t.expect(screen:Inspect().NumberSides).toEqual({ "Right" })
			screen:OnHit(7, 30, "Head", feet, false, false, 1.2)
			t.expect(screen:Inspect().ShardFrom).toBe("Head")
			screen:OnHit(9, 30, "Body", feet, false, false, 1.3) -- no live position: the hit point, as before
			t.expect(screen:Inspect().ShardFrom).toBe("Hit")
			host:Destroy()
		end)
""")

out = here / "v2" / "after" / "HudScreens.spec.lua"
out.write_text(src)
print("wrote", out, len(src.encode()))
