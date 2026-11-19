--!strict
-- Lobby/MissionsRouting (2026-11-04, Missions build; reference/missions/build/ms-screen/CHANGES.md): PassController binds
-- PassController.Missions next to SoonMinimal when PassScreen has a Missions frame and routes Shown / Hidden / Step /
-- Press / the default selection by the gui's Topic ("Shop" -> the coming-soon frame, else Missions); MissionsController's
-- Changed / ClaimResult / ResetResult reach the binder and its Claim / Reset get the binder's presses; Back goes through
-- the lobby; LobbyController.soonRoute sends PASS to Missions (Minimal hidden before UiScreens:Show) and SHOP to the
-- coming-soon frame; LobbyController.PassCall reaches PassController:CycleTab / :HandleBack; InputRouting lets Q / E and
-- LB / RB through on the Pass screen. The gui: the Missions template, else MissionsFake's tree with the live Minimal.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Fake = require(script.Parent.MissionsFake)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local PassController = require(Controllers.PassController)
local InputRouting = require(Controllers.LobbyController.InputRouting)

local NOW = 1762231560

type World = { Gui: ScreenGui, Fake: any, Lobby: any, Now: { number } }

-- a gui with both frames: the template when it exists (it keeps today's Minimal), else the fake + the live Minimal
local function gui(): ScreenGui
	local made, source = Fake.template()
	if source == "fake" then
		made:Destroy()
		made = Fake.fakeGui({ LiveMinimal = true })
	end
	return made
end

local function world(topic: string?): World
	local g = gui()
	g:SetAttribute("Topic", topic or "Pass")
	local now = { NOW }
	local fake: any = {
		View = Fake.sampleView(NOW),
		Changed = Signal.new(),
		ClaimResult = Signal.new(),
		ResetResult = Signal.new(),
		Claims = {},
		Resets = 0,
	}
	function fake.GetView(_self: any): any
		return fake.View
	end
	function fake.Claim(_self: any, kind: string, slot: number): (boolean, string?)
		table.insert(fake.Claims, kind .. tostring(slot))
		return true, nil
	end
	function fake.Reset(_self: any): (boolean, string?)
		fake.Resets += 1
		return true, nil
	end
	local lobby: any = { Backs = 0, Defaults = {} }
	function lobby.Back(_self: any): boolean
		lobby.Backs += 1
		return true
	end
	PassController:Stop()
	PassController:UseEnv({
		Missions = function(): any
			return fake
		end,
		Currency = function(): (number, number)
			return 143879, 7
		end,
		Lobby = function(): any
			return lobby
		end,
		Revealed = function(): boolean
			return true
		end,
		ServerNow = function(): number
			return now[1]
		end,
		Clock = function(): number
			return 0
		end,
		RegisterDefault = function(): boolean
			return true
		end,
	})
	PassController:Bind(g)
	return { Gui = g, Fake = fake, Lobby = lobby, Now = now }
end

local function stop(w: World)
	PassController:Stop()
	w.Gui:Destroy()
end

local function step(seconds: number)
	local n = math.max(1, math.floor(seconds * 60 + 0.5))
	for _ = 1, n do
		PassController:Step(1 / 60)
	end
end

local function missions(): any
	return PassController:Inspect().Missions
end

local function card(state: any, kind: string, slot: number): any
	for _, it in state.Pages.Challenges.Items do
		if it.Kind == kind and it.Slot == slot then
			return it
		end
	end
	return nil
end

return function(t: TestKit.Context)
	t.describe("PassController + Missions", function()
		t.it("binds Missions next to the coming-soon frame and feeds it", function()
			local w = world("Pass")
			local s = PassController:Inspect()
			t.expect(s.Bound).toBe(true)
			t.expect(s.Design).toBe("Missions")
			t.expect(s.Active).toBe("Missions")
			t.expect(s.MissionsWired).toBe(true)
			t.expect(s.Missions).never.toBeNil()
			t.expect(s.Missions.Counters.Coins.Target).toBe(143879)
			t.expect(s.Missions.Pill).toBe("18/19")
			stop(w)
		end)
		t.it("PASS shows Missions (Minimal hidden); its open plays on the binder's clock", function()
			local w = world("Pass")
			PassController:SetShown(true)
			t.expect((w.Gui:FindFirstChild("Missions") :: GuiObject).Visible).toBe(true)
			t.expect((w.Gui:FindFirstChild("Minimal") :: GuiObject).Visible).toBe(false)
			t.expect(missions().Shown).toBe(true)
			step(1.2)
			t.expect(missions().Phase).toBe("open")
			stop(w)
		end)
		t.it("SHOP shows the coming-soon frame and leaves Missions out", function()
			local w = world("Shop")
			local s = PassController:Inspect()
			if s.Soon == nil then
				-- the minimal style is off (LobbyStyle "Current"): there is no coming-soon frame to route to
				t.expect(s.Active).toBe("Missions")
				stop(w)
				return
			end
			t.expect(s.Active).toBe("Soon")
			PassController:SetShown(true)
			t.expect((w.Gui:FindFirstChild("Missions") :: GuiObject).Visible).toBe(false)
			t.expect((w.Gui:FindFirstChild("Minimal") :: GuiObject).Visible).toBe(true)
			t.expect(missions().Shown).toBe(false)
			t.expect(PassController:Inspect().Soon.Topic).toBe("Shop")
			stop(w)
		end)
		t.it("MissionsController's signals reach the binder; its presses reach the controller", function()
			local w = world("Pass")
			PassController:SetShown(true)
			step(1.2)
			t.expect(PassController:Press("Claim.Daily.1")).toBe(true)
			t.expect(w.Fake.Claims).toEqual({ "Daily1" })
			w.Fake.ClaimResult:Fire({ Ok = true, Kind = "Daily", Slot = 1, Coins = 250, Gems = 10 })
			task.wait() -- a deferred Signal delivers here
			step(0.3)
			t.expect(card(missions(), "Daily", 1).State).toBe("claimed")
			-- a new view (Changed): the binder takes it
			local view = Fake.sampleView(NOW, function(v)
				v.Daily[1].Claimed = true
				v.Track.Claimable = 3
			end)
			w.Fake.View = view
			w.Fake.Changed:Fire(view)
			task.wait()
			step(1.5)
			t.expect(missions().Tag.Text).toBe("3 Rewards Claimable!")
			-- RESET twice: the controller's Reset
			PassController:Press("Reset")
			step(0.2)
			PassController:Press("Reset")
			t.expect(w.Fake.Resets).toBe(1)
			stop(w)
		end)
		t.it("CycleTab and HandleBack route to Missions; Back goes through the lobby after M9", function()
			local w = world("Pass")
			t.expect(PassController:CycleTab(-1)).toBe(false) -- not shown yet
			PassController:SetShown(true)
			step(1.2)
			t.expect(PassController:CycleTab(-1)).toBe(true)
			t.expect(missions().Tab).toBe("Rewards")
			t.expect(PassController:CycleTab(-1)).toBe(false)
			t.expect(PassController:HandleBack()).toBe(true)
			t.expect(missions().Phase).toBe("closing")
			step(1)
			t.expect(w.Lobby.Backs).toBe(1)
			stop(w)
		end)
		t.it("the default selection is Missions' (the first CLAIM)", function()
			local w = world("Pass")
			PassController:SetShown(true)
			step(1.2)
			local pick = missions().Default
			t.expect(pick).toBe("ClaimBtn")
			stop(w)
		end)
	end)

	t.describe("InputRouting", function()
		t.it("lets Q / E and LB / RB through on the Pass screen", function()
			local ctx: any = { Screen = "Pass", SpawnEnabled = false, SettingsOpen = false, Busy = false }
			t.expect(InputRouting.allowed("TabPrev", ctx)).toBe(true)
			t.expect(InputRouting.allowed("TabNext", ctx)).toBe(true)
			t.expect(InputRouting.allowed("Back", ctx)).toBe(true)
			t.expect(InputRouting.actionOf(Enum.KeyCode.Q)).toBe("TabPrev")
			t.expect(InputRouting.actionOf(Enum.KeyCode.ButtonR1)).toBe("TabNext")
			ctx.Screen = "Lobby"
			t.expect(InputRouting.allowed("TabPrev", ctx)).toBe(false)
		end)
	end)

	t.describe("LobbyController", function()
		t.it("soonRoute: PASS -> Missions (Minimal hidden first), SHOP -> the coming-soon frame", function()
			local UiScreens = require(Controllers.UiScreens) :: any
			local LobbyController = require(Controllers.LobbyController) :: any
			local g = gui()
			local original = UiScreens.Get
			local stubbed = pcall(function()
				UiScreens.Get = function(_self: any, name: string): any
					return if name == "PassScreen" then g else nil
				end
			end)
			if not stubbed then
				g:Destroy()
				t.expect(type(LobbyController.soonRoute)).toBe("function")
				return
			end
			local ok, err = pcall(function()
				local minimal = g:FindFirstChild("Minimal") :: GuiObject
				local frame = g:FindFirstChild("Missions") :: GuiObject
				minimal.Visible = true
				frame.Visible = false
				t.expect(LobbyController.soonRoute("Pass")).toBe("Pass")
				t.expect(g:GetAttribute("Topic")).toBe("Pass")
				t.expect(minimal.Visible).toBe(false)
				t.expect(frame.Visible).toBe(true)
				local shop = LobbyController.soonRoute("Shop")
				if shop == "Pass" then
					-- the minimal style is on and the Final Shop isn't live: the coming-soon frame, Missions aside
					t.expect(g:GetAttribute("Topic")).toBe("Shop")
					t.expect(minimal.Visible).toBe(true)
					t.expect(frame.Visible).toBe(false)
				end
			end)
			UiScreens.Get = original
			g:Destroy()
			if not ok then
				error(err, 0)
			end
		end)
		t.it("PassCall reaches PassController; WirePassBadge is there", function()
			local LobbyController = require(Controllers.LobbyController) :: any
			t.expect(type(LobbyController.PassCall)).toBe("function")
			t.expect(type(LobbyController.WirePassBadge)).toBe("function")
			t.expect(LobbyController.PassCall("NoSuchMethod")).toBeNil()
			local w = world("Pass")
			PassController:SetShown(true)
			step(1.2)
			t.expect(LobbyController.PassCall("CycleTab", -1)).toBe(true)
			t.expect(missions().Tab).toBe("Rewards")
			stop(w)
		end)
	end)
end
