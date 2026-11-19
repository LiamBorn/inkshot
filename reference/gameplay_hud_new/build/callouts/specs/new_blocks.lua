
	------------------------------------------------------------------------------------------------
	-- (2026-10-16) GameplayHUDNew: the countdown, the team call-out, the as-drawn arc, the points feed's switch
	------------------------------------------------------------------------------------------------

	local newTemplate, newWhy = hudNewTemplate()
	local itNew: (string, () -> ()) -> () = if newTemplate ~= nil
		then t.it
		else function(name: string, _body: () -> ())
			t.skip(name .. " [skipped: " .. newWhy .. "]", function() end)
		end

	-- A detached copy of the new HUD, shaped like the lead's template (Layout, Redesign, Countdown.Number,
	-- IncomingShot > Indicator with NoTint): the draft / live template already is; the raw import gets reshaped.
	local function newCopy(host: Instance): (ScreenGui, Instance)
		local gui = ScreenCloner.CloneScreen(newTemplate :: ScreenGui, host)
		gui:SetAttribute("Layout", "GameplayHUDNew")
		gui:SetAttribute("Redesign", true)
		local root = gui:FindFirstChild("Screen") :: Instance
		local countdown = root:FindFirstChild("Countdown") :: Instance
		local count = countdown:FindFirstChild("Count")
		if count ~= nil and countdown:FindFirstChild("Number") == nil then
			count.Name = "Number"
		end
		local shot = root:FindFirstChild("IncomingShot")
		if shot ~= nil and shot:IsA("ImageLabel") then
			local holder = Instance.new("Frame")
			holder.Name = "IncomingShot"
			holder.BackgroundTransparency = 1
			holder.AnchorPoint = shot.AnchorPoint
			holder.Position = shot.Position
			holder.Size = shot.Size
			shot.Name = "Indicator"
			shot.Position = UDim2.fromScale(0.5, 0.5)
			shot.Size = UDim2.fromScale(1, 1)
			shot.Parent = holder
			holder.Parent = root
		end
		local indicator = (root:FindFirstChild("IncomingShot") :: Instance):FindFirstChild("Indicator") :: Instance
		if indicator:GetAttribute("NoTint") == nil then
			indicator:SetAttribute("NoTint", true)
		end
		return gui, root
	end

	t.describe("(2026-10-16) GameplayHUDNew countdown", function()
		itNew("the clock's red ring while it counts; the box stamps on and pulses each second; the number stamps; pale red from 3; it bursts at 0", function()
			local host = Instance.new("Folder")
			local _, root = newCopy(host)
			UiFx.Configure({ ReducedMotion = false })
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local countdown = root:FindFirstChild("Countdown") :: GuiObject
			local ring = countdown:FindFirstChild("Ring") :: ImageLabel
			local number = countdown:FindFirstChild("Number") :: GuiObject
			local digits = textOf(number)
			t.expect(callouts:Inspect().CountdownLook).toBe("HudNew")
			callouts:Step(at(1), state({ Remaining = 10.4 }))
			t.expect(countdown.Visible).toBe(false)
			callouts:Step(at(2), state({ Remaining = 9.9 }))
			local seen = callouts:Inspect()
			t.expect(seen.Countdown).toBe("10")
			t.expect(seen.CountdownRing).toBe("ff4b4b")
			t.expect(ring.ImageColor3:ToHex()).toBe("ff4b4b")
			-- its first frame: the box at the Stamp's x1.6 (and the second's x1.08 pulse), the number at x1.6
			local box = countdown:FindFirstChild("PolishScale") :: UIScale
			local numberScale = number:FindFirstChild("PolishScale") :: UIScale
			local first = HudCallouts.newCountdownLook(0, 0, nil, false)
			t.expect(first.Scale).toBeCloseTo(STAMP.From * 1.08, 1e-3)
			t.expect(box.Scale).toBeCloseTo(first.Scale, 1e-3)
			t.expect(numberScale.Scale).toBeCloseTo(STAMP.From, 1e-3)
			-- landed (the Stamp at half speed: 0.36 s), the pulse dying away, the number settling
			callouts:Step(at(2.4), state({ Remaining = 9.5 }))
			t.expect(box.Scale).toBeCloseTo(1 + 0.08 * math.exp(-0.4 * 7), 1e-3)
			t.expect(numberScale.Scale).toBeCloseTo(InkSplat.land(0.4 * InkSplat.TimeScale, STAMP, 1).Scale, 1e-3)
			t.expect(digits.TextTransparency).toBeCloseTo(0, 1e-3)
			-- the next second: the number stamps from x1.6 again and the box pulses x1.08
			callouts:Step(at(3), state({ Remaining = 8.9 }))
			t.expect(callouts:Inspect().Countdown).toBe("9")
			t.expect(numberScale.Scale).toBeCloseTo(STAMP.From, 1e-3)
			t.expect(box.Scale).toBeCloseTo(1.08, 1e-3)
			t.expect(callouts:Inspect().CountdownRed).toBe(false)
			-- from 3 the number is pale red; the ring stays the clock's red
			callouts:Step(at(9), state({ Remaining = 2.9 }))
			t.expect(callouts:Inspect().Countdown).toBe("3")
			t.expect(callouts:Inspect().CountdownRed).toBe(true)
			t.expect(digits.TextColor3:ToHex()).toBe(HudCallouts.HotNumber:ToHex())
			t.expect(ring.ImageColor3:ToHex()).toBe("ff4b4b")
			-- 0: "0" shows, the box grows to x1.5 while it fades over 0.5 s, a white ink ring bursts out of it
			callouts:Step(at(12), state({ Remaining = 0 }))
			seen = callouts:Inspect()
			t.expect(seen.Countdown).toBe("0")
			t.expect(seen.CountdownBurst).toBe(true)
			local burst = root:FindFirstChild("CountdownBurst") :: Frame
			t.expect(burst).never.toBeNil()
			callouts:Step(at(12.25), state({ Remaining = 0 }))
			t.expect(box.Scale).toBeCloseTo(1.25, 1e-3)
			t.expect(digits.TextTransparency).toBeCloseTo(0.5, 1e-2)
			t.expect(burst.Visible).toBe(true)
			t.expect((burst:FindFirstChildOfClass("UIStroke") :: UIStroke).Color:ToHex()).toBe("ffffff")
			callouts:Step(at(12.6), state({ Remaining = 0 }))
			t.expect(callouts:Inspect().Countdown).toBeNil()
			t.expect(countdown.Visible).toBe(false)
			t.expect(burst.Visible).toBe(false)
			-- overtime / a new round's clock: no countdown, and a clock jumping back above 10 never bursts
			callouts:Step(at(20), state({ Remaining = 5.5 }))
			t.expect(callouts:Inspect().Countdown).toBe("6")
			callouts:Step(at(20.5), state({ Remaining = 120 }))
			t.expect(callouts:Inspect().Countdown).toBeNil()
			t.expect(callouts:Inspect().CountdownBurst).toBe(false)
			callouts:Step(at(21), state({ Remaining = 5, Overtime = true }))
			t.expect(callouts:Inspect().Countdown).toBeNil()
			callouts:Destroy()
			t.expect(root:FindFirstChild("CountdownBurst")).toBeNil()
			host:Destroy()
		end)

		itNew("Countdown.RingTint picks the ring's colour; RingTint = false keeps the old look on the new layout", function()
			local host = Instance.new("Folder")
			local _, root = newCopy(host)
			UiFx.Configure({ ReducedMotion = false })
			local countdown = root:FindFirstChild("Countdown") :: GuiObject
			countdown:SetAttribute("RingTint", Color3.fromHex("#00c8ff"))
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			callouts:Step(at(1), state({ Remaining = 9.9 }))
			t.expect(callouts:Inspect().CountdownRing).toBe("00c8ff")
			callouts:Destroy()
			local _, other = newCopy(host)
			local otherCountdown = other:FindFirstChild("Countdown") :: GuiObject
			otherCountdown:SetAttribute("RingTint", false)
			local old = HudCallouts.new(other) :: HudCallouts.HudCallouts
			t.expect(old:Inspect().CountdownLook).toBeNil()
			t.expect(other:FindFirstChild("CountdownBurst")).toBeNil()
			old:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("(2026-10-16) GameplayHUDNew call-out", function()
		itNew("TeamCallout: 'Magenta' stamps in its ink over a slime blob, 'Took Your Flag!' slides in 70 px; one centred line; 2.6 s, then it drips away", function()
			local host = Instance.new("Folder")
			local _, root = newCopy(host)
			UiFx.Configure({ ReducedMotion = false })
			InkSplat.Configure({ Tier = function(): string
				return "High"
			end })
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local callout = root:FindFirstChild("Callout") :: GuiObject
			local team = callout:FindFirstChild("Team") :: GuiObject
			local rest = callout:FindFirstChild("Rest") :: GuiObject
			local home = callout.Position
			t.expect(callout:FindFirstChild("Label")).toBeNil()
			t.expect(callouts:Inspect().CalloutLook).toBe("HudNew")
			local ink = Color3.fromHex("#e02cd8")
			callouts:TeamCallout("Magenta", ink, "Took Your Flag!", 1)
			callouts:Step(at(1), state())
			local seen = callouts:Inspect()
			t.expect(seen.Callout).toBe("Magenta Took Your Flag!")
			t.expect(seen.CalloutTeam).toBe("Magenta")
			t.expect(seen.CalloutRest).toBe("Took Your Flag!")
			t.expect(seen.CalloutInk).toBe(ink:ToHex())
			-- the team word in its ink (light -> ink -> dark), the rest as authored
			local teamText = textOf(team)
			t.expect(teamText.Text).toBe("Magenta")
			t.expect(textOf(rest).Text).toBe("Took Your Flag!")
			local gradient = teamText:FindFirstChildOfClass("UIGradient")
			if gradient ~= nil then
				t.expect(gradient.Color.Keypoints[2].Value:ToHex()).toBe(ink:ToHex())
				t.expect(gradient.Color.Keypoints[1].Value:ToHex()).toBe(HudCallouts.inkGradient(ink).Keypoints[1].Value:ToHex())
			else
				t.expect(teamText.TextColor3:ToHex()).toBe(ink:ToHex())
			end
			-- one line centred on the call-out: the team word ends a space before the rest begins
			local constraint = callout:FindFirstChildOfClass("UIAspectRatioConstraint")
			local aspect = if constraint ~= nil then constraint.AspectRatio else 666 / 91
			local line = HudCallouts.calloutLine("Magenta", "Took Your Flag!", team.Size.Y.Scale, aspect)
			t.expect((line.TeamRight - line.TeamWidth + line.RestLeft + line.RestWidth) / 2).toBeCloseTo(0.5, 1e-4)
			t.expect(line.RestLeft > line.TeamRight).toBe(true)
			t.expect(team.Position.X.Scale + team.Size.X.Scale * (1 - team.AnchorPoint.X)).toBeCloseTo(line.TeamRight, 1e-4)
			t.expect(team.Size.X.Scale >= line.TeamWidth).toBe(true)
			t.expect(rest.Size.X.Scale >= line.RestWidth).toBe(true)
			t.expect(teamText.TextXAlignment).toBe(Enum.TextXAlignment.Right)
			t.expect(textOf(rest).TextXAlignment).toBe(Enum.TextXAlignment.Left)
			-- its first frame: the word at x1.6, the rest 70 px to the right and not out yet
			local slam = team:FindFirstChild("SlamScale") :: UIScale
			t.expect(slam.Scale).toBeCloseTo(STAMP.From, 1e-3)
			local px = 1 / (91 * aspect)
			local function restLeft(): number
				return rest.Position.X.Scale - rest.Size.X.Scale * rest.AnchorPoint.X
			end
			t.expect(restLeft()).toBeCloseTo(line.RestLeft + 70 * px, 1e-4)
			t.expect(textOf(rest).TextTransparency).toBeCloseTo(1, 1e-3)
			-- 7 droplets fly off the blob (High graphics)
			local layer = root:FindFirstChild("InkFx") :: Instance
			local drops = 0
			for _, child in layer:GetChildren() do
				if child.Name == "Droplet" then
					drops += 1
				end
			end
			t.expect(drops).toBe(7)
			-- 0.2 s: the slime blob at its strongest (42 %) behind the word, in its ink
			callouts:Step(at(1.2), state())
			local blob = callout:FindFirstChild("Blob") :: ImageLabel
			t.expect(blob.Visible).toBe(true)
			t.expect(blob.ImageColor3:ToHex()).toBe(ink:ToHex())
			t.expect(blob.ImageTransparency).toBeCloseTo(1 - 0.42, 1e-3)
			t.expect(blob.Position.X.Scale).toBeCloseTo(line.TeamCentre, 1e-4)
			-- 0.4 s: the word has landed, the rest is in place
			callouts:Step(at(1.4), state())
			t.expect(slam.Scale).toBeCloseTo(1, 1e-3)
			t.expect(team.Rotation).toBeCloseTo(0, 1e-3)
			t.expect(restLeft()).toBeCloseTo(line.RestLeft, 1e-4)
			t.expect(textOf(rest).TextTransparency).toBeCloseTo(0, 1e-3)
			-- it holds 2.6 s from its start; then it drips away: halfway it has fallen 6.5 px at half strength
			callouts:Step(at(3.5), state())
			t.expect(callout.Position).toBe(home)
			t.expect(blob.Visible).toBe(false) -- the blob went long ago (0.9 s)
			callouts:Step(at(1 + HudCallouts.CalloutHold + HudCallouts.CalloutDrip / 2), state())
			t.expect(callout.Position.Y.Scale).toBeCloseTo(home.Y.Scale + 26 * 0.25 / 91 * callout.Size.Y.Scale, 1e-5)
			t.expect(teamText.TextTransparency).toBeCloseTo(0.5, 1e-2)
			callouts:Step(at(1 + HudCallouts.CalloutHold + HudCallouts.CalloutDrip + 0.05), state())
			t.expect(callouts:Inspect().Callout).toBeNil()
			t.expect(callout.Visible).toBe(false)
			callouts:Destroy()
			t.expect(callout:FindFirstChild("Blob")).toBeNil() -- the runtime blob goes with it
			host:Destroy()
		end)

		itNew("the other call-outs show in Rest alone, centred, without the blob: '1 Minute Left!', QUEST COMPLETE!", function()
			local host = Instance.new("Folder")
			local _, root = newCopy(host)
			UiFx.Configure({ ReducedMotion = false })
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local callout = root:FindFirstChild("Callout") :: GuiObject
			local team = callout:FindFirstChild("Team") :: GuiObject
			local rest = callout:FindFirstChild("Rest") :: GuiObject
			callouts:Step(at(1), state({ Remaining = 60.2 }))
			callouts:Step(at(2), state({ Remaining = 59.8 }))
			local seen = callouts:Inspect()
			t.expect(seen.Callout).toBe("1 Minute Left!")
			t.expect(seen.CalloutTeam).toBeNil()
			t.expect(seen.CalloutRest).toBe("1 Minute Left!")
			t.expect(team.Visible).toBe(false)
			t.expect(textOf(rest).TextXAlignment).toBe(Enum.TextXAlignment.Center)
			-- once it has slid in (0.36 s), its words sit centred on the call-out
			callouts:Step(at(2.5), state({ Remaining = 59.4 }))
			t.expect(rest.Position.X.Scale - rest.Size.X.Scale * (rest.AnchorPoint.X - 0.5)).toBeCloseTo(0.5, 1e-4)
			local blob = callout:FindFirstChild("Blob") :: ImageLabel
			t.expect(blob.Visible).toBe(false)
			t.expect(callout.Visible).toBe(true)
			-- the quest call-out takes the free slot: its title in Rest
			callouts:QuestComplete({ Key = "q1", Text = "Splat 5 enemies", Amount = 500, Kind = "Coins" }, 10)
			callouts:Step(at(10), state({ Remaining = 40 }))
			seen = callouts:Inspect()
			t.expect(seen.Callout).toBe(HudCallouts.QuestTitle)
			t.expect(seen.CalloutRest).toBe(HudCallouts.QuestTitle)
			t.expect((seen.Quest :: any).Title).toBe(HudCallouts.QuestTitle)
			-- a team call-out after it: the team word comes back, left of the rest
			callouts:TeamCallout("Lime", Color3.fromHex("#a6f01a"), "Captured The Flag!", 11)
			callouts:Step(at(11), state({ Remaining = 39 }))
			t.expect(callouts:Inspect().Callout).toBe("Lime Captured The Flag!")
			t.expect(team.Visible).toBe(true)
			t.expect(textOf(rest).TextXAlignment).toBe(Enum.TextXAlignment.Left)
			callouts:Destroy()
			host:Destroy()
		end)

		it("TeamCallout on a call-out with a Label (the parked templates): the whole line in the Label, today's motion", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			UiFx.Configure({ ReducedMotion = false })
			local root = gui:FindFirstChild("Screen") :: Instance
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local seen = callouts:Inspect()
			t.expect(seen.CalloutLook).toBeNil()
			t.expect(seen.CountdownLook).toBeNil()
			callouts:TeamCallout("Magenta", Color3.fromHex("#e02cd8"), "Took Your Flag!", 1)
			callouts:Step(at(1.5), state())
			t.expect(callouts:Inspect().Callout).toBe("Magenta Took Your Flag!")
			local label = (root:FindFirstChild("Callout") :: Instance):FindFirstChild("Label") :: Instance
			t.expect(textOf(label).Text).toBe("Magenta Took Your Flag!")
			t.expect(root:FindFirstChild("CountdownBurst")).toBeNil()
			callouts:Destroy()
			host:Destroy()
		end)

		t.it("inkName: the palette's ink name for a team (by palette, its Id or the team's ink)", function()
			t.expect(HudCallouts.inkName(2, "LimeMagenta")).toBe("Magenta")
			t.expect(HudCallouts.inkName(1, "LimeMagenta")).toBe("Lime")
			t.expect(HudCallouts.inkName(1)).toBe("Tangerine") -- TeamConfig.DefaultPaletteId
			t.expect(HudCallouts.inkName(2, Color3.fromHex("#e02cd8"))).toBe("Magenta")
			t.expect(HudCallouts.inkName(2, Color3.fromHex("#2a52ff"))).toBe("Sea") -- the colourblind palette
			t.expect(HudCallouts.inkName(2, TeamConfig.Palettes[3])).toBe("Grape")
			t.expect(HudCallouts.inkName(3, "LimeMagenta")).toBe("")
			t.expect(HudCallouts.inkName(1, "NoSuchPalette")).toBe("")
		end)
	end)

	t.describe("(2026-10-16) GameplayHUDNew damage arc", function()
		local function arcImage(stage: Instance): ImageLabel?
			local layer = stage:FindFirstChild("DamageArcs")
			for _, child in (if layer ~= nil then layer:GetChildren() else {}) do
				if child:IsA("ImageLabel") and child.Visible then
					return child
				end
			end
			return nil
		end

		local function camera(): Camera
			local made = Instance.new("Camera")
			made.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, -1))
			return made
		end

		itNew("NoTint: the pink arc as drawn for every shooter; it pops 0.55 -> 1.08 -> 1 about the ring's centre with a jelly wobble", function()
			local host = Instance.new("Folder")
			local _, root = newCopy(host)
			UiFx.Configure({ ReducedMotion = false })
			local indicator = (root:FindFirstChild("IncomingShot") :: Instance):FindFirstChild("Indicator") :: ImageLabel
			local drawn = indicator.ImageColor3:ToHex()
			local stage = Instance.new("Frame")
			stage.Size = UDim2.fromOffset(1920, 1080)
			stage.Parent = host
			local overlay = DamageArcs.new(stage, { Indicator = indicator })
			local view = camera()
			local function step(now: number)
				overlay:Step({ Now = now, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
			end
			local seen = overlay:Inspect()
			t.expect(seen.Tinted).toBe(false)
			t.expect(seen.JellyPop).toBe(true)
			local cobalt = Color3.fromHex("#2f5bff")
			overlay:OnDamage(4, Vector3.new(0, 0, -20), cobalt, 40, 1) -- straight ahead
			step(1) -- it fades in from its next frame
			step(1.05)
			local row = overlay:Inspect().Arcs[1]
			t.expect(row.Tint).toBe(drawn) -- never the shooter's ink
			t.expect(row.Jelly).toBeCloseTo(DamageArcs.JellyFrom, 1e-3)
			-- it comes out from the crosshair: its middle at 0.55 of the ring's radius
			local image = arcImage(stage) :: ImageLabel
			t.expect(image.Position.X.Scale).toBeCloseTo(0.5, 1e-4)
			t.expect(image.Position.Y.Scale).toBeCloseTo(0.5 - DamageArcs.Geometry.Radius * DamageArcs.JellyFrom, 1e-4)
			-- the peak (0.18 s): x1.08 with the wobble
			step(1.05 + 0.18)
			local s, w = DamageArcs.jelly(0.18, DamageArcs.JellyFrom)
			t.expect(s).toBeCloseTo(DamageArcs.JellyPeak, 1e-6)
			t.expect(overlay:Inspect().Arcs[1].Jelly).toBeCloseTo(s * w, 1e-3)
			-- settled, still as drawn
			step(1.05 + 1.5)
			row = overlay:Inspect().Arcs[1]
			t.expect(math.abs(row.Jelly - 1) < 0.01).toBe(true)
			t.expect(row.Tint).toBe(drawn)
			-- a hit while it shows re-pops it from 0.9 (and a hit during that pop doesn't restart it)
			overlay:OnDamage(4, Vector3.new(0, 0, -20), cobalt, 10, 2.6)
			step(2.6)
			t.expect(overlay:Inspect().Arcs[1].Jelly).toBeCloseTo(DamageArcs.JellyAgain, 1e-3)
			overlay:OnDamage(4, Vector3.new(0, 0, -20), cobalt, 10, 2.7)
			step(2.7)
			local again, wobble = DamageArcs.jelly(0.1, DamageArcs.JellyAgain)
			t.expect(overlay:Inspect().Arcs[1].Jelly).toBeCloseTo(again * wobble, 1e-3)
			-- the live rules stay: it lingers (6 s at 80 %) and fades when the shooter is splatted
			step(2.7 + 4)
			t.expect(overlay:Inspect().Count).toBe(1)
			overlay:Step({ Now = 7, Dt = 1 / 60, Camera = view, Origin = Vector3.zero, Alive = function(_id: number): boolean?
				return false
			end })
			overlay:Step({ Now = 7.5, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
			t.expect(overlay:Inspect().Count).toBe(0)
			overlay:Destroy()
			host:Destroy()
		end)

		itNew("RingRadius puts the arc where the frame draws it; JellyPop = false keeps today's pop; without NoTint it is tinted as today", function()
			local host = Instance.new("Folder")
			local _, root = newCopy(host)
			UiFx.Configure({ ReducedMotion = false })
			local indicator = (root:FindFirstChild("IncomingShot") :: Instance):FindFirstChild("Indicator") :: ImageLabel
			local drawn = indicator.ImageColor3:ToHex()
			indicator:SetAttribute("RingRadius", 67.5)
			indicator:SetAttribute("JellyPop", false)
			local stage = Instance.new("Frame")
			stage.Size = UDim2.fromOffset(1920, 1080)
			stage.Parent = host
			local overlay = DamageArcs.new(stage, { Indicator = indicator })
			local view = camera()
			local seen = overlay:Inspect()
			t.expect(seen.RingRadius).toBe(67.5)
			t.expect(seen.JellyPop).toBe(false)
			t.expect(seen.Tinted).toBe(false)
			local cobalt = Color3.fromHex("#2f5bff")
			overlay:OnDamage(4, Vector3.new(0, 0, -20), cobalt, 40, 1)
			overlay:Step({ Now = 1, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
			overlay:Step({ Now = 1.05, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
			local image = arcImage(stage) :: ImageLabel
			t.expect(image.Position.Y.Scale).toBeCloseTo(0.5 - 67.5 / (DamageArcs.Geometry.LayerScale * 1080), 1e-4)
			local row = overlay:Inspect().Arcs[1]
			t.expect(row.Jelly).toBeNil()
			t.expect(row.Tint).toBe(drawn)
			overlay:Destroy()
			-- the parked templates' white arrow (no NoTint): the shooter's ink, no jelly, today's ring
			indicator:SetAttribute("NoTint", nil)
			indicator:SetAttribute("JellyPop", nil)
			indicator:SetAttribute("RingRadius", nil)
			local tinted = DamageArcs.new(stage, { Indicator = indicator })
			seen = tinted:Inspect()
			t.expect(seen.Tinted).toBe(true)
			t.expect(seen.JellyPop).toBe(false)
			tinted:OnDamage(4, Vector3.new(0, 0, -20), cobalt, 40, 1)
			tinted:Step({ Now = 1, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
			tinted:Step({ Now = 1.05, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
			t.expect(tinted:Inspect().Arcs[1].Tint).toBe(cobalt:ToHex())
			local arc = arcImage(stage) :: ImageLabel
			t.expect(arc.Position.Y.Scale).toBeCloseTo(0.5 - DamageArcs.Geometry.Radius, 1e-4)
			tinted:Destroy()
			host:Destroy()
		end)

		t.it("jelly: 0.55 -> 1.08 at 0.18 s -> 1 at 0.38 s; the wobble dies away", function()
			local s0, w0 = DamageArcs.jelly(0)
			t.expect(s0).toBeCloseTo(0.55, 1e-6)
			t.expect(w0).toBeCloseTo(1, 1e-6)
			t.expect((DamageArcs.jelly(0.18))).toBeCloseTo(1.08, 1e-6)
			t.expect((DamageArcs.jelly(0.38))).toBeCloseTo(1, 1e-6)
			local s9, w9 = DamageArcs.jelly(9)
			t.expect(s9).toBe(1)
			t.expect(w9).toBe(1)
			local _, w1 = DamageArcs.jelly(0.08)
			t.expect(math.abs(w1 - 1) > 0.03).toBe(true) -- it wobbles early on
		end)
	end)

	t.describe("(2026-10-16) GameplayHUDNew points feed switch", function()
		t.it("SetPointsFeedEnabled(false): no '+5p' feed for splats / assists, damage numbers stay; PointsFeedOnHudNew = true overrides", function()
			local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local template = if folder ~= nil then folder:FindFirstChild("CombatTextScreen") else nil
			if template == nil or not template:IsA("ScreenGui") then
				t.fail("no CombatTextScreen template")
				return
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(template, host)
			local screen = CombatTextScreen.new(gui)
			local camera = workspace.CurrentCamera
			local magenta = Color3.fromHex("#e02cd8")
			local reward = KillRewards.forSplat(false, 1, nil)
			t.expect(screen:Inspect().FeedEnabled).toBe(true) -- on by default
			screen:SetPointsFeedEnabled(false)
			screen:OnHit(7, 30, "Body", Vector3.new(0, 5, 0), false, false, 1)
			screen:OnKill(7, "P7", reward, 1.1, magenta)
			screen:OnAssist(9, KillRewards.forAssist(nil), 1.2, magenta)
			screen:Step({ Dt = 1 / 60, Now = 1.3, Camera = camera })
			local view = screen:Inspect()
			t.expect(view.FeedEnabled).toBe(false)
			t.expect(view.FeedShown).toBe(false)
			t.expect(view.FeedSkipped).toBe(2)
			t.expect(view.ActiveNumbers).toBe(1) -- the damage number stays
			-- back on: it shows; switched off while it shows: it goes at once
			screen:SetPointsFeedEnabled(true)
			screen:OnKill(8, "P8", reward, 2, magenta)
			screen:Step({ Dt = 1 / 60, Now = 2.1, Camera = camera })
			t.expect(screen:Inspect().FeedShown).toBe(true)
			screen:SetPointsFeedEnabled(false)
			t.expect(screen:Inspect().FeedShown).toBe(false)
			-- the rollback: the module's PointsFeedOnHudNew = true keeps the feed on whatever MatchHud asks
			local module = MatchHudFolder.Screens.CombatTextScreen
			local before = module:GetAttribute("PointsFeedOnHudNew")
			module:SetAttribute("PointsFeedOnHudNew", true)
			local ok, problem = pcall(function()
				t.expect(screen:Inspect().FeedEnabled).toBe(true)
				screen:OnKill(10, "P10", reward, 5, magenta)
				screen:Step({ Dt = 1 / 60, Now = 5.1, Camera = camera })
				t.expect(screen:Inspect().FeedShown).toBe(true)
			end)
			module:SetAttribute("PointsFeedOnHudNew", before)
			host:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)
	end)
