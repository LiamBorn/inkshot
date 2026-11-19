--!strict
-- First-time tips (Menus/Model/Onboarding: device-aware key caps via Shared/Input/Glyphs, the
-- "shown once" rule) and the profile card / reward formatting (Menus/Model/ProfileModel).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local Model = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model
local Onboarding = require(Model.Onboarding)
local ProfileModel = require(Model.ProfileModel)

local function profileView(matches: number): any
	return {
		SchemaVersion = 1,
		Level = 4,
		Xp = 870,
		XpToNextLevel = 2200,
		Currency = 12345,
		Loadout = { WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" },
		OwnedWeapons = { "InkAK" },
		OwnedCosmetics = {},
		Settings = {},
		Stats = { Matches = matches, Wins = 3, Kills = 25, Deaths = 10, TurfInked = 4321 },
	}
end

return function(t: TestKit.Context)
	t.describe("Onboarding tips", function()
		t.it("covers fire, squid, jump, bomb, special and map / super jump", function()
			local actions = {}
			for _, tip in Onboarding.tips("KeyboardMouse") do
				table.insert(actions, tip.Action)
			end
			t.expect(actions).toEqual({ "Fire", "Squid", "Jump", "SubWeapon", "Special", "Map" })
		end)

		t.it("names the right input on every device and pad style (Glyphs)", function()
			for _, device in { "KeyboardMouse", "Gamepad" } do
				for _, style in { "Xbox", "PlayStation" } do
					for _, tip in Onboarding.tips(device :: any, style :: any) do
						t.expect(tip.Key).toBe(Glyphs.Text(tip.Action, device :: any, style :: any))
						t.expect(tip.Key ~= "").toBe(true)
						t.expect((string.find(tip.Body, "{key}", 1, true))).never.toBeNil()
					end
				end
			end
			local keyboard = Onboarding.tips("KeyboardMouse")
			t.expect(keyboard[1].Key).toBe("LMB")
			t.expect(keyboard[2].Key).toBe("SHIFT")
			local pad = Onboarding.tips("Gamepad", "PlayStation")
			t.expect(pad[5].Key).toBe(Glyphs.Text("Special", "Gamepad", "PlayStation"))
		end)

		t.it("uses touch wording without key caps on touch", function()
			for _, tip in Onboarding.tips("Touch") do
				t.expect(tip.Key).toBe("")
				t.expect((string.find(tip.Body, "{key}", 1, true))).toBeNil()
			end
		end)

		t.it("renders plain text with the key in brackets", function()
			local tip = Onboarding.tips("KeyboardMouse")[2]
			t.expect(Onboarding.plain(tip)).toBe(
				"Hold [SHIFT] to turn into a squid: swim fast through your ink, refill it, and climb inked walls."
			)
		end)

		t.it("shows once: first-timers only, never twice in a session, the saved flag wins", function()
			t.expect(Onboarding.shouldShow(profileView(0), nil, false)).toBe(true)
			t.expect(Onboarding.shouldShow(profileView(3), nil, false)).toBe(false)
			t.expect(Onboarding.shouldShow(profileView(0), nil, true)).toBe(false)
			t.expect(Onboarding.shouldShow(nil, nil, false)).toBe(false)
			t.expect(Onboarding.shouldShow(profileView(5), false, false)).toBe(true)
			t.expect(Onboarding.shouldShow(profileView(0), true, false)).toBe(false)
		end)

		t.it("detects the persisted flag field", function()
			t.expect(Onboarding.hasPersistentFlag({})).toBe(false)
			t.expect(Onboarding.hasPersistentFlag({ OnboardingDone = { Kind = "boolean", Default = false } })).toBe(true)
			t.expect(Onboarding.hasPersistentFlag({ OnboardingDone = { Kind = "number", Default = 0 } })).toBe(false)
		end)
	end)

	t.describe("ProfileModel", function()
		t.it("formats thousands", function()
			t.expect(ProfileModel.thousands(0)).toBe("0")
			t.expect(ProfileModel.thousands(999)).toBe("999")
			t.expect(ProfileModel.thousands(1000)).toBe("1,000")
			t.expect(ProfileModel.thousands(123456)).toBe("123,456")
			t.expect(ProfileModel.thousands(1234567)).toBe("1,234,567")
			t.expect(ProfileModel.thousands(-2422)).toBe("-2,422")
		end)

		t.it("builds the card: level, XP bar inside the level, currency and stats", function()
			local card = ProfileModel.card(profileView(8))
			t.expect(card.Known).toBe(true)
			t.expect(card.LevelText).toBe("4")
			t.expect(card.XpFraction).toBeCloseTo(870 / 2200, 1e-9)
			t.expect(card.XpText).toBe("870 / 2,200 XP")
			t.expect(card.Currency).toBe("12,345")
			local stats: { [string]: string } = {}
			for _, stat in card.Stats do
				stats[stat.Id] = stat.Value
			end
			t.expect(stats.Matches).toBe("8")
			t.expect(stats.WinRate).toBe("38%")
			t.expect(stats.Ratio).toBe("2.50")
			t.expect(stats.Turf).toBe("4,321p")
		end)

		t.it("shows a loading card before the profile and survives empty stats", function()
			local card = ProfileModel.card(nil)
			t.expect(card.Known).toBe(false)
			t.expect(card.XpFraction).toBe(0)
			local empty = profileView(0)
			empty.Stats = { Matches = 0, Wins = 0, Kills = 0, Deaths = 0, TurfInked = 0 }
			local stats: { [string]: string } = {}
			for _, stat in ProfileModel.card(empty).Stats do
				stats[stat.Id] = stat.Value
			end
			t.expect(stats.WinRate).toBe("-")
			t.expect(stats.Ratio).toBe("-")
		end)

		t.it("formats the last reward (XP breakdown from ProgressionService)", function()
			local view = ProfileModel.reward({
				Xp = 2422,
				Currency = 380,
				LeveledUp = true,
				Lines = { { Label = "Win", Amount = 1200 }, { Label = "Turf", Amount = 1022 }, { Label = "Splats", Amount = 200 } },
			}) :: any
			t.expect(view.Xp).toBe("+2,422 XP")
			t.expect(view.LeveledUp).toBe(true)
			t.expect(view.Lines[1]).toEqual({ Label = "WIN", Amount = "+1,200" })
			t.expect(#view.Lines).toBe(3)
			t.expect(ProfileModel.reward(nil)).toBeNil()
		end)
	end)
end
