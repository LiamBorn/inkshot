--!strict
-- Weapon pictograms (2026-10-03): the Ink Shotgun, Ink Burst Rifle and Ink RPG have their own icons
-- (Catalog Icon -> UI/Icons) in the HUD and the menus; every other weapon keeps its archetype's.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local Catalog = require(UIController.Catalog)
local Icons = require(UIController.UI.Icons)

local OWN: { [string]: string } = { InkShotgun = "Shotgun", InkBurstRifle = "BurstRifle", InkRPG = "RPG", InkPistol = "Pistol" }
local BY_ARCHETYPE: { [string]: string } =
	{ InkAK = "Shooter", InkSniper = "Charger", SwellRoller = "Roller", TidebucketSlosher = "Slosher", GyreSplatling = "Splatling" }

return function(t: TestKit.Context)
	t.it("gives the shotgun, burst rifle, RPG and pistol their own pictograms", function()
		for weaponId, icon in OWN do
			t.expect(Catalog.weapon(weaponId).Icon).toBe(icon)
			t.expect(Icons.exists(icon)).toBe(true)
			t.expect(Icons.forWeapon(weaponId)).toBe(icon)
			local frame = Icons.create(nil, icon, Color3.new(1, 1, 1))
			t.expect(#frame:GetChildren() >= 5).toBe(true)
			frame:Destroy()
		end
	end)

	t.it("keeps the archetype pictogram for the other weapons and unknown ids", function()
		for weaponId, icon in BY_ARCHETYPE do
			t.expect(Icons.forWeapon(weaponId)).toBe(icon)
		end
		t.expect(Icons.forWeapon("NotAWeapon")).toBe("Shooter")
		t.expect(Icons.forWeapon(nil)).toBe("Shooter")
	end)
end
