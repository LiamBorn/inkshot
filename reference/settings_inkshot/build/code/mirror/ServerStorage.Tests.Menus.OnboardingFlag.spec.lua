--!strict
-- (Chat 27B) OnboardingDone: the persisted "first-time tips seen" flag. A Hidden SettingsConfig field
-- (saved through SettingsController / RequestSaveSettings / DataService like any setting, never a
-- SETTINGS row); the profile's own value decides when it arrives, and the flow opens the tips once.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Model = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model
local MenuFlow = require(Model.MenuFlow)
local Onboarding = require(Model.Onboarding)
local SettingsLayout = require(Model.SettingsLayout)
local ServerSettings = require(ServerScriptService.Server.Services.DataService.SettingsSchema)

local function profile(matches: number, flag: boolean?): any
	local settings: { [string]: any } = {}
	if flag ~= nil then
		settings.OnboardingDone = flag
	end
	return {
		SchemaVersion = 2,
		Level = 1,
		Xp = 0,
		XpToNextLevel = 1150,
		Currency = 0,
		Loadout = { WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" },
		OwnedWeapons = { "InkAK" },
		OwnedCosmetics = {},
		Settings = settings,
		Stats = { Matches = matches, Wins = 0, Kills = 0, Deaths = 0, TurfInked = 0 },
	}
end

-- The flow after the profile arrived with `firstTime`, then LET'S GO! (OnboardingDone).
local function arrive(firstTime: boolean): MenuFlow.State
	local state = MenuFlow.new(0)
	MenuFlow.handle(state, { Kind = "Phase", Phase = "Lobby" })
	MenuFlow.handle(state, { Kind = "ProfileLoaded", FirstTime = firstTime })
	return state
end

return function(t: TestKit.Context)
	t.describe("OnboardingDone setting", function()
		t.it("is a hidden boolean field, default false, saved like every setting", function()
			local field = SettingsConfig.Fields.OnboardingDone
			t.expect(field).never.toBeNil()
			t.expect(field.Kind).toBe("boolean")
			t.expect(field.Default).toBe(false)
			t.expect(field.Hidden).toBe(true)
			t.expect(Onboarding.hasPersistentFlag()).toBe(true)
			t.expect(SettingsLayout.findRow("OnboardingDone")).toBeNil()
			-- DataService accepts and stores it through RequestSaveSettings (validator + sanitize).
			t.expect((ServerSettings.validateRequest({ OnboardingDone = true }))).toBe(true)
			t.expect((ServerSettings.validateRequest({ OnboardingDone = 1 }))).toBe(false)
			local saved = ServerSettings.sanitize({ OnboardingDone = true }, ServerSettings.defaults()) :: any
			t.expect(saved.OnboardingDone).toBe(true)
			local repaired = ServerSettings.reconcile({ MasterVolume = 0.5 }) :: any
			t.expect(repaired.OnboardingDone).toBe(false)
		end)

		t.it("takes the arriving profile's own value over the controller's", function()
			t.expect(Onboarding.persistedFlag(profile(0, true), false)).toBe(true)
			t.expect(Onboarding.persistedFlag(profile(4, false), true)).toBe(false)
			-- No value in the view (older server): the controller's value.
			t.expect(Onboarding.persistedFlag(profile(0, nil), true)).toBe(true)
			t.expect(Onboarding.persistedFlag(profile(0, nil), nil)).toBeNil()
			-- Without the field in the config nothing is persisted (Stats.Matches decides).
			t.expect(Onboarding.persistedFlag(profile(0, true), true, {})).toBeNil()
		end)

		t.it("shows the tips once: not done -> tips; done -> none; dismissed -> none this session", function()
			local fresh = profile(0, false)
			t.expect(Onboarding.shouldShow(fresh, Onboarding.persistedFlag(fresh, nil), false)).toBe(true)
			local done = profile(0, true)
			t.expect(Onboarding.shouldShow(done, Onboarding.persistedFlag(done, nil), false)).toBe(false)
			t.expect(Onboarding.shouldShow(fresh, false, true)).toBe(false)
			-- A veteran whose flag says "not done" (e.g. reset) sees them again: the flag wins.
			local veteran = profile(12, false)
			t.expect(Onboarding.shouldShow(veteran, Onboarding.persistedFlag(veteran, nil), false)).toBe(true)
		end)

		t.it("the flow opens HOW TO PLAY as onboarding only when told it is the first time", function()
			local first = arrive(true)
			local shown = MenuFlow.present(first)
			t.expect(shown.Screen).toBe("HowToPlay")
			t.expect(shown.Onboarding).toBe(true)
			t.expect(MenuFlow.handle(first, { Kind = "OnboardingDone" })).toBe(true)
			t.expect(MenuFlow.present(first).Screen).toBe("Home")
			t.expect(first.OnboardingPending).toBe(false)

			local again = arrive(false) -- next session: the saved flag said done
			t.expect(MenuFlow.present(again).Screen).toBe("Home")
			t.expect(again.OnboardingPending).toBe(false)
		end)
	end)
end
