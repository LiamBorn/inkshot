-- Lead: Data/ItemRarity.spec's HUD case pinned the live WeaponName gradients to ItemRarity's Figma values, but the user's
-- 11-07 card look (FinalV3, kept by the 11-09 GameplayShowcase) gives the HUD its own name gradients. Keep the case as a
-- structure check (one three-stop gradient per tier), stop comparing colours. Checksum-gated single-match replace.
local spec = game.ServerStorage.Tests.Data:FindFirstChild("ItemRarity.spec")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = spec.Source
assert(sum(src) == 3395916459, "ItemRarity.spec changed since read: " .. sum(src))
local function rep(s, old, new)
	local a, b = string.find(s, old, 1, true)
	assert(a, "anchor not found: " .. string.sub(old, 1, 60))
	assert(not string.find(s, old, b + 1, true), "anchor not unique")
	return string.sub(s, 1, a - 1) .. new .. string.sub(s, b + 1)
end
src = rep(src, "t.it(\"the live match HUD's WeaponName name gradients are the same colours (when the HUD has them)\", function()",
	"t.it(\"the live match HUD's WeaponName name gradients: one three-stop gradient per tier (when the HUD has them)\", function()\n\t\t\t-- (2026-11-13, audit clean-up) the HUD's card look (11-07 FinalV3, kept by the 11-09 GameplayShowcase) has its own\n\t\t\t-- name gradients by the user's design, so only the structure is pinned here, not ItemRarity's Figma colours.")
src = rep(src, "\t\t\t\t\tt.expect(tier .. \" \" .. stops(gradient.Color)).toBe(tier .. \" \" .. FIGMA[tier])",
	"\t\t\t\t\tt.expect(tier .. \" \" .. #gradient.Color.Keypoints).toBe(tier .. \" 3\")")
local fn, err = loadstring(src)
assert(fn, "compile: " .. tostring(err))
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function() return src end)
return "ItemRarity.spec 3395916459 -> " .. sum(spec.Source) .. " (" .. #spec.Source .. " B)"
