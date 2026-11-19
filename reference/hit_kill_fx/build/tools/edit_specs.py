"""tools/edit_specs.py (2026-10-28, hit markers + kill streak): pull/*.spec.lua -> after/*.spec.lua.
  HudScreens.spec: the 2026-10-07 number case runs with DamageNumbers' Look = "Classic"; two Ink look cases (every hit
    red, one counting number per enemy, shards 3 / 4 / 5; the splat's hold, shrink to 60 %, linger, fade; the switch).
  FinalXPFeed.spec: XP2's droplet count runs with KillStreak = false (the streak throws its own); XP10 cases (the pose;
    a Kill line's streak in your ink, droplets, dried by 0.62 s, none on other lines, the switch).
"""
import pathlib
here = pathlib.Path(__file__).resolve().parent.parent

def checksum(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h

def edit(name, pairs):
    src = (here / "pull" / name).read_text()
    for old, new in pairs:
        n = src.count(old)
        assert n == 1, (name, n, old[:100])
        src = src.replace(old, new)
    out = here / "after" / name
    out.write_text(src)
    b = out.read_bytes()
    print("after/" + name, len(b), checksum(b))

# ---------------------------------------------------------------- HudScreens.spec
classic_title = 't.it("(Gameplay Polishing) one number per enemy that adds up: white body hits, gold head hits, red on the splat", function()'
edit("HudScreens.spec.lua", [
(classic_title + """
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			local screen = CombatTextScreen.new(gui)
""", classic_title + """
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			-- (2026-10-28) the 2026-10-07 look is the Classic one now (the template's Look = "Ink": the reference video 2)
			local numbersHolder = gui:FindFirstChild("DamageNumbers", true)
			if numbersHolder ~= nil then
				numbersHolder:SetAttribute("Look", "Classic")
			end
			local screen = CombatTextScreen.new(gui)
"""),
("""			-- a new hit on the splatted enemy's id later starts a new number
			screen:OnHit(7, 12, "Body", nil, false, false, 3)
			t.expect(screen:Inspect().Numbers).toEqual({ "12:White" })
			host:Destroy()
		end)
""", """			-- a new hit on the splatted enemy's id later starts a new number
			screen:OnHit(7, 12, "Body", nil, false, false, 3)
			t.expect(screen:Inspect().Numbers).toEqual({ "12:White" })
			t.expect(screen:Inspect().Shards).toBe(0) -- (2026-10-28) the Classic look throws no shards
			host:Destroy()
		end)

		-- (2026-10-28, reference/hit_kill_fx: the user's reference video 2) the Ink look: DamageNumbers.InkHit + Spike, Look = "Ink"
		local function inkScreen(): (CombatTextScreen.CombatTextScreen?, Instance?, Instance)
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			local holder = if gui ~= nil then gui:FindFirstChild("DamageNumbers", true) else nil
			if gui == nil or holder == nil or holder:FindFirstChild("InkHit") == nil or holder:FindFirstChild("Spike") == nil then
				return nil, nil, host
			end
			return CombatTextScreen.new(gui), holder, host
		end
		-- a point straight ahead of the camera: on screen
		local function ahead(): Vector3
			local camera = Workspace.CurrentCamera
			return camera.CFrame.Position + camera.CFrame.LookVector * 30
		end

		t.it("(2026-10-28) Ink look: every hit red (InkHit), one counting number per enemy, ink shards out of the hit: 3 / 4 / 5", function()
			local screen, holder, host = inkScreen()
			if screen == nil or holder == nil then
				t.fail("the template has no DamageNumbers.InkHit / Spike")
				host:Destroy()
				return
			end
			t.expect(holder:GetAttribute("Look")).toBe("Ink")
			local camera = Workspace.CurrentCamera
			t.expect(screen:Inspect().Look).toBe("Ink")
			t.expect(screen:Inspect().Spike).toBe(true)
			screen:OnHit(7, 30, "Body", ahead(), false, false, 1)
			local view = screen:Inspect()
			t.expect(view.Numbers).toEqual({ "30:Ink" })
			t.expect(view.Shards).toBe(3)
			t.expect(view.ShardLast).toBe("Body")
			screen:OnHit(7, 24, "Head", ahead(), false, false, 1.1)
			view = screen:Inspect()
			t.expect(view.Numbers).toEqual({ "54:Ink" }) -- the same number, still red
			t.expect(view.Shards).toBe(7)
			t.expect(view.ShardLast).toBe("Head")
			screen:Step({ Dt = 1 / 60, Now = 1.4, Camera = camera })
			t.expect(screen:Inspect().Shards).toBe(0) -- each lives 0.2 / 0.24 s
			screen:OnHit(9, 40, "Body", nil, false, false, 1.45) -- another enemy: its own number
			screen:OnHit(9, 10, nil, nil, true, false, 1.46) -- blocked (spawn protection): nothing, no shards
			t.expect(screen:Inspect().Shards).toBe(3)
			screen:OnHit(7, 89, "Body", ahead(), false, true, 1.5) -- the splat
			view = screen:Inspect()
			t.expect(view.Hits).toBe(4)
			t.expect(view.Numbers).toEqual({ "143:Ink", "40:Ink" })
			t.expect(view.Shards).toBe(8)
			t.expect(view.ShardLast).toBe("Kill")
			host:Destroy()
		end)

		t.it("(2026-10-28) Ink look: the splatted enemy's number holds, shrinks to 60 %, lingers, then fades; Look = Classic: no shards", function()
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
			screen:OnHit(7, 120, "Head", ahead(), false, true, 1) -- one shot that splats
			at(1.25) -- popped in, punched, settled; still holding
			local view = screen:Inspect()
			t.expect(view.ActiveNumbers).toBe(1)
			t.expect(view.NumberScales[1]).toBeCloseTo(1, 0.01)
			at(1.5) -- 0.15 s after the hold: shrunk to 60 %
			t.expect(screen:Inspect().NumberScales[1]).toBeCloseTo(CombatTextScreen.InkKillSmall, 0.01)
			at(1.85) -- lingering small
			t.expect(screen:Inspect().ActiveNumbers).toBe(1)
			at(2.12) -- hold 0.35 + shrink 0.1 + linger 0.45 + fade 0.15 = gone by 2.05
			t.expect(screen:Inspect().ActiveNumbers).toBe(0)
			-- the switch: Classic brings back the white / gold / red numbers, no shards
			holder:SetAttribute("Look", "Classic")
			screen:OnHit(8, 30, "Body", ahead(), false, false, 3)
			view = screen:Inspect()
			t.expect(view.Look).toBe("Classic")
			t.expect(view.Numbers).toEqual({ "30:White" })
			t.expect(view.Shards).toBe(0)
			host:Destroy()
		end)
"""),
])

# ---------------------------------------------------------------- FinalXPFeed.spec
xp2_title = 'itXP("XP2: the blot splats on in your team\'s ink and dries by 0.6 s, 4 droplets fly; GooFx = false: none", function()'
edit("FinalXPFeed.spec.lua", [
(xp2_title + """
			local xp, b = setup()
""", xp2_title + """
			-- (2026-10-28) a Kill line's streak throws droplets of its own (XP10's case counts those): off here
			local b = bench()
			local xpFrame = b.Screen:FindFirstChild("XPFeed")
			if xpFrame ~= nil then
				xpFrame:SetAttribute("KillStreak", false)
			end
			local xp = bind(b)
			xp:Step(frameAt(T0), { MapOpen = false })
"""),
("""			t.expect(XPFeed.Defaults.MaxLines).toBe(4)
			t.expect(XPFeed.Defaults.TouchMaxLines).toBe(2)
		end)
	end)
""", """			t.expect(XPFeed.Defaults.MaxLines).toBe(4)
			t.expect(XPFeed.Defaults.TouchMaxLines).toBe(2)
		end)

		itXP("XP10 (2026-10-28): the kill streak's pose: it splats in wide and flat, settles, then dries thin and is gone by 0.62 s", function()
			local _sx, _sy, a, _core = XPFeed.streakPose(-0.1)
			t.expect(a).toBe(0) -- not before its line shows
			local sx, sy, a1, core = XPFeed.streakPose(0.1)
			t.expect(a1).toBe(1)
			t.expect(sx).toBeGreaterThan(1) -- the outBack overshoot
			t.expect(sy).toBeLessThan(1)
			t.expect(core).toBe(1)
			sx, sy, a1, core = XPFeed.streakPose(0.27)
			t.expect(sx).toBeCloseTo(1, 1e-3)
			t.expect(sy).toBeCloseTo(1, 1e-3)
			t.expect(core).toBe(1)
			sx, sy, a1, core = XPFeed.streakPose(0.5)
			t.expect(core).toBe(0) -- the core dries first (0.18 s from 0.3 s)
			t.expect(a1).toBeGreaterThan(0)
			t.expect(sy).toBeLessThan(1)
			sx, sy, a1, core = XPFeed.streakPose(0.62)
			t.expect(a1).toBe(0)
		end)
	end)
"""),
("""		itXP("XP9: on phones the newest 2 lines, the feed 98.8 px higher (PhoneLayout off: as on PC); hidden under the big map", function()
""", """		itXP("XP10 (2026-10-28): a Kill line splats a goo streak in your ink behind it, throws droplets off both ends, dries by 0.62 s; no other line has one; KillStreak = false: none", function()
			local b = bench()
			local templates = b.Screen:FindFirstChild("XPFeed") and (b.Screen :: any).XPFeed:FindFirstChild("Templates")
			local template = if templates ~= nil then templates:FindFirstChild("Line") else nil
			if template == nil or template:FindFirstChild("Streak") == nil then
				-- the CONTRACT tree (no template yet) has no streak parts: nothing to draw
				local plain = bind(b)
				t.expect(plain:Inspect().KillStreak).toBe(false)
				plain:Destroy()
				b.Gui:Destroy()
				return
			end
			local xp = bind(b)
			xp:Step(frameAt(T0), { MapOpen = false })
			t.expect(xp:Inspect().KillStreak).toBe(true)
			xp:OnReward({ SPLAT, HEADSHOT }, T0)
			local show = T0 + CLEAR
			run(xp, T0, show + 0.1)
			local function lineOf(kind: string): any
				for _, l in xp:Inspect().Lines do
					if l.Kind == kind then
						return l
					end
				end
				return nil
			end
			local kill = lineOf("Splat")
			local streak = part(lineGui(b, kill.Id), "Streak") :: ImageLabel
			local core = part(lineGui(b, kill.Id), "StreakCore") :: ImageLabel
			t.expect(streak ~= nil and core ~= nil).toBe(true)
			t.expect(streak.Visible).toBe(true)
			t.expect(core.Visible).toBe(true)
			t.expect(same(streak.ImageColor3, PINK)).toBe(true) -- the viewer's team ink
			t.expect(kill.Streak).toBeGreaterThan(0.9)
			t.expect(kill.StreakWide).toBeGreaterThan(1) -- splatting in wide
			-- droplets: the blot's 4 and the streak's, 3 off each end
			local feed = b.Screen:FindFirstChild("XPFeed") :: Frame
			local drops = 0
			for _, d in feed:GetChildren() do
				if d.Name == "GooFx" and d:IsA("Frame") and d.Visible and same(d.BackgroundColor3, PINK) then
					drops += 1
				end
			end
			t.expect(drops).toBeGreaterThan(7)
			-- the headshot line (0.18 s later) has no streak
			run(xp, show + 0.1, show + 0.3)
			local head = lineOf("Headshot")
			t.expect(head.Streak).toBeNil()
			t.expect(part(lineGui(b, head.Id), "Streak")).toBeNil()
			-- dried away by 0.62 s
			run(xp, show + 0.3, show + 0.7)
			t.expect(lineOf("Splat").Streak).toBe(0)
			t.expect(streak.Visible).toBe(false)
			t.expect(core.Visible).toBe(false)
			xp:Destroy()
			b.Gui:Destroy()
			-- the switch: KillStreak = false, no streak
			local b2 = bench()
			local b2Feed = (b2.Screen :: any).XPFeed :: Instance
			b2Feed:SetAttribute("KillStreak", false)
			local off = bind(b2)
			off:OnReward({ SPLAT }, T0)
			run(off, T0, T0 + CLEAR + 0.1)
			t.expect(off:Inspect().KillStreak).toBe(false)
			t.expect(off:Inspect().Lines[1].Streak).toBeNil()
			t.expect(part(lineGui(b2, off:Inspect().Lines[1].Id), "Streak")).toBeNil()
			off:Destroy()
			b2.Gui:Destroy()
		end)

		itXP("XP9: on phones the newest 2 lines, the feed 98.8 px higher (PhoneLayout off: as on PC); hidden under the big map", function()
"""),
])
