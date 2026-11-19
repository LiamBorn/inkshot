	t.describe("Announce: who and when (N4-N9, D10-D12, the stack)", function()
		t.it("reads the Store's Streak first (a late join's server count), announces each multiple of 5 it passes", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			store.Combatants[3].Streak = 9
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			announce:Step(frame(1), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil() -- first sight: no line for a streak already running
			store.Combatants[3].Streak = 11 -- two splats in one frame: passes 10
			announce:Step(frame(2), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 10 SPLAT STREAK")
			t.expect(announce:Inspect().StreakSource).toBe("Store")
			store.Combatants[3].Streak = 0 -- splatted
			announce:Step(frame(6), VISIBLE) -- (the 10's line landed at 2, held 2.2 s once landed, dried by 5.76)
			store.Combatants[3].Streak = 4
			announce:Step(frame(7), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil()
			announce:Destroy()
			host:Destroy()
		end)

		t.it("two at once: the newer lands on top, the older eases (0.3 s) to x0.72 / 85 % just under it; a third pushes it out", function()
			UiFx.Configure({ ReducedMotion = false })
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			-- three streaks of priority 2 in one frame: they land StackGap (0.5 s) apart, first come first
			splats(feats, 2, 5, 1.1)
			splats(feats, 3, 5, 1.1)
			splats(feats, 4, 5, 1.1)
			announce:Step(frame(2), VISIBLE)
			local otto, eva, bot = "OTTOLU12 IS ON A 5 SPLAT STREAK", "EVA_COOKIE24 IS ON A 5 SPLAT STREAK", "BOT_JEAMS IS ON A 5 SPLAT STREAK"
			local inspect = announce:Inspect()
			t.expect(#inspect.Rows).toBe(1)
			t.expect(rowNamed(inspect, otto).Slot).toBe(1)
			t.expect(#inspect.Queue).toBe(2)
			announce:Step(frame(2.3), VISIBLE)
			t.expect(#announce:Inspect().Rows).toBe(1) -- not yet: 0.5 s apart
			-- the second lands on top; the first eases into the second row
			announce:Step(frame(2.5), VISIBLE)
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, eva).Slot).toBe(1)
			t.expect(rowNamed(inspect, otto).Slot).toBe(2)
			announce:Step(frame(2.65), VISIBLE) -- halfway
			local moving = rowNamed(announce:Inspect(), otto)
			t.expect(moving.Lower > 0.3 and moving.Lower < 1.1).toBe(true)
			announce:Step(frame(2.85), VISIBLE) -- 0.35 s: in the second row
			inspect = announce:Inspect()
			local second = rowNamed(inspect, otto)
			t.expect(second.Lower).toBeCloseTo(1, 1e-3)
			t.expect(second.Scale).toBeCloseTo(0.72, 2e-3)
			t.expect(second.Alpha).toBeCloseTo(0.85, 2e-3)
			local root = screen:FindFirstChild("Announce") :: Frame
			local function unitOf(text: string): Frame?
				for _, child in (path(root, "LaneA") :: Instance):GetChildren() do
					local line = child:FindFirstChild("Line")
					if child:IsA("Frame") and child.Visible and line ~= nil and plainOf((line :: TextLabel).Text) == text then
						return child
					end
				end
				return nil
			end
			local secondUnit, mainUnit = unitOf(otto) :: Frame, unitOf(eva) :: Frame
			t.expect(secondUnit.Position.Y.Scale).toBeCloseTo(0.5 + 0.84, 1e-3) -- 0.84 rows under the main row's middle
			t.expect(mainUnit.Position.Y.Scale).toBeCloseTo(0.5, 1e-3)
			t.expect(mainUnit.ZIndex > secondUnit.ZIndex).toBe(true)
			t.expect((secondUnit:FindFirstChild("Line") :: TextLabel).TextTransparency).toBeCloseTo(0.15, 2e-3)
			-- the stack stays about 1.7 rows tall: the main row's top to the second row's bottom
			t.expect(0.84 + 0.5 + 0.72 / 2).toBeCloseTo(1.7, 1e-6)
			-- a third pushes the oldest out (it dries where it is); the one on top eases down
			announce:Step(frame(3), VISIBLE)
			inspect = announce:Inspect()
			t.expect(#inspect.Rows).toBe(3)
			t.expect(rowNamed(inspect, bot).Slot).toBe(1)
			t.expect(rowNamed(inspect, eva).Slot).toBe(2)
			local out = rowNamed(inspect, otto)
			t.expect(out.Leaving).toBe(true)
			t.expect(out.Lower).toBeCloseTo(1, 1e-3)
			announce:Step(frame(3 + InkSplat.dryEnd() + 0.05), VISIBLE)
			t.expect(rowNamed(announce:Inspect(), otto)).toBeNil()
			t.expect(#announce:Inspect().Rows).toBe(2)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("stacks by priority: a line lands on top unless the main row outranks it; one both rows outrank waits; the stack eases back", function()
			UiFx.Configure({ ReducedMotion = false })
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			splats(feats, 3, 5, 1.1) -- Eva (2)
			announce:Step(frame(2), VISIBLE)
			local eva, mine = "EVA_COOKIE24 IS ON A 5 SPLAT STREAK", "LIAMBORN IS ON A 5 SPLAT STREAK"
			local flag = "PINK TOOK YOUR FLAG!"
			-- a flag lands on top: Eva eases into the second row
			announce:OnEvent("Notify", { Kind = "Banner", Data = { Id = "FlagTaken", TeamId = 2, FlagTeamId = 1 } }, 2.6)
			announce:Step(frame(2.6), VISIBLE)
			local inspect = announce:Inspect()
			t.expect(rowNamed(inspect, flag).Slot).toBe(1)
			t.expect(rowNamed(inspect, flag).Kind).toBe("Flag")
			t.expect(rowNamed(inspect, eva).Slot).toBe(2)
			t.expect(screen:GetAttribute("SpotPlateFlag")).toBe(true)
			-- your streak (3): the flag (4) outranks it, so it takes the second row and pushes Eva out (shown 1.2 s)
			splats(feats, 1, 5, 3.2)
			announce:Step(frame(3.2), VISIBLE)
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, flag).Slot).toBe(1)
			t.expect(rowNamed(inspect, mine).Slot).toBe(2)
			t.expect(rowNamed(inspect, mine).Priority).toBe(3)
			t.expect(rowNamed(inspect, eva).Leaving).toBe(true)
			-- two more of priority 2: both rows outrank them, so they wait (4 wait at most)
			splats(feats, 4, 5, 3.8) -- bot_jeams
			splats(feats, 2, 5, 3.8) -- Ottolu
			announce:Step(frame(3.8), VISIBLE)
			inspect = announce:Inspect()
			t.expect(table.concat(inspect.Queue, " | ")).toBe("OTTOLU12 IS ON A 5 SPLAT STREAK | BOT_JEAMS IS ON A 5 SPLAT STREAK")
			t.expect(rowNamed(inspect, "BOT_JEAMS IS ON A 5 SPLAT STREAK")).toBeNil()
			-- the flag holds 2.4 s once landed, then dries: yours eases back up to the main row, and the next waiting line
			-- takes the second row
			local flagOut = 2.6 + LAND_END + Announce.FlagHold
			announce:Step(frame(flagOut + 0.01), VISIBLE)
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, flag).Leaving).toBe(true)
			t.expect(rowNamed(inspect, mine).Slot).toBe(1)
			t.expect(rowNamed(inspect, "OTTOLU12 IS ON A 5 SPLAT STREAK").Slot).toBe(2)
			t.expect((inspect.Line :: any).Text).toBe(mine)
			announce:Step(frame(flagOut + 0.4), VISIBLE)
			t.expect(rowNamed(announce:Inspect(), mine).Lower).toBeCloseTo(0, 1e-3) -- up in the main row
			-- the last one pushes Ottolu's out once that has shown 0.8 s
			announce:Step(frame(flagOut + 0.6), VISIBLE)
			t.expect(rowNamed(announce:Inspect(), "BOT_JEAMS IS ON A 5 SPLAT STREAK")).toBeNil()
			announce:Step(frame(flagOut + 0.82), VISIBLE)
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, "BOT_JEAMS IS ON A 5 SPLAT STREAK").Slot).toBe(2)
			t.expect(rowNamed(inspect, "OTTOLU12 IS ON A 5 SPLAT STREAK").Leaving).toBe(true)
			-- at most 4 wait
			splats(feats, 1, 5, 6.5)
			splats(feats, 2, 5, 6.5)
			splats(feats, 3, 5, 6.5)
			splats(feats, 4, 5, 6.5)
			announce:OnEvent("Notify", { Kind = "Banner", Data = { Id = "FlagDropped", TeamId = 2, FlagTeamId = 1 } }, 6.5)
			t.expect(#announce:Inspect().Queue <= Announce.QueueMax).toBe(true)
			t.expect(Announce.QueueMax).toBe(4)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("the kill banner's lines join the stack (HudCallouts' inbox): yours, in their own words; a chain takes over on top", function()
			UiFx.Configure({ ReducedMotion = false })
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			-- HudCallouts appends "kind \t now \t text" lines; the next Step takes them (the streak's line is never one: D10)
			screen:SetAttribute("AnnounceStackInbox", "Chain\t1.200\tDouble Splat\nStreak\t1.200\tSplat Streak x5")
			announce:Step(frame(1.2), VISIBLE)
			t.expect(screen:GetAttribute("AnnounceStackInbox")).toBeNil()
			local inspect = announce:Inspect()
			t.expect(#inspect.Rows).toBe(1)
			local double = rowNamed(inspect, "Double Splat")
			t.expect(double.Kind).toBe("Kill")
			t.expect(double.Feat).toBe("Chain")
			t.expect(double.Priority).toBe(Announce.Priority.Mine)
			local root = screen:FindFirstChild("Announce") :: Frame
			t.expect((path(root, "LaneA.Unit.Line") :: TextLabel).Text).toBe("Double Splat") -- its own words, white
			-- your streak (3) lands on top 0.5 s later: the chain line eases into the second row
			splats(feats, 1, 5, 1.5)
			announce:Step(frame(1.75), VISIBLE)
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, "LIAMBORN IS ON A 5 SPLAT STREAK").Slot).toBe(1)
			t.expect(rowNamed(inspect, "Double Splat").Slot).toBe(2)
			-- the chain goes on: the same row takes the new words, punches, stamps them again and moves back on top
			announce:KillLine("Triple Splat", "Chain", 2.2)
			inspect = announce:Inspect()
			t.expect(rowNamed(inspect, "Double Splat")).toBeNil()
			local triple = rowNamed(inspect, "Triple Splat")
			t.expect(triple.Slot).toBe(1)
			t.expect(rowNamed(inspect, "LIAMBORN IS ON A 5 SPLAT STREAK").Slot).toBe(2)
			t.expect(#inspect.Rows).toBe(2)
			announce:Step(frame(2.2), VISIBLE)
			local unit: Frame? = nil
			for _, child in (path(root, "LaneA") :: Instance):GetChildren() do
				local line = child:FindFirstChild("Line")
				if line ~= nil and (line :: TextLabel).Text == "Triple Splat" then
					unit = child :: Frame
				end
			end
			t.expect(unit ~= nil).toBe(true)
			local slam = ((unit :: Frame):FindFirstChild("Line") :: Instance):FindFirstChild("SlamScale") :: UIScale
			t.expect(slam.Scale).toBeCloseTo(1.6, 1e-3) -- the words stamp again from x1.6
			announce:Step(frame(2.2 + 0.24), VISIBLE)
			t.expect(((unit :: Frame):FindFirstChild("PlateScale") :: UIScale).Scale > 1.05).toBe(true) -- the punch
			-- its hold starts over: 1.55 s once landed, from the take-over
			local tripleOut = 2.2 + LAND_END + Announce.KillHold
			announce:Step(frame(tripleOut - 0.05), VISIBLE)
			t.expect(rowNamed(announce:Inspect(), "Triple Splat").Leaving).toBe(false)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("a line waits behind a kill banner / call-out / countdown without ageing, 12 s at most in all", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			screen:SetAttribute("SpotBanner", true) -- a kill-banner line holds the spot the whole time
			splats(feats, 3, 5, 1.1)
			announce:Step(frame(2), VISIBLE) -- queued at 2 s
			for _, clock in { 4, 6, 8, 10, 12, 13.9 } do
				announce:Step(frame(clock), VISIBLE)
			end
			t.expect(#announce:Inspect().Queue).toBe(1) -- 11.9 s behind it: still waiting (it used to go at 5 s)
			announce:Step(frame(14.1), VISIBLE)
			t.expect(#announce:Inspect().Queue).toBe(0) -- 12.1 s: WaitMax
			t.expect(Announce.WaitMax).toBe(12)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("a splat that takes 1st: '<NAME> TOOK 1ST!' (none in the first 20 s, 6 s apart, none when the 1st only died)", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			store.Combatants[2].Kills = 3
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			announce:Step(frame(1), VISIBLE)
			t.expect(announce:Inspect().Leader).toBe(2)
			store.Combatants[3].Kills = 4 -- 10 s in: quiet
			announce:Step(frame(11), VISIBLE)
			t.expect(announce:Inspect().Leader).toBe(3)
			t.expect(announce:Inspect().Line).toBeNil()
			store.Combatants[2].Kills = 5 -- 25 s in
			announce:Step(frame(25), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("OTTOLU12 TOOK 1ST!")
			store.Combatants[3].Kills = 6 -- 3 s later: too soon
			announce:Step(frame(28), VISIBLE)
			t.expect(announce:Inspect().Leader).toBe(3)
			t.expect(#announce:Inspect().Rows).toBe(1) -- only Ottolu's line, still holding
			t.expect((announce:Inspect().Line :: any).Text).toBe("OTTOLU12 TOOK 1ST!")
			t.expect(#announce:Inspect().Queue).toBe(0)
			store.Combatants[2].Kills = 6 -- a tie: Eva stays 1st by name
			announce:Step(frame(30), VISIBLE)
			t.expect(announce:Inspect().Leader).toBe(3)
			store.Combatants[3].Deaths = 1 -- Eva is splatted: Ottolu is 1st without a splat of his own
			announce:Step(frame(36), VISIBLE)
			t.expect(announce:Inspect().Leader).toBe(2)
			t.expect(announce:Inspect().Line).toBeNil()
			t.expect(#announce:Inspect().Queue).toBe(0)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("shares the spot (D23): waits for a call-out / kill banner / countdown, a flag line excepted; is cut by them", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			screen:SetAttribute("SpotBanner", true) -- HudCallouts draws its own banner (no stack bound there)
			splats(feats, 3, 5, 1.1)
			announce:Step(frame(2), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil() -- a kill-banner line holds the spot
			announce:OnEvent("Notify", { Kind = "Banner", Data = { Id = "FlagCaptured", TeamId = 1, FlagTeamId = 2 } }, 2)
			announce:Step(frame(2.1), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("LIME CAPTURED THE FLAG!") -- flags show over it
			screen:SetAttribute("SpotBanner", false)
			announce:Step(frame(2.7), VISIBLE) -- Eva's line lands in the second row (the flag outranks it)
			local eva = "EVA_COOKIE24 IS ON A 5 SPLAT STREAK"
			t.expect(rowNamed(announce:Inspect(), eva).Slot).toBe(2)
			-- a call-out cuts every row but a flag row; one cut that early shows again after
			screen:SetAttribute("SpotCallout", true)
			announce:Step(frame(3), VISIBLE)
			local inspect = announce:Inspect()
			t.expect(rowNamed(inspect, eva).Leaving).toBe(true)
			t.expect(rowNamed(inspect, "LIME CAPTURED THE FLAG!").Leaving).toBe(false)
			t.expect(inspect.Queue[1]).toBe(eva)
			screen:SetAttribute("SpotCallout", false)
			-- the countdown: lines wait; a flag line shows
			screen:SetAttribute("SpotCountdown", true)
			announce:Step(frame(6), VISIBLE)
			t.expect(rowNamed(announce:Inspect(), eva)).toBeNil()
			t.expect(announce:Inspect().Queue[1]).toBe(eva)
			announce:OnEvent("Notify", { Kind = "Banner", Data = { Id = "FlagDropped", TeamId = 2, FlagTeamId = 1 } }, 6)
			announce:Step(frame(6.1), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("PINK DROPPED THE FLAG!")
			t.expect(rowNamed(announce:Inspect(), eva)).toBeNil()
			announce:Destroy()
			host:Destroy()
		end)
	end)
