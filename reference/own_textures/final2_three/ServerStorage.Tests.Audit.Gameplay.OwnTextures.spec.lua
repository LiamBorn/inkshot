--!strict
--[[
	Audit/Gameplay/OwnTextures (round 8, 2026-11-14, audit shared#41; reference/own_textures/CHANGES.md)
	ShotVfxConfig's swirl ring, specks and teardrops were other creators' images. The game now has its own drop-in
	replacements (original art, same frame layouts, sizes, fade and grey), picked by the switch OWN_TEXTURES at the top
	of ShotVfxConfig (exported as OwnTextures.Enabled; false = the other creators' images, the look until the user
	picks). Pins:
	  * the switch and both sets of images are there
	  * every emitter that draws one of the three images draws the set the switch picks, never the other set
	  * OFF draws exactly the three images the game drew before (the look stays until the user picks)
	  * the own images are three distinct uploads, none of them a pack image
	  * the swirl and disc emitters keep their 4x4 flipbooks (the own sheets are 4x4 too); the teardrops have none
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local CFG = require(ReplicatedStorage.Shared.Config.ShotVfxConfig) :: any

local KEYS = { "Swirl", "Specs", "Drop" }

-- the emitters that draw each image today (a new emitter of one of them joins its list)
local USERS: { [string]: { string } } = {
	Swirl = { "Swirl", "MuzzleRing", "SwirlFlat", "SwirlSheen", "InkBubbles" },
	Specs = { "Specs", "RiseSpecs" },
	Drop = { "PuddleDrops", "MuzzleDrops", "MuzzleSpikes", "TrailDrops", "RiseDrops", "WakeDrops", "RainDrops" },
}

-- what the game drew before the switch existed
local BEFORE: { [string]: string } = {
	Swirl = "rbxassetid://125371106485273",
	Specs = "rbxassetid://13332328212",
	Drop = "rbxassetid://8271975883",
}

return function(t: TestKit.Context)
	t.describe("Audit: the game's own particle textures (shared#41)", function()
		local own = CFG.OwnTextures

		t.it("has the switch and both sets of images", function()
			t.expect(type(own)).toBe("table")
			t.expect(type(own.Enabled)).toBe("boolean")
			for _, key in KEYS do
				t.expect(type(own.Pack[key])).toBe("string")
				t.expect(type(own.Own[key])).toBe("string")
			end
		end)

		t.it("every emitter of the three images draws the set the switch picks, never the other", function()
			local picked = if own.Enabled then own.Own else own.Pack
			local other = if own.Enabled then own.Pack else own.Own
			local seen: { [string]: number } = { Swirl = 0, Specs = 0, Drop = 0 }
			for _, spec in CFG.Emitters do
				for _, key in KEYS do
					t.expect(spec.Texture == other[key]).toBe(false)
					if spec.Texture == picked[key] then
						seen[key] += 1
					end
				end
			end
			for _, key in KEYS do
				t.expect(seen[key] >= #USERS[key]).toBe(true)
				for _, name in USERS[key] do
					t.expect(CFG.Emitters[name].Texture).toBe(picked[key])
				end
			end
		end)

		t.it("OFF draws the three images the game drew before", function()
			for _, key in KEYS do
				t.expect(own.Pack[key]).toBe(BEFORE[key])
			end
			if not own.Enabled then
				for _, key in KEYS do
					for _, name in USERS[key] do
						t.expect(CFG.Emitters[name].Texture).toBe(BEFORE[key])
					end
				end
			end
		end)

		t.it("the own images are three distinct uploads, none of them a pack image", function()
			local ids: { [string]: boolean } = {}
			for _, key in KEYS do
				local id = own.Own[key]
				local digits = string.match(id, "^rbxassetid://(%d+)$")
				t.expect(digits ~= nil).toBe(true)
				t.expect((tonumber(digits) or 0) > 0).toBe(true)
				t.expect(ids[id]).toBe(nil)
				ids[id] = true
				for _, packKey in KEYS do
					t.expect(id == own.Pack[packKey]).toBe(false)
				end
			end
		end)

		t.it("the swirl and disc emitters keep their 4x4 flipbooks; the teardrops have none", function()
			for _, name in USERS.Swirl do
				t.expect(CFG.Emitters[name].Flipbook.Layout).toBe("Grid4x4")
			end
			for _, name in USERS.Specs do
				t.expect(CFG.Emitters[name].Flipbook.Layout).toBe("Grid4x4")
			end
			for _, name in USERS.Drop do
				t.expect(CFG.Emitters[name].Flipbook).toBe(nil)
			end
		end)
	end)
end
