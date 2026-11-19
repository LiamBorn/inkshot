-- The id rename of 2026-10-03 (Ivory arsenal), as it was run in Edit mode (execute_luau).
-- Re-run it only on a place that still has the OLD ids (e.g. after a sync overwrote the Studio edits);
-- afterwards re-apply the hand edits listed in CHANGES.md.
-- Two passes: (1) every script outside ServerStorage.Tests except EXCLUDE, (2) the specs, where the
-- Blaster-mechanics specs map the Popper Blaster to the Ink RPG (the weapon that now uses the archetype).

local SES = game:GetService("ScriptEditorService")
local BASE = {
	{ "TwinfinDualies", "InkBurstRifle" }, { "Twinfin Dualies", "Ink Burst Rifle" },
	{ "GlintCharger", "InkSniper" }, { "Glint Charger", "Ink Sniper" },
	{ "SplatBomb", "InkGrenade" }, { "Splat Bomb", "Ink Grenade" },
	{ "Spritzer", "InkAK" },
}
local EXCLUDE = {
	-- shipped migration steps keep the v0..v2 ids (step 2 -> 3 renames them)
	["ServerScriptService.Server.Services.DataService.Migrations"] = true,
	-- archetype docs describe the mechanics, not the new guns (hand-edited instead)
	["ReplicatedStorage.Shared.Weapons.Archetypes.Dualies"] = true,
	["ReplicatedStorage.Shared.Weapons.Archetypes.Blaster"] = true,
	["ReplicatedStorage.Shared.Weapons.Archetypes.Common.DualiesRules"] = true,
	["ServerScriptService.Server.Services.WeaponService.Archetypes.Dualies"] = true,
	["ServerScriptService.Server.Services.WeaponService.Archetypes.Blaster"] = true,
	-- hand-edited configs
	["ReplicatedStorage.Shared.Config.WeaponConfig"] = true,
	["ReplicatedStorage.Shared.Config.ItemCatalog"] = true,
	["ReplicatedStorage.Shared.Config.SubWeaponConfig"] = true,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController.FeedbackMap"] = true,
	-- a stored v1 profile (migration fixture): keeps its old ids on purpose
	["ServerStorage.Tests.Data.Fixtures.ProfileV1"] = true,
}
local BLASTER_SPECS = { ["Blaster.spec"] = true, ["ArchetypeConfig.spec"] = true, ["ArchetypesLive.spec"] = true, ["Presentation.spec"] = true }

local function plain(s)
	return (s:gsub("%p", "%%%0"))
end

local changed = {}
for _, s in ipairs(game:GetDescendants()) do
	if s:IsA("LuaSourceContainer") and not EXCLUDE[s:GetFullName()] then
		local ok, src = pcall(function()
			return s.Source
		end)
		if ok and src then
			local list = table.clone(BASE)
			local isSpec = s:GetFullName():find("^ServerStorage%.Tests") ~= nil
			if isSpec and BLASTER_SPECS[s.Name] then
				table.insert(list, { "PopperBlaster", "InkRPG" })
				table.insert(list, { "Popper Blaster", "Ink RPG" })
			else
				table.insert(list, { "PopperBlaster", "InkShotgun" })
				table.insert(list, { "Popper Blaster", "Ink Shotgun" })
			end
			local new, total = src, 0
			for _, pair in ipairs(list) do
				local n
				new, n = new:gsub(plain(pair[1]), pair[2])
				total += n
			end
			if total > 0 then
				SES:UpdateSourceAsync(s, function()
					return new
				end)
				table.insert(changed, s:GetFullName() .. " (" .. total .. ")")
			end
		end
	end
end
return #changed .. "\n" .. table.concat(changed, "\n")
