--!strict
-- SettingsSystems/UiScale (2026-11-02, FinalSettings systems; reference/final_settings/build/systems/CHANGES.md):
-- the UI Scale setting (DisplaySettingsController/UiScaler) on a code-built designer-like screen. Each part of a root
-- frame gets a SettingsUiScale around its own anchor: it grows until it touches the edge of its root and shrinks
-- freely; a Board / Canvas only shrinks; backdrops, scrims and borders (>= 98 % of the root) stay. Ours goes first
-- among the part's UIScales (Roblox applies only the first) and carries the binders' scales live. k = 1 leaves
-- nothing behind. A screen with UiScaleSelf = true (it scales itself; the LobbyHUD build) gets nothing and is released
-- if it was scaled. Plus the controller: a Loader unit that defers the settings screen and skips the splatter layer.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local UiScaler = require(Controllers.DisplaySettingsController.UiScaler)

type World = { Holder: Folder, Gui: ScreenGui, Root: Frame, Parts: { [string]: Frame } }

local function frame(name: string, parent: Instance, position: UDim2, size: UDim2): Frame
	local part = Instance.new("Frame")
	part.Name = name
	part.AnchorPoint = Vector2.new(0.5, 0.5)
	part.Position = position
	part.Size = size
	part.BackgroundTransparency = 0.5
	part.Parent = parent
	return part
end

-- A screen like the designer ones: a full-screen root holding parts anchored at their centres.
local function build(): World
	local holder = Instance.new("Folder")
	holder.Name = "SettingsSystemsUiScaleSpec"
	holder.Archivable = false
	local gui = Instance.new("ScreenGui")
	gui.Name = "SpecScreen"
	gui.IgnoreGuiInset = true
	gui.Parent = holder
	local root = frame("Screen", gui, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
	root.BackgroundTransparency = 1
	local parts = {
		Center = frame("Center", root, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.2, 0.1)),
		Corner = frame("Corner", root, UDim2.fromScale(0.111, 0.922), UDim2.fromScale(0.206, 0.042)),
		Board = frame("Board", root, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)),
		Backdrop = frame("Backdrop", root, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(2, 2)),
		Scrim = frame("Scrim", root, UDim2.fromScale(0.5, 0.852), UDim2.fromScale(1, 0.296)),
		Posed = frame("Posed", root, UDim2.fromScale(0.3, 0.3), UDim2.fromScale(0.1, 0.1)),
	}
	local pose = Instance.new("UIScale")
	pose.Name = "Pose"
	pose.Scale = 0.5
	pose.Parent = parts.Posed
	holder.Parent = StarterGui
	return { Holder = holder, Gui = gui, Root = root, Parts = parts }
end

local function ours(part: Instance): UIScale?
	return part:FindFirstChild(UiScaler.ScaleName) :: UIScale?
end

local function scaleOf(part: Instance): number?
	local scale = ours(part)
	return if scale ~= nil then scale.Scale else nil
end

local function countOurs(root: Instance): number
	local count = 0
	for _, item in root:GetDescendants() do
		if item.Name == UiScaler.ScaleName then
			count += 1
		end
	end
	return count
end

return function(t: TestKit.Context)
	t.describe("UiScaler maths", function()
		t.it("sorts parts into widgets, boards and spans", function()
			local world = build()
			t.expect(UiScaler.kind(world.Parts.Center)).toBe("Widget")
			t.expect(UiScaler.kind(world.Parts.Board)).toBe("Board")
			t.expect(UiScaler.kind(world.Parts.Backdrop)).toBe("Skip")
			t.expect(UiScaler.kind(world.Parts.Scrim)).toBe("Skip")
			world.Holder:Destroy()
		end)

		t.it("room: how far a part can grow around its anchor and stay inside its root", function()
			-- (UDim2 keeps float32 scales: 0.2 reads back as 0.2000000029)
			t.expect(UiScaler.room(UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.2, 0.1), Vector2.new(0.5, 0.5))).toBeCloseTo(5, 1e-5)
			t.expect(UiScaler.room(UDim2.fromScale(0.111, 0.922), UDim2.fromScale(0.206, 0.042), Vector2.new(0.5, 0.5))).toBeCloseTo(0.111 / 0.103, 1e-5)
			t.expect(UiScaler.room(UDim2.fromScale(0, 0), UDim2.fromScale(0.2, 0.2), Vector2.new(0, 0))).toBeCloseTo(5, 1e-5)
			t.expect(UiScaler.room(UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0, 0), Vector2.new(0.5, 0.5))).toBe(math.huge)
		end)

		t.it("factorFor: widgets follow k (growth limited by room), boards only shrink, spans never move", function()
			t.expect(UiScaler.factorFor("Widget", 1.2, 5)).toBe(1.2)
			t.expect(UiScaler.factorFor("Widget", 1.2, 1.1)).toBe(1.1)
			t.expect(UiScaler.factorFor("Widget", 1.2, 0.9)).toBe(1) -- already at an edge: no growth
			t.expect(UiScaler.factorFor("Widget", 0.8, 0.9)).toBe(0.8)
			t.expect(UiScaler.factorFor("Board", 1.2, math.huge)).toBe(1)
			t.expect(UiScaler.factorFor("Board", 0.85, math.huge)).toBe(0.85)
			t.expect(UiScaler.factorFor("Skip", 0.8, math.huge)).toBe(1)
			t.expect(UiScaler.factorFor("Widget", 0 / 0, 5)).toBe(1)
		end)
	end)

	t.describe("UiScaler.attach", function()
		t.it("k = 1 creates nothing", function()
			local world = build()
			local attachment = UiScaler.attach(world.Gui, 1)
			t.expect(countOurs(world.Gui)).toBe(0)
			t.expect(#attachment:GetWidgets()).toBe(0)
			attachment:Destroy()
			world.Holder:Destroy()
		end)

		t.it("120 %: widgets grow in place, an edge widget until it touches the edge; boards and spans stay", function()
			local world = build()
			task.wait()
			local base = world.Parts.Center.AbsoluteSize
			local attachment = UiScaler.attach(world.Gui, 1.2)
			task.wait()
			t.expect(scaleOf(world.Parts.Center)).toBeCloseTo(1.2, 1e-5)
			t.expect(scaleOf(world.Parts.Corner)).toBeCloseTo(0.111 / 0.103, 1e-5)
			t.expect(scaleOf(world.Parts.Board)).toBeNil()
			t.expect(scaleOf(world.Parts.Backdrop)).toBeNil()
			t.expect(scaleOf(world.Parts.Scrim)).toBeNil()
			if base.X > 0 then
				t.expect(world.Parts.Center.AbsoluteSize.X).toBeCloseTo(base.X * 1.2, 0.01)
			end
			attachment:Destroy()
			world.Holder:Destroy()
		end)

		t.it("80 %: every widget and the board shrink; spans stay", function()
			local world = build()
			local attachment = UiScaler.attach(world.Gui, 0.8)
			t.expect(scaleOf(world.Parts.Center)).toBeCloseTo(0.8, 1e-5)
			t.expect(scaleOf(world.Parts.Corner)).toBeCloseTo(0.8, 1e-5)
			t.expect(scaleOf(world.Parts.Board)).toBeCloseTo(0.8, 1e-5)
			t.expect(scaleOf(world.Parts.Backdrop)).toBeNil()
			t.expect(#attachment:GetWidgets()).toBe(4)
			attachment:Destroy()
			world.Holder:Destroy()
		end)

		t.it("ours goes first among a part's UIScales and carries the binder's live", function()
			local world = build()
			local posed = world.Parts.Posed
			local pose = posed:FindFirstChild("Pose") :: UIScale
			local attachment = UiScaler.attach(world.Gui, 1.2)
			t.expect(posed:FindFirstChildOfClass("UIScale")).toBe(ours(posed))
			t.expect(posed:FindFirstChild("Pose")).toBe(pose) -- the binder's own is still there, same instance
			t.expect(scaleOf(posed)).toBeCloseTo(0.6, 1e-5)
			pose.Scale = 0.8
			task.wait()
			t.expect(scaleOf(posed)).toBeCloseTo(0.96, 1e-5)
			local pop = Instance.new("UIScale")
			pop.Name = "Pop"
			pop.Scale = 1.1
			pop.Parent = posed
			task.wait()
			t.expect(scaleOf(posed)).toBeCloseTo(1.2 * 0.8 * 1.1, 1e-5)
			pop:Destroy()
			task.wait()
			t.expect(scaleOf(posed)).toBeCloseTo(0.96, 1e-5)
			attachment:Destroy()
			world.Holder:Destroy()
		end)

		t.it("a value someone writes into ours counts as one more factor", function()
			local world = build()
			local attachment = UiScaler.attach(world.Gui, 1.2)
			local scale = ours(world.Parts.Center) :: UIScale
			scale.Scale = 0.5 -- a FindFirstChildOfClass("UIScale") user taking ours for its own
			task.wait()
			t.expect(scale.Scale).toBeCloseTo(0.6, 1e-5)
			attachment:Destroy()
			world.Holder:Destroy()
		end)

		t.it("parts added later take the scale; removed ones are let go", function()
			local world = build()
			local attachment = UiScaler.attach(world.Gui, 0.9)
			local late = frame("Late", world.Root, UDim2.fromScale(0.5, 0.2), UDim2.fromScale(0.1, 0.1))
			task.wait()
			task.wait()
			t.expect(scaleOf(late)).toBeCloseTo(0.9, 1e-5)
			late:Destroy()
			task.wait()
			t.expect(#attachment:GetWidgets()).toBe(4)
			attachment:Destroy()
			world.Holder:Destroy()
		end)

		t.it("a screen that scales itself (UiScaleSelf = true) gets no SettingsUiScale", function()
			local world = build()
			t.expect(UiScaler.SelfAttribute).toBe("UiScaleSelf")
			t.expect(UiScaler.scalesItself(world.Gui)).toBe(false)
			world.Gui:SetAttribute(UiScaler.SelfAttribute, true)
			t.expect(UiScaler.scalesItself(world.Gui)).toBe(true)
			local attachment = UiScaler.attach(world.Gui, 1.2)
			t.expect(countOurs(world.Gui)).toBe(0)
			t.expect(#attachment:GetWidgets()).toBe(0)
			t.expect(attachment:GetScale()).toBe(1)
			attachment:SetScale(0.8)
			t.expect(countOurs(world.Gui)).toBe(0)
			t.expect((world.Parts.Posed:FindFirstChildOfClass("UIScale") :: UIScale).Name).toBe("Pose")
			attachment:Destroy()
			world.Holder:Destroy()
		end)

		t.it("is released when UiScaleSelf turns on after it was scaled, and scaled again when it turns off", function()
			local world = build()
			local attachment = UiScaler.attach(world.Gui, 1.2)
			t.expect(countOurs(world.Gui)).toBe(3) -- Center, Corner, Posed (the Board only shrinks)
			world.Gui:SetAttribute(UiScaler.SelfAttribute, true)
			task.wait() -- deferred attribute signal
			t.expect(countOurs(world.Gui)).toBe(0)
			t.expect(#attachment:GetWidgets()).toBe(0)
			t.expect((world.Parts.Posed:FindFirstChildOfClass("UIScale") :: UIScale).Name).toBe("Pose")
			world.Gui:SetAttribute(UiScaler.SelfAttribute, false)
			task.wait()
			t.expect(countOurs(world.Gui)).toBe(3)
			t.expect(scaleOf(world.Parts.Center)).toBeCloseTo(1.2, 1e-5)
			attachment:SetScale(1) -- k = 1 stops following the attribute too
			world.Gui:SetAttribute(UiScaler.SelfAttribute, nil)
			task.wait()
			t.expect(countOurs(world.Gui)).toBe(0)
			attachment:Destroy()
			world.Holder:Destroy()
		end)

		t.it("back to 1 (and Destroy) removes every SettingsUiScale and gives the binders' UIScales back", function()
			local world = build()
			local attachment = UiScaler.attach(world.Gui, 1.15)
			t.expect(countOurs(world.Gui)).toBeGreaterThan(0)
			attachment:SetScale(1)
			t.expect(countOurs(world.Gui)).toBe(0)
			t.expect((world.Parts.Posed:FindFirstChildOfClass("UIScale") :: UIScale).Name).toBe("Pose")
			attachment:SetScale(0.85)
			t.expect(countOurs(world.Gui)).toBe(4) -- Center, Corner, Board, Posed
			attachment:Destroy()
			t.expect(countOurs(world.Gui)).toBe(0)
			attachment:SetScale(1.2) -- destroyed: nothing
			t.expect(countOurs(world.Gui)).toBe(0)
			world.Holder:Destroy()
		end)
	end)

	t.describe("DisplaySettingsController", function()
		t.it("is a Loader unit after SettingsController and UiScreens", function()
			local controller = require(Controllers.DisplaySettingsController) :: any
			t.expect(controller.Name).toBe("DisplaySettingsController")
			t.expect(table.find(controller.Dependencies, "SettingsController")).never.toBeNil()
			t.expect(table.find(controller.Dependencies, "UiScreens")).never.toBeNil()
			for _, hook in { "Init", "Start", "Stop", "GetState" } do
				t.expect(type(controller[hook])).toBe("function")
			end
			local state = controller:GetState()
			t.expect(state.UiScale).toBe(1)
			t.expect(state.Screens).toEqual({})
			t.expect(type(state.SelfScaled)).toBe("table")
		end)

		t.it("scales every bound screen but the splatter layer, and the settings screen once it has closed", function()
			local source = (Controllers.DisplaySettingsController :: ModuleScript).Source
			for _, needle in {
				"local SKIP_SCREENS: { [string]: boolean } = { InkSplatterScreen = true }",
				"local SETTINGS_SCREEN = \"SettingsScreen\"",
				"if UiScreens:IsShown(name) then\n\t\t\tpendingSettings = true",
				"maid:Add(UiScreens.Bound:Connect(function(name: string)",
				"maid:Add(UiScreens.Hidden:Connect(function(name: string)",
				"elseif scale ~= 1 then\n\t\tattachments[name] = UiScaler.attach(gui, scale)",
				"if gui ~= nil and UiScaler.scalesItself(gui) then\n\t\t\ttable.insert(selfScaled, name)",
				"SelfScaled = selfScaled,",
			} do
				if string.find(source, needle, 1, true) == nil then
					t.fail("DisplaySettingsController lost: " .. needle)
				end
			end
		end)
	end)
end
