	t.describe("Announce: the ability banner (lane B, N8)", function()
		t.it("'<Ability> ready!': the icon ringed in its rarity's ink, the name in its gradient, the key cap; 1.7 s", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			announce:Step(frame(1), VISIBLE)
			announce:AbilityReady("X", "TidalSlam", "Rare", 1.5)
			announce:Step(frame(1.5), VISIBLE)
			local banner = announce:Inspect().Banner :: any
			t.expect(banner.Text).toBe("Tidal Slam ready!")
			t.expect(banner.Tier).toBe("Rare")
			t.expect(banner.KeyText ~= "").toBe(true)
			local root = screen:FindFirstChild("Announce") :: Frame
			local look = Goo.rarity("Rare")
			t.expect((path(root, "LaneB.Unit.Icon.Ring") :: Frame).BackgroundColor3:ToHex()).toBe(look.Ink:ToHex())
			local gradient = (path(root, "LaneB.Unit.AbilityName") :: Instance):FindFirstChildOfClass("UIGradient") :: UIGradient
			t.expect(gradient.Color.Keypoints[2].Value:ToHex()).toBe(look.Gradient.Keypoints[2].Value:ToHex())
			t.expect((path(root, "LaneB.Unit.Icon.Image") :: ImageLabel).Image).toBe("rbxassetid://77976707559129")
			t.expect((path(root, "LaneB.Unit.AbilityName") :: TextLabel).Text).toBe("Tidal Slam")
			t.expect((path(root, "LaneB.Unit.Rest") :: TextLabel).Text).toBe(" ready!")
			t.expect((path(root, "LaneB.Unit.Key") :: Frame).Visible).toBe(true)
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(true)
			local plate = path(root, "LaneB.Unit.Plate") :: Frame
			t.expect(plate.Size.X.Scale).toBeCloseTo(banner.Stretch, 1e-4)
			-- the icon pops (x0.85 -> 1.05 -> 1), the plate lands like lane A
			local iconScale = (path(root, "LaneB.Unit.Icon") :: Instance):FindFirstChild("PopScale") :: UIScale
			announce:Step(frame(1.5 + 0.04 + 0.121), VISIBLE)
			t.expect(iconScale.Scale).toBeCloseTo(1.05, 2e-2)
			announce:Step(frame(2.2), VISIBLE)
			t.expect(iconScale.Scale).toBeCloseTo(1, 1e-4)
			-- 1.7 s, then it dries; the lane is free 0.35 s later
			announce:Step(frame(1.5 + 1.7 + 0.36), VISIBLE)
			t.expect(announce:Inspect().Banner).toBeNil()
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(false)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("a newer banner cuts the one showing; on touch there is no key cap; nothing while the HUD is away", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			announce:Step(frame(1, "Touch"), VISIBLE)
			announce:AbilityReady("X", "TidalSlam", "Rare", 1)
			announce:Step(frame(1.2, "Touch"), VISIBLE)
			t.expect((announce:Inspect().Banner :: any).KeyText).toBe("")
			local root = screen:FindFirstChild("Announce") :: Frame
			t.expect((path(root, "LaneB.Unit.Key") :: Frame).Visible).toBe(false)
			announce:AbilityReady("G", "InkGrenade", nil, 1.5)
			announce:Step(frame(1.5, "Touch"), VISIBLE)
			t.expect((announce:Inspect().Banner :: any).Text).toBe("Tidal Slam ready!")
			t.expect((announce:Inspect().Banner :: any).Leaving).toBe(true)
			t.expect(announce:Inspect().BannerQueue[1]).toBe("Ink Grenade ready!")
			announce:Step(frame(1.5 + 0.36, "Touch"), VISIBLE)
			local grenade = announce:Inspect().Banner :: any
			t.expect(grenade.Text).toBe("Ink Grenade ready!")
			t.expect(grenade.Tier).toBe("Common") -- ItemRarity's tier when none is given
			-- the map open: no banner
			announce:Step(frame(5, "Touch"), { Visible = true, MapOpen = true })
			announce:AbilityReady("X", "TidalSlam", "Rare", 5)
			announce:Step(frame(5.1, "Touch"), VISIBLE)
			t.expect(announce:Inspect().Banner).toBeNil()
			-- unknown slots and the SOON slot never show
			announce:AbilityReady("Z", "RainCloud", "Uncommon", 6)
			announce:Step(frame(6.1, "Touch"), VISIBLE)
			t.expect(announce:Inspect().Banner).toBeNil()
			announce:Destroy()
			host:Destroy()
		end)
	end)

	-- HudCallouts on a Design = "Final" copy of the live HUD (or the lead's draft)
	local template, why = hudTemplate()
	local it: (string, () -> ()) -> () = if template ~= nil
		then t.it
		else function(name: string, _body: () -> ())
			t.skip(name .. " [skipped: " .. why .. "]", function() end)
		end

	local function copy(host: Instance, final: boolean): (ScreenGui, Instance)
		local gui = ScreenCloner.CloneScreen(template :: ScreenGui, host)
		gui:SetAttribute("Design", if final then "Final" else "Trythis")
		return gui, gui:FindFirstChild("Screen") :: Instance
	end

	t.describe("HudCallouts on a Final template", function()
		it("shows no special pill; notifications become call-outs; no team call-out; no streak banner line", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local _, root = copy(host, true)
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			t.expect(callouts:Inspect().Final).toBe(true)
			t.expect(callouts:HasPrompt()).toBe(true)
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
			callouts:Step({ Now = 2, Dt = 1 / 60 }, state({ SpecialReady = true }))
			callouts:Step({ Now = 2.5, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Prompt).toBeNil()
			t.expect(#callouts:Inspect().PromptQueue).toBe(0)
			local prompt = root:FindFirstChild("SpecialPrompt")
			t.expect(prompt == nil or not (prompt :: GuiObject).Visible).toBe(true)
			-- GO!: the call-out, Rest alone
			callouts:Notify("GO!", 3, 2.6)
			callouts:Step({ Now = 3.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Callout).toBe("GO!")
			t.expect(root:GetAttribute("SpotCallout")).toBe(true)
			-- the special's own prompt (priority 2) is lane B's
			callouts:Notify("Special Ability! Press X", 3.2, 3.2, 2)
			t.expect(#callouts:Inspect().PromptQueue).toBe(0)
			-- a team call-out shows nothing (the plate shows flag lines)
			callouts:Step({ Now = 7, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Callout).toBeNil()
			callouts:TeamCallout("Pink", PINK, "Took Your Flag!", 7)
			callouts:Step({ Now = 7.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Callout).toBeNil()
			-- the viewer's streak line is the plate's (D10); a chain line still shows
			callouts:Banner("Splat Streak x5", "Streak", 8)
			t.expect(#callouts:Inspect().BannerQueue).toBe(0)
			callouts:Banner("Double Splat", "Chain", 8)
			callouts:Step({ Now = 8.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Banner).toBe("Double Splat")
			t.expect(root:GetAttribute("SpotBanner")).toBe(true)
			callouts:Destroy()
			host:Destroy()
		end)

		it("shares the spot with the plate: banner lines wait / give way, a call-out waits for a flag plate, the ring waits", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local _, root = copy(host, true)
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
			-- a plate is up: a banner line waits (and doesn't go stale meanwhile)
			root:SetAttribute("SpotPlate", true)
			callouts:Banner("Revenge", "Revenge", 1)
			callouts:Step({ Now = 1.2, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Banner).toBeNil()
			callouts:Step({ Now = 5.5, Dt = 1 / 60 }, state())
			root:SetAttribute("SpotPlate", false)
			callouts:Step({ Now = 5.6, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Banner).toBe("Revenge")
			-- a flag plate comes in: the line that just popped in gives way and shows again after
			root:SetAttribute("SpotPlate", true)
			root:SetAttribute("SpotPlateFlag", true)
			callouts:Step({ Now = 5.7, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().BannerQueue[1]).toBe("Revenge")
			-- a call-out waits for the flag plate, then starts
			callouts:Notify("OVERTIME!", 6, 2.6)
			t.expect(callouts:Inspect().CalloutPending).toBe("OVERTIME!")
			t.expect(root:GetAttribute("SpotCallout")).toBe(true)
			callouts:Step({ Now = 6.5, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Callout).toBeNil()
			root:SetAttribute("SpotPlate", false)
			root:SetAttribute("SpotPlateFlag", false)
			callouts:Step({ Now = 8, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().CalloutPending).toBeNil()
			callouts:Step({ Now = 8.1, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Callout).toBe("OVERTIME!")
			callouts:Step({ Now = 12, Dt = 1 / 60 }, state())
			-- the countdown: SpotCountdown while it counts; the ring waits while a plate is up and lands again after
			callouts:Step({ Now = 20, Dt = 1 / 60 }, state({ Remaining = 9.5 }))
			t.expect(root:GetAttribute("SpotCountdown")).toBe(true)
			t.expect(callouts:Inspect().Countdown).toBe("10")
			root:SetAttribute("SpotPlate", true)
			callouts:Step({ Now = 20.5, Dt = 1 / 60 }, state({ Remaining = 9 }))
			t.expect(callouts:Inspect().Countdown).toBeNil()
			t.expect(callouts:Inspect().CountdownHeld).toBe(true)
			root:SetAttribute("SpotPlate", false)
			callouts:Step({ Now = 21, Dt = 1 / 60 }, state({ Remaining = 8.5 }))
			t.expect(callouts:Inspect().Countdown).toBe("9")
			t.expect(callouts:Inspect().CountdownHeld).toBe(false)
			callouts:Destroy()
			t.expect(root:GetAttribute("SpotCountdown")).toBeNil()
			host:Destroy()
		end)

		it("hands its kill-banner lines to the announcement stack when one is bound (AnnounceStack); shows them itself without", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local _, root = copy(host, true)
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
			root:SetAttribute("AnnounceStack", true) -- (Announce sets it while it is bound)
			callouts:Banner("Double Splat", "Chain", 2)
			callouts:Banner("Revenge", "Revenge", 2)
			callouts:Banner("Splat Streak x5", "Streak", 2) -- never: the stack shows every streak itself (D10)
			t.expect(root:GetAttribute("AnnounceStackInbox")).toBe("Chain\t2.000\tDouble Splat\nRevenge\t2.000\tRevenge")
			callouts:Step({ Now = 2.1, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Banner).toBeNil()
			t.expect(#callouts:Inspect().BannerQueue).toBe(0)
			t.expect(root:GetAttribute("SpotBanner")).toBe(false)
			t.expect((root:FindFirstChild("KillBanner") :: GuiObject).Visible).toBe(false)
			-- without a stack it shows its own banner, as before
			root:SetAttribute("AnnounceStack", nil)
			callouts:Banner("Shutdown", "Shutdown", 3)
			callouts:Step({ Now = 3.1, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Banner).toBe("Shutdown")
			callouts:Destroy()
			host:Destroy()
		end)

		it("with Announce on the same screen: the banner lines land in the stack; a call-out cuts its rows", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local gui, root = copy(host, true)
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = root, store = store, gui = gui, feats = feats })
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local function tick(now: number)
				announce:Step(frame(now), VISIBLE) -- MatchHud steps GameplayHUDNew (Final) before the call-outs
				callouts:Step({ Now = now, Dt = 1 / 60 }, state())
			end
			tick(1)
			splats(feats, 3, 5, 1.1)
			callouts:Banner("Double Splat", "Chain", 1.1)
			tick(2)
			-- yours (the kill banner's line) on top; Eva's streak lands under it 0.5 s later
			local inspect = announce:Inspect()
			t.expect((inspect.Line :: any).Text).toBe("Double Splat")
			t.expect(callouts:Inspect().Banner).toBeNil() -- HudCallouts shows none: it handed the line over
			t.expect((root:FindFirstChild("KillBanner") :: GuiObject).Visible).toBe(false)
			tick(2.5)
			t.expect(rowNamed(announce:Inspect(), "EVA_COOKIE24 IS ON A 5 SPLAT STREAK").Slot).toBe(2)
			callouts:Notify("1 MINUTE LEFT!", 2.6, 2.6)
			tick(2.65)
			tick(2.7)
			t.expect(callouts:Inspect().Callout).toBe("1 MINUTE LEFT!")
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, "Double Splat").Leaving).toBe(true)
			t.expect(rowNamed(inspect, "EVA_COOKIE24 IS ON A 5 SPLAT STREAK").Leaving).toBe(true)
			callouts:Destroy()
			announce:Destroy()
			t.expect(root:GetAttribute("AnnounceStack")).toBeNil()
			host:Destroy()
		end)
	end)


	-- the Final template once Announce is baked into it: the lead's draft before the swap, the live one after
	local templates = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local draftsFolder = if templates ~= nil then templates:FindFirstChild("Drafts") else nil
	local draft: Instance? = if draftsFolder ~= nil then draftsFolder:FindFirstChild("GameplayHUDScreen_Final") else nil
	if draft == nil and templates ~= nil then
		local live = templates:FindFirstChild("GameplayHUDScreen")
		draft = if live ~= nil and live:GetAttribute("Design") == "Final" then live else nil
	end
	local baked = draft ~= nil and draft:IsA("ScreenGui") and path(draft, "Screen.Announce") ~= nil
	local itDraft: (string, () -> ()) -> () = if baked
		then t.it
		else function(name: string, _body: () -> ())
			t.skip(name .. " [skipped: no Final template (Drafts.GameplayHUDScreen_Final or a live Design = Final) with a baked Screen.Announce]", function() end)
		end

	t.describe("Announce on the Final template", function()
		itDraft("binds the baked Screen.Announce of the Final template and draws on it", function()
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(draft :: ScreenGui, host)
			t.expect(gui:GetAttribute("Design")).toBe("Final")
			local screen = gui:FindFirstChild("Screen") :: Instance
			local root = screen:FindFirstChild("Announce") :: Frame
			t.expect(root:GetAttribute("BakedBy")).toBe(Announce.BakedBy)
			local loose = {}
			for _, part in (path(draft :: Instance, "Screen.Announce") :: Instance):GetDescendants() do
				if part:IsA("GuiObject") and (part.AnchorPoint.X ~= 0.5 or part.AnchorPoint.Y ~= 0.5) then
					table.insert(loose, part.Name)
				end
				if part:GetAttribute("AnnounceRuntime") ~= nil or not part.Archivable then
					table.insert(loose, part.Name .. " (runtime)")
				end
			end
			t.expect(table.concat(loose, ", ")).toBe("")
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			t.expect(announce:Inspect().Built).toBe(false)
			-- lane A in the kill banner's look: the template's slash, its words' font
			local banner = screen:FindFirstChild("KillBanner")
			local slash = if banner ~= nil then banner:FindFirstChild("Slash") else nil
			if slash ~= nil and slash:IsA("ImageLabel") then
				t.expect((path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel).Image).toBe(slash.Image)
			end
			t.expect(path(root, "LaneA.Unit2") ~= nil).toBe(true) -- the stack's rows (runtime copies)
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(false)
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(false)
			announce:Step(frame(1), VISIBLE)
			splats(feats, 3, 5, 1.1)
			announce:AbilityReady("X", "TidalSlam", "Rare", 2)
			announce:Step(frame(2), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect((announce:Inspect().Banner :: any).Text).toBe("Tidal Slam ready!")
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(true)
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(true)
			t.expect(screen:GetAttribute("SpotPlate")).toBe(true)
			announce:Destroy()
			t.expect(path(root, "LaneA.Unit2")).toBeNil()
			host:Destroy()
		end)
	end)

	t.describe("Announce with HudCallouts on a Final template", function()
		it("a 5-splat streak reached inside a run of kill banners lands in the stack at once (the lead's repro, 10-21)", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local gui, root = copy(host, true)
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = root, store = store, gui = gui, feats = feats })
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			-- your splats: two lone ones, then seven 1 s apart: Double / Triple / Quad / Multi Splat ..., each taking over the
			-- chain line; the streak reaches 5 at 15 s. They used to hold the streak off until about 21-22 s; now they share
			-- the stack
			local kills = { 1, 7, 13, 14, 15, 16, 17, 18, 19 }
			local streak = "LIAMBORN IS ON A 5 SPLAT STREAK"
			local nextKill, victim = 1, 100
			local queuedAt: number?, shownAt: number? = nil, nil
			local bannerShown, most = false, 0
			local clock = 0
			while clock < 30 do
				clock += 1 / 30
				while nextKill <= #kills and kills[nextKill] <= clock do
					victim += 1
					for _, line in feats:OnElimination({ VictimId = victim, KillerId = 1 }, 1, clock) do
						callouts:Banner(line.Text, line.Kind, clock) -- (HudCallouts drops "Splat Streak xN" on Final)
					end
					nextKill += 1
				end
				announce:Step(frame(clock), VISIBLE) -- MatchHud steps GameplayHUDNew (Final) before the call-outs
				callouts:Step({ Now = clock, Dt = 1 / 30 }, state())
				local inspect = announce:Inspect()
				local row = rowNamed(inspect, streak)
				if queuedAt == nil and (row ~= nil or table.find(inspect.Queue, streak) ~= nil) then
					queuedAt = clock
				end
				if shownAt == nil and row ~= nil then
					shownAt = clock
				end
				bannerShown = bannerShown or root:GetAttribute("SpotBanner") == true
				local up = 0
				for _, each in inspect.Rows do
					if not each.Leaving then
						up += 1
					end
				end
				most = math.max(most, up)
			end
			t.expect(queuedAt ~= nil and math.abs((queuedAt :: number) - 15) < 0.1).toBe(true)
			t.expect(shownAt ~= nil).toBe(true)
			t.expect((shownAt :: number) - (queuedAt :: number) <= Announce.StackGap + 0.05).toBe(true)
			t.expect(bannerShown).toBe(false) -- HudCallouts drew no banner of its own: every line was the stack's
			t.expect(most <= 2).toBe(true) -- two rows at most
			callouts:Destroy()
			announce:Destroy()
			host:Destroy()
		end)
	end)


	t.describe("HudCallouts without Design = Final", function()
		it("keeps the pill, the team call-out and the streak banner", function()
			UiFx.Configure({ ReducedMotion = false })
			local host = Instance.new("Folder")
			local _, root = copy(host, false)
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			t.expect(callouts:Inspect().Final).toBeNil()
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
			callouts:Step({ Now = 2, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Prompt).toBe(HudCallouts.specialText("X"))
			callouts:TeamCallout("Pink", PINK, "Took Your Flag!", 3)
			callouts:Step({ Now = 3.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Callout).toBe("Pink Took Your Flag!")
			callouts:Banner("Splat Streak x5", "Streak", 4)
			t.expect(#callouts:Inspect().BannerQueue).toBe(1)
			t.expect(root:GetAttribute("SpotCallout")).toBeNil()
			callouts:Destroy()
			host:Destroy()
		end)
	end)
end
