	t.describe("Announce: the tree and the kill banner's look", function()
		t.it("builds Screen.Announce with both lanes (the CONTRACT names) when the template has none; the stack's rows", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local announce = Announce.new({ screen = screen, store = store, gui = gui })
			local root = screen:FindFirstChild("Announce") :: Frame
			t.expect(root ~= nil).toBe(true)
			t.expect(root.Archivable).toBe(false)
			t.expect(announce:Inspect().Built).toBe(true)
			for _, name in {
				"LaneA.Unit.PlateScale",
				"LaneA.Unit.Stretch.Plate.Body",
				"LaneA.Unit.Stretch.Plate.Body.Left",
				"LaneA.Unit.Stretch.Plate.Body.Middle",
				"LaneA.Unit.Stretch.Plate.Body.Right",
				"LaneA.Unit.Stretch.Plate.Drop1",
				"LaneA.Unit.Stretch.Plate.Drop5",
				"LaneA.Unit.Line",
				"LaneA.Unit.Line.SlamScale",
				"LaneA.Unit.LineShadow",
				"LaneA.Unit.LineShadow.SlamScale",
				"LaneB.Unit.Plate.Body",
				"LaneB.Unit.Plate.Drop3",
				"LaneB.Unit.Icon.Ring",
				"LaneB.Unit.Icon.Image",
				"LaneB.Unit.AbilityName",
				"LaneB.Unit.Rest",
				"LaneB.Unit.Key.Label",
			} do
				t.expect(path(root, name) ~= nil).toBe(true)
			end
			t.expect((path(root, "LaneA.Unit.Line") :: TextLabel).RichText).toBe(true)
			t.expect((path(root, "LaneB.Unit.AbilityName") :: Instance):FindFirstChildOfClass("UIGradient") ~= nil).toBe(true)
			-- the main row's spot: a row as drawn (the slash at ROW_H = 100 px: 296.98 x 100) centred on x 966.5 with its top
			-- at y 253.25 (today's lane A spot, under the top 10); lane B's plate x0.8 with its middle on (960, 452)
			local laneA = path(root, "LaneA") :: Frame
			t.expect(laneA.Size.X.Scale).toBeCloseTo(ROW_W / 1920, 1e-5)
			t.expect(laneA.Size.Y.Scale).toBeCloseTo(ROW_H / 1080, 1e-5)
			t.expect(laneA.Position.X.Scale).toBeCloseTo(966.5 / 1920, 1e-5)
			t.expect(laneA.Position.Y.Scale).toBeCloseTo((253.25 + ROW_H / 2) / 1080, 1e-5)
			local aspect = laneA:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint
			t.expect(aspect.AspectRatio).toBeCloseTo(ROW_W / ROW_H, 1e-4)
			-- the kill banner's slash in three: crops of its stored picture (1022 x 344), the ends at x 285 / 735
			local crops = { Left = { 0, 285 }, Middle = { 285, 450 }, Right = { 735, 287 } }
			for name, crop in crops do
				local slice = path(root, "LaneA.Unit.Stretch.Plate.Body." .. name) :: ImageLabel
				t.expect(slice.Image).toBe("rbxassetid://85428065472457")
				t.expect(name .. " " .. slice.ImageRectOffset.X .. " " .. slice.ImageRectSize.X .. " " .. slice.ImageRectSize.Y)
					.toBe(name .. " " .. crop[1] .. " " .. crop[2] .. " 344")
			end
			-- the words: white FredokaOne, a 2.5 px dark outline; the drop dark; the banner's strokes stay 2 px
			for _, name in { "LaneA.Unit.Line", "LaneA.Unit.LineShadow" } do
				local outline = (path(root, name) :: Instance):FindFirstChildOfClass("UIStroke") :: UIStroke
				t.expect(outline.Thickness).toBe(2.5)
				t.expect(outline:GetAttribute("BaseThickness")).toBe(2.5)
			end
			t.expect((path(root, "LaneA.Unit.Line") :: TextLabel).TextColor3:ToHex()).toBe("ffffff")
			t.expect((path(root, "LaneA.Unit.LineShadow") :: TextLabel).TextColor3:ToHex()).toBe("0a0712")
			for _, name in { "LaneB.Unit.Shadow", "LaneB.Unit.NameEdge", "LaneB.Unit.Rest" } do
				local outline = (path(root, name) :: Instance):FindFirstChildOfClass("UIStroke") :: UIStroke
				t.expect(outline:GetAttribute("BaseThickness")).toBe(2)
			end
			local laneB = path(root, "LaneB") :: Frame
			t.expect(laneB.Position.X.Scale).toBeCloseTo(0.5, 1e-5)
			t.expect(laneB.Position.Y.Scale).toBeCloseTo((452 + (0.5 - 49 / 89) * 89 * 0.8) / 1080, 1e-5)
			t.expect(laneB.Size.X.Scale).toBeCloseTo(354 * 0.8 / 1920, 1e-5)
			-- the stack's other rows: runtime copies of Unit, hidden
			for _, name in { "Unit2", "Unit3", "Unit4" } do
				local copyUnit = path(root, "LaneA." .. name) :: Frame
				t.expect(copyUnit ~= nil and copyUnit.Visible == false and copyUnit:GetAttribute("AnnounceRuntime") == true).toBe(true)
				t.expect(path(copyUnit, "Stretch.Plate.Body.Middle") ~= nil and path(copyUnit, "Line.SlamScale") ~= nil).toBe(true)
			end
			-- every part anchored at 0.5, 0.5 (CONTRACT.md; Hud/FinalHud checks the template)
			local loose = {}
			for _, part in root:GetDescendants() do
				if part:IsA("GuiObject") and (part.AnchorPoint.X ~= 0.5 or part.AnchorPoint.Y ~= 0.5) then
					table.insert(loose, part.Name)
				end
			end
			t.expect(table.concat(loose, ", ")).toBe("")
			-- the stack is bound: HudCallouts hands its kill-banner lines over
			t.expect(screen:GetAttribute("AnnounceStack")).toBe(true)
			-- hidden at rest
			announce:Step(frame(1), VISIBLE)
			t.expect(laneA.Visible).toBe(false)
			t.expect(laneB.Visible).toBe(false)
			t.expect(screen:GetAttribute("SpotPlate")).toBe(false)
			announce:Destroy()
			t.expect(screen:FindFirstChild("Announce")).toBeNil()
			t.expect(screen:GetAttribute("SpotPlate")).toBeNil()
			t.expect(screen:GetAttribute("AnnounceStack")).toBeNil()
			host:Destroy()
		end)

		t.it("bakes the tree as a template's own parts that Announce.new binds; rebakes; refuses an Announce it didn't bake", function()
			local host, gui, screen = fakeScreen()
			local root = Announce.bake(screen)
			t.expect(root.Archivable).toBe(true)
			t.expect(root:GetAttribute("BakedBy")).toBe(Announce.BakedBy)
			local runtime = 0
			for _, part in root:GetDescendants() do
				if part:GetAttribute("AnnounceRuntime") ~= nil or not part.Archivable then
					runtime += 1
				end
			end
			t.expect(runtime).toBe(0)
			-- every word scales with the screen (TextScaled kept on: TextWrapped = false after it would turn it off)
			for _, part in root:GetDescendants() do
				if part:IsA("TextLabel") then
					t.expect(part.TextScaled).toBe(true)
				end
			end
			t.expect(path(root, "LaneB.Unit.Name")).toBeNil() -- never a child named after a property
			-- the samples show where the binder draws them, with the goo pictures
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(true)
			t.expect((path(root, "LaneB") :: Frame).Visible).toBe(true)
			t.expect(plainOf((path(root, "LaneA.Unit.LineShadow") :: TextLabel).Text)).toBe("LIAMBORN IS ON A 5 SPLAT STREAK")
			t.expect((path(root, "LaneA.Unit.LineShadow") :: TextLabel).RichText).toBe(true)
			t.expect((path(root, "LaneB.Unit.AbilityName") :: TextLabel).Text).toBe("Tidal Slam")
			t.expect((path(root, "LaneB.Unit.Key.Label") :: TextLabel).Text).toBe("X")
			t.expect((path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel).Image).toBe("rbxassetid://85428065472457")
			t.expect((path(root, "LaneA.Unit") :: Frame).Visible).toBe(true)
			-- the sample's lime name is drawn darker on the lime (the contrast rule)
			t.expect(string.find((path(root, "LaneA.Unit.Line") :: TextLabel).Text, "a2f00c", 1, true)).toBeNil()
			t.expect((path(root, "LaneB.Unit.Plate.Drop5") :: ImageLabel).Image).toBe(Announce.Art.Drops[5].Image)
			-- the binder takes the baked parts (no second tree), copies the row for the stack, hides them until a line comes
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			t.expect(announce:Inspect().Built).toBe(false)
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(false)
			local count = 0
			for _, child in screen:GetChildren() do
				if child.Name == "Announce" then
					count += 1
				end
			end
			t.expect(count).toBe(1)
			announce:Step(frame(1), VISIBLE)
			splats(feats, 3, 5, 1.1)
			announce:Step(frame(2), VISIBLE)
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(true)
			t.expect(plainOf((path(root, "LaneA.Unit.LineShadow") :: TextLabel).Text)).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect(path(root, "LaneA.Unit2") ~= nil).toBe(true)
			announce:Destroy()
			task.wait()
			t.expect(screen:FindFirstChild("Announce")).toBe(root) -- a template's parts stay
			t.expect(path(root, "LaneA.Unit2")).toBeNil() -- its runtime copies go
			local left = 0
			for _, part in root:GetDescendants() do
				if part:GetAttribute("AnnounceRuntime") ~= nil then
					left += 1
				end
			end
			t.expect(left).toBe(0)
			-- a bake replaces its own bake, never someone else's Announce
			local again = Announce.bake(screen)
			t.expect(again ~= root).toBe(true)
			-- one lane: "LaneA" rebakes lane A inside the earlier bake; lane B and an edit to it stay as they are
			local children = #screen:GetChildren()
			local oldA, keptB = path(again, "LaneA") :: Frame, path(again, "LaneB") :: Frame
			keptB:SetAttribute("Edited", true)
			t.expect(Announce.bake(screen, "LaneA")).toBe(again)
			t.expect(#screen:GetChildren()).toBe(children)
			t.expect(#again:GetChildren()).toBe(2)
			t.expect(path(again, "LaneB")).toBe(keptB)
			t.expect(keptB:GetAttribute("Edited")).toBe(true)
			local newA = path(again, "LaneA") :: Frame
			t.expect(newA ~= oldA).toBe(true)
			t.expect(oldA.Parent).toBeNil()
			t.expect(newA.Visible).toBe(true)
			t.expect(newA.Size.X.Scale).toBeCloseTo(ROW_W / 1920, 1e-5)
			t.expect(plainOf((path(newA, "Unit.Line") :: TextLabel).Text)).toBe("LIAMBORN IS ON A 5 SPLAT STREAK")
			local loose = 0
			for _, part in newA:GetDescendants() do
				if part:GetAttribute("AnnounceRuntime") ~= nil or not part.Archivable then
					loose += 1
				end
			end
			t.expect(loose).toBe(0)
			t.expect(function()
				Announce.bake(screen, "LaneC")
			end).toThrow()
			again.Name = "Baked"
			local foreign = Instance.new("Frame")
			foreign.Name = "Announce"
			foreign.Parent = screen
			t.expect(function()
				Announce.bake(screen)
			end).toThrow()
			t.expect(function()
				Announce.bake(screen, "LaneA")
			end).toThrow()
			host:Destroy()
		end)

		t.it("a line lands like the kill banner: a splat turning in (x0.2 -> 1.12 -> 1), its words stamp, it holds, it dries", function()
			UiFx.Configure({ ReducedMotion = false })
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE) -- first sight: remembers, no line
			splats(feats, 3, 4, 1.5)
			announce:Step(frame(2), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil()
			splats(feats, 3, 1, 2.5) -- Eva's 5th
			announce:Step(frame(3), VISIBLE)
			local shown = announce:Inspect().Line
			t.expect(shown ~= nil).toBe(true)
			t.expect((shown :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect((shown :: any).Priority).toBe(2)
			t.expect(announce:Inspect().StreakSource).toBe("KillFeats")
			t.expect(screen:GetAttribute("SpotPlate")).toBe(true)
			t.expect(screen:GetAttribute("SpotPlateFlag")).toBe(false)
			local root = screen:FindFirstChild("Announce") :: Frame
			local unit = path(root, "LaneA.Unit") :: Frame
			local scale = unit:FindFirstChild("PlateScale") :: UIScale
			local line = path(root, "LaneA.Unit.Line") :: TextLabel
			local slam = line:FindFirstChild("SlamScale") :: UIScale
			local middle = path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(true)
			t.expect(unit.Visible).toBe(true)
			t.expect(string.find(line.Text, PINK:ToHex(), 1, true) ~= nil).toBe(true)
			-- the row stretched to the words: the slash's middle wider, its ends as drawn
			local _, _, stretch = Announce.fitLine("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect(stretch > 1).toBe(true)
			t.expect(unit.Size.X.Scale).toBeCloseTo(stretch, 1e-4)
			local left = path(root, "LaneA.Unit.Stretch.Plate.Body.Left") :: ImageLabel
			t.expect(left.Size.X.Scale * stretch).toBeCloseTo(285 / 1022, 1e-4)
			t.expect(middle.Size.X.Scale > 450 / 1022 / stretch).toBe(true)
			-- its first frame: x0.2, turned -18 deg (a long row less: its ends swing no further), see-through, no words yet
			t.expect(scale.Scale).toBeCloseTo(0.2, 1e-3)
			t.expect(unit.Rotation).toBeCloseTo(-18 / stretch, 1e-3)
			t.expect(middle.ImageTransparency).toBeCloseTo(1, 1e-3)
			t.expect(slam.Scale).toBeCloseTo(0.001, 1e-4)
			-- the peak: x1.12 at 0.09 x 4 s
			announce:Step(frame(3 + 0.36), VISIBLE)
			t.expect(scale.Scale).toBeCloseTo(1.12, 1e-3)
			t.expect(middle.ImageTransparency).toBeCloseTo(0, 1e-3)
			-- the words stamp from x1.6, 0.24 s in
			announce:Step(frame(3 + 0.24 + 0.16), VISIBLE)
			t.expect(slam.Scale).toBeCloseTo(InkSplat.land(0.16, InkSplat.Presets.Stamp, 1, 1.6).Scale, 1e-3)
			-- at rest from 0.92 s: x1, upright, the words in; its droplets fly as it hits (unless the graphics tier throws none)
			announce:Step(frame(3.5), VISIBLE)
			if InkSplat.dropletCount(5) > 0 then
				local flying = 0
				for index = 1, 5 do
					if (path(root, "LaneA.Unit.Stretch.Plate.Drop" .. index) :: GuiObject).Visible then
						flying += 1
					end
				end
				t.expect(flying > 0).toBe(true)
			end
			announce:Step(frame(3 + LAND_END + 0.01), VISIBLE)
			t.expect(scale.Scale).toBeCloseTo(1, 1e-4)
			t.expect(unit.Rotation).toBeCloseTo(0, 1e-3)
			t.expect(slam.Scale).toBeCloseTo(1, 1e-3)
			t.expect(line.TextTransparency).toBeCloseTo(0, 1e-3)
			-- it holds 2.2 s once landed, then dries: smaller while it fades, words and slash together
			local exitAt = 3 + LAND_END + Announce.Hold
			announce:Step(frame(exitAt - 0.01), VISIBLE)
			t.expect(scale.Scale).toBeCloseTo(1, 1e-4)
			announce:Step(frame(exitAt + 0.32), VISIBLE)
			local dry = InkSplat.dry(0.32)
			t.expect(scale.Scale).toBeCloseTo(dry.Scale, 1e-3)
			t.expect(line.TextTransparency).toBeCloseTo(1 - dry.Alpha, 1e-3)
			t.expect(middle.ImageTransparency).toBeCloseTo(1 - dry.Alpha, 1e-3)
			t.expect(screen:GetAttribute("SpotPlate")).toBe(true) -- the spot is the stack's until it has dried
			announce:Step(frame(exitAt + InkSplat.dryEnd() + 0.01), VISIBLE)
			t.expect(#announce:Inspect().Rows).toBe(0)
			t.expect(announce:Inspect().Line).toBeNil()
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(false)
			t.expect(screen:GetAttribute("SpotPlate")).toBe(false)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("redraws its looks every frame and fades with the screen: a transition's write-back never sticks", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			t.expect(announce:Inspect().Ready).toBe(true) -- bound at rest: the authored looks are taken at once
			announce:Step(frame(1), VISIBLE)
			splats(feats, 3, 5, 1.1)
			announce:Step(frame(2), VISIBLE)
			announce:Step(frame(3.1), VISIBLE) -- landed (0.92 s) and holding: the slash and its words fully shown
			local root = screen:FindFirstChild("Announce") :: Frame
			local body = path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel
			local line = path(root, "LaneA.Unit.Line") :: TextLabel
			t.expect(line.TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect(body.ImageTransparency).toBeCloseTo(0, 1e-3)
			-- the HUD's show fade starts (it records the looks and drives them to invisible): the plate follows it
			Transitions.Play(gui, "Fade", "In", 60)
			t.expect(Transitions.IsRunning(gui)).toBe(true)
			announce:Step(frame(3.15), VISIBLE)
			t.expect(line.TextTransparency).toBeCloseTo(1 - Transitions.GetVisibility(gui), 1e-3)
			Transitions.Cancel(gui) -- the fade ends: it writes its recorded looks back
			-- anything writing the looks invisible meanwhile (a stale write-back mid-fade) is undone by the next quiet Step
			line.TextTransparency = 1
			body.ImageTransparency = 1
			announce:Step(frame(3.25), VISIBLE)
			t.expect(line.TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect(body.ImageTransparency).toBeCloseTo(0, 1e-3)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("binds during the screen's show fade without taking faded looks as authored; takes them at the first quiet Step", function()
			local host, gui, screen = fakeScreen()
			local root = Announce.bake(screen) -- the template's own parts, authored and showing
			local line = path(root, "LaneA.Unit.Line") :: TextLabel
			local body = path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel
			Transitions.Play(gui, "Fade", "In", 60) -- the HUD's first show fade: every part driven to invisible
			t.expect(line.TextTransparency).toBeCloseTo(1, 1e-3)
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			t.expect(announce:Inspect().Ready).toBe(false) -- not while it fades
			splats(feats, 3, 5, 1.1)
			announce:Step(frame(1.5), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil() -- the line waits
			t.expect(#announce:Inspect().Queue).toBe(1)
			Transitions.Cancel(gui) -- the fade ends: the authored looks are written back
			announce:Step(frame(2), VISIBLE)
			t.expect(announce:Inspect().Ready).toBe(true)
			announce:Step(frame(3.1), VISIBLE) -- landed and holding
			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect(line.TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect(body.ImageTransparency).toBeCloseTo(0, 1e-3)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("lays each shadow out exactly like its words: the line's markup recoloured, the same TextBounds (coloured line)", function()
			-- TextBounds need a laid-out screen: a short-lived, non-archivable probe ScreenGui in StarterGui
			local probe = Instance.new("ScreenGui")
			probe.Name = "FinalAnnounceProbe"
			probe.Archivable = false
			probe.DisplayOrder = -100
			probe.IgnoreGuiInset = true
			probe:SetAttribute("Design", "Final")
			local screen = Instance.new("Frame")
			screen.Name = "Screen"
			screen.Size = UDim2.fromScale(1, 1)
			screen.BackgroundTransparency = 1
			screen.Parent = probe
			local abilities = Instance.new("Frame")
			abilities.Name = "Abilities"
			abilities.Visible = false
			abilities:SetAttribute("Icon_TidalSlam", "rbxassetid://77976707559129")
			abilities.Parent = screen
			probe.Parent = StarterGui
			local store = fakeStore()
			roster(store)
			local announce = Announce.new({ screen = screen, store = store, gui = probe })
			announce:Step(frame(1), VISIBLE)
			-- "PINK TOOK YOUR FLAG!": PINK in pink, YOUR FLAG in lime
			announce:OnEvent("Notify", { Kind = "Banner", Data = { Id = "FlagTaken", TeamId = 2, FlagTeamId = 1 } }, 1)
			announce:Step(frame(1.1), VISIBLE)
			announce:Step(frame(2.1), VISIBLE) -- landed and holding
			local root = screen:FindFirstChild("Announce") :: Frame
			local line = path(root, "LaneA.Unit.Line") :: TextLabel
			local shadow = path(root, "LaneA.Unit.LineShadow") :: TextLabel
			t.expect(line.RichText).toBe(true)
			t.expect(shadow.RichText).toBe(true)
			t.expect(shadow.Text).toBe(Announce.shadowMarkup(line.Text, shadow.TextColor3))
			t.expect(plainOf(shadow.Text)).toBe("PINK TOOK YOUR FLAG!")
			t.expect(string.find(shadow.Text, PINK:ToHex(), 1, true)).toBeNil() -- no colour but the shadow's
			t.expect(shadow.TextScaled).toBe(line.TextScaled)
			t.expect(shadow.Size).toBe(line.Size)
			t.expect(shadow.Rotation).toBe(line.Rotation) -- tilted with the band, like the kill banner's title
			t.expect(line.Rotation < 0).toBe(true)
			t.expect(shadow.Position.X.Scale).toBeCloseTo(line.Position.X.Scale, 1e-6)
			t.expect(shadow.Position.Y.Scale - line.Position.Y.Scale).toBeCloseTo(2.6 / ROW_H, 1e-5) -- 2.6 px down
			local lineBounds, shadowBounds = line.TextBounds, shadow.TextBounds
			t.expect(lineBounds.X > 0).toBe(true) -- laid out
			t.expect(shadowBounds.X).toBeCloseTo(lineBounds.X, 0.01)
			t.expect(shadowBounds.Y).toBeCloseTo(lineBounds.Y, 0.01)
			-- lane B: the name and its dark edge alike; the drop shadow as wide as the name and " ready!" together
			announce:AbilityReady("X", "TidalSlam", "Rare", 2.1)
			announce:Step(frame(2.7), VISIBLE)
			local name = path(root, "LaneB.Unit.AbilityName") :: TextLabel
			local edge = path(root, "LaneB.Unit.NameEdge") :: TextLabel
			local rest = path(root, "LaneB.Unit.Rest") :: TextLabel
			local drop = path(root, "LaneB.Unit.Shadow") :: TextLabel
			t.expect(name.TextBounds.X > 0).toBe(true)
			t.expect(edge.RichText).toBe(name.RichText)
			t.expect(edge.TextBounds.X).toBeCloseTo(name.TextBounds.X, 0.01)
			t.expect(edge.TextBounds.Y).toBeCloseTo(name.TextBounds.Y, 0.01)
			t.expect(drop.RichText).toBe(name.RichText)
			t.expect(drop.TextBounds.Y).toBeCloseTo(name.TextBounds.Y, 0.01)
			t.expect(drop.TextBounds.Y).toBeCloseTo(rest.TextBounds.Y, 0.01)
			t.expect(math.abs(drop.TextBounds.X - (name.TextBounds.X + rest.TextBounds.X)) < 1.5).toBe(true)
			t.expect(drop.Position.Y.Scale - name.Position.Y.Scale).toBeCloseTo(1.5 / 89, 1e-5) -- still 1.5 px down
			announce:Destroy()
			probe:Destroy()
		end)

		t.it("GooFx = false: no droplets; under the big map nothing shows or starts", function()
			UiFx.Configure({ ReducedMotion = false })
			local host, gui, screen = fakeScreen()
			screen:SetAttribute("GooFx", false)
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			splats(feats, 4, 5, 1.2)
			announce:Step(frame(2), VISIBLE)
			local root = screen:FindFirstChild("Announce") :: Frame
			for _, clock in { 2.2, 2.5, 2.9 } do
				announce:Step(frame(clock), VISIBLE)
				for index = 1, 5 do
					t.expect((path(root, "LaneA.Unit.Stretch.Plate.Drop" .. index) :: GuiObject).Visible).toBe(false)
				end
			end
			-- the map opens: the lane hides; a new line waits for the HUD
			announce:Step(frame(3), { Visible = true, MapOpen = true })
			t.expect((path(root, "LaneA") :: Frame).Visible).toBe(false)
			announce:Step(frame(6), { Visible = true, MapOpen = true }) -- the first line has gone meanwhile
			splats(feats, 3, 5, 6.1)
			announce:Step(frame(6.5), { Visible = true, MapOpen = true })
			t.expect(announce:Inspect().Line).toBeNil()
			t.expect(#announce:Inspect().Queue).toBe(1)
			announce:Step(frame(7), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			announce:Destroy()
			host:Destroy()
		end)
	end)
