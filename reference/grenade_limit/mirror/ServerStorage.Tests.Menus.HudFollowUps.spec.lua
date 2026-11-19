--!strict
-- HUD follow-ups done with the menus (Chat 23 requests, Chat 27 wiring): key hints come from
-- Shared/Input/Glyphs with no key caps on touch. (The code-built HUD's kill feed and getters were retired
-- with it by Chat 34; the wave H HUD's feed and results are covered by Tests/Hud.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local Catalog = require(UIController.Catalog)

return function(t: TestKit.Context)
	t.describe("key hints", function()
		t.it("come from Glyphs and hide key caps on touch", function()
			for _, action in { "Special", "Squid", "Map", "SubWeapon", "Confirm" } do
				t.expect(Catalog.key("KeyboardMouse", action)).toBe(Glyphs.Text(action, "KeyboardMouse"))
				t.expect(Catalog.key("Touch", action)).toBe("")
			end
			t.expect(Catalog.key("Gamepad", "Special") ~= "").toBe(true)
		end)
	end)
end
