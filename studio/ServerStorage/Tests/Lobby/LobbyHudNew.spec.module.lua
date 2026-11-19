--!strict
-- Lobby/LobbyHudNew (2026-10-19, LobbyHUDNew build: reference/lobby_hud_new/PLAN.md, build/CHANGES.md): the LobbyHUDNew
-- lobby screen (Figma InkShot LobbyHUDNew 1049:606; live as LobbyScreen with gui Version "LobbyHUDNew", or
-- Drafts.LobbyScreen_LobbyHUDNew before the swap) and its binder LobbyScreen.HudNew. The template: anchors, the parts
-- the binder reads, the switches. The binder (detached script-free clones, Step driven by the spec's own clock):
-- routing with the Gamemodes (D1) / Pass (D2) screens and their "Soon!" fallback, the stand-by buttons (D6), SPAWN
-- without its key cap (D10) and the between-rounds queue, real badges only (D12), the goo trail (M5, D8), the focus
-- step-back (M13, D7), the version line (M14, D9), the step-driven count-up (M11), the opening / quick pop / exit
-- (M1, M2, M9), phones x1.2 (D11, on a drawn clone) and reduced motion (M15). The motion maths have their own cases.
-- (2026-10-20, matchmaking build; reference/matchmaking/build/banner/CHANGES.md) the SPAWN test: SpawnAction
-- "Matchmaking" opens the Gamemodes screen (also between rounds), "Deploy" / a missing Gamemodes screen deploy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local SoonBubble = require(StarterPlayer.StarterPlayerScripts.Client.UI.SoonBubble)
local Common = require(Lobby.Common)
local LobbyScreen = require(Lobby.Screens.LobbyScreen)
local HudNew = require(Lobby.Screens.LobbyScreen.HudNew)
local Motion = require(Lobby.Screens.LobbyScreen.HudNew.Motion)

local BUTTONS = { "LoadoutBtn", "InventoryBtn", "ShopBtn", "GamemodesBtn", "PassBtn" }

local function template(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil
	end
	local live = folder:FindFirstChild("LobbyScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "LobbyHUDNew" then
		return live
	end
	local drafts = folder:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("LobbyScreen_LobbyHUDNew") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

type Calls = { Open: { string }, Soon: { string }, Deploys: number, Settings: number, Votes: number }
type Env = { Has: boolean, Focus: boolean, SpawnAction: string? }

local function actionsFor(calls: Calls, env: Env): any
	return {
		Open = function(screen: string)
			table.insert(calls.Open, screen)
		end,
		Deploy = function()
			calls.Deploys += 1
		end,
		Settings = function()
			calls.Settings += 1
		end,
		Soon = function(_button: GuiObject, what: string)
			table.insert(calls.Soon, what)
		end,
		Vote = function()
			calls.Votes += 1
		end,
		Has = function(_screen: string): boolean
			return env.Has
		end,
		Focus = function(): boolean
			return env.Focus
		end,
		-- (2026-10-20, matchmaking build) LobbyController's SpawnAction: "Deploy" unless a case asks for the SPAWN test
		SpawnAction = function(): string
			return env.SpawnAction or "Deploy"
		end,
	}
end

local function bind(attributes: { [string]: any }?): (ScreenGui, any, Calls, Env)
	local gui = ScreenCloner.CloneScreen(template() :: ScreenGui, nil, 40) :: ScreenGui
	for key, value in attributes or {} do
		gui:SetAttribute(key, value)
	end
	local calls: Calls = { Open = {}, Soon = {}, Deploys = 0, Settings = 0, Votes = 0 }
	local env: Env = { Has = true, Focus = false }
	local binder = HudNew.new(gui, actionsFor(calls, env), nil)
	return gui, binder, calls, env
end

local function at(gui: Instance, path: string): any
	return Common.find(gui, "Screen." .. path)
end

local function scaleOf(inst: Instance): number
	local s = inst:FindFirstChild("LobbyMotion")
	return if s ~= nil and s:IsA("UIScale") then s.Scale else 1
end

-- the binder's design-px -> screen-px factor for this clone (as HudNew's factor(): 1 while nothing is measured)
local function pixel(gui: ScreenGui): number
	local size = (gui:FindFirstChild("Screen") :: GuiObject).AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return 1
	end
	return math.min(size.X / 1920, size.Y / 1080)
end

-- steps the binder from `from` for `seconds` in 1/60 s frames; returns the last time
local function run(binder: any, from: number, seconds: number): number
	local t = from
	local frames = math.max(1, math.ceil(seconds * 60))
	for _ = 1, frames do
		t += seconds / frames
		binder:Step(t)
	end
	return t
end

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("Lobby HUD New (the LobbyHUDNew screen is not in this place)", function() end)
		return
	end

	-- the bubbles move on the binder's clock here (no RenderStepped loop), and none outlives its test
	local savedManual = SoonBubble.Manual
	t.beforeEach(function()
		SoonBubble.Manual = true
	end)
	t.afterEach(function()
		SoonBubble.clear()
		SoonBubble.Manual = savedManual
	end)

	t.describe("LobbyHUDNew template", function()
		t.it("anchors every GuiObject at 0.5, 0.5, carries its switches and has the parts the binder reads", function()
			local gui = template() :: ScreenGui
			local off: { string } = {}
			local runtime = 0
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					table.insert(off, d:GetFullName())
				end
				if d:GetAttribute("LobbyRuntime") ~= nil then
					runtime += 1
				end
			end
			t.expect(off).toEqual({})
			t.expect(runtime).toBe(0)
			t.expect(gui:GetAttribute("Version")).toBe("LobbyHUDNew")
			for key, value in { GooTrail = true, VersionStyle = "White", SpawnKeycap = false, LoadoutTitle = "Loadout", PhoneScale = 1.2, FocusStepBack = true, SoonStyle = "Bubble" } :: { [string]: any } do
				t.expect(gui:GetAttribute(key)).toBe(value)
			end
			t.expect(type(gui:GetAttribute("GooPuddle"))).toBe("string")
			t.expect(gui:FindFirstChild("Scaler")).never.toBeNil() -- every live screen keeps its Scaler
			for _, name in BUTTONS do
				local button = at(gui, "Hotbar.Categories." .. name)
				t.expect(button ~= nil and button:IsA("GuiButton")).toBe(true)
				for _, part in { "Blob.Body", "Blob.Rim", "Icon", "Title", "Badge.Dot", "Badge.Count" } do
					t.expect(at(gui, "Hotbar.Categories." .. name .. "." .. part)).never.toBeNil()
				end
				t.expect(type(at(gui, "Hotbar.Categories." .. name .. ".Blob.Body"):GetAttribute("ShineMask"))).toBe("string")
			end
			t.expect(at(gui, "SpawnBtn"):IsA("GuiButton")).toBe(true)
			t.expect(at(gui, "SpawnBtn.Keycap.Key")).never.toBeNil()
			t.expect(at(gui, "SpawnBtn.Keycap").Visible).toBe(false) -- (D10)
			t.expect(type(at(gui, "SpawnBtn.Blob.Body"):GetAttribute("ShineMask"))).toBe("string")
			for k = 1, 6 do
				t.expect(at(gui, "SpawnBtn.Blob.Bubble" .. k)).never.toBeNil()
			end
			t.expect(at(gui, "Party.Me.Headshot"):IsA("ImageLabel")).toBe(true)
			t.expect(at(gui, "Party.InviteBtn"):IsA("GuiButton")).toBe(true)
			local version = at(gui, "Version")
			t.expect(version:IsA("TextLabel")).toBe(true)
			t.expect(version.TextTransparency).toBeCloseTo(0.45, 1e-6) -- (D9) white 55 %
			t.expect(at(gui, "Scrim")).never.toBeNil()
			local gear = at(gui, "LobbySettingsBtn")
			t.expect(gear).never.toBeNil()
			t.expect(gear.Position.X.Scale).toBeCloseTo(1836 / 1920, 1e-4) -- (D3) the top-right corner
			t.expect(at(gui, "Players")).toBeNil() -- (D4)
			for _, name in { "Coins", "Gems" } do
				t.expect(at(gui, "Currency." .. name .. ".Counter")).never.toBeNil()
				t.expect(at(gui, "Currency." .. name .. ".AddBtn"):IsA("GuiButton")).toBe(true)
			end
		end)

		t.it("LobbyScreen.new hands it to HudNew; a screen without the Version keeps Hud", function()
			local gui = ScreenCloner.CloneScreen(template() :: ScreenGui, nil, 40) :: ScreenGui
			local binder = LobbyScreen.new(gui, actionsFor({ Open = {}, Soon = {}, Deploys = 0, Settings = 0, Votes = 0 }, { Has = true, Focus = false }), nil) :: any
			t.expect(binder:Inspect().Layout).toBe("LobbyHUDNew")
			binder:Destroy()
			gui:SetAttribute("Version", nil)
			local old = LobbyScreen.new(gui, actionsFor({ Open = {}, Soon = {}, Deploys = 0, Settings = 0, Votes = 0 }, { Has = true, Focus = false }), nil) :: any
			t.expect(old:Inspect().Layout).toBe("LobyHUD")
			old:Destroy()
			gui:Destroy()
		end)
	end)

	t.describe("LobbyHUDNew binder", function()
		t.it("routes Loadout / Inventory / Shop / Gamemodes (D1) / Pass (D2) and the gear", function()
			local gui, binder, calls, _env = bind()
			for _, name in BUTTONS do
				UiFx.Activate(at(gui, "Hotbar.Categories." .. name))
			end
			UiFx.Activate(at(gui, "LobbySettingsBtn"))
			t.expect(calls.Open).toEqual({ "Loadouts", "Inventory", "Shop", "Gamemodes", "Pass" })
			t.expect(calls.Soon).toEqual({})
			t.expect(calls.Settings).toBe(1)
			binder:Destroy()
			SoonBubble.clear()
			gui:Destroy()
		end)

		t.it("a screen that isn't there answers Soon! instead of opening; a map vote still opens the vote", function()
			local gui, binder, calls, env = bind()
			env.Has = false
			UiFx.Activate(at(gui, "Hotbar.Categories.GamemodesBtn"))
			UiFx.Activate(at(gui, "Hotbar.Categories.PassBtn"))
			t.expect(calls.Open).toEqual({})
			t.expect(SoonBubble.Inspect().Live).toBe(2)
			binder:SetVote(true, "12s")
			UiFx.Activate(at(gui, "Hotbar.Categories.GamemodesBtn"))
			t.expect(calls.Votes).toBe(1)
			t.expect(binder:Inspect().Vote.Title).toBe("Vote")
			binder:SetVote(false, nil)
			t.expect(binder:Inspect().Vote.Title).toBe("Gamemodes")
			binder:Destroy()
			SoonBubble.clear()
			gui:Destroy()
		end)

		t.it("the stand-by buttons (coins +, gems +, party +) shake and say Soon! (D6); SoonStyle Notice keeps the notice line", function()
			local gui, binder, calls, _env = bind()
			for _, path in { "Currency.Coins.AddBtn", "Currency.Gems.AddBtn", "Party.InviteBtn" } do
				UiFx.Activate(at(gui, path))
			end
			t.expect(SoonBubble.Inspect().Live).toBe(3)
			t.expect(calls.Soon).toEqual({})
			local now = os.clock()
			SoonBubble.Step(now + SoonBubble.endTime() + 0.05)
			t.expect(SoonBubble.Inspect().Live).toBe(0)
			binder:Destroy()
			gui:Destroy()
			local gui2, binder2, calls2, _env2 = bind({ SoonStyle = "Notice" })
			UiFx.Activate(at(gui2, "Currency.Coins.AddBtn"))
			UiFx.Activate(at(gui2, "Party.InviteBtn"))
			t.expect(calls2.Soon).toEqual({ "Buying coins", "Party" })
			binder2:Destroy()
			gui2:Destroy()
		end)

		t.it("SPAWN: no key cap (D10) but the prompt is kept; SPAWNING with its dots; never twice; SpawnKeycap brings the cap back", function()
			local gui, binder, calls, _env = bind()
			binder:SetSpawn("Ready", true, "Press F")
			t.expect(at(gui, "SpawnBtn.Keycap").Visible).toBe(false)
			t.expect(binder:Inspect().Prompt).toBe("Press F")
			t.expect(binder:Inspect().Keycap).toBe(false)
			t.expect(UiFx.Activate(binder.Spawn)).toBe(true)
			t.expect(calls.Deploys).toBe(1)
			binder:SetSpawn("Spawning", false, "Press F")
			t.expect(binder:Inspect().SpawnTitle).toBe("SPAWNING...")
			local t0 = os.clock()
			local seen: { [string]: boolean } = {}
			for k = 0, 9 do
				binder:Step(t0 + k * 0.11)
				seen[binder:Inspect().SpawnTitle] = true
			end
			t.expect(seen["SPAWNING."] and seen["SPAWNING.."] and seen["SPAWNING..."]).toBe(true)
			UiFx.Activate(binder.Spawn)
			t.expect(calls.Deploys).toBe(1)
			binder:Destroy()
			gui:Destroy()
			local gui2, binder2, _calls2, _env2 = bind({ SpawnKeycap = true })
			binder2:SetSpawn("Ready", true, "Press X")
			t.expect(at(gui2, "SpawnBtn.Keycap").Visible).toBe(true)
			t.expect(at(gui2, "SpawnBtn.Keycap.Key").Text).toBe("X")
			binder2:Destroy()
			gui2:Destroy()
		end)

		t.it("SPAWN between rounds: the press is queued (faster shine) and deploys when the round lets it", function()
			local gui, binder, calls, _env = bind()
			binder:SetSpawn("Loading", false, "Press F")
			UiFx.Activate(binder.Spawn)
			t.expect(calls.Deploys).toBe(0)
			t.expect(binder:Inspect().SpawnQueued).toBe(true)
			t.expect(string.sub(binder:Inspect().SpawnTitle, 1, 8)).toBe("SPAWNING")
			t.expect(binder.CanQueue).toBe(true)
			binder:SetSpawn("Ready", true, "Press F")
			task.wait()
			task.wait()
			t.expect(calls.Deploys).toBe(1)
			t.expect(binder:Inspect().SpawnQueued).toBe(false)
			binder:Destroy()
			gui:Destroy()
		end)

		-- (2026-10-20, matchmaking build; reference/matchmaking/PLAN.md §6 D1, code_map/BACKEND.md §E4)
		t.it("the SPAWN test: SpawnAction Matchmaking opens Gamemodes with SPAWN's press, also between rounds; Deploy and a missing screen deploy", function()
			local gui, binder, calls, env = bind()
			env.SpawnAction = "Matchmaking"
			binder:SetSpawn("Ready", true, "Press F")
			t.expect(UiFx.Activate(binder.Spawn)).toBe(true)
			t.expect(calls.Deploys).toBe(0)
			t.expect(calls.Open).toEqual({ "Gamemodes" })
			t.expect(binder:Inspect().SpawnQueued).toBe(false)
			binder:Destroy()
			gui:Destroy()
			-- between rounds: no queued deploy, the screen opens
			local gui2, binder2, calls2, env2 = bind()
			env2.SpawnAction = "Matchmaking"
			binder2:SetSpawn("Loading", false, "Press F")
			UiFx.Activate(binder2.Spawn)
			t.expect(calls2.Deploys).toBe(0)
			t.expect(binder2:Inspect().SpawnQueued).toBe(false)
			t.expect(calls2.Open).toEqual({ "Gamemodes" })
			binder2:Destroy()
			gui2:Destroy()
			-- no Gamemodes screen (not registered / rolled back): today's deploy
			local gui3, binder3, calls3, env3 = bind()
			env3.SpawnAction = "Matchmaking"
			env3.Has = false
			binder3:SetSpawn("Ready", true, "Press F")
			UiFx.Activate(binder3.Spawn)
			t.expect(calls3.Deploys).toBe(1)
			t.expect(calls3.Open).toEqual({})
			binder3:Destroy()
			gui3:Destroy()
			-- the rollback (SpawnAction "Deploy", or LobbyController:Spawn({ Direct = true })): today's deploy
			local gui4, binder4, calls4, env4 = bind()
			env4.SpawnAction = "Deploy"
			binder4:SetSpawn("Ready", true, "Press F")
			UiFx.Activate(binder4.Spawn)
			t.expect(calls4.Deploys).toBe(1)
			t.expect(calls4.Open).toEqual({})
			binder4:Destroy()
			gui4:Destroy()
			-- the live template carries a known SpawnAction ("Matchmaking" while the test runs, "Deploy" / none = rollback)
			local value = (template() :: ScreenGui):GetAttribute("SpawnAction")
			t.expect(value == nil or value == "Matchmaking" or value == "Deploy").toBe(true)
		end)

		t.it("badges count real things only (D12): the frame's placeholder 2s never show; 9+; 0 hides; Loadout seen clears", function()
			local gui, binder, _calls, _env = bind()
			for _, name in BUTTONS do
				t.expect(at(gui, "Hotbar.Categories." .. name .. ".Badge").Visible).toBe(false)
			end
			binder:Step(os.clock() + 10)
			binder:SetBadge("Shop", 2)
			binder:Step(os.clock() + 11)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge").Visible).toBe(true)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge.Count").Text).toBe("2")
			binder:SetBadge("Shop", 12)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge.Count").Text).toBe("9+")
			binder:SetBadge("Shop", 0)
			binder:Step(os.clock() + 20)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge").Visible).toBe(false)
			binder:SetOwned({ Rifle = { Default = true } })
			binder:SetOwned({ Rifle = { Default = true, Neon = true } })
			t.expect(binder:Inspect().Badges.Loadout).toBe(1)
			UiFx.Activate(at(gui, "Hotbar.Categories.LoadoutBtn"))
			t.expect(binder:Inspect().Badges.Loadout).toBe(0)
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("the goo trail (M5): a puddle of the hovered button's ink that stretches to the next one, gone when nothing is hovered", function()
			local gui, binder, _calls, _env = bind()
			local shop = UiFx.Get(at(gui, "Hotbar.Categories.ShopBtn")) :: any
			local pass = UiFx.Get(at(gui, "Hotbar.Categories.PassBtn")) :: any
			local now = os.clock()
			binder:Step(now)
			shop.StateChanged:Fire("Hot")
			local t1 = run(binder, now, 0.3)
			local goo = binder:Inspect().Goo
			t.expect(goo.Visible).toBe(true)
			t.expect(goo.On).toBeCloseTo(1, 1e-6)
			t.expect(goo.Color).toBe(HudNew.Inks.Shop)
			t.expect(goo.Lead).toBeCloseTo(0.5 * 868, 0.5)
			shop.StateChanged:Fire("Idle")
			pass.StateChanged:Fire("Hot")
			local t2 = run(binder, t1, 0.05)
			goo = binder:Inspect().Goo
			t.expect(goo.Color).toBe(HudNew.Inks.Pass)
			t.expect(goo.Lead > goo.Tail + 5).toBe(true) -- the lead runs ahead: it stretches
			local stretched = at(gui, "Hotbar.GooTrail").Size.X.Scale
			t.expect(stretched > Motion.Goo.Width / 868 + 0.02).toBe(true)
			pass.StateChanged:Fire("Idle")
			run(binder, t2, 0.4)
			t.expect(binder:Inspect().Goo.Visible).toBe(false)
			binder:Destroy()
			gui:Destroy()
			-- GooTrail = false (D8 rollback): never shows
			local gui2, binder2, _c, _e = bind({ GooTrail = false })
			local shop2 = UiFx.Get(at(gui2, "Hotbar.Categories.ShopBtn")) :: any
			shop2.StateChanged:Fire("Hot")
			run(binder2, os.clock(), 0.3)
			t.expect(binder2:Inspect().Goo.Visible).toBe(false)
			binder2:Destroy()
			gui2:Destroy()
		end)

		t.it("the focus step-back (M13): while the Equip frame is open the bar sinks, coins / party / version go, the scrim halves, SPAWN stays", function()
			local gui, binder, _calls, env = bind()
			local now = os.clock()
			binder:Step(now)
			env.Focus = true
			local t1 = run(binder, now, Motion.Focus.In + 0.05)
			t.expect(binder:Inspect().Focus.Value).toBe(1)
			t.expect(at(gui, "Hotbar").Position.Y.Offset).toBeCloseTo(Motion.Focus.Sink * pixel(gui), 0.6) -- whole pixels
			t.expect(scaleOf(at(gui, "Currency")) < 0.01).toBe(true)
			t.expect(scaleOf(at(gui, "Party")) < 0.01).toBe(true)
			t.expect(scaleOf(at(gui, "Version")) < 0.01).toBe(true)
			local points = at(gui, "Scrim"):FindFirstChildOfClass("UIGradient").Transparency.Keypoints
			t.expect(points[#points].Value).toBeCloseTo(1 - (1 - 0.68) * Motion.Focus.Scrim, 1e-3)
			t.expect(at(gui, "SpawnBtn").Visible).toBe(true)
			env.Focus = false
			run(binder, t1, Motion.Focus.Out + 0.05)
			t.expect(binder:Inspect().Focus.Value).toBe(0)
			t.expect(at(gui, "Hotbar").Position.Y.Offset).toBeCloseTo(0, 0.11)
			t.expect(scaleOf(at(gui, "Currency"))).toBeCloseTo(1, 1e-4)
			binder:Destroy()
			gui:Destroy()
			local gui2, binder2, _c, env2 = bind({ FocusStepBack = false })
			env2.Focus = true
			run(binder2, os.clock(), 0.4)
			t.expect(binder2:Inspect().Focus.Value).toBe(0)
			binder2:Destroy()
			gui2:Destroy()
		end)

		t.it("the version line (M14) and its colour switch (D9); the Loadout title (D5)", function()
			local gui, binder, _calls, _env = bind()
			local text = binder:Inspect().Version :: string
			t.expect(string.find(text, "(BETA)", 1, true) ~= nil).toBe(true)
			t.expect(string.sub(text, 1, 1)).toBe("v")
			t.expect(binder:Inspect().LoadoutTitle).toBe("Loadout")
			binder:Destroy()
			gui:Destroy()
			local gui2, binder2, _c, _e = bind({ VersionStyle = "Frame", LoadoutTitle = "Weapons" })
			local label = at(gui2, "Version") :: TextLabel
			t.expect(label.TextColor3).toBe(Color3.new(0, 0, 0))
			t.expect(label.TextTransparency).toBeCloseTo(0.62, 1e-6)
			t.expect(binder2:Inspect().LoadoutTitle).toBe("Weapons")
			binder2:Destroy()
			gui2:Destroy()
		end)

		t.it("coins count up on the binder's own clock (M11) and a gain floats +N; gems read 0 (D13)", function()
			local gui, binder, _calls, _env = bind()
			gui.Enabled = true -- detached: nothing is drawn; the count only runs on a shown screen
			binder:SetCurrency(100, nil)
			t.expect(binder:Inspect().Currency.Coins).toBe("100")
			t.expect(binder:Inspect().Currency.Gems).toBe("0")
			local now = os.clock()
			binder:SetCurrency(350, nil)
			binder:Step(now + 0.25)
			local mid = tonumber((string.gsub(binder:Inspect().Currency.Coins, ",", ""))) :: number
			t.expect(mid > 100 and mid < 350).toBe(true)
			t.expect(at(gui, "Currency.Coins"):FindFirstChild("GainFloat")).never.toBeNil()
			binder:Step(now + 0.7)
			t.expect(binder:Inspect().Currency.Coins).toBe("350")
			binder:Step(now + 1.5)
			t.expect(at(gui, "Currency.Coins"):FindFirstChild("GainFloat")).toBeNil()
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("opening (M1), quick pop (M2), exit with the buttons dropping edges first (M9), and coming home", function()
			local gui, binder, _calls, _env = bind()
			binder:SetSpawn("Ready", true, "Press F")
			local t0 = os.clock()
			binder:PlayIntro()
			binder:Step(t0 + 0.01)
			t.expect(at(gui, "Hotbar.Plate").Position.Y.Offset > 100 * pixel(gui)).toBe(true) -- the bar rises from 170 px below
			t.expect(scaleOf(at(gui, "SpawnBtn.Blob")) < 0.01).toBe(true)
			t.expect(scaleOf(at(gui, "Party.Me")) < 0.01).toBe(true)
			binder:Step(t0 + Motion.openingEnd() + 0.1)
			t.expect(at(gui, "Hotbar.Plate").Position.Y.Offset).toBeCloseTo(0, 0.11)
			for _, path in { "SpawnBtn.Blob", "Hotbar.Plate", "Hotbar.Categories.PassBtn.Blob", "Currency.Coins", "Party.Me", "Version" } do
				t.expect(scaleOf(at(gui, path))).toBeCloseTo(1, 1e-3)
			end
			binder:PlayIntro() -- back from a menu: the quick pop
			t.expect(binder:Inspect().Cue).toBe("Quick")
			local t1 = os.clock()
			binder:PlayExit()
			binder:Step(t1 + 0.3)
			local loadoutDrop = at(gui, "Hotbar.Categories.LoadoutBtn").Position.Y.Offset
			local shopDrop = at(gui, "Hotbar.Categories.ShopBtn").Position.Y.Offset
			t.expect(loadoutDrop > shopDrop and shopDrop > 0).toBe(true)
			t.expect(binder:Inspect().Cue).toBe("Exit")
			t.expect(Motion.exitEnd() < 1.2).toBe(true)
			UiFx.Configure({ ReducedMotion = true })
			binder:EnsureRest()
			t.expect(binder:Inspect().Cue).toBe("Open")
			UiFx.ResetConfiguration()
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("reduced motion (M15): no goo, no shine, the step-back at once", function()
			UiFx.Configure({ ReducedMotion = true })
			local gui, binder, _calls, env = bind()
			binder:SetSpawn("Ready", true, "Press F")
			t.expect(binder:Inspect().SpawnShine).toBe(false)
			local shop = UiFx.Get(at(gui, "Hotbar.Categories.ShopBtn")) :: any
			shop.StateChanged:Fire("Hot")
			local now = os.clock()
			run(binder, now, 0.2)
			t.expect(binder:Inspect().Goo.Visible).toBe(false)
			env.Focus = true
			binder:Step(now + 0.25)
			t.expect(binder:Inspect().Focus.Value).toBe(1)
			binder:Destroy()
			gui:Destroy()
			UiFx.ResetConfiguration()
		end)

		t.it("on a drawn screen: phones grow the bottom group x1.2 (D11) and the + follows its number", function()
			local gui = (template() :: ScreenGui):Clone()
			gui.Name = "LobbyHudNewSpecDrawn"
			gui.Archivable = false
			for _, d in gui:GetDescendants() do
				if d:IsA("LocalScript") then
					d:Destroy()
				end
			end
			gui:SetAttribute("PhoneHeight", 100000) -- any screen counts as a phone here
			gui.Enabled = true
			gui.Parent = StarterGui
			local calls: Calls = { Open = {}, Soon = {}, Deploys = 0, Settings = 0, Votes = 0 }
			local ok, problem = pcall(function()
				local binder = HudNew.new(gui, actionsFor(calls, { Has = true, Focus = false }), nil)
				local info = binder:Inspect()
				if gui.AbsoluteSize.Y > 0 then
					t.expect(info.Phone).toBe(true)
					t.expect(info.PhoneScale).toBeCloseTo(1.2, 1e-6)
					binder:Step(os.clock())
					t.expect(scaleOf(at(gui, "Hotbar"))).toBeCloseTo(1.2, 1e-4)
					-- the bottom group grows from the bottom centre: the bar moves up, its bottom edge stays put
					t.expect(at(gui, "Hotbar").Position.Y.Offset < 0).toBe(true)
					binder:SetCurrency(0, nil)
					binder:Step(os.clock() + 0.1)
					local short = binder:Inspect().AddX.Coins
					gui.Enabled = true
					binder:SetCurrency(2229879, nil)
					binder:Step(os.clock() + 1)
					binder:Step(os.clock() + 1.1)
					local long = binder:Inspect().AddX.Coins
					t.expect(long > short + 0.05).toBe(true)
				end
				binder:Destroy()
			end)
			gui:Destroy()
			t.expect(problem).toBeNil()
			t.expect(ok).toBe(true)
		end)
	end)

	t.describe("LobbyHUDNew motion", function()
		t.it("the opening ends in time; the quick pop; the exit drop goes edges first", function()
			t.expect(Motion.openingEnd() < 2.6).toBe(true)
			t.expect(Motion.openingSlide("Plate", 0, false)).toBeCloseTo(Motion.PlateRise, 1e-6)
			t.expect(Motion.openingSlide("Plate", Motion.PlateRiseTime + 0.01, false)).toBeCloseTo(0, 1e-6)
			t.expect(Motion.openingSlide("Coins", Motion.Opening.Coins.Delay, false)).toBeCloseTo(-Motion.RowSlide, 1e-6)
			t.expect(Motion.quick("Party", 0.01) < 0.6).toBe(true)
			t.expect(Motion.quick("Version", Motion.QuickTime + 0.2)).toBeCloseTo(1, 3)
			t.expect(Motion.drop(1, 0.2) > Motion.drop(3, 0.2)).toBe(true)
			t.expect(Motion.drop(3, 0.1 + Motion.DropTime)).toBeCloseTo(Motion.DropDistance, 1e-6)
			local scale, dx = Motion.exit("Currency", Motion.ExitDelay.Currency + 0.7)
			t.expect(scale).toBe(1)
			t.expect(dx).toBeCloseTo(-300, 1e-6)
		end)

		t.it("SPAWN's squash, the drops finish their cycle after the hover (M6), the coin flips twice", function()
			local sx, sy = Motion.squash(0.07)
			t.expect(sx).toBeCloseTo(1.1, 1e-6)
			t.expect(sy).toBeCloseTo(0.86, 1e-6)
			local rx, ry = Motion.squash(1)
			t.expect(rx).toBe(1)
			t.expect(ry).toBe(1)
			local d = Motion.Drip
			local hoverEnd = d.Delay[6] + 0.3 -- mid-stretch
			local _, still = Motion.dripPose(6, 0, hoverEnd, d.Delay[6] + d.Stretch - 0.01)
			t.expect((still :: number) > 1.4).toBe(true) -- the cycle carries on after the hover
			t.expect((Motion.dripPose(6, 0, hoverEnd, d.Delay[6] + d.Period + 0.31))).toBeNil()
			t.expect(Motion.coinFlip(0.175) < 0.1).toBe(true)
			t.expect(Motion.coinFlip(0.35)).toBeCloseTo(1, 1e-6)
			local rise, alpha = Motion.floatUp(1.3)
			t.expect(rise).toBeCloseTo(-34, 1e-6)
			t.expect(alpha).toBeCloseTo(0, 1e-6)
		end)

		t.it("the goo springs settle on their target and the puddle thins while stretched", function()
			local x, v = 0, 0
			for _ = 1, 120 do
				x, v = Motion.spring2(x, v, 100, Motion.Goo.LeadK, Motion.Goo.LeadC, 1 / 60)
			end
			t.expect(x).toBeCloseTo(100, 0.5)
			local centre, width, height = Motion.gooShape(300, 100)
			t.expect(centre).toBe(200)
			t.expect(width).toBe(200 + Motion.Goo.Width)
			t.expect(height).toBe(Motion.Goo.Height - math.min(Motion.Goo.Thin, 200 * Motion.Goo.ThinRate))
			local _, _, thinnest = Motion.gooShape(800, 0)
			t.expect(thinnest).toBe(Motion.Goo.Height - Motion.Goo.Thin) -- never thinner than that
		end)
	end)
end
