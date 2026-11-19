--!strict
-- own-textures push 3 (round 8 follow-up): the splat flipbook and the glow spark join the OwnTextures switch; the spec covers all five. Edit, under .studio_lock.
local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function once(s: string, old: string, new: string): string
	local i, j = string.find(s, old, 1, true)
	assert(i ~= nil and j ~= nil, "anchor missing: " .. string.sub(old, 1, 60))
	assert(string.find(s, old, j + 1, true) == nil, "anchor matches twice: " .. string.sub(old, 1, 60))
	return string.sub(s, 1, i - 1) .. new .. string.sub(s, j + 1)
end
local SES = game:GetService("ScriptEditorService")
local target = game:GetService("ReplicatedStorage").Shared.Config.ShotVfxConfig
local live = target.Source
local h = sum(live)
local function specScript(): Instance?
	local tests = game:GetService("ServerStorage"):FindFirstChild("Tests")
	local audit = tests and tests:FindFirstChild("Audit")
	local folder = audit and audit:FindFirstChild("Gameplay")
	return folder and folder:FindFirstChild("OwnTextures.spec")
end
local spec = specScript()
assert(spec ~= nil, "OwnTextures.spec missing")
local sh = sum((spec :: any).Source)
if h == 2406282696 and sh == 3550099016 then
	return "push3: already done"
end
assert(h == 141511969, "push3: ShotVfxConfig is " .. h .. ", expected 141511969 (re-read first)")
assert(sh == 2338088044, "push3: OwnTextures.spec is " .. sh .. ", expected 2338088044")
local HUNKS = {
	{ [=[

-- 4x4 glossy toon splash: the original file of purpl3_dev's rbxassetid://109217745540546 (unloadable by the game),
-- uploaded for the game (an earlier rebuild from its preview: rbxassetid://123316620726866, unused)
local SPLAT_FLIPBOOK = "rbxassetid://92734552606620"
-- (round 8, 2026-11-14, audit shared #41) the swirl ring, the specks and the teardrops below were other creators'
-- images. The game has its OWN replacements, original art drawn for it with the same frame layout, size, fade and
-- grey (reference/own_textures). The switch is this ModuleScript's attribute "OwnTextures", read once at require:
]=], [=[

-- (round 8, 2026-11-14, audit shared #41 + the lead's follow-up) the five particle images below come from other
-- creators (the splat flipbook and the glow spark are the game's uploads of their original files). The game has its
-- OWN replacements, original art drawn for it with the same frame layout, size, fade and grey
-- (reference/own_textures). The switch is this ModuleScript's attribute "OwnTextures", read once at require:
]=] },
	{ [=[
local PACK_TEXTURES = {
]=], [=[
local PACK_TEXTURES = {
	-- 4x4 glossy toon splash: the original file of purpl3_dev's rbxassetid://109217745540546 (unloadable by the game),
	-- uploaded for the game (an earlier rebuild from its preview: rbxassetid://123316620726866, unused)
	Splat = "rbxassetid://92734552606620",
]=] },
	{ [=[
	Drop = "rbxassetid://8271975883", -- teardrop "ShardDrop" (Yuruzuu)
]=], [=[
	Drop = "rbxassetid://8271975883", -- teardrop "ShardDrop" (Yuruzuu)
	-- "glowspark": the original file of rider286's rbxassetid://7922645282 (unloadable by the game), uploaded for the game
	Spark = "rbxassetid://118023948914656",
]=] },
	{ [=[
local OWN_IMAGES = {
]=], [=[
local OWN_IMAGES = {
	Splat = "rbxassetid://95095001933723", -- 4x4 glossy toon ink splash (own_textures/art/ink_splat.png)
]=] },
	{ [=[
	Drop = "rbxassetid://105343743930105", -- teardrop (ink_drop.png)
]=], [=[
	Drop = "rbxassetid://105343743930105", -- teardrop (ink_drop.png)
	Spark = "rbxassetid://108642319283615", -- a white glow dot with a soft halo, off centre (ink_spark.png)
]=] },
	{ [=[
local TEXTURES = if OWN_TEXTURES then OWN_IMAGES else PACK_TEXTURES
]=], [=[
local TEXTURES = if OWN_TEXTURES then OWN_IMAGES else PACK_TEXTURES
local SPLAT_FLIPBOOK = TEXTURES.Splat
]=] },
	{ [=[
local SHARD_DROP = TEXTURES.Drop
-- "glowspark": the original file of rider286's rbxassetid://7922645282 (unloadable by the game), uploaded for the game
local GLOW_SPARK = "rbxassetid://118023948914656"
]=], [=[
local SHARD_DROP = TEXTURES.Drop
local GLOW_SPARK = TEXTURES.Spark
]=] },
	{ [=[

	-- (round 8, audit shared #41) the images that draw the swirl ring, the specks and the teardrops (the "OwnTextures"
	-- attribute, see the top of this file): Pack = the other creators' images, Own = the game's own replacements.
]=], [=[

	-- (round 8, audit shared #41 + follow-up) the images that draw the splat, the swirl ring, the specks, the teardrops
	-- and the glow spark (the "OwnTextures" attribute, see the top of this file): Pack = the other creators' images,
	-- Own = the game's own replacements. The Fallbacks above are keyed by the picked splat and spark.
]=] },
}
local out = live
for _, pair in HUNKS do
	out = once(out, pair[1], pair[2])
end
assert(sum(out) == 2406282696, "push3: result " .. sum(out))
local fn, err = loadstring(out)
assert(fn ~= nil, "push3: config does not compile: " .. tostring(err))
local SPEC = [=[
--!strict
--[[
	Audit/Gameplay/OwnTextures (round 8, 2026-11-14, audit shared#41; reference/own_textures/CHANGES.md)
	ShotVfxConfig's splat flipbook, swirl ring, specks, teardrops and glow spark come from other creators. The game now
	has its own drop-in replacements (original art, same frame layouts, sizes, fade and grey), picked by the attribute
	"OwnTextures" on ShotVfxConfig (exported as OwnTextures.Enabled; false / unset = the other creators' images, the look
	until the user picks). (follow-up 2026-11-14: the splat and the spark joined the first three.) Pins:
	  * the switch and both sets of images are there
	  * every emitter that draws one of the five images draws the set the switch picks, never the other set
	  * OFF draws exactly the five images the game drew before (the look stays until the user picks)
	  * the own images are five distinct uploads, none of them a pack image
	  * the splat, swirl and disc emitters keep their 4x4 flipbooks (the own sheets are 4x4 too); drops and spark have none
	  * the Fallbacks (still images for a texture that fails to load) are keyed by the picked splat and spark
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local CFG = require(ReplicatedStorage.Shared.Config.ShotVfxConfig) :: any

local KEYS = { "Splat", "Swirl", "Specs", "Drop", "Spark" }

-- the emitters that draw each image today (a new emitter of one of them joins its list)
local USERS: { [string]: { string } } = {
	Splat = { "SplatFlat", "SplatFace", "BurstSplat", "MuzzleSplat", "MuzzleFlash" },
	Swirl = { "Swirl", "MuzzleRing", "SwirlFlat", "SwirlSheen", "InkBubbles" },
	Specs = { "Specs", "RiseSpecs" },
	Drop = { "PuddleDrops", "MuzzleDrops", "MuzzleSpikes", "TrailDrops", "RiseDrops", "WakeDrops", "RainDrops" },
	Spark = { "SparksLinger" },
}

-- what the game drew before the switch existed
local BEFORE: { [string]: string } = {
	Splat = "rbxassetid://92734552606620",
	Swirl = "rbxassetid://125371106485273",
	Specs = "rbxassetid://13332328212",
	Drop = "rbxassetid://8271975883",
	Spark = "rbxassetid://118023948914656",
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

		t.it("every emitter of the five images draws the set the switch picks, never the other", function()
			local picked = if own.Enabled then own.Own else own.Pack
			local other = if own.Enabled then own.Pack else own.Own
			local seen: { [string]: number } = { Splat = 0, Swirl = 0, Specs = 0, Drop = 0, Spark = 0 }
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

		t.it("OFF draws the five images the game drew before", function()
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

		t.it("the own images are five distinct uploads, none of them a pack image", function()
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

		t.it("the splat, swirl and disc emitters keep their 4x4 flipbooks; the teardrops and the spark have none", function()
			for _, name in USERS.Splat do
				t.expect(CFG.Emitters[name].Flipbook.Layout).toBe("Grid4x4")
			end
			for _, name in USERS.Spark do
				t.expect(CFG.Emitters[name].Flipbook).toBe(nil)
			end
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

		t.it("the Fallbacks are keyed by the picked splat and spark", function()
			local picked = if own.Enabled then own.Own else own.Pack
			local other = if own.Enabled then own.Pack else own.Own
			t.expect(CFG.Fallbacks[picked.Splat] ~= nil).toBe(true)
			t.expect(CFG.Fallbacks[picked.Spark] ~= nil).toBe(true)
			t.expect(CFG.Fallbacks[other.Splat]).toBe(nil)
			t.expect(CFG.Fallbacks[other.Spark]).toBe(nil)
		end)
	end)
end
]=]
assert(sum(SPEC) == 3550099016, "push3: spec text " .. sum(SPEC))
local fs, errs = loadstring(SPEC)
assert(fs ~= nil, "push3: spec does not compile: " .. tostring(errs))
SES:UpdateSourceAsync(target, function()
	return out
end)
assert(sum(target.Source) == 2406282696, "push3: config write did not land")
SES:UpdateSourceAsync(spec :: any, function()
	return SPEC
end)
assert(sum((spec :: any).Source) == 3550099016, "push3: spec write did not land")
return "push3: ShotVfxConfig 141511969 -> " .. sum(target.Source) .. " (" .. #target.Source .. " B); OwnTextures.spec 2338088044 -> " .. sum((spec :: any).Source) .. "; attribute " .. tostring(target:GetAttribute("OwnTextures"))
