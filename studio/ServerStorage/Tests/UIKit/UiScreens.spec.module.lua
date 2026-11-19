--!strict
-- UIKit/UiScreens (Chat 30): the z-order / transition policy of the 24 designer screens, the
-- script-free cloning (on detached clones of the authored screens; StarterGui.UI is only read), the
-- template lookup, engine-copy cleanup, transition bookkeeping, and the authored-template contract the
-- kit relies on (InkSplatterScreen splats, the Lobby's buttons / plates / coin rows, JudgingScreen BigText,
-- design sizes).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local UiScreensFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens
local ScreenCloner = require(UiScreensFolder.ScreenCloner)
local ScreenPolicy = require(UiScreensFolder.ScreenPolicy)
local Transitions = require(UiScreensFolder.Transitions)

local SCREEN_NAMES: { string } = {}
for _, name in Keys.UiScreens :: { [string]: string } do
	table.insert(SCREEN_NAMES, name)
end
table.sort(SCREEN_NAMES)

local function authoredFolder(): Instance?
	return StarterGui:FindFirstChild(Keys.Instances.StarterUi)
end

return function(t: TestKit.Context)
	t.describe("ScreenPolicy", function()
		t.it("has a rule for each of the 27 screens with unique display orders", function()
			-- (weapon showroom, 2026-10-08) + MonetizationPackScreen, GunPreviewScreen; (match end build, 2026-10-09)
			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen; (2026-10-10) + LeaderboardQuestsScreen,
			-- SettingsScreen; (2026-10-11) + QuestCompletedScreen; (2026-10-13, reference/weapons_redesign) WeaponsScreen
			-- replaces LoadoutScreen + LoadoutEditScreen; (2026-10-13, reference/inventory) + InventoryScreen
			-- (2026-10-13, reference/equip_frame) + EquipScreen
			-- (2026-10-19, reference/lobby_hud_new) + GamemodesScreen, PassScreen
			-- (2026-10-20, reference/matchmaking/build) + MatchmakingScreen
			-- (2026-10-29, reference/lobby_minimal/build) + CrateOpenScreen (the crate opening's results frame)
			-- (2026-11-08, reference/party_ui/build) + PartyScreen (the party screen)
			-- (2026-11-11, reference/update_list/build) + UpdateListScreen (WHAT'S NEW)
			t.expect(#SCREEN_NAMES).toBe(27)
			local seen: { [number]: string } = {}
			for _, name in SCREEN_NAMES do
				local rule = ScreenPolicy.Screens[name]
				t.expect(rule).never.toBeNil()
				t.expect(ScreenPolicy.Layers[rule.Layer]).never.toBeNil()
				t.expect(ScreenPolicy.Transitions[rule.Transition]).never.toBeNil()
				local order = ScreenPolicy.displayOrder(name)
				if seen[order] ~= nil then
					t.fail(string.format("%s and %s share DisplayOrder %d", name, seen[order], order))
				end
				seen[order] = name
			end
		end)

		t.it("stacks HUD < combat text < overlays < menus < results < the ink transition", function()
			local function order(name: string): number
				return ScreenPolicy.displayOrder(name)
			end
			t.expect(order("GameplayHUDScreen")).toBeLessThan(order("CombatTextScreen"))
			t.expect(order("CombatTextScreen")).toBeLessThan(order("SplattedScreen"))
			t.expect(order("StageMapScreen")).toBeLessThan(order("LobbyScreen"))
			t.expect(order("LobbyScreen")).toBeLessThan(order("WeaponsScreen"))
			t.expect(order("WeaponsScreen")).toBeLessThan(order("WeaponShopScreen"))
			t.expect(order("WeaponShopScreen")).toBeLessThan(order("ResultsScreen"))
			t.expect(order("ResultsScreen")).toBeLessThan(order("MapVotingScreen"))
			for _, name in SCREEN_NAMES do
				if name ~= "InkSplatterScreen" then
					t.expect(order(name)).toBeLessThan(order("InkSplatterScreen"))
				end
			end
			-- above the old code-built HUD (6) and touch controls (7), the splatter above every menu (<= 60)
			t.expect(order("GameplayHUDScreen")).toBeGreaterThan(7)
			t.expect(order("InkSplatterScreen")).toBeGreaterThan(60)
		end)

		t.it("puts the quest banner in front of the HUD, overlays, menus and results; under settings and the splatter", function()
			-- (2026-10-11, reference/quest_toast_live/CHANGES.md) the "Quest Completed" banner (QuestController.QuestToast)
			local banner = ScreenPolicy.displayOrder("QuestCompletedScreen")
			for _, name in SCREEN_NAMES do
				local rule = ScreenPolicy.Screens[name]
				if name ~= "QuestCompletedScreen" and rule.Layer ~= "Settings" and rule.Layer ~= "Transition" then
					t.expect(ScreenPolicy.displayOrder(name)).toBeLessThan(banner)
				end
			end
			t.expect(banner).toBeLessThan(ScreenPolicy.displayOrder("SettingsScreen"))
			t.expect(banner).toBeLessThan(ScreenPolicy.displayOrder("InkSplatterScreen"))
			t.expect(banner).toBeLessThan(56) -- the old code-built menu dim
			t.expect(ScreenPolicy.freesCursor("QuestCompletedScreen")).toBe(false)
			t.expect(ScreenPolicy.rule("QuestCompletedScreen").Transition).toBe("None")
		end)

		-- (2026-10-20, reference/matchmaking/build/CONTRACT.md) the search banner: over the menus (39-45) and the Equip
		-- frame (53), under the quest banner, the settings panel and the ink transition; never the cursor, no transition
		t.it("puts the matchmaking banner at 54: over the menus and the Equip frame, under the quest banner, settings and the splatter", function()
			local banner = ScreenPolicy.displayOrder("MatchmakingScreen")
			t.expect(banner).toBe(54)
			for _, name in SCREEN_NAMES do
				local layer = ScreenPolicy.Screens[name].Layer
				if layer == "Menu" or layer == "Popup" or layer == "Results" or layer == "Hud" or layer == "HudText" or layer == "Overlay" then
					t.expect(ScreenPolicy.displayOrder(name)).toBeLessThan(banner)
				end
			end
			t.expect(banner).toBeLessThan(ScreenPolicy.displayOrder("QuestCompletedScreen"))
			t.expect(banner).toBeLessThan(ScreenPolicy.displayOrder("SettingsScreen"))
			t.expect(banner).toBeLessThan(ScreenPolicy.displayOrder("InkSplatterScreen"))
			t.expect(ScreenPolicy.freesCursor("MatchmakingScreen")).toBe(false)
			t.expect(ScreenPolicy.layer("MatchmakingScreen").Modal).toBe(false)
			t.expect(ScreenPolicy.layer("MatchmakingScreen").Exclusive).toBe(false)
			t.expect(ScreenPolicy.rule("MatchmakingScreen").Transition).toBe("None")
			t.expect(ScreenPolicy.rule("MatchmakingScreen").OpenWipe == true).toBe(false)
		end)

		t.it("frees the cursor for menus, results, the splatted screen and the map; never for the HUD", function()
			local freeing =
				{ "LobbyScreen", "WeaponsScreen", "WeaponShopScreen", "ResultsScreen", "MapVotingScreen", "SplattedScreen", "StageMapScreen" }
			for _, name in freeing do
				t.expect(ScreenPolicy.freesCursor(name)).toBe(true)
			end
			for _, name in { "GameplayHUDScreen", "CombatTextScreen", "InkSplatterScreen" } do
				t.expect(ScreenPolicy.freesCursor(name)).toBe(false)
			end
			t.expect(ScreenPolicy.layer("LobbyScreen").Exclusive).toBe(true)
			t.expect(ScreenPolicy.layer("ResultsScreen").Exclusive).toBe(false)
		end)

		t.it("turns Pop / Slide into Fade with reduced motion and honours a requested transition", function()
			t.expect(ScreenPolicy.transitionFor("WeaponsScreen", nil, false)).toBe("Pop")
			t.expect(ScreenPolicy.transitionFor("WeaponsScreen", nil, true)).toBe("Fade")
			t.expect(ScreenPolicy.transitionFor("ResultsScreen", nil, true)).toBe("Fade")
			t.expect(ScreenPolicy.transitionFor("LobbyScreen", "Slide", false)).toBe("Slide")
			t.expect(ScreenPolicy.transitionFor("LobbyScreen", "None", true)).toBe("None")
			t.expect(ScreenPolicy.rule("SomethingNew").Layer).toBe("Overlay")
		end)
	end)

	t.describe("ScreenCloner (detached)", function()
		local function fakeTemplate(): ScreenGui
			local gui = Instance.new("ScreenGui")
			gui.Name = "FakeScreen"
			gui.ResetOnSpawn = true
			gui.Enabled = true
			local frame = Instance.new("Frame")
			frame.Name = "Screen"
			frame.Parent = gui
			local localScript = Instance.new("LocalScript")
			localScript.Name = "Scaler"
			localScript.Parent = gui
			local module = Instance.new("ModuleScript")
			module.Name = "BigText"
			module.Parent = gui
			local nested = Instance.new("Script")
			nested.Parent = frame
			return gui
		end

		t.it("clones script-free, disabled, ResetOnSpawn off, with the policy's DisplayOrder", function()
			local template = fakeTemplate()
			local clone = ScreenCloner.CloneScreen(template, nil, 42)
			t.expect(ScreenCloner.CountScripts(clone)).toBe(0)
			t.expect(clone.Enabled).toBe(false)
			t.expect(clone.ResetOnSpawn).toBe(false)
			t.expect(clone.DisplayOrder).toBe(42)
			t.expect(clone:GetAttribute(ScreenCloner.CloneAttribute)).toBe(true)
			t.expect(clone:FindFirstChild("Screen")).never.toBeNil()
			-- the template is untouched
			t.expect(ScreenCloner.CountScripts(template)).toBe(3)
			t.expect(template.Enabled).toBe(true)
			t.expect(template.ResetOnSpawn).toBe(true)
			clone:Destroy()
			template:Destroy()
		end)

		t.it("finds the moved templates first, then StarterGui.UI, else nothing", function()
			local replicated = Instance.new("Folder")
			local starter = Instance.new("Folder")
			t.expect((ScreenCloner.FindTemplates(replicated, starter))).toBeNil()
			local authored = Instance.new("Folder")
			authored.Name = Keys.Instances.StarterUi
			authored.Parent = starter
			local found, from = ScreenCloner.FindTemplates(replicated, starter)
			t.expect(found).toBe(authored)
			t.expect(from).toBe("StarterGui")
			local moved = Instance.new("Folder")
			moved.Name = Keys.Instances.UiTemplates
			moved.Parent = replicated
			found, from = ScreenCloner.FindTemplates(replicated, starter)
			t.expect(found).toBe(moved)
			t.expect(from).toBe("UITemplates")
			replicated:Destroy()
			starter:Destroy()
		end)

		t.it("removes StarterGui copies of the UI folder from a PlayerGui, nothing else", function()
			local playerGui = Instance.new("Folder")
			for _ = 1, 2 do
				local copy = Instance.new("Folder")
				copy.Name = Keys.Instances.StarterUi
				copy.Parent = playerGui
			end
			local keep = Instance.new("ScreenGui")
			keep.Name = Keys.Instances.StarterUi -- not a Folder: kept
			keep.Parent = playerGui
			local other = Instance.new("ScreenGui")
			other.Name = "LobbyScreen"
			other.Parent = playerGui
			t.expect(ScreenCloner.RemoveEngineCopies(playerGui)).toBe(2)
			t.expect(#playerGui:GetChildren()).toBe(2)
			playerGui:Destroy()
		end)
	end)

	t.describe("Transitions (bookkeeping without frames)", function()
		local function screen(): (ScreenGui, Frame, UIStroke)
			local gui = Instance.new("ScreenGui")
			local frame = Instance.new("Frame")
			frame.Name = "Screen"
			frame.BackgroundTransparency = 0.25
			frame.Parent = gui
			local stroke = Instance.new("UIStroke")
			stroke.Transparency = 0.1
			stroke.Parent = frame
			return gui, frame, stroke
		end

		t.it("hides everything at the start of a show and writes the authored values back on cancel", function()
			local gui, frame, stroke = screen()
			Transitions.Play(gui, "Pop", "In", 0.2)
			t.expect(Transitions.IsRunning(gui)).toBe(true)
			t.expect(frame.BackgroundTransparency).toBe(1)
			t.expect(stroke.Transparency).toBe(1)
			local pop = frame:FindFirstChild("UiScreensPop") :: UIScale
			t.expect(pop).never.toBeNil()
			t.expect(pop.Scale).toBeCloseTo(0.94, 1e-6) -- UIScale.Scale is float32
			Transitions.Cancel(gui)
			t.expect(Transitions.IsRunning(gui)).toBe(false)
			t.expect(frame.BackgroundTransparency).toBe(0.25)
			t.expect(stroke.Transparency).toBeCloseTo(0.1, 1e-6) -- float32
			t.expect(pop.Scale).toBe(1)
			gui:Destroy()
		end)

		t.it("completes a None transition at once and reports it", function()
			local gui, frame = screen()
			local done: boolean? = nil
			Transitions.Play(gui, "None", "In", 0, function(completed: boolean)
				done = completed
			end)
			t.expect(done).toBe(true)
			t.expect(Transitions.GetVisibility(gui)).toBe(1)
			t.expect(frame.BackgroundTransparency).toBe(0.25)
			done = nil
			Transitions.Play(gui, "Fade", "Out", 0, function(completed: boolean)
				done = completed
			end)
			t.expect(done).toBe(true)
			t.expect(Transitions.GetVisibility(gui)).toBe(0)
			t.expect(frame.BackgroundTransparency).toBe(0.25) -- at rest the authored values stay
			gui:Destroy()
		end)

		t.it("slides the root frames down at the start of a slide", function()
			local gui, frame = screen()
			frame.Position = UDim2.fromScale(0, 0)
			Transitions.Play(gui, "Slide", "In", 0.3)
			t.expect(frame.Position.Y.Scale).toBeCloseTo(0.06, 1e-6)
			Transitions.Cancel(gui)
			t.expect(frame.Position).toBe(UDim2.fromScale(0, 0))
			gui:Destroy()
		end)
	end)

	local folder = authoredFolder()
	if folder == nil then
		t.skip("authored screens (needs StarterGui.UI in Edit mode)", function() end)
		return
	end
	local authored = folder :: Instance

	t.describe("authored templates (read only)", function()
		-- (integrator 2026-10-05) The designer keeps working in StarterGui.UI (a 13th screen, TeamDeathmatchHUDScreen,
		-- appeared): the 24 screens the game binds must all be there with a design size; extra screens are allowed.
		t.it("include the 24 Keys.UiScreens screens, each with a design size (extra designer screens allowed)", function()
			for _, name in SCREEN_NAMES do
				local child = authored:FindFirstChild(name)
				t.expect(child ~= nil and child:IsA("ScreenGui")).toBe(true)
				if child ~= nil then
					t.expect(type(child:GetAttribute(Keys.UiAttributes.DesignWidth))).toBe("number")
					t.expect(type(child:GetAttribute(Keys.UiAttributes.DesignHeight))).toBe("number")
				end
			end
		end)

		t.it("clone script-free and complete for every screen", function()
			for _, name in SCREEN_NAMES do
				local template = authored:FindFirstChild(name) :: ScreenGui
				local scripts = ScreenCloner.CountScripts(template)
				local clone = ScreenCloner.CloneScreen(template, nil, ScreenPolicy.displayOrder(name))
				t.expect(ScreenCloner.CountScripts(clone)).toBe(0)
				t.expect(#clone:GetDescendants()).toBe(#template:GetDescendants() - scripts)
				t.expect(clone.Enabled).toBe(false)
				t.expect(clone.ResetOnSpawn).toBe(false)
				t.expect(ScreenCloner.CountScripts(template)).toBe(scripts) -- the template keeps its scripts
				clone:Destroy()
			end
		end)

		t.it("InkSplatterScreen has Splat1-5 images under Screen", function()
			local screen = (authored:FindFirstChild("InkSplatterScreen") :: Instance):FindFirstChild("Screen")
			t.expect(screen).never.toBeNil()
			for i = 1, 5 do
				local splat = (screen :: Instance):FindFirstChild("Splat" .. i)
				t.expect(splat ~= nil and splat:IsA("ImageLabel")).toBe(true)
			end
		end)

		t.it("the Lobby has its buttons, SPAWN and coin rows (LobyHUD: hotbar + Players list; Group 367: side buttons + titled plates); JudgingScreen has BigText containers", function()
			-- (Figma Group 367, 2026-10-05; Group 315's buttons carried drips instead)
			local lobby = authored:FindFirstChild("LobbyScreen") :: Instance
			local function at(path: string): Instance?
				local current: Instance? = lobby
				for part in string.gmatch(path, "[^%.]+") do
					current = if current ~= nil then current:FindFirstChild(part) else nil
				end
				return current
			end
			-- (Lobby HUD, 2026-10-12) the LobyHUD lobby (Figma LobyHUD 708:146): a hotbar of five buttons, SPAWN with
			-- its title and key cap, the coin rows and the Players list (LobbyScreen.Hud reads these)
			local hotbar = at("Screen.Hotbar")
			if hotbar ~= nil then
				for _, name in { "LoadoutBtn", "InventoryBtn", "ShopBtn", "GamemodesBtn", "PassBtn" } do
					local button = at("Screen.Hotbar.Categories." .. name)
					t.expect(button ~= nil and button:IsA("GuiButton")).toBe(true)
					t.expect(at("Screen.Hotbar.Categories." .. name .. ".Title")).never.toBeNil()
					t.expect(at("Screen.Hotbar.Categories." .. name .. ".Badge.Count")).never.toBeNil()
				end
				local spawn = at("Screen.SpawnBtn")
				t.expect(spawn ~= nil and spawn:IsA("GuiButton")).toBe(true)
				t.expect(at("Screen.SpawnBtn.Title")).never.toBeNil()
				local key = at("Screen.SpawnBtn.Keycap.Key")
				t.expect(key ~= nil and key:IsA("TextLabel")).toBe(true)
				if lobby:GetAttribute("Version") == "LobbyHUDNew" then
					-- (2026-10-19, reference/lobby_hud_new) LobbyHUDNew: the party row and the version line instead of the
					-- Players list (LobbyScreen.HudNew reads these)
					local invite = at("Screen.Party.InviteBtn")
					t.expect(invite ~= nil and invite:IsA("GuiButton")).toBe(true)
					t.expect(at("Screen.Party.Me.Headshot")).never.toBeNil()
					local version = at("Screen.Version")
					t.expect(version ~= nil and version:IsA("TextLabel")).toBe(true)
				elseif lobby:GetAttribute("Version") == "LobbyHUDNewPolished" then
					-- (2026-11-02, reference/lobby_hud_polished) LobbyHUDNewPolished: the party row, the status line, the
					-- players list (Slot rows) and the top bar (LobbyScreen.HudPolished + HudCorner read these)
					local invite = at("Screen.Party.InviteBtn")
					t.expect(invite ~= nil and invite:IsA("GuiButton")).toBe(true)
					t.expect(at("Screen.Party.Me.Headshot")).never.toBeNil()
					t.expect(at("Screen.Players.Slot1.PlayerName")).never.toBeNil()
					local status = at("Screen.Status.Version")
					t.expect(status ~= nil and status:IsA("TextLabel")).toBe(true)
					for _, name in { "SettingsBtn", "CloseBtn" } do
						local button = at("Screen.TopBar." .. name)
						t.expect(button ~= nil and button:IsA("GuiButton")).toBe(true)
					end
				else
					t.expect(at("Screen.Players.Row1.PlayerName")).never.toBeNil()
				end
			end
			for _, name in (if hotbar ~= nil then {} else { "LoadoutBtn", "ShopBtn", "InventoryBtn" }) do
				local button = at("Screen.SideButtons." .. name)
				t.expect(button ~= nil and button:IsA("GuiButton")).toBe(true)
			end
			for _, name in (if hotbar ~= nil then {} else { "OrangePlate", "LimePlate", "PurplePlate" }) do
				local plate = at("Screen.BottomPlates." .. name)
				t.expect(plate ~= nil and plate:IsA("GuiButton")).toBe(true)
				t.expect(at("Screen.BottomPlates." .. name .. ".Title")).never.toBeNil()
				local label = at("Screen.BottomPlates." .. name .. ".Pill.PressF")
				t.expect(label ~= nil and label:IsA("TextLabel")).toBe(true)
			end
			for _, name in { "Gems", "Coins" } do
				t.expect(at("Screen.Currency." .. name .. ".Counter")).never.toBeNil()
				local add = at("Screen.Currency." .. name .. ".AddBtn")
				t.expect(add ~= nil and add:IsA("GuiButton")).toBe(true)
			end
			local judging = authored:FindFirstChild("JudgingScreen") :: Instance
			local containers = 0
			for _, item in judging:GetDescendants() do
				if item:GetAttribute(Keys.UiAttributes.BigText) == true then
					containers += 1
				end
			end
			t.expect(containers).toBeGreaterThan(0)
			t.expect(judging:FindFirstChild("BigText")).never.toBeNil()
		end)
	end)
end
