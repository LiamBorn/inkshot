--!strict
--[[
	Lobby/TutorialView (2026-11-23, first-time tutorial; reference/tutorial/build/CHANGES.md): the tutorial's own
	ScreenGui and its UiHider. The view is built in ServerStorage, where every AbsoluteSize is 0, so these cases check
	the tree, the node states, the clock-driven motion (Step(dt) only) and the spotlight's "not live" rules; the hole and
	ring geometry is checked in the Edit preview and the playtest (CHANGES.md). The hider runs on a fake PlayerGui.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Folder = StarterPlayer.StarterPlayerScripts.Client.Controllers.TutorialController
local TutorialView = require(Folder.TutorialView) :: any
local UiHider = require(Folder.UiHider) :: any

local function stage(): Folder
	local f = Instance.new("Folder")
	f.Name = "TutorialViewSpecStage"
	f.Parent = ServerStorage
	return f
end

local function steps(): any
	return { { Title = "GEAR UP" }, { Title = "PICK A MODE" }, { Title = "YOUR LOADOUT" } }
end

local function run(view: any, seconds: number)
	local n = math.ceil(seconds / (1 / 60))
	for _ = 1, n do
		view:Step(1 / 60)
	end
end

local function screen(parent: Instance, name: string, enabled: boolean, order: number?): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.Enabled = enabled
	gui.DisplayOrder = order or 40
	gui.Parent = parent
	return gui
end

local function frame(parent: Instance, name: string, visible: boolean?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Visible = visible ~= false
	f.Parent = parent
	return f
end

return function(t: TestKit.Context)
	local holder: Folder? = nil
	t.afterEach(function()
		if holder ~= nil then
			holder:Destroy()
			holder = nil
		end
	end)

	t.describe("TutorialView: the tracker", function()
		t.it("builds its own ScreenGui over the menus, under the transitions", function()
			holder = stage()
			local view = TutorialView.new(holder, { Steps = steps() })
			local gui = holder:FindFirstChild("TutorialScreen") :: ScreenGui
			t.expect(gui).never.toBeNil()
			t.expect(gui.DisplayOrder).toBe(59) -- under the narrator (60)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ResetOnSpawn).toBe(false)
			t.expect(gui:GetAttribute("Tutorial")).toBe(true)
			local nodes = gui:FindFirstChild("Steps", true) :: Frame
			t.expect(nodes:FindFirstChild("Node1")).never.toBeNil()
			t.expect(nodes:FindFirstChild("Node3")).never.toBeNil()
			t.expect(nodes:FindFirstChild("Node4")).toBeNil()
			t.expect(nodes:FindFirstChild("Link2")).never.toBeNil()
			t.expect(nodes:FindFirstChild("Link3")).toBeNil()
			local title = gui:FindFirstChild("Title", true) :: TextLabel
			t.expect(title.Text).toBe("TUTORIAL\nPROGRESS")
			t.expect(title.Rotation).toBe(-3)
			view:Destroy()
			t.expect(holder:FindFirstChild("TutorialScreen")).toBeNil()
		end)

		t.it("node states and the caption follow SetProgress", function()
			holder = stage()
			local view = TutorialView.new(holder, { Steps = steps() })
			t.expect(view:Inspect().States).toEqual({ "Current", "Locked", "Locked" })
			t.expect(view:Inspect().Caption).toBe("STEP 1: GEAR UP")
			view:SetProgress(1, true)
			t.expect(view:Inspect().States).toEqual({ "Done", "Current", "Locked" })
			t.expect(view:Inspect().Caption).toBe("STEP 2: PICK A MODE")
			view:SetProgress(2, false)
			t.expect(view:Inspect().States).toEqual({ "Done", "Done", "Current" })
			t.expect(view:Inspect().Caption).toBe("STEP 3: YOUR LOADOUT")
			view:Destroy()
		end)

		t.it("a done node's check pops in on the view's clock only", function()
			holder = stage()
			local view = TutorialView.new(holder, { Steps = steps() })
			view:Show()
			view:SetProgress(1, true)
			local pop = (holder:FindFirstChild("Node1", true) :: Frame):FindFirstChild("Check"):FindFirstChild("Pop") :: UIScale
			view:Step(0)
			t.expect(pop.Scale).toBeCloseTo(0, 0.001)
			run(view, 0.5)
			t.expect(pop.Scale).toBeCloseTo(1, 0.001)
			view:Destroy()
		end)

		t.it("slides in from the left and settles", function()
			holder = stage()
			local view = TutorialView.new(holder, { Steps = steps() })
			view:Show()
			view:Step(0)
			local tracker = holder:FindFirstChild("Tracker", true) :: Frame
			t.expect(tracker.Visible).toBe(true)
			t.expect(tracker.Position.X.Offset).toBeLessThan(-100)
			run(view, 0.6)
			t.expect(tracker.Position.X.Offset).toBeGreaterThan(0)
			view:Destroy()
		end)

		t.it("Celebrate: every node done, TUTORIAL COMPLETE, confetti, then it slides out", function()
			holder = stage()
			local view = TutorialView.new(holder, { Steps = steps() })
			view:Show()
			run(view, 0.6)
			view:Celebrate()
			local info = view:Inspect()
			t.expect(info.States).toEqual({ "Done", "Done", "Done" })
			t.expect(info.Title).toBe("TUTORIAL\nCOMPLETE!")
			t.expect(info.Caption).toBe("YOU'RE READY!")
			t.expect(info.Confetti).toBe(26)
			t.expect(info.Skip.Visible).toBe(false)
			run(view, 2)
			t.expect(view:Inspect().Confetti).toBe(0)
			t.expect(view:Inspect().Exiting).toBe(false)
			run(view, 1.3)
			t.expect(view:Inspect().Exiting).toBe(true)
			run(view, 0.6)
			t.expect(view:Inspect().Shown).toBe(false)
			t.expect((holder:FindFirstChild("Tracker", true) :: Frame).Visible).toBe(false)
			view:Destroy()
		end)

		t.it("SKIP TUTORIAL needs a second press within 3 s", function()
			holder = stage()
			local skipped = 0
			local view = TutorialView.new(holder, {
				Steps = steps(),
				OnSkip = function()
					skipped += 1
				end,
			})
			view:_skipPressed()
			t.expect(skipped).toBe(0)
			t.expect(view:Inspect().Skip.Text).toBe("PRESS AGAIN TO SKIP")
			run(view, 3.2)
			t.expect(view:Inspect().Skip.Text).toBe("SKIP TUTORIAL")
			view:_skipPressed()
			run(view, 1)
			view:_skipPressed()
			t.expect(skipped).toBe(1)
			view:Destroy()
		end)

		t.it("AllowSkip = false hides SKIP TUTORIAL", function()
			holder = stage()
			local view = TutorialView.new(holder, { Steps = steps(), AllowSkip = false })
			t.expect(view:Inspect().Skip.Visible).toBe(false)
			view:Destroy()
		end)
	end)

	t.describe("TutorialView: the spotlight", function()
		t.it("a target that isn't on screen gets no dim, ring or tooltip, and no click lands", function()
			holder = stage()
			local view = TutorialView.new(holder, { Steps = steps() })
			local gui = screen(holder, "FakeLobby", true)
			local button = Instance.new("TextButton")
			button.Parent = gui
			view:SetFocus({ Key = "Lobby.Loadout", Targets = { button }, Tooltip = "OPEN YOUR LOADOUT" })
			run(view, 0.5)
			local info = view:Inspect()
			t.expect(info.Focus).toBe("Lobby.Loadout")
			t.expect(info.Live).toBe(false)
			t.expect(info.Tooltip).toBeNil()
			t.expect(info.SpotAlpha).toBeLessThan(0.01)
			t.expect(view:HoleContains(Vector2.new(0, 0))).toBe(false)
			view:Destroy()
		end)

		t.it("liveTarget: off for a disabled gui, a hidden ancestor, a zero size or no parent", function()
			holder = stage()
			local gui = screen(holder, "FakeScreen", false)
			local f = frame(gui, "Panel")
			t.expect(TutorialView.liveTarget(f)).toBe(false) -- size 0 here, and the gui is off
			t.expect(TutorialView.liveTarget(nil)).toBe(false)
			local orphan = Instance.new("Frame")
			t.expect(TutorialView.liveTarget(orphan)).toBe(false)
		end)

		t.it("SetFocus(nil) clears it; a new key restarts the pop", function()
			holder = stage()
			local view = TutorialView.new(holder, { Steps = steps() })
			local target = Instance.new("Frame")
			view:SetFocus({ Key = "A", Targets = { target }, Tooltip = "ONE" })
			run(view, 1)
			local at = view.FocusAt
			view:SetFocus({ Key = "A", Targets = { target }, Tooltip = "ONE" })
			t.expect(view.FocusAt).toBe(at)
			view:SetFocus({ Key = "B", Targets = { target }, Tooltip = "TWO" })
			t.expect(view.FocusAt).toBe(view.Clock)
			view:SetFocus(nil)
			t.expect(view:Inspect().Focus).toBeNil()
			view:Destroy()
		end)
	end)

	t.describe("UiHider", function()
		t.it("switches every other game screen off, keeps the focus, the kept and the high ones, puts them back", function()
			holder = stage()
			local pg = holder :: Instance
			local lobby = screen(pg, "LobbyScreen", true)
			local quests = screen(pg, "LeaderboardQuestsScreen", true, 22)
			local closed = screen(pg, "InventoryScreen", false)
			local wipe = screen(pg, "InkSplatterScreen", true, 70)
			local touch = screen(pg, "TouchGui", true, 0)
			local hider = UiHider.new(pg)
			hider:Apply({ Focus = lobby })
			t.expect(lobby.Enabled).toBe(true)
			t.expect(quests.Enabled).toBe(false)
			t.expect(closed.Enabled).toBe(false)
			t.expect(wipe.Enabled).toBe(true)
			t.expect(touch.Enabled).toBe(true)
			t.expect(hider:Inspect().Screens).toEqual({ "LeaderboardQuestsScreen" })
			hider:Release()
			t.expect(quests.Enabled).toBe(true)
			t.expect(closed.Enabled).toBe(false)
			t.expect(hider:IsHiding()).toBe(false)
		end)

		t.it("a screen the game shows again is hidden again and comes back on Release", function()
			holder = stage()
			local lobby = screen(holder, "LobbyScreen", true)
			local toast = screen(holder, "QuestCompletedScreen", false, 55)
			local hider = UiHider.new(holder)
			hider:Apply({ Focus = lobby })
			toast.Enabled = true -- the game pops it while the tutorial runs
			hider:Apply({ Focus = lobby })
			hider:Step()
			t.expect(toast.Enabled).toBe(false)
			hider:Release()
			t.expect(toast.Enabled).toBe(true)
		end)

		t.it("Truth wins on Release (a screen the game closed meanwhile stays closed)", function()
			holder = stage()
			local lobby = screen(holder, "LobbyScreen", true)
			local bar = screen(holder, "MatchmakingScreen", true, 54)
			local hider = UiHider.new(holder, {
				Truth = function(inst: Instance, prop: string): boolean?
					return if inst == bar and prop == "Enabled" then false else nil
				end,
			})
			hider:Apply({ Focus = lobby })
			t.expect(bar.Enabled).toBe(false)
			hider:Release()
			t.expect(bar.Enabled).toBe(false)
		end)

		t.it("Isolate hides the target's siblings at every level, not inside a laid-out container", function()
			holder = stage()
			local lobby = screen(holder, "LobbyScreen", true)
			local root = frame(lobby, "Screen")
			local hotbar = frame(root, "Hotbar")
			local spawn = frame(root, "SpawnBtn")
			local quests = frame(root, "Quests")
			local categories = frame(hotbar, "Categories")
			local plate = frame(hotbar, "Plate")
			local loadout = frame(categories, "LoadoutBtn")
			local inventory = frame(categories, "InventoryBtn")
			local hidden = frame(root, "Minimal", false)
			local hider = UiHider.new(holder)
			hider:Apply({ Focus = lobby, Isolate = loadout })
			t.expect(loadout.Visible).toBe(true)
			t.expect(categories.Visible).toBe(true)
			t.expect(hotbar.Visible).toBe(true)
			t.expect(root.Visible).toBe(true)
			t.expect(inventory.Visible).toBe(false)
			t.expect(plate.Visible).toBe(false)
			t.expect(spawn.Visible).toBe(false)
			t.expect(quests.Visible).toBe(false)
			t.expect(hidden.Visible).toBe(false)
			-- a new target (PLAY) swaps the set: LOADOUT's side comes back, PLAY's siblings go
			hider:Apply({ Focus = lobby, Isolate = spawn })
			t.expect(spawn.Visible).toBe(true)
			t.expect(hotbar.Visible).toBe(false)
			t.expect(quests.Visible).toBe(false)
			t.expect(inventory.Visible).toBe(true)
			t.expect(plate.Visible).toBe(true)
			hider:Release()
			t.expect(hotbar.Visible).toBe(true)
			t.expect(quests.Visible).toBe(true)
			t.expect(hidden.Visible).toBe(false)
			-- a UIListLayout container keeps its children (hiding one would move the target)
			Instance.new("UIListLayout").Parent = categories
			hider:Apply({ Focus = lobby, Isolate = loadout })
			t.expect(inventory.Visible).toBe(true)
			t.expect(plate.Visible).toBe(false)
			hider:Release()
		end)
	end)
end
