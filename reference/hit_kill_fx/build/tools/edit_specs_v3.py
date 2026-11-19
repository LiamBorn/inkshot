"""tools/edit_specs_v3.py (2026-10-28, hit markers, live check of the second pass): v2/after/HudScreens.spec.lua ->
v3/after/HudScreens.spec.lua, for tools/edit_combattext_v3.py:
- the shoulder case projects into shoulderPlace's space (less CombatTextScreen.guiInset(); 0, 0 in Edit);
- a new case swaps in a 58 px top bar: the spot moves up by exactly the inset. Edit has no inset, which is how the
  58 px slip reached the live game;
- (second push) the shoulder case checks the digits' alignment (Right beside the screen-left shoulder, Left on the right);
- (third push) a new case: the splat's number stays where the splat landed when the puppet moves 40 studs.
The live file is v2/after (68564 / 724082356).
"""
import pathlib
here = pathlib.Path(__file__).resolve().parent.parent
src = (here / "v2" / "after" / "HudScreens.spec.lua").read_text()

def sub(old, new, count=1):
    global src
    n = src.count(old)
    assert n == count, (n, old[:90])
    src = src.replace(old, new)

sub("""			local function project(world: Vector3): Vector2
				local p = camera:WorldToViewportPoint(world)
				return Vector2.new(p.X, p.Y)
			end
""", """			local function project(world: Vector3): Vector2
				local p = camera:WorldToViewportPoint(world)
				return Vector2.new(p.X, p.Y) - CombatTextScreen.guiInset() -- shoulderPlace's space (no inset in Edit)
			end
""")

sub("""			screen:OnHit(9, 30, "Body", feet, false, false, 1.3) -- no live position: the hit point, as before
			t.expect(screen:Inspect().ShardFrom).toBe("Hit")
			host:Destroy()
		end)
""", """			screen:OnHit(9, 30, "Body", feet, false, false, 1.3) -- no live position: the hit point, as before
			t.expect(screen:Inspect().ShardFrom).toBe("Hit")
			host:Destroy()
		end)

		-- (2026-10-28, live check) AbsolutePosition leaves out the top bar's inset (0, 58 in Play; Edit has none), so the
		-- spot comes in the holder's px: with a 58 px top bar it sits exactly 58 px higher than the viewport point
		t.it("(2026-10-28, live check) Ink look: the shoulder spot takes the top-bar inset off (the holder's px)", function()
			local camera = Workspace.CurrentCamera
			local view = camera.ViewportSize
			if view.X < 200 or view.Y < 200 then
				t.fail("Studio isn't drawing (camera viewport " .. tostring(view) .. ")")
				return
			end
			local chest = ahead()
			local real = CombatTextScreen.guiInset()
			local plain = CombatTextScreen.shoulderPlace(camera, chest, "Left", 80, 1)
			local was = CombatTextScreen.guiInset
			CombatTextScreen.guiInset = function(): Vector2
				return Vector2.new(0, 58)
			end
			local ok, topBar = pcall(CombatTextScreen.shoulderPlace, camera, chest, "Left", 80, 1)
			CombatTextScreen.guiInset = was
			t.expect(ok).toBe(true)
			t.expect(plain ~= nil and topBar ~= nil).toBe(true)
			t.expect((topBar :: Vector2).X).toBeCloseTo((plain :: Vector2).X + real.X, 0.01)
			t.expect((topBar :: Vector2).Y).toBeCloseTo((plain :: Vector2).Y + real.Y - 58, 0.01)
		end)
""")

# (second push) the digits hug the shoulder: right-aligned beside the screen-left one, left-aligned on the right
sub("""			screen:Step({ Dt = 1 / 60, Now = 1.05, Camera = camera })
			t.expect(screen:Inspect().NumberSides).toEqual({ "Left" })
			holder:SetAttribute("Side", "Right")
			screen:Step({ Dt = 1 / 60, Now = 1.1, Camera = camera })
			t.expect(screen:Inspect().NumberSides).toEqual({ "Right" })
""", """			screen:Step({ Dt = 1 / 60, Now = 1.05, Camera = camera })
			t.expect(screen:Inspect().NumberSides).toEqual({ "Left" })
			-- (live check) the digits hug the shoulder: right-aligned beside the screen-left one, left-aligned on the right
			local function alignment(): string
				local frame = holder:FindFirstChild("Number1")
				local label = if frame ~= nil then frame:FindFirstChildWhichIsA("TextLabel", true) else nil
				return if label ~= nil then label.TextXAlignment.Name else "none"
			end
			t.expect(alignment()).toBe("Right")
			holder:SetAttribute("Side", "Right")
			screen:Step({ Dt = 1 / 60, Now = 1.1, Camera = camera })
			t.expect(screen:Inspect().NumberSides).toEqual({ "Right" })
			t.expect(alignment()).toBe("Left")
""")

# (third push) the splat's number stays where the splat landed, wherever the puppet goes next
sub("""			t.expect((topBar :: Vector2).Y).toBeCloseTo((plain :: Vector2).Y + real.Y - 58, 0.01)
		end)
""", """			t.expect((topBar :: Vector2).Y).toBeCloseTo((plain :: Vector2).Y + real.Y - 58, 0.01)
		end)

		-- (2026-10-28, live check) a frozen live check drew the splat's number beside the bot after it had respawned across
		-- the map: once splatted, the number keeps the chest from the splatting hit
		t.it("(2026-10-28, live check) Ink look: the splat's number stays where the splat landed, wherever the puppet goes", function()
			local screen, holder, host = inkScreen()
			if screen == nil or holder == nil then
				t.fail("the template has no DamageNumbers.InkHit / Spike")
				host:Destroy()
				return
			end
			local camera = Workspace.CurrentCamera
			local chest = ahead()
			screen:SetLocate(function(id: number): Vector3?
				return if id == 7 then chest else nil
			end)
			screen:OnHit(7, 20, "Body", chest, false, false, 1)
			screen:Step({ Dt = 1 / 60, Now = 1.05, Camera = camera })
			screen:OnHit(7, 30, "Head", chest, false, true, 1.1) -- the splat
			screen:Step({ Dt = 1 / 60, Now = 1.3, Camera = camera }) -- past the pop and the punch, before the shrink
			local frame = holder:FindFirstChild("Number1") :: GuiObject
			t.expect(frame.Visible).toBe(true)
			local before = frame.Position
			chest = chest + camera.CFrame.RightVector * 40 -- the bot respawns far off to the side
			screen:Step({ Dt = 1 / 60, Now = 1.35, Camera = camera })
			t.expect(frame.Visible).toBe(true)
			t.expect(frame.Position.X.Offset).toBeCloseTo(before.X.Offset, 0.01)
			t.expect(frame.Position.Y.Offset).toBeCloseTo(before.Y.Offset, 0.01)
			t.expect(screen:Inspect().Numbers).toEqual({ "50:Ink" })
			host:Destroy()
		end)
""")

out = here / "v3" / "after" / "HudScreens.spec.lua"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(src)
print("wrote", out, len(src.encode()))
